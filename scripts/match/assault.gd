class_name Assault
extends Node
## A side's all-out attack: the big push worth saving up for. It costs a lot. After a few seconds of
## horns, which both sides hear, every building that trains troops calls up reserves past its cap, and
## the whole army charges one place, faster and shooting faster, going on to the next when it falls.
## Then it is spent, and the side has to build up again. Numbers in tuning ("assault.*").
##
## It is also what breaks a main base: outside one, a base takes only part of the damage (Base).
## Troops following the hero stay with the hero. One per side; the player's listens for the G key.

signal called(at: OwnedSite)
signal began
signal ended

enum Stage { READY, HORNS, ON, SPENT }

const SEND_S := 1.0

var side: int = Side.PLAYER
var economy: Economy
var map: GameMap
## The player's hero and squads. Null for the enemy.
var hero: Hero
var orders: SquadOrders

var stage: Stage = Stage.READY
var goal: OwnedSite
## Seconds left in the present stage; 0 when ready.
var left := 0.0

var _reserves := {}
var _wave_left := 0.0
var _send_left := 0.0


static func cfg(key: String) -> float:
	return float(Tuning.get_value("assault.%s" % key))


func is_on() -> bool:
	return stage == Stage.HORNS or stage == Stage.ON


## What it costs now: less for each pad this side is behind, so a lost war can be answered.
func cost() -> float:
	var off := economy.pads_behind(side) * cfg("discount_per_pad")
	return cfg("cost") * maxf(1.0 - off, cfg("min_price"))


func can_launch() -> bool:
	return stage == Stage.READY and economy.can_afford(side, cost()) and not trainers().is_empty()


## Buys the attack on `at` (the best place to hit when null). Returns false when it can't.
func launch(at: OwnedSite = null) -> bool:
	var target := at if at != null and _is_hostile(at) else next_goal(_start())
	if target == null or not can_launch() or not economy.try_spend(side, cost()):
		return false
	goal = target
	stage = Stage.HORNS
	left = cfg("horns_s")
	called.emit(goal)
	return true


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if stage == Stage.READY:
		return
	left = maxf(left - delta, 0.0)
	match stage:
		Stage.HORNS:
			if left <= 0.0:
				_begin()
		Stage.ON:
			_call_up(delta)
			_send_left -= delta
			if _send_left <= 0.0:
				_send_left = SEND_S
				_drive(false)
			if left <= 0.0:
				stage = Stage.SPENT
				left = cfg("cooldown_s")
				Unit.fury.erase(side)
				ended.emit()
		Stage.SPENT:
			if left <= 0.0:
				stage = Stage.READY


func _begin() -> void:
	stage = Stage.ON
	left = cfg("duration_s")
	Unit.fury[side] = {"speed": cfg("speed_mult"), "fire": cfg("fire_mult")}
	_reserves.clear()
	for b in trainers():
		_reserves[b] = int(cfg("reserve_vehicles" if b.unit_kind == Unit.VEHICLE else "reserve_infantry"))
	_wave_left = 0.0
	_send_left = SEND_S
	if orders != null:
		for site in orders.squads():
			site.recall()
	_drive(true)
	began.emit()


func trainers() -> Array[PadBuilding]:
	var out: Array[PadBuilding] = []
	for site in map.sites.values():
		if site.side == side:
			out.append_array(site.trainers())
	return out


# One reserve from every building at a time, so they stream out instead of appearing in a block.
func _call_up(delta: float) -> void:
	_wave_left -= delta
	if _wave_left > 0.0:
		return
	_wave_left = cfg("reserve_gap_s")
	for b in _reserves.keys():
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.side != side or _reserves[b] <= 0:
			_reserves.erase(b)
		elif Unit.count_of(side) < int(cfg("army_max")):
			_reserves[b] -= 1
			_march(b.call_up())


# Sends the army at the goal: everyone at the start, later only those with nothing left to do.
func _drive(everyone: bool) -> void:
	if goal == null or not is_instance_valid(goal) or not _is_hostile(goal):
		goal = next_goal(_start() if goal == null or not is_instance_valid(goal) else LaneGraph.to_plane(goal.global_position))
		everyone = true
	if goal == null:
		return
	var at := LaneGraph.to_plane(goal.global_position)
	for u in map.units_root().get_children():
		if not (u is Unit) or u.side != side or not u.is_alive() or u.state == Unit.State.FOLLOWING:
			continue
		var idle: bool = u.state == Unit.State.IDLE or u.has_arrived()
		if everyone or (idle and u.target == null and u.plane_position().distance_to(at) > 5.0):
			_march(u)


func _march(u: Unit) -> void:
	if goal == null or u == null:
		return
	u.state = Unit.State.CHARGING
	u.falling_back = false
	u.march_route([LaneGraph.to_plane(goal.global_position)] as Array[Vector2])


## The other side's place nearest `from`: a pad with something standing on it, or the main base once it
## is closer than any pad.
func next_goal(from: Vector2) -> OwnedSite:
	var best: OwnedSite = null
	var best_d := INF
	for site in map.sites.values():
		var d := LaneGraph.to_plane(site.global_position).distance_to(from)
		if _is_hostile(site) and d < best_d:
			best_d = d
			best = site
	return best


# Where the attack starts from: what the player points at, else the middle of the army.
func _start() -> Vector2:
	if hero != null and hero.is_alive():
		return LaneGraph.to_plane(hero.aim_point)
	var sum := Vector2.ZERO
	var n := 0
	for u in map.units_root().get_children():
		if u is Unit and u.side == side:
			sum += u.plane_position()
			n += 1
	return sum / maxi(n, 1)


func _is_hostile(site: OwnedSite) -> bool:
	return site.side == (Side.PLAYER if side == Side.ENEMY else Side.ENEMY) and (site is Base or site.building != null)


## The button's text.
func label() -> String:
	match stage:
		Stage.HORNS:
			return "ALL-OUT ATTACK\nin %d" % ceili(left)
		Stage.ON:
			return "ALL-OUT ATTACK\n%d s left" % ceili(left)
		Stage.SPENT:
			return "REGROUPING\n%d s" % ceili(left)
	return "G  ALL-OUT\nATTACK  $%d" % roundi(cost())


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if hero == null or key == null or not key.pressed or key.echo or key.physical_keycode != KEY_G:
		return
	launch()
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	Unit.fury.erase(side)
