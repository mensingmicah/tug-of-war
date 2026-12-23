class_name SquadCommand
extends Node
## The hero's Rally and Charge commands (D-027, issue #13).
##
## - Rally (press): ready idle units of the hero's side within `command.rally_radius` leave their
##   building's formation and follow the hero.
## - Rally Horn (hold Rally for `command.horn_hold_s`): every ready idle unit on the map follows.
## - Charge: every following unit charges the pad or base the hero is aiming at, then on toward the
##   enemy base from there, fighting whatever comes into range.
##
## - Aimed order: when the send button is pressed on an enemy, the troops it would send go and kill that
##   one first. Followers then come back to the hero; Rally calls them off early.
##
## Following units stand in formation slots behind the hero, rows of `command.follow_columns`,
## opposite the way the hero last walked, and walk there round the terrain. Followers hold where
## they are while the hero is dead and rejoin after respawn.
##
## Gameplay is in rally/horn/charge/tick so tests can drive it; when `player_controlled`, the
## input map drives them.

signal rallied(count: int)
signal horn_sounded(count: int)
signal charged(count: int)
signal focused(foe: Node3D, count: int)

@export var player_controlled := true

var hero: Hero
var graph: LaneGraph
var pads: Array[Pad] = []
## The hero's own base, whose Home Guard answers Rally too. Optional.
var base: Base
## Squad selection (SquadOrders). Optional.
var orders: SquadOrders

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
		if not is_instance_valid(pad) or pad.side != side:
			continue
		for b in pad.trainers():
			for u in b.ready_units():
				if u.state != Unit.State.IDLE or not u.is_alive():
					continue
				if radius > 0.0 and u.plane_position().distance_to(point) > radius:
					continue
				out.append(u)
	return out


# Ready units at pads and at the hero's base, within `radius` of the hero (0: anywhere).
# With squad orders in play that means every living unit, since troops wait at the front, not at home.
func _ready_units(radius: float) -> Array[Unit]:
	if orders != null:
		var all := orders.all_units()
		return all.filter(func(u: Unit) -> bool:
			return radius <= 0.0 or u.plane_position().distance_to(_hero_pos()) <= radius)
	var out := ready_units_near(pads, hero.side, _hero_pos(), radius)
	if base != null and is_instance_valid(base) and base.guard != null:
		for u in base.guard.ready_units():
			if radius <= 0.0 or u.plane_position().distance_to(_hero_pos()) <= radius:
				out.append(u)
	return out


## Rally: nearby ready units follow the hero. Returns how many joined.
func rally() -> int:
	if not _hero_ready():
		return 0
	if orders != null and orders.selected != null:
		orders.clear()  # the next right click is for the troops just called
	var n := _add_followers(_ready_units(float(Tuning.get_value("command.rally_radius"))))
	rallied.emit(n)
	return n


## Rally Horn: every ready unit on the map follows the hero. Returns how many joined.
func horn() -> int:
	if not _hero_ready():
		return 0
	if orders != null and orders.selected != null:
		orders.clear()  # the next right click is for the troops just called
	var n := _add_followers(_ready_units(0.0))
	_horn_flash_left = float(Tuning.get_value("command.horn_flash_s"))
	horn_sounded.emit(n)
	return n


## Charge: following units charge the site the hero aims at, then on toward the enemy base. Returns
## how many charged; 0 if nobody follows or no site lies that way.
func charge() -> int:
	_prune()
	if not _hero_ready() or followers.is_empty() or graph == null:
		return 0
	var aim := LaneGraph.to_plane(hero.aim_point) - _hero_pos()
	var points := open_charge_stops(graph, _hero_pos(), aim, hero.side)
	if points.is_empty():
		return 0
	var n := followers.size()
	for u in followers:
		u.state = Unit.State.CHARGING
		u.march_route(points)
	followers.clear()
	charged.emit(n)
	return n


## The send button with no squad picked: followers charge, or with nobody following, every squad goes
## to hold `at`. With an enemy at `at`, they go after that one instead. Returns how many moved.
func send(at: Vector2) -> int:
	_prune()
	var foe := enemy_at(at)
	if not followers.is_empty() and foe != null and _hero_ready():
		for u in followers:
			u.focus_on(foe)
		focused.emit(foe, followers.size())
		return followers.size()
	if orders == null or not followers.is_empty():
		return charge()
	return orders.order_all(at, foe)


## The send button: the selected squad if there is one, else whoever send() picks.
func press_send() -> void:
	var at := LaneGraph.to_plane(hero.aim_point)
	if orders == null or orders.order_to(at, enemy_at(at)) < 0:
		send(at)


## The enemy an aimed order at `at` would name: the nearest one within "command.focus_snap_m" of its
## edge, or null.
func enemy_at(at: Vector2) -> Node3D:
	if hero == null:
		return null
	var near := Damage.enemies_near(get_tree(), hero.side, LaneGraph.to_world(at), float(Tuning.get_value("command.focus_snap_m")))
	return near[0] if not near.is_empty() else null


## True when there are troops to send and something worth an aimed order is on screen near the hero: a
## tank, a building or a turret.
func big_enemy_near() -> bool:
	if not _hero_ready() or orders == null or orders.all_units().is_empty():
		return false
	for foe in Damage.enemies_near(get_tree(), hero.side, hero.global_position, float(Tuning.get_value("command.focus_hint_m"))):
		if foe.get("unit_class") == &"armored" or foe is PadBuilding:
			return true
	return false


## Every enemy that some of the hero's troops are ordered to kill.
func focused_enemies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var units: Array[Unit] = orders.all_units() if orders != null else followers
	for u in units:
		var foe := u.focus() if is_instance_valid(u) else null
		if foe != null and foe not in out:
			out.append(foe)
	return out


## The enemy under the hero's aim that the send button would name now, or null: nothing there, or no
## troops to send.
func aimed_enemy() -> Node3D:
	if not _hero_ready():
		return null
	var foe := enemy_at(LaneGraph.to_plane(hero.aim_point))
	if foe == null or not followers.is_empty():
		return foe
	return foe if orders != null and not orders.all_units().is_empty() else null


## The pad or base a charge from `from` toward `direction` heads for first. The nearest
## one wins, but being off the aim line counts as being farther away
## (`command.open_charge_aim_sharpness`). Sites the hero is standing on, and any outside
## `command.charge_min_alignment`, don't count. Empty if none is left.
static func open_charge_target(sites: LaneGraph, from: Vector2, direction: Vector2) -> StringName:
	var best: StringName = &""
	var best_score := INF
	for id in sites.node_ids():
		var to := sites.position_of(id) - from
		var align := to.normalized().dot(direction.normalized())
		if to.length() < float(Tuning.get_value("command.open_charge_min_distance")) \
				or align < float(Tuning.get_value("command.charge_min_alignment")):
			continue
		var score := to.length() / pow(align, float(Tuning.get_value("command.open_charge_aim_sharpness")))
		if score < best_score:
			best_score = score
			best = id
	return best


## Where a charge goes, in order: the target above, then the sites between it and the
## enemy base. A charge aimed back toward home just goes to that site and holds there.
static func open_charge_stops(sites: LaneGraph, from: Vector2, direction: Vector2, for_side: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var first := open_charge_target(sites, from, direction)
	if first == &"":
		return points
	points.append(sites.position_of(first))
	for id in sites.nodes_of_kind(&"base"):
		if sites.side_of(id) in [for_side, Side.NEUTRAL]:
			continue
		var goal := sites.position_of(id)
		if goal.distance_to(points[0]) > goal.distance_to(from):
			return points
		for step in sites.find_path(first, id).slice(1):
			points.append(sites.position_of(step))
	return points


## The way from the hero to where a Charge would head first, for the preview dots. Empty
## when nobody follows or the hero aims at nothing.
func charge_preview() -> Array[Vector2]:
	var points: Array[Vector2] = []
	if graph == null or followers.is_empty() or not _hero_ready():
		return points
	var from := _hero_pos()
	var foe := aimed_enemy()
	if foe != null:
		points.append(from)
		points.append_array(Terrain.active.find_route(from, LaneGraph.to_plane(foe.global_position)))
		return points
	var id := open_charge_target(graph, from, LaneGraph.to_plane(hero.aim_point) - from)
	if id == &"":
		return points
	points.append(from)
	points.append_array(Terrain.active.find_route(from, graph.position_of(id)))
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
		parts.append("Following: %d   Right click: charge, or attack what you point at" % n)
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


## Sends every follower toward its current slot, round the terrain.
func update_followers() -> void:
	_prune()
	if followers.is_empty() or not _hero_ready():
		return
	var spacing := 0.0
	for u in followers:
		spacing = maxf(spacing, float(Unit.stats(u.kind)["slot_spacing"]))
	var p := _hero_pos()
	for i in followers.size():
		var u := followers[i]
		if u.focus() != null:
			continue
		var slot := follow_slot(i, p, heading, spacing)
		u.march_route([_reachable_slot(p, slot, u.radius)] as Array[Vector2], true)


# A slot behind a wall from the hero is pulled in toward the hero until it isn't.
func _reachable_slot(hero_pos: Vector2, slot: Vector2, radius: float) -> Vector2:
	var out := slot
	for i in 5:
		out = Terrain.active.resolve(hero_pos.lerp(slot, 1.0 - i * 0.2), radius)
		if Terrain.active.clear_walk(hero_pos, out, 0.0):
			break
	return out


func _add_followers(units: Array[Unit]) -> int:
	_prune()
	var n := 0
	for u in units:
		if u in followers:
			continue
		u.state = Unit.State.FOLLOWING
		followers.append(u)
		n += 1
	var called_off := false
	for u in followers:
		if u.focus() != null:
			u.move_along([] as Array[Vector2])
			called_off = true
	if n > 0 or called_off:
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
		# A right click on the minimap is the minimap's own order.
		if Input.is_action_just_pressed(&"charge") and hero != null and not get_viewport().gui_get_hovered_control() is Minimap:
			press_send()
	tick(delta)
