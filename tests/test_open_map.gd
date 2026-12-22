extends GutTest
## The open battlefield map: terrain, free pathing, sight, and Charge without lanes (issue #33).
## Units, shots and the command are stepped by hand.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")
const PATH := "res://data/maps/open_field.json"

var map: GameMap
var hero: Hero
var command: SquadCommand


func before_each() -> void:
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	map.map_path = PATH
	add_child_autofree(map)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	add_child_autofree(hero)
	hero.set_physics_process(false)
	command = SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	add_child_autofree(command)
	command.set_physics_process(false)


func _at(id: StringName) -> Vector2:
	return map.graph.position_of(id)


func _unit(at: Vector2, side: int = Side.PLAYER, kind: StringName = Unit.INFANTRY) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	map.units_root().add_child(u)
	u.set_physics_process(false)
	u.global_position = LaneGraph.to_world(at)
	return u


func _route_is_clear(from: Vector2, route: Array[Vector2]) -> bool:
	var a := from
	for b in route:
		if not map.terrain.clear_walk(a, b, 0.9):
			return false
		a = b
	return true


# --- Map data -----------------------------------------------------------------------------------

func test_map_is_fair_the_same_turned_half_way_round() -> void:
	for id in map.graph.node_ids():
		var twin := map.graph.nearest_node(-_at(id))
		assert_eq(_at(twin), -_at(id), "%s has a twin" % id)
		assert_eq(map.graph.neighbors(twin).size(), map.graph.neighbors(id).size())
	for b in map.terrain.boxes:
		assert_true(map.terrain.boxes.any(func(o): return o["pos"] == -b["pos"] and o["half"] == b["half"] \
			and o["yaw"] == b["yaw"] and o["kind"] == b["kind"]), "%s at %s has a twin" % [b["kind"], b["pos"]])


func test_sites_and_formations_stand_clear_of_terrain() -> void:
	for id in map.graph.node_ids():
		assert_gt(map.terrain.distance(_at(id)), 6.0, "%s has room round it" % id)
	for pad in map.pads():
		for side in [Side.PLAYER, Side.ENEMY]:
			for kind in [PadBuilding.BARRACKS, PadBuilding.MOTOR_POOL]:
				var b := PadBuilding.new()
				b.setup(kind, side)
				b.back_dir = pad.base_dir(side)
				pad.add_child(b)
				for i in b.cap:
					assert_gt(map.terrain.distance(LaneGraph.to_plane(b.slot_position(i))), 1.2, "%s slot %d on %s" % [kind, i, pad.node_id])
				b.free()


func test_every_site_reaches_every_other_round_the_terrain() -> void:
	for a in map.graph.node_ids():
		for b in map.graph.node_ids():
			if a == b:
				continue
			for lateral in [-1.0, 0.0, 1.0]:
				var route := map.terrain.find_route(_at(a), _at(b), lateral)
				assert_false(route.is_empty(), "%s to %s" % [a, b])
				assert_true(_route_is_clear(_at(a), route), "%s to %s stays clear" % [a, b])


func test_a_lane_map_has_no_terrain() -> void:
	map.free()
	assert_null(Terrain.active, "gone with the open map")
	var lanes: GameMap = MAP_SCENE.instantiate()
	add_child_autofree(lanes)
	assert_null(Terrain.active)
	assert_null(lanes.terrain)
	map = lanes


# --- Movement -----------------------------------------------------------------------------------

func test_resolve_pushes_out_of_terrain_and_keeps_open_ground() -> void:
	assert_eq(map.terrain.resolve(Vector2(0, 12), 0.5), Vector2(0, 12))
	for r in [0.4, 1.1]:
		var worst := INF
		for x in range(-56, 57):
			for z in range(-62, 63):
				var p := map.terrain.resolve(Vector2(x, z), r)
				worst = minf(worst, map.terrain.distance(p))
				if not map.terrain.bounds.has_point(p):
					worst = -INF
		assert_gt(worst, r - 0.05, "every spot on the map resolves to free ground, radius %s" % r)


func test_hero_cannot_walk_or_dash_through_a_ridge() -> void:
	var ridge: Dictionary = map.terrain.boxes.filter(func(b): return b["kind"] == Terrain.RIDGE)[0]
	var across := Vector2.from_angle(ridge["yaw"] + PI / 2.0)
	hero.position = LaneGraph.to_world(ridge["pos"] - across * 4.0)
	hero.dash(across)
	for i in 120:
		hero.move_step(across, 1.0 / 60.0)
		assert_gt(map.terrain.distance(LaneGraph.to_plane(hero.position)), hero.radius - 0.02)
	assert_lt((LaneGraph.to_plane(hero.position) - ridge["pos"]).dot(across), 0.0, "still on the near side")


func test_a_mixed_squad_marches_base_to_base_without_getting_stuck() -> void:
	for t in map.bases():
		t.remove_from_group(Damage.GROUP)
		for turret in t.turrets():
			turret.remove_from_group(Damage.GROUP)
	hero.position = Vector3(50, 0, 58)
	var squad: Array[Unit] = []
	for i in 16:
		var u := _unit(Vector2(-6 + (i % 8) * 1.7, 40 + floori(i / 8.0) * 2.6), Side.PLAYER, Unit.VEHICLE if i % 4 == 0 else Unit.INFANTRY)
		u.state = Unit.State.CHARGING
		u.march_route([_at(&"pad_mid"), _at(&"pad_nw"), _at(&"enemy_base")] as Array[Vector2])
		squad.append(u)
	var inside := 0
	for i in 30 * 60:
		UnitSpacing.invalidate()
		for u in squad:
			u.tick(1.0 / 30.0)
			if map.terrain.distance(u.plane_position()) < u.radius - 0.05:
				inside += 1
	assert_eq(inside, 0, "nobody walks into terrain")
	for u in squad:
		assert_true(u.has_arrived(), "%s arrived, at %s" % [u.kind, u.plane_position()])
		assert_lt(u.plane_position().distance_to(_at(&"enemy_base")), 10.0)


func test_a_squad_spreads_across_a_bridge() -> void:
	var narrow := map.terrain.find_route(_at(&"pad_sw"), _at(&"pad_nw"), -1.0)
	var wide := map.terrain.find_route(_at(&"pad_sw"), _at(&"pad_nw"), 1.0)
	assert_gt(narrow[0].distance_to(wide[0]), 2.0)


func test_a_shoved_unit_finds_its_way_again() -> void:
	hero.position = Vector3(50, 0, 58)
	var u := _unit(Vector2(-13, 20))
	u.state = Unit.State.CHARGING
	u.march_route([Vector2(-13, 24)] as Array[Vector2])
	u.global_position = Vector3(-13, 0, 9)  # now the ridge is in the way
	for i in 30 * 20:
		UnitSpacing.invalidate()
		u.tick(1.0 / 30.0)
	assert_true(u.has_arrived())
	assert_gt(u.plane_position().y, 18.0)


# --- Sight and shots ----------------------------------------------------------------------------

func test_ridges_hide_enemies_and_canals_do_not() -> void:
	var u := _unit(Vector2(-13, 19.5))
	var foe := _unit(Vector2(-13, 9.5), Side.ENEMY)
	assert_null(u.find_target(), "a ridge stands between them")
	foe.global_position = Vector3(-21, 0, -4)
	u.global_position = Vector3(-21, 0, 6)
	assert_eq(u.find_target(), foe, "across the canal")


func test_a_ridge_stops_bullets_and_bursts_rockets() -> void:
	var foe := _unit(Vector2(-13, 9), Side.ENEMY)
	for weapon in ["rifle", "launcher"]:
		var shot := Projectile.new()
		shot.setup(Vector3(-13, 0, 20), foe.global_position, Tuning.get_value("weapons.%s" % weapon), Side.PLAYER)
		map.units_root().add_child(shot)
		shot.set_physics_process(false)
		for i in 60:
			if not shot.is_queued_for_deletion():
				shot.step(1.0 / 30.0)
		assert_true(shot.is_queued_for_deletion())
		assert_gt(shot.position.z, 12.0, "%s stopped at the ridge" % weapon)
	assert_eq(foe.health, foe.max_health)


# --- Charge and follow --------------------------------------------------------------------------

func test_charge_heads_for_the_pad_aimed_at_then_the_enemy_base() -> void:
	for id in [&"pad_mid", &"pad_nw"]:
		var stops := SquadCommand.open_charge_stops(map.graph, _at(&"pad_sw"), _at(id) - _at(&"pad_sw"), Side.PLAYER)
		assert_eq(stops[0], _at(id))
		assert_eq(stops[-1], _at(&"enemy_base"))


func test_charge_aimed_home_stops_at_that_pad() -> void:
	var stops := SquadCommand.open_charge_stops(map.graph, _at(&"pad_mid"), _at(&"pad_sw") - _at(&"pad_mid"), Side.PLAYER)
	assert_eq(stops, [_at(&"pad_sw")] as Array[Vector2])


func test_followers_reach_the_hero_round_terrain_then_charge() -> void:
	hero.position = Vector3(-13, 0, 9)
	var u := _unit(Vector2(-13, 20))
	u.state = Unit.State.FOLLOWING
	command.followers.append(u)
	for i in 30 * 12:
		UnitSpacing.invalidate()
		command.tick(1.0 / 30.0)
		u.tick(1.0 / 30.0)
	assert_lt(u.plane_position().distance_to(Vector2(-13, 9)), 6.5)
	assert_true(map.terrain.clear_walk(u.plane_position(), Vector2(-13, 9), 0.0), "on the hero's side of the ridge")
	hero.aim_point = LaneGraph.to_world(_at(&"pad_mid"))
	assert_eq(command.charge_preview()[-1], _at(&"pad_mid"))
	assert_eq(command.charge(), 1)
	assert_eq(u.state, Unit.State.CHARGING)
	assert_true(command.charge_preview().is_empty(), "nobody follows any more")


# --- Picking a map ------------------------------------------------------------------------------

func test_main_scene_plays_the_picked_map() -> void:
	var before := MapPicker.selected
	for entry in MapPicker.MAPS:
		MapPicker.selected = entry["path"]
		var main: Node = load("res://scenes/main.tscn").instantiate()
		add_child(main)
		assert_eq(main.get_node("TestMap").map_path, entry["path"])
		assert_eq(main.has_node("ChargePreview"), entry["path"] == PATH)
		assert_false(get_tree().paused, "the picker stays shut inside tests")
		main.free()
	MapPicker.selected = before
