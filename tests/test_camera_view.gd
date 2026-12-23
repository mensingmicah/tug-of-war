extends GutTest
## What the close, low camera needs to stay readable: walls that fade, and arrows to what is out of view.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var main: Node3D
var map: GameMap
var hero: Hero


func before_each() -> void:
	TacticalCamera.zoom = 0.0
	main = MAIN_SCENE.instantiate()
	main.get_node("MatchFlow").log_path = ""
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	add_child_autofree(view)
	view.add_child(main)
	map = main.get_node("TestMap")
	hero = main.get_node("Hero")
	main.process_mode = Node.PROCESS_MODE_DISABLED


func _marks() -> EdgeMarks:
	return main.get_node("HeroHud").find_children("*", "EdgeMarks", true, false)[0]


func _stand(at: Vector3) -> void:
	hero.global_position = at
	main.get_node("Camera").snap_to(at)


func test_a_wall_between_the_camera_and_the_hero_fades_and_one_behind_does_not() -> void:
	var fade: SightFade = main.get_node("SightFade")
	var box: Dictionary = map.terrain.boxes.filter(func(b): return b["kind"] == Terrain.RUIN)[0]
	var wall := map.get_node("Terrain").get_child(map.terrain.boxes.find(box))
	var gap: float = box["half"].y + 1.5
	_stand(LaneGraph.to_world(box["pos"] - Vector2(0, gap)))
	assert_has(fade.in_the_way(), wall)
	_stand(LaneGraph.to_world(box["pos"] + Vector2(0, gap)))
	assert_does_not_have(fade.in_the_way(), wall)


func test_your_main_base_never_fades_out_and_nothing_fades_in_the_command_view() -> void:
	var fade: SightFade = main.get_node("SightFade")
	var base: Base = map.bases().filter(func(b): return b.side == Side.PLAYER)[0]
	_stand(base.global_position + Vector3(0, 0, -(base.radius * 0.5 + 1.0)))
	assert_has(fade.in_the_way(), base.get_node("Visual"))
	SightFade._show(base.get_node("Visual"), false)
	for m: GeometryInstance3D in base.get_node("Visual").find_children("*", "GeometryInstance3D", true, false):
		assert_lt(m.transparency, 0.6)
	TacticalCamera.zoom = Tuning.get_value("camera.command_distance")
	assert_eq(fade.in_the_way().size(), 0)
	TacticalCamera.zoom = 0.0


func test_an_enemy_just_out_of_view_gets_an_arrow_on_its_side() -> void:
	_stand(Vector3(0, 0, 45))
	var foe := Unit.new()
	foe.setup(Unit.VEHICLE, Side.ENEMY)
	foe.position = hero.global_position + Vector3(28, 0, 0)
	map.units_root().add_child(foe)
	var red := _marks().find_marks().filter(func(m): return m["kind"] == &"enemy")
	assert_eq(red.size(), 1)
	assert_gt(red[0]["dir"].x, 0.9)
	foe.global_position = hero.global_position + Vector3(5, 0, 0)
	assert_eq(_marks().find_marks().filter(func(m): return m["kind"] == &"enemy").size(), 0, "none once in view")


func test_the_nearest_open_pad_out_of_view_gets_an_arrow() -> void:
	_stand(Vector3(0, 0, 60))
	assert_eq(_marks().find_marks().filter(func(m): return m["kind"] == &"pad").size(), 1)
	for pad in map.pads():
		pad.side = Side.PLAYER
		pad.build(PadBuilding.BARRACKS, Side.PLAYER, _rich())
	assert_eq(_marks().find_marks().filter(func(m): return m["kind"] == &"pad").size(), 0)


func _rich() -> Economy:
	var e: Economy = main.get_node("Economy")
	e.add(Side.PLAYER, 1000.0)
	return e
