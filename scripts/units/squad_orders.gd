class_name SquadOrders
extends Node
## Choosing which troops go where: all the troops one base trains are a squad. Select one (number
## key, Tab, or its card on the HUD), then right-click the ground or click the minimap, and its units
## go there and hold it. Units it trains later follow them. The Home Guard is a squad too.
##
## A squad without an order gathers at the front (`auto_front`): just ahead of the own pad nearest the
## enemy base, squads side by side, so new troops never pile up at home. X drops an order again.
##
## Rally still works on whoever waits at a building; a rallied unit follows the hero until charged.

signal selected_changed(site: OwnedSite)
signal ordered(site: OwnedSite, at: Vector2, count: int)
## The same order named one enemy to kill first.
signal focused(foe: Node3D, count: int)

var side: int = Side.PLAYER
var pads: Array[Pad] = []
var base: Base
var selected: OwnedSite
## Squads without an order walk to the front by themselves.
var auto_front := false
var enemy_base: Base

var _front := Vector2.INF
var _front_left := 0.0


## Every squad this side has, the Home Guard first, then its pads in map order.
func squads() -> Array[OwnedSite]:
	var out: Array[OwnedSite] = []
	if base != null and is_instance_valid(base) and base.guard != null:
		out.append(base)
	for pad in pads:
		if pad.side == side and not pad.trainers().is_empty():
			out.append(pad)
	return out


func select(site: OwnedSite) -> void:
	selected = site if site != selected else null
	selected_changed.emit(selected)


func clear() -> void:
	selected = null
	selected_changed.emit(null)


## Selects the next squad; after the last one, none.
func cycle() -> void:
	var list := squads()
	var i := list.find(selected) + 1
	selected = list[i] if i < list.size() else null
	selected_changed.emit(selected)


## Sends the selected squad to hold the ground at `at`, snapping to a pad or base close by. Returns how
## many units moved, or -1 with nothing selected. With `foe`, they go after that enemy first and hold
## the ground where it stood once it is dead.
func order_to(at: Vector2, foe: Node3D = null) -> int:
	if selected == null or not is_instance_valid(selected):
		selected = null
		return -1
	var spot := at if foe == null else LaneGraph.to_plane(foe.global_position)
	for pad in pads:
		var p := LaneGraph.to_plane(pad.global_position)
		if p.distance_to(spot) < float(Tuning.get_value("squads.snap_m")):
			spot = p
	var n := selected.deploy_to(spot)
	_focus(selected, foe, spot)
	ordered.emit(selected, spot, n)
	if foe != null:
		focused.emit(foe, n)
	return n


## Sends every squad to hold the ground round `at`, side by side, after killing `foe` if one is named.
## Returns how many units moved.
func order_all(at: Vector2, foe: Node3D = null) -> int:
	var n := 0
	var list := squads()
	if foe != null:
		at = LaneGraph.to_plane(foe.global_position)
	for i in list.size():
		var spot := _place(at, i)
		n += list[i].deploy_to(spot)
		_focus(list[i], foe, spot)
	ordered.emit(null, at, n)
	if foe != null:
		focused.emit(foe, n)
	return n


func _focus(site: OwnedSite, foe: Node3D, then_at: Vector2) -> void:
	if foe == null:
		return
	for u in site.squad():
		if u.state != Unit.State.FOLLOWING:
			u.focus_on(foe, then_at)


## Every living unit of every squad, wherever it is.
func all_units() -> Array[Unit]:
	var out: Array[Unit] = []
	for b in squads():
		out.append_array(b.squad())
	return out


## Drops the selected squad's order, or everyone's with nothing selected.
func recall() -> void:
	if selected != null and is_instance_valid(selected):
		selected.recall()
	else:
		for b in squads():
			b.recall()


## The middle of the front: ahead of the own pad nearest the enemy base, or of the own base.
func front() -> Vector2:
	if base == null or enemy_base == null:
		return Vector2.INF
	var goal := LaneGraph.to_plane(enemy_base.global_position)
	var best := LaneGraph.to_plane(base.global_position)
	best += (goal - best).normalized() * 6.0
	for pad in pads:
		var at := LaneGraph.to_plane(pad.global_position)
		if pad.side == side and at.distance_to(goal) < best.distance_to(goal):
			best = at
	return best


# Squad `i`'s place in a row through `at`, across the way to the enemy base.
func _place(at: Vector2, i: int) -> Vector2:
	var way := (LaneGraph.to_plane(enemy_base.global_position) - at) if enemy_base != null else Vector2.UP
	if way.length() < 1.0:
		way = Vector2.UP
	var across := Vector2(-way.y, way.x).normalized()
	# 0, 1, -1, 2, -2 ...
	var step := ceili(i / 2.0) * (1 if i % 2 == 1 else -1)
	var spot := at + across * step * float(Tuning.get_value("squads.front_spread_m"))
	return Terrain.active.resolve(spot, 1.0)


## Moves the gathering place with the front.
func update_front() -> void:
	var now := front()
	if now == Vector2.INF:
		return
	var goal := LaneGraph.to_plane(enemy_base.global_position)
	# After losing ground, those already there stay and fight; only recruits gather farther back.
	var advance := _front == Vector2.INF or now.distance_to(goal) <= _front.distance_to(goal)
	_front = now
	var ahead := now + (goal - now).limit_length(float(Tuning.get_value("squads.front_ahead_m")))
	var list := squads()
	for i in list.size():
		list[i].gather_at(_place(ahead, i), advance)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_TAB:
		cycle()
	elif key.physical_keycode == KEY_X:
		recall()
	else:
		var i := key.physical_keycode - KEY_1
		var list := squads()
		if i < 0 or i >= list.size():
			return
		select(list[i])
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_front_left -= delta
	if auto_front and _front_left <= 0.0:
		_front_left = Tuning.get_value("squads.front_check_s")
		update_front()
	if selected != null and (not is_instance_valid(selected) or selected.side != side):
		clear()
