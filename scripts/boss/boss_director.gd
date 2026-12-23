class_name BossDirector
extends Node
## Runs the mid-match boss (Juggernaut): when it comes, where it goes, and how the sect's troops
## answer it. Numbers in tuning ("boss.*"); set "boss.enabled" to false to play without it.
##
## It comes once, at "arrive_s", from the east or west edge, and wades down the canal to the middle
## of the map, so both sides are the same distance from it. After a while there it goes for the side
## that is ahead: pad by pad, the one with more pads (more troops, if level). Nobody's machine never
## attacks a base, so it can't end a match by itself. Restarted by a side, it walks at the other base.

signal warned(from: Vector3)
signal arrived(boss: Juggernaut)

enum Stage { WAITING, WARNED, HERE, DONE }

var map: GameMap
var economy: Economy
var projectile_parent: Node
## The AI commanders whose troops should react to it (both, in an AI-vs-AI run).
var commanders: Array[EnemyCommander] = []

var stage: int = Stage.WAITING
var elapsed := 0.0
var boss: Juggernaut

var _entry := Vector2.ZERO
var _linger := 0.0
var _think_left := 0.0


static func cfg(key: String) -> float:
	return Juggernaut.cfg(key)


func _ready() -> void:
	_linger = cfg("linger_s")
	if not bool(Tuning.get_value("boss.enabled")):
		stage = Stage.DONE


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	elapsed += delta
	match stage:
		Stage.WAITING:
			if elapsed >= cfg("arrive_s") - cfg("warning_s"):
				_entry = entry_point(1 if randf() < 0.5 else -1)
				stage = Stage.WARNED
				warned.emit(LaneGraph.to_world(_entry))
		Stage.WARNED:
			if elapsed >= cfg("arrive_s"):
				bring()
		Stage.HERE:
			if not is_instance_valid(boss):
				stage = Stage.DONE
				return
			if boss.side == Side.NEUTRAL and boss.route.is_empty():
				_linger -= delta
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = cfg("think_s")
				_steer()
				for c in commanders:
					_answer(c)


## Where it walks on: the map's edge on `dir` (1 east, -1 west), in line with the canal.
func entry_point(dir: int) -> Vector2:
	var x := dir * map.size.x * 0.5
	if map.terrain != null:
		for b in map.terrain.boxes:
			var at: Vector2 = b["pos"]
			if b["kind"] == Terrain.CANAL and signf(at.x) == dir and absf(absf(at.x) - absf(x)) < b["half"].x:
				return Vector2(x, at.y + (x - at.x) * tan(float(b["yaw"])))
	return Vector2(x, 0.0)


func bring() -> void:
	stage = Stage.HERE
	boss = Juggernaut.new()
	boss.name = "Juggernaut"
	boss.projectile_parent = projectile_parent
	# Starts just past the edge, so it walks into view instead of appearing.
	boss.position = LaneGraph.to_world(_entry + Vector2(signf(_entry.x) * 9.0, 0.0))
	boss.route = [Vector2.ZERO] as Array[Vector2]
	boss.rotation.y = atan2(_entry.x, _entry.y)
	map.add_child(boss)
	arrived.emit(boss)


## The side that is ahead: more pads, then more troops. NEUTRAL when dead level.
func leader() -> int:
	var gap := economy.pads_owned(Side.PLAYER) - economy.pads_owned(Side.ENEMY)
	if gap == 0:
		gap = Unit.count_of(Side.PLAYER) - Unit.count_of(Side.ENEMY)
	return Side.PLAYER if gap > 0 else (Side.ENEMY if gap < 0 else Side.NEUTRAL)


# Picks what the machine goes for next, once it is done with the last one.
func _steer() -> void:
	if not boss.is_alive():
		return
	if boss.side != Side.NEUTRAL:
		for base in map.bases():
			if base.side != boss.side and boss.quarry != base:
				_go_for(base)
		return
	if _linger > 0.0 or (is_instance_valid(boss.quarry) and boss.quarry.call("is_alive")):
		return
	var best := _nearest_building(leader())
	if best == null:
		best = _nearest_building(Side.NEUTRAL)
	if best != null:
		_go_for(best)
	elif boss.route.is_empty() and boss.plane_position().length() > 1.0:
		boss.route = _way_to(Vector2.ZERO)


# The nearest pad building of `side`; NEUTRAL means of either side.
func _nearest_building(side: int) -> PadBuilding:
	var best: PadBuilding = null
	var best_d := INF
	for pad in map.pads():
		if pad.building == null or not pad.building.is_alive() or (side != Side.NEUTRAL and pad.side != side):
			continue
		var d := boss.plane_position().distance_to(LaneGraph.to_plane(pad.global_position))
		if d < best_d:
			best_d = d
			best = pad.building
	return best


func _go_for(target: Node3D) -> void:
	boss.quarry = target
	boss.route = _way_to(LaneGraph.to_plane(target.global_position))


func _way_to(to: Vector2) -> Array[Vector2]:
	if Terrain.active == null:
		return [to] as Array[Vector2]
	var way := Terrain.active.find_route(boss.plane_position(), to)
	return way if not way.is_empty() else ([to] as Array[Vector2])


# --- The sect's answer --------------------------------------------------------------------------

## Sends an AI side's free troops at the machine: enough of them to hold the wreck, or everyone
## worth sending while it is walking about. A machine fighting for that side is left alone.
func _answer(c: EnemyCommander) -> void:
	if boss.phase == Juggernaut.Phase.BLOWING or boss.side == c.side:
		return
	var at := boss.plane_position()
	var near := cfg("claim_radius") * 0.5 if boss.is_wreck() else cfg("answer_near")
	var sent: Array[Unit] = []
	for u in c.free_units():
		if u.plane_position().distance_to(at) > near and u.target == null:
			sent.append(u)
	if not boss.is_wreck() and EnemyCommander.power(sent) < cfg("answer_min_power"):
		return
	sent.sort_custom(func(a: Unit, b: Unit) -> bool: return a.plane_position().distance_squared_to(at) \
		< b.plane_position().distance_squared_to(at))
	if boss.is_wreck():
		sent.resize(mini(sent.size(), int(cfg("answer_wreck_units"))))
	for u in sent:
		u.state = Unit.State.CHARGING
		if Terrain.active != null:
			u.march_route([at] as Array[Vector2])
		else:
			u.move_along([at] as Array[Vector2])
