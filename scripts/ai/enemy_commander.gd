class_name EnemyCommander
extends Node
## The sect's commander, the Chief Architect (D-031): a rule-based AI that plays by the player's
## rules. Same pads, claim time, income, building costs, free timed production up to caps, same unit
## orders. In a match it has a `hero` (its Proctor), who must stand on a pad to claim, build or
## upgrade there. Without one it stands in for a hero with short delays (`claim_delay_s`,
## `build_delay_s`), which tests use.
##
## Rules, checked every `enemy_ai.think_interval_s`, thresholds in tuning ("enemy_ai.*"):
##
## 1. Claim. One pad at a time: the nearest neutral pad that touches its own territory and is no
##    farther from its base than the reach allows. It skips pads the other side is holding in force.
## 2. Build. An owned empty pad gets a building when affordable: a Motor Pool once Barracks outnumber
##    Motor Pools by `barracks_per_motor_pool`, else a Barracks. In a base with several slots that comes
##    first, then a Supply Post (up to `supply_max`), then a Cannon, then more troops. Once it has
##    `shield_after` buildings (`shield_after_behind` when it holds fewer pads), a base without a shield dome gets one before those (up to `shield_max`). With its pads
##    full, it upgrades.
## 3. Fall back. A push that is outweighed `fall_back_ratio` to one where it stands walks home to its
##    nearest pad instead of dying there.
## 4. Defend. Enemies within `defend_radius` of one of its pads (with a building) or its base are a
##    threat. It sends its nearest free units until they are `defend_ratio` times the threat.
## 5. Push. When its free power reaches `push_advantage` times the other side's army (and at least
##    `push_min_power`), it attacks the target that is closest, richest and least guarded. At
##    It leaves pads under a shield dome alone without `storm_infantry`
##    to walk in; with them, the infantry goes for the generator first. At `flank_min_power` it splits and sends `flank_share` of the army at a second target. When every
##    building is capped, waiting wastes production, so it settles for `capped_push_advantage`.
## 6. Raid. Every `raid_interval_s` without a push, `raid_size` units go for the softest pad.
## 7. Hunt. Every `hunt_interval_s` (difficulty) a squad goes after the other side's hero and keeps
##    following it. Squads grow through the match, so standing around is never safe for long.
## 8. Save up. From `save_from_s` (difficulty) on, it puts money aside: no upgrades, no extra buildings on
##    a base that has one, no raids or hunts. At its goal (`save_goal`, a bit different every time and
##    bigger each round) it spends it all on Reinforcements, lets them gather for `gather_s`, and marches
##    with everything for `march_s`. Then it rebuilds for `regroup_s` before saving again. When a much
##    bigger army is at its door, it spends what it has at once.
##
## Each push picks its way: straight there, or round by another pad when the direct way
## runs into the other side's troops.
##
## "Free" units are ready idle units at its buildings plus sent units that have arrived and have
## nothing in range. Power is "enemy_ai.power.<kind>" per unit (heroes and turrets have one too).
##
## Side-agnostic: `side` can be either side, so AI-vs-AI runs can time matches. Gameplay is in
## tick(delta) and the static rule functions so tests can drive it on set-up boards.

signal claimed(pad: Pad)
signal built(pad: Pad, building: PadBuilding)
signal pushed(target: StringName, count: int)
signal scrambled(site: StringName, count: int)
signal upgraded(pad: Pad)
signal raided(target: StringName, count: int)
signal fell_back(count: int)
signal hunting(count: int)

var side: int = Side.ENEMY
var economy: Economy
var graph: LaneGraph
## Pad and base nodes by lane graph id (GameMap.sites).
var sites: Dictionary = {}
## Node every trained unit lives under (GameMap.units_root()).
var units_root: Node
## The hero that claims and builds for it (Proctor.setup sets it). Null: it claims by timer.
var hero: Hero

## Pad being claimed, the seconds left before the claim starts, and claim progress.
var claiming: Pad
var claim_wait := 0.0
var claim_progress := 0.0

## Seconds left before it may push or raid (difficulty). It still claims, builds and defends.
var grace_left := 0.0
## Training speed of its pad buildings, 1 is normal (difficulty).
var train_rate := 1.0

## Where it buys troops. Null: it never saves up.
var reinforcements: Reinforcements
## Seconds into the match before it starts saving, and the money it first aims for (difficulty).
var save_from_s := 0.0
var save_goal := 0.0:
	set(value):
		save_goal = value
		_next_goal = _vary(value)
var _next_goal := 0.0
## Seconds until the bought army sets off, and left of its march.
var _gather := 0.0
var _march := 0.0
var _regroup := 0.0

var _think_left := 0.0
## Seconds each owned empty pad has waited for a building, by pad.
var _build_wait := {}
## Groups sent out: {"units": Array[Unit], "target": StringName}.
var _pushes: Array[Dictionary] = []
var _raid_left := -1.0
## Hunting squads (difficulty): seconds to the next one, between them, and their starting size.
## An interval of 0 turns hunting off.
var hunt_left := 0.0
var hunt_interval_s := 0.0
var hunt_size := 0
var _hunters: Array[Unit] = []
var _elapsed := 0.0
## Pads given up on after a standoff, and the seconds until they are worth another try.
var _avoid := {}
var _standoff := 0.0


func _physics_process(delta: float) -> void:
	tick(delta)


func other_side() -> int:
	return Side.PLAYER if side == Side.ENEMY else Side.ENEMY


## Seconds since the match began.
func elapsed() -> float:
	return _elapsed


static func cfg(key: String) -> Variant:
	return Tuning.get_value("enemy_ai.%s" % key)


## Power of one unit of `kind` ("infantry", "vehicle" or "hero").
static func power_of(kind: StringName) -> float:
	return float(Tuning.get_value("enemy_ai.power.%s" % kind))


## Power of a hero: far more inside a tank.
static func hero_power(h: Hero) -> float:
	return power_of(&"hero" if h.driving == null else &"tank")


## True while the other side's hero is driving a tank. Troops that can hurt it come first then.
func faces_tank() -> bool:
	var foe := rival()
	return foe != null and foe.driving != null


## Rule 4: whether `available` power should push against `opposing` power. `all_capped` is true
## when every production building is full.
static func wants_push(available: float, opposing: float, all_capped: bool) -> bool:
	if available < float(cfg("push_min_power")):
		return false
	var ratio := float(cfg("capped_push_advantage" if all_capped else "push_advantage"))
	return available >= opposing * ratio


## Rule 2: which building to put up next, given how many of each it already has.
static func next_building(barracks: int, motor_pools: int) -> StringName:
	if barracks >= (motor_pools + 1) * int(cfg("barracks_per_motor_pool")):
		return PadBuilding.MOTOR_POOL
	return PadBuilding.BARRACKS


## Rule 2 for `pad`, which has room: troops first, then money, then defense.
func choose_building(pad: Pad) -> StringName:
	var counts := {PadBuilding.BARRACKS: 0, PadBuilding.MOTOR_POOL: 0, PadBuilding.SUPPLY: 0}
	for p in pads():
		for b in p.standing(side):
			counts[b.kind] = counts.get(b.kind, 0) + 1
	if faces_tank():
		return PadBuilding.CANNON if pad.slots.size() > 1 and pad.cannons().is_empty() else PadBuilding.MOTOR_POOL
	if pad.slots.size() > 1 and not pad.trainers().is_empty():
		var total := 0
		for kind in counts:
			total += counts[kind]
		var here := pad.standing(side).map(func(b: PadBuilding) -> StringName: return b.kind)
		# A side that is behind digs in sooner, so domes help it hold on rather than help the leader.
		var enough := int(cfg("shield_after" if economy.pads_behind(side) == 0 else "shield_after_behind"))
		if total >= enough and PadBuilding.SHIELD not in here \
				and counts.get(PadBuilding.SHIELD, 0) < int(cfg("shield_max")):
			return PadBuilding.SHIELD
		if PadBuilding.SUPPLY not in here and counts[PadBuilding.SUPPLY] < int(cfg("supply_max")):
			return PadBuilding.SUPPLY
		if pad.cannons().is_empty():
			return PadBuilding.CANNON
	return next_building(counts[PadBuilding.BARRACKS], counts[PadBuilding.MOTOR_POOL])


## One step: claim and build timers every step, orders every think interval.
func tick(delta: float) -> void:
	if economy == null or graph == null:
		return
	_advance_claim(delta)
	_advance_builds(delta)
	if _raid_left < 0.0:
		_raid_left = float(cfg("raid_interval_s"))
	_raid_left = maxf(_raid_left - delta, 0.0)
	grace_left = maxf(grace_left - delta, 0.0)
	hunt_left -= delta
	_elapsed += delta
	if _gather > 0.0 or (reinforcements != null and reinforcements.queued() > 0):
		_gather = maxf(_gather - delta, 0.0)
	elif _march > 0.0:
		_march -= delta
		if _march <= 0.0:
			_regroup = cfg("regroup_s")
	else:
		_regroup = maxf(_regroup - delta, 0.0)
	for pad in _avoid.keys():
		_avoid[pad] -= delta
		if _avoid[pad] <= 0.0:
			_avoid.erase(pad)
	_think_left -= delta
	if _think_left > 0.0:
		return
	_think_left = float(cfg("think_interval_s"))
	think()


## Makes this interval's decisions: pick a pad to claim, defend, then push.
func think() -> void:
	if claiming != null and hero != null and _is_held(claiming):
		claiming = null
	if claiming == null:
		var pad := claim_target()
		if pad != null:
			claiming = pad
			_standoff = 0.0
			claim_wait = float(cfg("claim_delay_s"))
			claim_progress = 0.0
	_spend_savings()
	if is_marching():
		march()
		return
	fall_back()
	hunt()
	if defend() or grace_left > 0.0 or is_gathering() or is_saving() or push() > 0:
		return
	if _raid_left <= 0.0:
		raid()


# --- Sites --------------------------------------------------------------------------------------

func own_base() -> Base:
	return _base_of(side)


func other_base() -> Base:
	return _base_of(other_side())


func _base_of(s: int) -> Base:
	for id in sites:
		if sites[id] is Base and sites[id].side == s:
			return sites[id]
	return null


func pads() -> Array[Pad]:
	var out: Array[Pad] = []
	for id in sites:
		if sites[id] is Pad:
			out.append(sites[id])
	return out


func _lane_distance(from: StringName, to: StringName) -> float:
	var path := graph.find_path(from, to)
	return graph.path_length(path) if not path.is_empty() else INF


# --- Rule 1: claim ------------------------------------------------------------------------------

## The neutral pad to claim next, or null: nearest its base by lane distance, touching a site it
## owns, and within `claim_reach` of its half of the map.
func claim_target() -> Pad:
	var mine := own_base()
	var theirs := other_base()
	if mine == null:
		return null
	var reach := float(cfg("claim_reach")) if hero == null else Proctor.cfg("claim_reach")
	var best: Pad = null
	var best_d := INF
	for pad in pads():
		if not pad.is_open_to(side) or not _touches_own_site(pad.node_id):
			continue
		var d := _lane_distance(mine.node_id, pad.node_id)
		if theirs != null and d > _lane_distance(theirs.node_id, pad.node_id) * reach + 0.01:
			continue
		if hero != null:
			if _is_held(pad) or _avoid.has(pad):
				continue
			# Near the hero, but its own side of the map first.
			d = d * float(cfg("claim_home_weight")) \
				+ LaneGraph.to_plane(hero.global_position).distance_to(LaneGraph.to_plane(pad.global_position))
		if d < best_d:
			best_d = d
			best = pad
	return best


# True when the other side has clearly more troops round `pad` than this side, its hero included.
func _is_held(pad: Pad) -> bool:
	var at := LaneGraph.to_plane(pad.global_position)
	var r := float(cfg("site_radius"))
	return power_near(other_side(), at, r) > maxf(power_near(side, at, r), power_of(&"hero"))


func _touches_own_site(id: StringName) -> bool:
	for n in graph.neighbors(id):
		if sites.has(n) and sites[n].side == side:
			return true
	return false


## True when an enemy of this side (hero or unit) stands on `pad`.
func is_contested(pad: Pad) -> bool:
	for node in Damage.enemies_near(get_tree(), side, pad.global_position, pad.reach()):
		if node is Unit or node is Hero:
			return true
	return false


func _advance_claim(delta: float) -> void:
	if claiming == null:
		return
	if not is_instance_valid(claiming) or not claiming.is_open_to(side):
		claiming = null
		return
	if hero != null:
		if not hero.is_alive() or not claiming.contains(hero.global_position):
			claim_progress = 0.0
			return
	elif claim_wait > 0.0:
		claim_wait -= delta
		return
	if is_contested(claiming):
		claim_progress = 0.0
		_standoff += delta
		if hero != null and _standoff >= float(cfg("standoff_s")):
			_avoid[claiming] = float(cfg("standoff_retry_s"))
			claiming = null
			_standoff = 0.0
		return
	claim_progress += delta
	if claim_progress >= Pad.claim_time():
		var pad := claiming
		claiming = null
		claim_progress = 0.0
		pad.side = side
		claimed.emit(pad)


# --- Rule 2: build ------------------------------------------------------------------------------

func _advance_builds(delta: float) -> void:
	var empty: Array[Pad] = []
	for pad in pads():
		if pad.side != side:
			_build_wait.erase(pad)
			continue
		if pad.can_build(side) and not (is_saving() and pad.building != null):
			empty.append(pad)
	for pad in empty:
		_build_wait[pad] = _build_wait.get(pad, 0.0) + delta
		if hero != null:
			if not _hero_on(pad):
				_build_wait[pad] = 0.0
				continue
			if _build_wait[pad] < Proctor.cfg("build_s"):
				continue
		elif _build_wait[pad] < float(cfg("build_delay_s")):
			continue
		var b := pad.build(choose_building(pad), side, economy)
		if b != null:
			b.train_rate = train_rate
			if hero != null:
				b.muster()
			_build_wait.erase(pad)
			built.emit(pad, b)
	if hero != null:
		for pad in pads():
			if pad in empty or is_saving():
				continue
			if _hero_on(pad) and pad.upgrade(side, economy):
				upgraded.emit(pad)


func _hero_on(pad: Pad) -> bool:
	return hero.is_alive() and pad.contains(hero.global_position)


## The own pad nearest the hero where it could spend money right now: an empty one it can build on,
## or, with none empty, one it can upgrade. Null when there is nothing to do.
func pad_to_build() -> Pad:
	var empty: Array[Pad] = []
	var full: Array[Pad] = []
	var saving := false
	for pad in pads():
		if pad.side != side:
			continue
		if is_saving() and pad.building != null:
			continue
		if pad.can_build(side):
			if economy.can_afford(side, PadBuilding.cost_of(choose_building(pad))):
				empty.append(pad)
			else:
				saving = true
		elif pad.can_upgrade(side) and economy.can_afford(side, PadBuilding.upgrade_cost_of(pad.upgradeable(side).kind)):
			full.append(pad)
	if empty.is_empty() and saving:
		return null
	var best: Pad = null
	var best_d := INF
	for pad in (full if empty.is_empty() else empty):
		var d := pad.global_position.distance_to(hero.global_position) if hero != null else 0.0
		if d < best_d and not _is_held(pad):
			best_d = d
			best = pad
	return best


# --- Armies -------------------------------------------------------------------------------------

## Every live unit of side `s` under the units root.
func units_of(s: int) -> Array[Unit]:
	var out: Array[Unit] = []
	if units_root == null:
		return out
	for n in units_root.get_children():
		if n is Unit and n.side == s and n.is_alive() and not n.is_queued_for_deletion():
			out.append(n)
	return out


## Units free for a new order: ready idle ones at buildings, and sent ones that have arrived and
## have nothing in range.
func free_units() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in units_of(side):
		if u in _hunters:
			continue
		if u.state == Unit.State.IDLE or (u.has_arrived() and u.target == null):
			out.append(u)
	return out


static func power(units: Array) -> float:
	var total := 0.0
	for u in units:
		total += power_of(u.kind)
	return total


## Power of side `s` within `radius` of a ground-plane point: units, hero and turrets.
func power_near(s: int, point: Vector2, radius: float) -> float:
	var total := 0.0
	for node in get_tree().get_nodes_in_group(Damage.GROUP):
		if node.get("side") != s or node.is_queued_for_deletion() or not node.call("is_alive"):
			continue
		if LaneGraph.to_plane(node.global_position).distance_to(point) > radius:
			continue
		if node is Unit:
			total += power_of(node.kind)
		elif node is Hero:
			total += hero_power(node)
		elif node is Turret:
			total += power_of(&"turret")
		elif node is Cannon:
			total += power_of(&"cannon")
	return total


## The other side's whole army: its units plus its hero if alive.
func opposing_power() -> float:
	var total := power(units_of(other_side()))
	for h in get_tree().get_nodes_in_group(Damage.GROUP):
		if h is Hero and h.side == other_side() and h.is_alive():
			total += hero_power(h)
	return total


## True when every production building of this side is full (and it has at least one).
func all_capped() -> bool:
	var any := false
	for pad in pads():
		if pad.side != side:
			continue
		for b in pad.trainers():
			any = true
			if not b.is_capped():
				return false
	return any


func _send(units: Array[Unit], node_id: StringName, via: StringName = &"") -> void:
	for u in units:
		u.state = Unit.State.CHARGING
		if via != &"":
			u.march_route([graph.position_of(via), graph.position_of(node_id)] as Array[Vector2])
		else:
			u.march_to(graph, node_id)


static func _center(units: Array[Unit]) -> Vector2:
	var sum := Vector2.ZERO
	for u in units:
		sum += u.plane_position()
	return sum / maxi(units.size(), 1)


## A pad to go round by on the way from `from` to `target`, or empty to go straight. The
## shortest way wins, but every bit of enemy power met on it counts as extra distance.
func pick_route(from: Vector2, target: StringName) -> StringName:
	var to := graph.position_of(target)
	var straight := from.distance_to(to)
	var best: StringName = &""
	var best_cost := _route_cost([from, to] as Array[Vector2], to)
	for pad in pads():
		var at := LaneGraph.to_plane(pad.global_position)
		var length := from.distance_to(at) + at.distance_to(to)
		if pad.node_id == target or length > straight * float(cfg("route_max_detour")) or from.distance_to(at) < 8.0:
			continue
		var cost := _route_cost([from, at, to] as Array[Vector2], to)
		if cost < best_cost:
			best_cost = cost
			best = pad.node_id
	return best


func _route_cost(points: Array[Vector2], target: Vector2) -> float:
	var length := 0.0
	var danger := 0.0
	var step := float(cfg("site_radius"))
	for i in points.size() - 1:
		var leg := points[i].distance_to(points[i + 1])
		length += leg
		for j in range(1, ceili(leg / step)):
			var p := points[i].lerp(points[i + 1], j * step / leg)
			# Whoever guards the target is met whichever way they come.
			if p.distance_to(target) > step * 1.2:
				danger = maxf(danger, power_near(other_side(), p, step * 0.7))
		if i > 0:
			danger = maxf(danger, power_near(other_side(), points[i], step * 0.7))
	return length + danger * float(cfg("route_guard_weight")) + randf() * float(cfg("route_jitter"))


# --- Rule 3: fall back --------------------------------------------------------------------------

## Pulls every push that is badly outweighed where it stands back to its nearest own pad or base.
## Returns how many units turned round.
func fall_back() -> int:
	var turned := 0
	var r := float(cfg("group_radius"))
	for i in range(_pushes.size() - 1, -1, -1):
		var units: Array[Unit] = []
		for u in _pushes[i]["units"]:
			if is_instance_valid(u) and not u.is_queued_for_deletion() and u.is_alive():
				units.append(u)
		_pushes[i]["units"] = units
		if units.is_empty() or units.all(func(u: Unit) -> bool: return u.has_arrived() and u.target == null):
			_pushes.remove_at(i)
			continue
		var at := _center(units)
		var theirs := power_near(other_side(), at, r)
		if theirs < maxf(power_near(side, at, r), 1.0) * float(cfg("fall_back_ratio")):
			continue
		var home := _nearest_own_site(at)
		if home == &"":
			continue
		_send(units, home)
		for u in units:
			u.falling_back = true
		turned += units.size()
		_pushes.remove_at(i)
	if turned > 0:
		fell_back.emit(turned)
	return turned


func _nearest_own_site(point: Vector2) -> StringName:
	var best: StringName = &""
	var best_d := INF
	for id in sites:
		if sites[id].side != side:
			continue
		var d := graph.position_of(id).distance_to(point)
		# A site they are standing at is the fight they are leaving.
		if d < best_d and d > float(cfg("group_radius")):
			best_d = d
			best = id
	return best


# --- Rule 4: defend -----------------------------------------------------------------------------

## Threats to this side's sites: {"site": node id, "power": float, "point": Vector2}, the
## strongest first. Units and the hero within `defend_radius` of a base or a pad with a building.
func threats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := float(cfg("defend_radius"))
	for id in sites:
		var site: OwnedSite = sites[id]
		if site.side != side:
			continue
		if site is Pad and site.building == null:
			continue
		var p := 0.0
		for node in Damage.enemies_near(get_tree(), side, site.global_position, r):
			if node is Unit:
				p += power_of(node.kind)
			elif node is Hero:
				p += hero_power(node)
		if p > 0.0:
			out.append({"site": id, "power": p, "point": LaneGraph.to_plane(site.global_position)})
	out.sort_custom(func(a, b): return a["power"] > b["power"])
	return out


## Sends the nearest free units to the worst threat until they outweigh it by `defend_ratio`.
## Returns true when there was a threat (so it doesn't also push this interval).
func defend() -> bool:
	var list := threats()
	if list.is_empty():
		return false
	var threat: Dictionary = list[0]
	var point: Vector2 = threat["point"]
	var r := float(cfg("defend_radius"))
	# Units already near the site count toward the defense and stay put.
	var have := 0.0
	var spare: Array[Unit] = []
	var free := free_units()
	for u in units_of(side):
		if u.plane_position().distance_to(point) <= r:
			have += power_of(u.kind)
		elif u in free:
			spare.append(u)
	var need := float(threat["power"]) * float(cfg("defend_ratio"))
	spare.sort_custom(func(a: Unit, b: Unit): return a.plane_position().distance_squared_to(point) \
		< b.plane_position().distance_squared_to(point))
	var sent: Array[Unit] = []
	for u in spare:
		if have >= need:
			break
		sent.append(u)
		have += power_of(u.kind)
	if not sent.is_empty():
		_send(sent, threat["site"])
		scrambled.emit(threat["site"], sent.size())
	return true


# --- Rules 5 and 6: push and raid ----------------------------------------------------------------

## Sites worth attacking from `from`, best first: the other side's pads with buildings, and its base.
## Closer, richer and less guarded is better; the base waits until its pads are gone or bare.
func targets_from(from: Vector2) -> Array[StringName]:
	var scores := {}
	var r := float(cfg("site_radius"))
	for id in sites:
		var site: OwnedSite = sites[id]
		if site.side != other_side() or (site is Pad and site.building == null):
			continue
		var at := graph.position_of(id)
		var score := from.distance_to(at) + power_near(other_side(), at, r) * float(cfg("target_guard_weight"))
		if site is Base:
			score += float(cfg("target_base_penalty"))
		else:
			score -= (site.income_mult + site.standing(site.side).size() - 1) * float(cfg("target_value_weight"))
		scores[id] = score
	var out: Array[StringName] = []
	out.assign(scores.keys())
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return scores[a] < scores[b])
	return out


## Where a push from this side's base would go first. Empty if there is nothing to attack.
func push_target() -> StringName:
	var mine := own_base()
	var list := targets_from(LaneGraph.to_plane(mine.global_position) if mine != null else Vector2.ZERO)
	return list[0] if not list.is_empty() else &""


## Sends every free unit out if rule 5 says so. Returns how many went.
func push() -> int:
	var free := free_units()
	if not wants_push(power(free), opposing_power(), all_capped()):
		return 0
	return _push_with(free)


func _push_with(free: Array[Unit]) -> int:
	var from := _center(free)
	var list := targets_from(from)
	if _infantry(free).size() < int(cfg("storm_infantry")):
		list.assign(list.filter(func(id: StringName) -> bool: return dome_at(id) == null))
	if list.is_empty():
		return 0
	var flank: Array[Unit] = []
	if list.size() > 1 and power(free) >= float(cfg("flank_min_power")):
		var second := graph.position_of(list[1])
		free.sort_custom(func(a: Unit, b: Unit) -> bool: return a.plane_position().distance_squared_to(second) \
			< b.plane_position().distance_squared_to(second))
		var share := power(free) * float(cfg("flank_share"))
		while power(flank) < share:
			flank.append(free.pop_front())
	_attack(free, list[0])
	if not flank.is_empty():
		_attack(flank, list[1])
	_raid_left = float(cfg("raid_interval_s"))
	return free.size() + flank.size()


func _attack(units: Array[Unit], target: StringName) -> void:
	_send(units, target, pick_route(_center(units), target))
	_storm(units, target)
	_pushes.append({"units": units, "target": target})
	pushed.emit(target, units.size())


## The other side's shield dome over `site`, or null.
func dome_at(site: StringName) -> ShieldDome:
	return ShieldDome.over(graph.position_of(site), side)


static func _infantry(units: Array[Unit]) -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.kind == Unit.INFANTRY)


# Infantry sent at a pad under a dome goes straight for the generator.
func _storm(units: Array[Unit], target: StringName) -> void:
	var dome := dome_at(target)
	if dome == null:
		return
	for u in _infantry(units):
		u.focus_on(dome, graph.position_of(target))


## Sends a few units at the least guarded pad, to keep the other side busy. Returns how many went.
func raid() -> int:
	var free := free_units()
	var size := int(cfg("raid_size"))
	if free.size() < size:
		return 0
	var best: StringName = &""
	var best_guard := INF
	for pad in pads():
		if pad.side != other_side() or pad.building == null:
			continue
		var guard := power_near(other_side(), graph.position_of(pad.node_id), float(cfg("site_radius")))
		if guard < best_guard:
			best_guard = guard
			best = pad.node_id
	if best == &"" or best_guard > size * 1.5:
		return 0
	var to := graph.position_of(best)
	free.sort_custom(func(a: Unit, b: Unit) -> bool: return a.plane_position().distance_squared_to(to) \
		< b.plane_position().distance_squared_to(to))
	free.resize(size)
	_send(free, best, pick_route(_center(free), best))
	_storm(free, best)
	_pushes.append({"units": free, "target": best})
	_raid_left = float(cfg("raid_interval_s"))
	raided.emit(best, size)
	return size


# --- Rule 8: save up, then march ------------------------------------------------------------------

## True while it puts money aside for its next army.
func is_saving() -> bool:
	return reinforcements != null and _elapsed >= save_from_s and not faces_tank() and _regroup <= 0.0 \
		and not is_gathering() and not is_marching() and not reinforcements.trainers(Unit.INFANTRY).is_empty()


## The bought army is still coming out of its buildings or forming up.
func is_gathering() -> bool:
	return reinforcements != null and (_gather > 0.0 or (_march > 0.0 and reinforcements.queued() > 0))


func is_marching() -> bool:
	return _march > 0.0 and not is_gathering()


func _spend_savings() -> void:
	if reinforcements == null:
		return
	if is_saving() and economy.money(side) >= _next_goal:
		if raise_army() > 0:
			_gather = cfg("gather_s")
			_march = cfg("march_s")
			save_goal *= float(cfg("save_growth"))
	elif not is_gathering():
		var list := threats()
		if not list.is_empty() and list[0]["power"] > power(units_of(side)) * float(cfg("alarm_ratio")):
			raise_army()


## Spends all it can on troops, some of it on vehicles once it has a Motor Pool. Returns how many it bought.
func raise_army() -> int:
	var before := reinforcements.queued()
	var tanks := roundi(economy.money(side) * float(cfg("vehicle_share")) / Reinforcements.cost_of(Unit.VEHICLE))
	while tanks > 0 and reinforcements.problem(Unit.VEHICLE) == "" and reinforcements.buy(Unit.VEHICLE):
		tanks -= 1
	while reinforcements.problem(Unit.INFANTRY) == "" and reinforcements.buy(Unit.INFANTRY):
		pass
	return reinforcements.queued() - before


## Sends everyone who has nothing to do at the best target. No holding back and no turning round.
func march() -> int:
	var free := free_units()
	return _push_with(free) if not free.is_empty() else 0


static func _vary(goal: float) -> float:
	var spread := float(cfg("save_spread"))
	return goal * randf_range(1.0 - spread, 1.0 + spread)


# --- Rule 7: hunt -------------------------------------------------------------------------------

## The other side's hero while it is alive, or null.
func rival() -> Hero:
	for h in get_tree().get_nodes_in_group(Damage.GROUP):
		if h is Hero and h.side == other_side() and h.is_alive():
			return h
	return null


## Keeps the current hunters on the other hero's heels, and sends a new squad when it is time.
## Returns how many were sent.
func hunt() -> int:
	var prey := rival()
	_hunters.assign(_hunters.filter(func(u) -> bool: return is_instance_valid(u) and not u.is_queued_for_deletion() and u.is_alive()))
	if prey == null:
		_hunters.clear()
		return 0
	var at := LaneGraph.to_plane(prey.global_position)
	for u in _hunters:
		if u.target == null:
			_walk_to(u, at)
	if hunt_interval_s <= 0.0 or hunt_left > 0.0 or is_gathering() or is_saving():
		return 0
	var size := hunt_size + mini(floori(_elapsed / float(cfg("hunt_grow_s"))), int(cfg("hunt_grow_max")))
	var free := free_units()
	if free.size() < mini(size, 2):
		return 0
	hunt_left = hunt_interval_s
	free.sort_custom(func(a: Unit, b: Unit) -> bool: return a.plane_position().distance_squared_to(at) \
		< b.plane_position().distance_squared_to(at))
	if prey.driving != null:
		# Rifles barely scratch a tank, so armor goes first.
		var armor := free.filter(func(u: Unit) -> bool: return u.kind == Unit.VEHICLE)
		free.assign(armor + free.filter(func(u: Unit) -> bool: return u.kind != Unit.VEHICLE))
	free.resize(mini(size, free.size()))
	for u in free:
		u.state = Unit.State.CHARGING
		_walk_to(u, at)
	_hunters.append_array(free)
	hunting.emit(free.size())
	return free.size()


func _walk_to(u: Unit, at: Vector2) -> void:
	u.march_route([at] as Array[Vector2])
