class_name SquadOrders
extends Node
## Choosing which troops go where: every building that trains units is a squad. Select one (number
## key, Tab, or its card on the HUD), then right-click the ground or click the minimap, and its units
## go there and hold it. Units it trains later follow them. The Home Guard is a squad too.
##
## Rally still works on whoever waits at a building; a rallied unit follows the hero until charged.

signal selected_changed(building: PadBuilding)
signal ordered(building: PadBuilding, at: Vector2, count: int)

var side: int = Side.PLAYER
var pads: Array[Pad] = []
var base: Base
var selected: PadBuilding


## Every squad this side has, the Home Guard first, then its pads in map order.
func squads() -> Array[PadBuilding]:
	var out: Array[PadBuilding] = []
	if base != null and is_instance_valid(base) and base.guard != null:
		out.append(base.guard)
	for pad in pads:
		if pad.side == side and pad.building != null and is_instance_valid(pad.building) and pad.building.cap > 0:
			out.append(pad.building)
	return out


func select(building: PadBuilding) -> void:
	selected = building if building != selected else null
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
## many units moved, or -1 with nothing selected.
func order_to(at: Vector2) -> int:
	if selected == null or not is_instance_valid(selected):
		selected = null
		return -1
	var spot := at
	for pad in pads:
		var p := LaneGraph.to_plane(pad.global_position)
		if p.distance_to(at) < float(Tuning.get_value("squads.snap_m")):
			spot = p
	var n := selected.deploy_to(spot)
	ordered.emit(selected, spot, n)
	return n


## Calls the selected squad back: future recruits wait at their building again.
func recall() -> void:
	if selected != null and is_instance_valid(selected):
		selected.recall()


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


func _process(_delta: float) -> void:
	if selected != null and (not is_instance_valid(selected) or selected.is_queued_for_deletion() or selected.side != side):
		clear()
