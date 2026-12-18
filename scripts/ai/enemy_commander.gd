class_name EnemyCommander
extends Node
## The sect's commander, the Chief Architect (D-031, issue #14): a minimal rule-based AI that plays
## by the player's rules. It has no hero, so it stands in for one: it claims and builds on pads
## with short delays instead of walking there. Everything else is the same as the player's: the
## same pads, claim time, income, building costs, free timed production up to caps, and the same
## unit orders (units charge down lanes on the lane graph).
##
## Five rules, checked every `enemy_ai.think_interval_s`, thresholds in tuning ("enemy_ai.*"):
##
## 1. Claim. One pad at a time, like a hero: the neutral pad nearest its base that touches its
##    own territory on the lane graph and is no farther from its base than `claim_reach` times the
##    distance to the other base. It waits `claim_delay_s` (the walk it doesn't make), then claims
##    for the pad's claim time. Any enemy of its side on the pad resets the claim.
## 2. Build. An owned empty pad gets a building after `build_delay_s`, when affordable: a Motor
##    Pool once Barracks outnumber Motor Pools by `barracks_per_motor_pool`, else a Barracks.
## 3. Defend. Enemies within `defend_radius` of one of its pads (with a building) or its base are
##    a threat. It sends its nearest free units there until their power is `defend_ratio` times the
##    threat's power.
## 4. Push. Free units march on the other side's nearest pad building (by lane distance from its
##    own base), or its base when it has none, once their power reaches `push_advantage` times the
##    other side's army, and at least `push_min_power`. When every production building is capped,
##    holding is wasting production, so it settles for `capped_push_advantage` instead.
## 5. Units it has sent stay where they end up and join the next order.
##
## "Free" units are ready idle units at its buildings plus sent units that have arrived and have
## nothing in range. Power is "enemy_ai.power.<kind>" per unit (the hero counts as "hero").
##
## Side-agnostic: `side` can be either side, so AI-vs-AI runs can time matches. Gameplay is in
## tick(delta) and the static rule functions so tests can drive it on set-up boards.

signal claimed(pad: Pad)
signal built(pad: Pad, building: PadBuilding)
signal pushed(target: StringName, count: int)
signal scrambled(site: StringName, count: int)

var side: int = Side.ENEMY
var economy: Economy
var graph: LaneGraph
## Pad and base nodes by lane graph id (GameMap.sites).
var sites: Dictionary = {}
## Node every trained unit lives under (GameMap.units_root()).
var units_root: Node

## Pad being claimed, the seconds left before the claim starts, and claim progress.
var claiming: Pad
var claim_wait := 0.0
var claim_progress := 0.0

var _think_left := 0.0
## Seconds each owned empty pad has waited for a building, by pad.
var _build_wait := {}


func _physics_process(delta: float) -> void:
	tick(delta)


func other_side() -> int:
	return Side.PLAYER if side == Side.ENEMY else Side.ENEMY


static func cfg(key: String) -> Variant:
	return Tuning.get_value("enemy_ai.%s" % key)


## Power of one unit of `kind` ("infantry", "vehicle" or "hero").
static func power_of(kind: StringName) -> float:
	return float(Tuning.get_value("enemy_ai.power.%s" % kind))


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


## One step: claim and build timers every step, orders every think interval.
func tick(delta: float) -> void:
	if economy == null or graph == null:
		return
	_advance_claim(delta)
	_advance_builds(delta)
	_think_left -= delta
	if _think_left > 0.0:
		return
	_think_left = float(cfg("think_interval_s"))
	think()


## Makes this interval's decisions: pick a pad to claim, defend, then push.
func think() -> void:
	if claiming == null:
		var pad := claim_target()
		if pad != null:
			claiming = pad
			claim_wait = float(cfg("claim_delay_s"))
			claim_progress = 0.0
	var defended := defend()
	if not defended:
		push()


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
	var reach := float(cfg("claim_reach"))
	var best: Pad = null
	var best_d := INF
	for pad in pads():
		if pad.side != Side.NEUTRAL or not _touches_own_site(pad.node_id):
			continue
		var d := _lane_distance(mine.node_id, pad.node_id)
		if theirs != null and d > _lane_distance(theirs.node_id, pad.node_id) * reach + 0.01:
			continue
		if d < best_d:
			best_d = d
			best = pad
	return best


func _touches_own_site(id: StringName) -> bool:
	for n in graph.neighbors(id):
		if sites.has(n) and sites[n].side == side:
			return true
	return false


## True when an enemy of this side (hero or unit) stands on `pad`.
func is_contested(pad: Pad) -> bool:
	for node in Damage.enemies_near(get_tree(), side, pad.global_position, Pad.radius()):
		if node is Unit or node is Hero:
			return true
	return false


func _advance_claim(delta: float) -> void:
	if claiming == null:
		return
	if not is_instance_valid(claiming) or claiming.side != Side.NEUTRAL:
		claiming = null
		return
	if claim_wait > 0.0:
		claim_wait -= delta
		return
	if is_contested(claiming):
		claim_progress = 0.0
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
	var counts := {PadBuilding.BARRACKS: 0, PadBuilding.MOTOR_POOL: 0}
	var empty: Array[Pad] = []
	for pad in pads():
		if pad.side != side:
			_build_wait.erase(pad)
			continue
		if pad.building != null:
			counts[pad.building.kind] = counts.get(pad.building.kind, 0) + 1
		else:
			empty.append(pad)
	for pad in empty:
		_build_wait[pad] = _build_wait.get(pad, 0.0) + delta
		if _build_wait[pad] < float(cfg("build_delay_s")):
			continue
		var kind := next_building(counts[PadBuilding.BARRACKS], counts[PadBuilding.MOTOR_POOL])
		var b := pad.build(kind, side, economy)
		if b != null:
			_build_wait.erase(pad)
			counts[kind] += 1
			built.emit(pad, b)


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
		if u.state == Unit.State.IDLE or (u.has_arrived() and u.target == null):
			out.append(u)
	return out


static func power(units: Array) -> float:
	var total := 0.0
	for u in units:
		total += power_of(u.kind)
	return total


## The other side's whole army: its units plus its hero if alive.
func opposing_power() -> float:
	var total := power(units_of(other_side()))
	for h in get_tree().get_nodes_in_group(Damage.GROUP):
		if h is Hero and h.side == other_side() and h.is_alive():
			total += power_of(&"hero")
	return total


## True when every production building of this side is full (and it has at least one).
func all_capped() -> bool:
	var any := false
	for pad in pads():
		if pad.side == side and pad.building != null and is_instance_valid(pad.building):
			any = true
			if not pad.building.is_capped():
				return false
	return any


func _send(units: Array[Unit], node_id: StringName) -> void:
	for u in units:
		u.state = Unit.State.CHARGING
		u.march_to(graph, node_id)


# --- Rule 3: defend -----------------------------------------------------------------------------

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
				p += power_of(&"hero")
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


# --- Rule 4: push -------------------------------------------------------------------------------

## Where a push goes: the other side's pad with a building nearest this side's base by lane
## distance, else the other side's base. Empty if neither exists.
func push_target() -> StringName:
	var mine := own_base()
	var best: StringName = &""
	var best_d := INF
	for pad in pads():
		if pad.side != other_side() or pad.building == null:
			continue
		var d := _lane_distance(mine.node_id, pad.node_id) if mine != null else 0.0
		if d < best_d:
			best_d = d
			best = pad.node_id
	if best == &"" and other_base() != null:
		best = other_base().node_id
	return best


## Sends every free unit at the push target if rule 4 says so. Returns how many went.
func push() -> int:
	var free := free_units()
	if not wants_push(power(free), opposing_power(), all_capped()):
		return 0
	var target := push_target()
	if target == &"":
		return 0
	_send(free, target)
	pushed.emit(target, free.size())
	return free.size()
