extends GutTest
## The temple city map: fair, walkable, every block's model there, and its own light.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const PATH := "res://data/maps/temple_city.json"
const FORMATIONS := [PadBuilding.BARRACKS, PadBuilding.MOTOR_POOL]

var map: GameMap


func before_each() -> void:
	map = MAP_SCENE.instantiate()
	map.map_path = PATH
	add_child_autofree(map)


func _at(id: StringName) -> Vector2:
	return map.graph.position_of(id)


func test_map_is_fair_the_same_turned_half_way_round() -> void:
	for id in map.graph.node_ids():
		var twin := map.graph.nearest_node(-_at(id))
		assert_eq(_at(twin), -_at(id), "%s has a twin" % id)
		assert_eq(map.graph.neighbors(twin).size(), map.graph.neighbors(id).size())
		assert_eq(map.graph.income_of(twin), map.graph.income_of(id))
		for spot in map.graph.slots_of(id):
			assert_true(map.graph.slots_of(twin).any(func(o: Vector2) -> bool: return o.is_equal_approx(-spot)) or id == &"pad_mid" or _is_base(id), "%s slot %s has a twin" % [id, spot])
	for b in map.terrain.boxes:
		assert_true(map.terrain.boxes.any(func(o: Dictionary) -> bool: return o["pos"] == -b["pos"] and o["half"] == b["half"] \
			and o["yaw"] == b["yaw"] and o["kind"] == b["kind"]), "%s at %s has a twin" % [b["kind"], b["pos"]])


func _is_base(id: StringName) -> bool:
	return map.graph.kind_of(id) == &"base"


func test_sites_and_formations_stand_clear_of_buildings() -> void:
	for id in map.graph.node_ids():
		assert_gt(map.terrain.distance(_at(id)), 6.0, "%s has room round it" % id)
	for pad in map.pads():
		for spot in pad.slots:
			assert_gt(map.terrain.distance(_at(pad.node_id) + spot), 3.2, "building spot %s on %s" % [spot, pad.node_id])
		for side in [Side.PLAYER, Side.ENEMY]:
			for kind: StringName in FORMATIONS:
				var b := PadBuilding.new()
				b.setup(kind, side)
				b.back_dir = pad.base_dir(side)
				pad.add_child(b)
				for i in b.cap:
					assert_gt(map.terrain.distance(LaneGraph.to_plane(b.slot_position(i))), 1.2, "%s slot %d on %s" % [kind, i, pad.node_id])
				b.free()


func test_streets_are_wide_enough_for_armor() -> void:
	# Any two blocks are either touching nothing or leave a street of at least 4 m.
	var boxes := map.terrain.boxes
	for i in boxes.size():
		for j in i:
			var gap := INF
			var a: Dictionary = boxes[i]
			for k in 80:
				# Points round the outline of one box, measured against the other.
				var t := k / 20.0
				var side := floori(t)
				var u := (t - side) * 2.0 - 1.0
				var on: Vector2 = [Vector2(u, -1), Vector2(1, u), Vector2(-u, 1), Vector2(-1, -u)][side] * a["half"]
				var one := Terrain.new()
				one.boxes = [boxes[j]]
				gap = minf(gap, one.distance(a["pos"] + on.rotated(a["yaw"])))
			assert_gt(gap, 3.99, "%s at %s and %s at %s" % [a["kind"], a["pos"], boxes[j]["kind"], boxes[j]["pos"]])


func test_every_site_reaches_every_other_round_the_blocks() -> void:
	for a in map.graph.node_ids():
		for b in map.graph.node_ids():
			if a == b:
				continue
			for lateral in [-1.0, 0.0, 1.0]:
				var route := map.terrain.find_route(_at(a), _at(b), lateral)
				assert_false(route.is_empty(), "%s to %s" % [a, b])
				var from := _at(a)
				for p in route:
					assert_true(map.terrain.clear_walk(from, p, 0.9), "%s to %s stays clear" % [a, b])
					from = p


func test_every_block_has_a_model_that_fills_its_box() -> void:
	var pieces := map.get_node("Terrain")
	for i in map.terrain.boxes.size():
		var box := map.terrain.boxes[i]
		if box["kind"] != Terrain.BLOCK:
			continue
		assert_eq(box["sight"], true)
		var top := 0.0
		for m: MeshInstance3D in pieces.get_child(i).find_children("*", "MeshInstance3D", true, false):
			var bounds := m.get_aabb()
			top = maxf(top, bounds.end.y)
			# Pavement reaches 2.2 m past the walls; nothing goes farther.
			assert_lt(bounds.end.x, box["half"].x + 2.3, box["model"])
			assert_lt(bounds.end.z, box["half"].y + 2.3, box["model"])
			assert_gt(bounds.end.x, box["half"].x - 0.6, box["model"])
		assert_between(top, 2.0, 9.0, "%s stands low enough for the camera" % box["model"])


func test_a_tall_block_hides_troops_farther_behind_it_than_a_low_wall() -> void:
	var fade := SightFade.new()
	fade.map = map
	var hero := Hero.new()
	hero.player_controlled = false
	add_child_autofree(hero)
	fade.hero = hero
	add_child_autofree(fade)
	var hall: Dictionary = map.terrain.boxes.filter(func(b: Dictionary) -> bool: return b.get("model", "") == "civic_hall")[0]
	var piece := map.get_node("Terrain").get_child(map.terrain.boxes.find(hall))
	hero.position = LaneGraph.to_world(hall["pos"] - Vector2(0.0, hall["half"].y + 6.5))
	assert_has(fade.in_the_way(), piece)
	hero.position = LaneGraph.to_world(hall["pos"] + Vector2(0.0, hall["half"].y + 2.0))
	assert_does_not_have(fade.in_the_way(), piece, "standing in front of it")


func test_the_camera_sits_lower_here_and_only_here() -> void:
	assert_almost_eq(rad_to_deg(TacticalCamera.pitch_at(TacticalCamera.distance())), 22.0, 0.01)
	assert_gt(TacticalCamera.offset_at(TacticalCamera.setting("zoom_min")).y, 6.0, "above the blocks even zoomed in")
	map.free()
	map = null
	assert_eq(TacticalCamera.setting("pitch_deg"), float(Tuning.get_value("camera.pitch_deg")))


func test_it_rains_here_and_a_map_without_rain_stays_dry() -> void:
	assert_eq(map.rain, 1.0)
	assert_not_null(map.find_child("Rain", true, false))
	map.free()
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	assert_eq(map.rain, 0.0)
	assert_null(map.find_child("Rain", true, false))


func test_main_scene_lights_the_city_its_own_way() -> void:
	var before := MapPicker.selected
	MapPicker.selected = PATH
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	assert_eq(main.get_node("TemplesLighting").scene_file_path, "res://art_kit/temple_city/city_lighting.tscn")
	main.free()
	MapPicker.selected = before
