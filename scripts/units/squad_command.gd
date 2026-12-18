class_name SquadCommand
extends Node
## The hero's Rally and Charge commands (D-027, issue #13).
##
## - Rally (press): ready idle units of the hero's side within `command.rally_radius` leave their
##   building's formation and follow the hero.
## - Rally Horn (hold Rally for `command.horn_hold_s`): every ready idle unit on the map follows.
## - Charge: every following unit charges down the lane edge nearest the hero that runs along the
##   aim direction, then on down that lane to its end, fighting whatever comes into range.
##
## Following units stand in formation slots behind the hero, rows of `command.follow_columns`,
## opposite the way the hero last walked. A follower far from its slot walks the lane graph to the
## node nearest the hero first, so a Rally Horn brings units along the lanes (D-030). Followers
## hold where they are while the hero is dead and rejoin after respawn.
##
## Gameplay is in rally/horn/charge/tick so tests can drive it; when `player_controlled`, the
## input map drives them.

signal rallied(count: int)
signal horn_sounded(count: int)
signal charged(count: int)

@export var player_controlled := true

var hero: Hero
var graph: LaneGraph
var pads: Array[Pad] = []

## Units following the hero, in formation order.
var followers: Array[Unit] = []
## Ground-plane direction the formation faces: the way the hero last walked. Followers stand
## behind it. Set at start toward the enemy (main.gd); the map convention otherwise.
var heading := Vector2(0, -1)

var _last_hero_pos := Vector2.INF
var _repath_left := 0.0
var _rally_held := false
var _rally_held_time := 0.0
var _horn_used := false
var _horn_flash_left := 0.0


## Ready idle units of `side` waiting at pad buildings in `from_pads`, all of them, or only those
## within `radius` of `point` on the ground plane when `radius` is positive.
static func ready_units_near(from_pads: Array[Pad], side: int, point: Vector2, radius: float) -> Array[Unit]:
	var out: Array[Unit] = []
	for pad in from_pads:
		if not is_instance_valid(pad) or pad.building == null or not is_instance_valid(pad.building):
			continue
		if pad.building.side != side:
			continue
		for u in pad.building.ready_units():
			if u.state != Unit.State.IDLE or not u.is_alive():
				continue
			if radius > 0.0 and u.plane_position().distance_to(point) > radius:
				continue
			out.append(u)
	return out


## Rally: nearby ready units follow the hero. Returns how many joined.
func rally() -> int:
	if not _hero_ready():
		return 0
	var n := _add_followers(ready_units_near(pads, hero.side, _hero_pos(), float(Tuning.get_value("command.rally_radius"))))
	rallied.emit(n)
	return n


## Rally Horn: every ready unit on the map follows the hero. Returns how many joined.
func horn() -> int:
	if not _hero_ready():
		return 0
	var n := _add_followers(ready_units_near(pads, hero.side, _hero_pos(), 0.0))
	_horn_flash_left = float(Tuning.get_value("command.horn_flash_s"))
	horn_sounded.emit(n)
	return n


## Charge: following units charge down the lane nearest the hero in the aim direction. Returns how
## many charged; 0 if nobody follows or no lane runs that way.
func charge() -> int:
	_prune()
	if not _hero_ready() or followers.is_empty() or graph == null:
		return 0
	var points := charge_route(graph, _hero_pos(), LaneGraph.to_plane(hero.aim_point) - _hero_pos())
	if points.is_empty():
		return 0
	var n := followers.size()
	for u in followers:
		u.state = Unit.State.CHARGING
		u.move_along(points)
	followers.clear()
	charged.emit(n)
	return n


## The ground-plane route of a charge from `from` toward `direction`: the closest point on the
## nearest lane edge running that way, then the rest of that lane to its end. Empty if no lane
## edge runs within `command.charge_min_alignment` of the direction.
static func charge_route(lane_graph: LaneGraph, from: Vector2, direction: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var edge := lane_graph.nearest_edge_in_direction(from, direction, float(Tuning.get_value("command.charge_min_alignment")))
	if edge.is_empty():
		return points
	points.append(edge["point"])
	for id in lane_graph.lane_onward(edge["from"], edge["to"]):
		points.append(lane_graph.position_of(id))
	return points


## Ground-plane position of follow slot `i` for a hero at `hero_pos` facing `facing`: rows of
## `command.follow_columns` behind the hero, `spacing` metres apart.
static func follow_slot(i: int, hero_pos: Vector2, facing: Vector2, spacing: float) -> Vector2:
	var cols := int(Tuning.get_value("command.follow_columns"))
	var back := -facing.normalized() if not facing.is_zero_approx() else Vector2(0, 1)
	var right := Vector2(-back.y, back.x)
	var row := floori(i / float(cols))
	var col := i % cols
	var depth := float(Tuning.get_value("command.follow_back_offset")) + row * spacing
	return hero_pos + back * depth + right * (col - (cols - 1) * 0.5) * spacing


## Text for the HUD: how many follow, and a flash after the Rally Horn. Empty when nothing to say.
func status_text() -> String:
	var parts: Array[String] = []
	var n := 0
	for u in followers:
		if is_instance_valid(u) and u.is_alive():
			n += 1
	if n > 0:
		parts.append("Following: %d   Right click: charge" % n)
	if _horn_flash_left > 0.0:
		parts.append("RALLY HORN")
	return "\n".join(parts)


## Advances the formation: tracks which way the hero walks and re-routes followers to their slots.
func tick(delta: float) -> void:
	_horn_flash_left = maxf(0.0, _horn_flash_left - delta)
	if _rally_held and not _horn_used:
		_rally_held_time += delta
		if _rally_held_time >= float(Tuning.get_value("command.horn_hold_s")):
			_horn_used = true
			horn()
	if not _hero_ready():
		return
	var p := _hero_pos()
	if _last_hero_pos != Vector2.INF:
		var moved := p - _last_hero_pos
		if moved.length() > 0.001:
			heading = moved.normalized()
	_last_hero_pos = p
	_repath_left -= delta
	if _repath_left > 0.0:
		return
	_repath_left = float(Tuning.get_value("command.follow_repath_s"))
	update_followers()


## Sends every follower toward its current slot: straight there when near, over the lane graph
## to the hero's nearest node first when farther than `command.direct_follow_distance`.
func update_followers() -> void:
	_prune()
	if followers.is_empty() or not _hero_ready():
		return
	var spacing := 0.0
	for u in followers:
		spacing = maxf(spacing, float(Unit.stats(u.kind)["slot_spacing"]))
	var p := _hero_pos()
	var direct := float(Tuning.get_value("command.direct_follow_distance"))
	for i in followers.size():
		var u := followers[i]
		var slot := follow_slot(i, p, heading, spacing)
		var points: Array[Vector2] = []
		if graph != null and u.plane_position().distance_to(slot) > direct:
			points = _graph_points(u.plane_position(), p)
		points.append(slot)
		u.move_along(points, true)


# Lane-graph waypoints from a unit at `from` to the node nearest the hero, skipping a first node
# the unit already stands past (as Unit.march_to does), and the last node if the hero is closer
# to the unit than that node is.
func _graph_points(from: Vector2, hero_pos: Vector2) -> Array[Vector2]:
	var ids := graph.find_path(graph.nearest_node(from), graph.nearest_node(hero_pos))
	var points: Array[Vector2] = []
	for id in ids:
		points.append(graph.position_of(id))
	if points.size() >= 2 and from.distance_to(points[1]) < points[0].distance_to(points[1]):
		points.remove_at(0)
	return points


func _add_followers(units: Array[Unit]) -> int:
	_prune()
	var n := 0
	for u in units:
		if u in followers:
			continue
		u.state = Unit.State.FOLLOWING
		followers.append(u)
		n += 1
	if n > 0:
		update_followers()
	return n


func _prune() -> void:
	followers.assign(followers.filter(func(u): return is_instance_valid(u) and not u.is_queued_for_deletion() \
		and u.is_alive() and u.state == Unit.State.FOLLOWING))


func _hero_ready() -> bool:
	return hero != null and is_instance_valid(hero) and hero.is_alive()


func _hero_pos() -> Vector2:
	return LaneGraph.to_plane(hero.global_position)


## Press Rally: rally at once; keep holding to sound the horn.
func press_rally() -> void:
	_rally_held = true
	_rally_held_time = 0.0
	_horn_used = false
	rally()


func release_rally() -> void:
	_rally_held = false


func _physics_process(delta: float) -> void:
	if player_controlled:
		if Input.is_action_just_pressed(&"rally"):
			press_rally()
		if Input.is_action_just_released(&"rally"):
			release_rally()
		if Input.is_action_just_pressed(&"charge"):
			charge()
	tick(delta)
