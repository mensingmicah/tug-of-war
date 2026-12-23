class_name Proctor
extends Node
## The sect's field commander: drives a Hero for an EnemyCommander. The commander decides what to
## claim, build and attack; the Proctor has to walk there and do it, so the player can cut it off,
## and killing it stops the sect's claiming and building until it respawns.
##
## What it does, first match wins (numbers in tuning, "proctor.*"):
## 1. Step out of a strike that is about to land.
## 2. Badly hurt: go home and heal.
## 2b. Grab a weapon crate close by; one farther off waits until after 3b.
## 3. Claim the pad the commander picked, once the pad it stands on has its building.
## 3b. Put its own crew on a silent cannon nearby.
## 3c. Climb into an empty tank nearby.
## 4. Build or upgrade on an owned pad when there is money for it.
## 5. Buy the Armory, a main base upgrade or a tank with money to spare. Against a driven tank, its own
##    tank or the Launcher comes first.
## 6. Chase the other hero when it is near and this one is healthy.
## 7. Otherwise fight next to its army in the field. With no army out, go looking for trouble: the other
##    side's softest pad, or its hero. It never just stands around while healthy.
##
## In a fight it circles its target instead of standing still, and sometimes dashes when hit.
## Whatever it is doing, it shoots the nearest enemy it can see, in bursts and with some aim error,
## and calls a strike on a crowd. Side-agnostic, so AI-vs-AI runs can drive both heroes.

var hero: Hero
var commander: EnemyCommander

var goal := Vector2.ZERO
## Why it is going there, for debugging and tests.
var errand: StringName = &"idle"

## Shooting skill (difficulty): how far off a burst can be, and the rest between bursts.
var aim_error_deg := cfg("aim_error_deg")
var pause_s := cfg("pause_s")
## Seconds into the match before it buys a tank unprompted (difficulty).
var tank_from_s := cfg("tank_from_s")

var _path: Array[Vector2] = []
var _path_goal := Vector2.INF
var _think_left := 0.0
var _burst_left := 0.0
var _pause_left := 0.0
var _aim_error := 0.0
var _healing := false
var _strafe := 1.0
var _strafe_left := 0.0
var _last_health := 0.0
var _stuck_from := Vector2.INF
var _stuck_s := 0.0


static func cfg(key: String) -> float:
	return float(Tuning.get_value("proctor.%s" % key))


## Gives `driven` the Proctor's own health and speed. Call once, before play.
func setup(driven: Hero, for_commander: EnemyCommander) -> void:
	hero = driven
	commander = for_commander
	hero.player_controlled = false
	hero.set_stats(cfg("max_health"), cfg("move_speed"))
	commander.hero = hero
	goal = _here()
	_last_health = hero.health


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if hero == null or commander == null or not hero.is_alive():
		_healing = false
		_path.clear()  # it comes back somewhere else
		_stuck_from = Vector2.INF
		return
	_think_left -= delta
	if _think_left <= 0.0:
		_think_left = cfg("think_interval_s")
		think()
	_dodge()
	_circle(delta)
	_walk(delta)
	_fight(delta)


func _here() -> Vector2:
	return LaneGraph.to_plane(hero.global_position)


# --- Deciding -----------------------------------------------------------------------------------

func think() -> void:
	var strike := _strike_overhead()
	if strike != null:
		var away := _here() - LaneGraph.to_plane(strike.global_position)
		if away.length() < 0.1:
			away = Vector2.RIGHT
		_go(&"dodge", _here() + away.normalized() * 8.0)
		hero.dash(away.normalized())
		return
	var fraction := _health_left()
	if fraction < cfg("retreat_below"):
		_healing = true
	elif fraction > cfg("return_above"):
		_healing = false
	var base := commander.own_base()
	if _healing and base != null:
		_go(&"heal", _beside(base))
		return
	var site := commander.pad_to_build()
	# Standing on a pad it can pay for: put the building up before walking on to the next one.
	if site != null and site.building == null and site.contains(hero.global_position):
		_go(&"build", _beside(site))
		return
	var crate := _crate_within(cfg("crate_near"))
	if crate != null:
		_go(&"crate", LaneGraph.to_plane(crate.global_position))
		return
	if commander.claiming != null:
		_go(&"claim", LaneGraph.to_plane(commander.claiming.global_position))
		return
	var gun := _loose_cannon()
	if gun != null:
		_go(&"cannon", LaneGraph.to_plane(gun.global_position))
		if hero.global_position.distance_to(gun.global_position) <= float(Cannon.cfg("reach")):
			gun.take(hero.side)
		return
	crate = _crate_within(cfg("crate_far"))
	if crate != null:
		_go(&"crate", LaneGraph.to_plane(crate.global_position))
		return
	var ride := _loose_tank()
	if ride != null:
		_go(&"board", LaneGraph.to_plane(ride.global_position))
		if hero.global_position.distance_to(ride.global_position) <= float(Tank.cfg("reach")):
			hero.board(ride)
		return
	if site != null and not commander.faces_tank():
		_go(&"build", _beside(site))
		return
	var wanted := _base_purchase(base)
	if wanted != &"":
		if base.in_reach(hero.global_position):
			if base.buy(wanted, commander.economy) and wanted == Base.ARMORY:
				hero.loadout.unlock(WeaponLoadout.LAUNCHER)
		else:
			_go(&"armory", _beside(base))
			return
	if site != null:
		_go(&"build", _beside(site))
		return
	var prey := commander.rival()
	_maybe_strike()
	if prey != null and not _outgunned_by(prey) and fraction > cfg("chase_above") and prey.global_position.distance_to(hero.global_position) < cfg("chase_range") \
			and not _in_enemy_base(prey) and not _shut_out(prey.global_position):
		_go(&"chase", LaneGraph.to_plane(prey.global_position))
		return
	var front := _front()
	if front != Vector2.INF:
		_go(&"fight", front)
		return
	var prowl := _prowl() if fraction > cfg("prowl_above") else Vector2.INF
	if prowl != Vector2.INF:
		_go(&"prowl", prowl)
		return
	_go(&"wait", _foremost_pad())


func _go(why: StringName, to: Vector2) -> void:
	errand = why
	goal = to


# The other side's base turrets make a chase there a waste.
func _in_enemy_base(prey: Hero) -> bool:
	var base := commander.other_base()
	return base != null and prey.global_position.distance_to(base.global_position) < 24.0


# In a tank, a spot under the other side's shield dome is out of reach.
func _shut_out(spot: Vector3) -> bool:
	return hero.driving != null and ShieldDome.over(LaneGraph.to_plane(spot), hero.side) != null


# With a target in sight and nothing better to do, keep moving round it at a fixed distance.
func _circle(delta: float) -> void:
	var foe := hero.target_in_hand
	if foe == null or not is_instance_valid(foe) or errand not in [&"fight", &"chase", &"prowl", &"wait"]:
		return
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = cfg("strafe_s") * randf_range(0.6, 1.4)
		_strafe = -_strafe if randf() < 0.6 else _strafe
	var at := LaneGraph.to_plane(foe.global_position)
	var out := (_here() - at).normalized()
	var dist := cfg("strafe_distance")
	if ShieldDome.over(at, hero.side) != null:
		dist = cfg("strafe_under_dome")  # stay inside, where shots count
	var spot := at + out.rotated(_strafe * 0.5) * dist
	goal = Terrain.active.resolve(spot, hero.radius + 0.3)


func _dodge() -> void:
	if hero.driving == null and hero.health < _last_health and randf() < cfg("dash_when_hit") and hero.target_in_hand != null:
		var to := LaneGraph.to_plane(hero.target_in_hand.global_position) - _here()
		hero.dash(Vector2(-to.y, to.x).normalized() * _strafe)
	_last_health = hero.health


func _strike_overhead() -> Strike:
	for s in get_tree().get_nodes_in_group(Strike.GROUP):
		if s.side != hero.side and LaneGraph.to_plane(s.global_position).distance_to(_here()) < float(Strike.cfg("radius")) + 2.0:
			return s
	return null


# A spot on a site's own-base side, clear of the building in the middle.
func _beside(site: OwnedSite) -> Vector2:
	var at := LaneGraph.to_plane(site.global_position)
	if site is Base:
		var center := -at.normalized() if at.length() > 0.1 else Vector2.DOWN
		return at + center * 6.5
	return at + (_here() - at).limit_length(Pad.radius() * 0.6)


# The next thing to buy at the base that it can afford with some to spare, or empty.
func _base_purchase(base: Base) -> StringName:
	if base == null or commander.is_saving():
		return &""
	var urgent := commander.faces_tank() and hero.driving == null
	var spare := 0.0 if urgent else cfg("armory_spare_money")
	for kind in base.offers():
		if kind == Base.TANK and (hero.driving != null or not (urgent or commander.elapsed() >= tank_from_s)):
			continue
		if commander.economy.can_afford(hero.side, float(Base.offer_stats(kind)["cost"]) + spare):
			return kind
		if not urgent:
			break  # save for the first one
	return &""


# On foot with only bullets against a tank: not a fight to look for.
func _outgunned_by(prey: Hero) -> bool:
	return prey.driving != null and hero.driving == null and not hero.loadout.is_unlocked(WeaponLoadout.LAUNCHER)


func _health_left() -> float:
	return hero.driving.health / hero.driving.max_health if hero.driving != null else hero.health / hero.max_health


# An empty tank it could reach before anyone else, or null.
func _loose_tank() -> Tank:
	if hero.driving != null:
		return null
	for t in get_tree().get_nodes_in_group(Tank.GROUP):
		if t.is_free() and t.global_position.distance_to(hero.global_position) <= cfg("take_cannon_within"):
			return t
	return null


# A cannon without a crew close by that nobody guards, or null.
func _loose_cannon() -> Cannon:
	for pad in commander.pads():
		for c in pad.cannons():
			if c.is_silent() and c.global_position.distance_to(hero.global_position) <= cfg("take_cannon_within") \
					and commander.power_near(commander.other_side(), LaneGraph.to_plane(c.global_position), 12.0) \
						<= commander.power_near(hero.side, LaneGraph.to_plane(c.global_position), 12.0):
				return c
	return null


# The nearest weapon crate it may take within `reach`, landed or on its way down. Null when it is
# already carrying a special weapon or driving.
func _crate_within(reach: float) -> WeaponCrate:
	var best: WeaponCrate = null
	if hero.loadout.special != &"" or hero.driving != null:
		return best
	for crate: WeaponCrate in get_tree().get_nodes_in_group(WeaponCrate.GROUP):
		var d := crate.global_position.distance_to(hero.global_position)
		if d <= reach and hero in crate.takers and not crate.is_queued_for_deletion():
			best = crate
			reach = d
	return best


# Behind the biggest group of its units in the field, or Vector2.INF with none out.
func _front() -> Vector2:
	var other := commander.other_base()
	var theirs := LaneGraph.to_plane(other.global_position) if other != null else Vector2.ZERO
	var best: Unit = null
	var best_n := 2
	var field := commander.units_of(hero.side).filter(func(u): return u.state != Unit.State.IDLE)
	for u in field:
		var n := 0
		for v in field:
			if v.plane_position().distance_to(u.plane_position()) < 10.0:
				n += 1
		if n > best_n:
			best_n = n
			best = u
	if best != null:
		var p := best.plane_position()
		return p + (p - theirs).normalized() * cfg("behind_army")
	return Vector2.INF


# Somewhere to make trouble alone: just short of the other side's pad that is closest and least
# guarded, else its hero. Vector2.INF when everything is too well held.
func _prowl() -> Vector2:
	var best := Vector2.INF
	var best_cost := INF
	for pad in commander.pads():
		if pad.side != commander.other_side() or pad.building == null or _shut_out(pad.global_position):
			continue
		var at := LaneGraph.to_plane(pad.global_position)
		var guard := commander.power_near(commander.other_side(), at, float(EnemyCommander.cfg("site_radius")))
		var cost := at.distance_to(_here()) + guard * float(EnemyCommander.cfg("target_guard_weight"))
		if guard <= cfg("prowl_max_guard") and cost < best_cost:
			best_cost = cost
			best = at + (_here() - at).limit_length(cfg("engage_range") * 0.7)
			var dome := commander.dome_at(pad.node_id)
			if dome != null:
				# Shots don't get in from outside, so walk right up to the generator.
				var gen := LaneGraph.to_plane(dome.global_position)
				best = gen + (_here() - gen).limit_length(3.5)
	if best != Vector2.INF:
		return best
	var prey := commander.rival()
	if prey != null and not _in_enemy_base(prey) and not _outgunned_by(prey) and not _shut_out(prey.global_position):
		return LaneGraph.to_plane(prey.global_position)
	return Vector2.INF


# Its pad nearest the other base, or its own base with no pads.
func _foremost_pad() -> Vector2:
	var other := commander.other_base()
	var theirs := LaneGraph.to_plane(other.global_position) if other != null else Vector2.ZERO
	var spot := LaneGraph.to_plane(commander.own_base().global_position)
	for pad in commander.pads():
		var at := LaneGraph.to_plane(pad.global_position)
		if pad.side == hero.side and at.distance_to(theirs) < spot.distance_to(theirs):
			spot = at
	return spot + (spot - theirs).normalized() * 5.0


func _maybe_strike() -> void:
	if hero.strike_cooldown_left() > 0.0 or commander.is_saving() \
			or not commander.economy.can_afford(hero.side, float(Strike.cfg("cost")) + cfg("strike_spare_money")):
		return
	var radius := float(Strike.cfg("radius"))
	var best_power := cfg("strike_min_power")
	var at: Variant = null
	for foe in Damage.enemies_near(get_tree(), hero.side, hero.global_position, float(Strike.cfg("range"))):
		if not (foe is Unit or foe is Hero) or ShieldDome.over(LaneGraph.to_plane(foe.global_position), hero.side) != null:
			continue
		var power := commander.power_near(commander.other_side(), LaneGraph.to_plane(foe.global_position), radius)
		if power >= best_power:
			best_power = power + 0.01
			at = foe.global_position
	if at != null:
		hero.call_strike(at)


# --- Moving -------------------------------------------------------------------------------------

func _walk(delta: float) -> void:
	if goal.distance_to(_here()) < cfg("arrive_distance"):
		_stuck_from = Vector2.INF
		return
	_unstick(delta)
	if goal.distance_to(_path_goal) > 1.0 or _path.is_empty():
		_path_goal = goal
		var round_domes: Array[Vector3] = []
		if hero.driving != null:
			round_domes = ShieldDome.circles_against(hero.side, hero.radius)
		_path = Terrain.active.find_route(_here(), goal, 0.0, round_domes)
	while _path.size() > 1 and _path[0].distance_to(_here()) < 0.6:
		_path.remove_at(0)
	if _path.is_empty():
		return
	var to := _path[0] - _here()
	if to.length() < 0.2:
		_path.clear()
		return
	hero.move_step(to.normalized(), delta)
	if hero.target_in_hand == null:
		hero.aim_point = hero.global_position + Vector3(to.x, 0.0, to.y).normalized() * 10.0
		hero.face_aim()


# A dash or a shove can leave it on the wrong side of a wall from its old path. When it gets nowhere
# for a moment, it plans a new way.
func _unstick(delta: float) -> void:
	if _stuck_from == Vector2.INF or _here().distance_to(_stuck_from) > 1.0:
		_stuck_from = _here()
		_stuck_s = 0.0
		return
	_stuck_s += delta
	if _stuck_s >= cfg("stuck_s"):
		_path.clear()
		_stuck_from = Vector2.INF


# --- Shooting -----------------------------------------------------------------------------------

func _fight(delta: float) -> void:
	var foe := Damage.nearest_enemy(get_tree(), hero.side, hero.global_position, cfg("engage_range"), true)
	hero.target_in_hand = foe
	if foe == null:
		_burst_left = 0.0
		return
	if hero.driving == null:
		_pick_weapon(foe)
	if _burst_left <= 0.0:
		_pause_left -= delta
		if _pause_left > 0.0:
			return
		_burst_left = cfg("burst_s")
		_pause_left = pause_s
		_aim_error = deg_to_rad(randf_range(-1.0, 1.0) * aim_error_deg)
	_burst_left -= delta
	var gun: Dictionary = Tank.cfg("weapon") if hero.driving != null else WeaponLoadout.stats(hero.loadout.current())
	var speed := float(gun["projectile_speed"])
	var to := Damage.aim_at(foe, hero.global_position, speed) - hero.global_position
	hero.aim_point = hero.global_position + to.rotated(Vector3.UP, _aim_error)
	hero.face_aim()
	# A short-ranged special weapon isn't wasted on someone it can't reach.
	if foe.global_position.distance_to(hero.global_position) <= float(gun["range"]):
		hero.fire()


# The special weapon until it is empty, else the rifle; the Launcher for armor, unless the special
# already hurts armor.
func _pick_weapon(foe: Node3D) -> void:
	var special := hero.loadout.special
	var wanted := special if special != &"" else WeaponLoadout.RIFLE
	if foe.get("unit_class") == &"armored" and hero.loadout.is_unlocked(WeaponLoadout.LAUNCHER) \
			and WeaponLoadout.stats(wanted)["damage_type"] == "bullets":
		wanted = WeaponLoadout.LAUNCHER
	if hero.loadout.current() != wanted and not hero.loadout.is_swapping():
		hero.loadout.request_swap()
