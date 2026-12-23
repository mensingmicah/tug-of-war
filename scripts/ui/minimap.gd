class_name Minimap
extends Control
## The whole map in a corner: terrain or roads, pads and bases in their owner's color, every unit as
## a dot, both heroes as larger dots, and a frame for roughly what the camera shows. Redrawn a few
## times a second. Clicking it sends the selected squad there. Drawn, not rendered, so it costs little in a browser.

const WIDTH := 210.0
const REDRAW_S := 0.1

var map: GameMap
var hero: Hero
var rival: Hero
var orders: SquadOrders

var _left := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, WIDTH * map.size.y / map.size.x)
	size = custom_minimum_size


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = REDRAW_S
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and orders != null and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		orders.order_to((click.position / size - Vector2(0.5, 0.5)) * map.size)


## Where a ground-plane point sits on the minimap.
func to_map(p: Vector2) -> Vector2:
	return (p / map.size + Vector2(0.5, 0.5)) * size


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.06, 0.78))
	var k := size.x / map.size.x
	for b in map.terrain.boxes:
		var color := Color(0.2, 0.36, 0.48) if b["kind"] == Terrain.CANAL else Color(0.4, 0.42, 0.44)
		var half: Vector2 = b["half"]
		var poly := PackedVector2Array()
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner: Vector2 = b["pos"] + (c * half).rotated(b["yaw"])
			poly.append(to_map(corner).clamp(Vector2.ZERO, size))
		if Geometry2D.triangulate_polygon(poly).size() > 0:
			draw_colored_polygon(poly, color)
	for id in map.sites:
		var site: OwnedSite = map.sites[id]
		var at := to_map(LaneGraph.to_plane(site.global_position))
		var color := _color(site.side)
		if site is Base:
			draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), color)
		else:
			var r := 7.5 if (site as Pad).slots.size() > 1 else 5.5
			draw_circle(at, r, Color(0, 0, 0, 0.6))
			draw_arc(at, r, 0.0, TAU, 20, color, 2.0)
			var pad := site as Pad
			for i in pad.slots.size():
				var b := pad.buildings[i]
				if b == null:
					continue
				if b is ShieldDome and b.is_alive():
					draw_circle(at, b.reach() * k, Color(_color(b.side), 0.22))
					draw_arc(at, b.reach() * k, 0.0, TAU, 28, _color(b.side), 1.0)
				var dot := at if pad.slots.size() == 1 else at + pad.slots[i].normalized() * 2.6
				draw_circle(dot, 2.0 if pad.slots.size() > 1 else r - 2.5, _color(b.side) if b.is_alive() else Color.WHITE)
	for u in map.units_root().get_children():
		if u is Unit:
			draw_circle(to_map(u.plane_position()), 2.6 if u.kind == Unit.VEHICLE else 1.6, _color(u.side))
	if orders != null:
		for b in orders.squads():
			if b.is_ordered():
				var lit := b == orders.selected
				draw_line(to_map(LaneGraph.to_plane(b.global_position)), to_map(b.deploy_point()),
					Color(1.0, 0.8, 0.4, 0.9 if lit else 0.35), 2.0 if lit else 1.0)
	for b: Juggernaut in get_tree().get_nodes_in_group(Juggernaut.GROUP):
		var at := to_map(b.plane_position()).clamp(Vector2.ZERO, size)
		draw_circle(at, 8.0 + 2.0 * sin(Time.get_ticks_msec() * 0.006), Color(b.body_color(), 0.35))
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color.BLACK)
		draw_rect(Rect2(at - Vector2(3.5, 3.5), Vector2(7, 7)), b.body_color())
	for crate in get_tree().get_nodes_in_group(WeaponCrate.GROUP):
		var c := to_map(Vector2(crate.global_position.x, crate.global_position.z))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color.WHITE)
	for tank in get_tree().get_nodes_in_group(Tank.GROUP):
		if tank.is_free():
			draw_rect(Rect2(to_map(LaneGraph.to_plane(tank.global_position)) - Vector2(5, 5), Vector2(10, 10)), Color.WHITE, false, 2.0)
	if rival != null and rival.is_alive():
		_draw_hero(rival)
	if hero != null and hero.is_alive():
		_draw_hero(hero)
		var view := Vector2(65, 39) * k * TacticalCamera.distance() / 42.0
		var frame := Rect2(to_map(LaneGraph.to_plane(hero.global_position)) - view * Vector2(0.5, 0.55), view)
		draw_rect(frame.intersection(Rect2(Vector2.ZERO, size)), Color(1, 1, 1, 0.3), false, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.65, 0.1, 0.5), false, 1.5)


func _draw_hero(h: Hero) -> void:
	var at := to_map(LaneGraph.to_plane(h.global_position))
	if h.driving != null:
		draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Color.WHITE)
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), _color(h.side))
		return
	draw_circle(at, 5.0, Color.WHITE)
	draw_circle(at, 3.4, _color(h.side))


static func _color(side: int) -> Color:
	return Side.color_of(side).lightened(0.25 if side == Side.ENEMY else 0.0)
