extends GutTest
## Shield domes: what they stop, who can walk in, and how the enemy uses and cracks them (issue #47).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")
const SHOT := preload("res://scripts/combat/projectile.gd")

var map: GameMap
var economy: Economy
var ai: EnemyCommander


func before_each() -> void:
	seed(6)
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	for base in map.bases():
		base.guard.set_physics_process(false)
		for t in base.turrets():
			t.set_physics_process(false)
	ai = EnemyCommander.new()
	ai.economy = economy
	ai.graph = map.graph
	ai.sites = map.sites
	ai.units_root = map.units_root()
	add_child_autofree(ai)
	ai.set_physics_process(false)


func _build(id: StringName, side: int, kind: StringName) -> PadBuilding:
	var pad: Pad = map.sites[id]
	pad.side = side
	economy.add(side, 1000.0)
	var b := pad.build(kind, side, economy)
	b.set_physics_process(false)
	return b


func _dome(id: StringName, side: int) -> ShieldDome:
	var d: ShieldDome = _build(id, side, PadBuilding.SHIELD)
	d.tick(60.0)
	return d


func _unit(at: Vector2, side: int, kind := Unit.INFANTRY) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	map.units_root().add_child(u)
	u.global_position = LaneGraph.to_world(at)
	u.set_physics_process(false)
	u.state = Unit.State.CHARGING
	return u


func _shoot(from: Vector2, to: Vector2, side: int, weapon: String) -> void:
	var shot: Projectile = SHOT.new()
	shot.setup(LaneGraph.to_world(from), LaneGraph.to_world(to), Tuning.get_value("weapons.%s" % weapon), side)
	map.units_root().add_child(shot)
	for i in 200:
		if shot.is_queued_for_deletion():
			return
		shot.step(1.0 / 60.0)


func _simulate(seconds: float) -> void:
	for i in ceili(seconds * 30.0):
		UnitSpacing.invalidate()
		for n in map.units_root().get_children():
			n.set_physics_process(false)
			if n is Unit and not n.is_queued_for_deletion():
				n.tick(1.0 / 30.0)
			elif n is Projectile:
				n.step(1.0 / 30.0)


func test_stops_shots_from_outside_but_not_from_inside_or_its_own_side() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	watch_signals(dome)
	var full := dome.health
	for weapon in ["rifle", "launcher"]:
		_shoot(dome.center + Vector2(0, 20), LaneGraph.to_plane(dome.global_position), Side.PLAYER, weapon)
		assert_eq(dome.health, full, "%s from outside" % weapon)
	assert_signal_emit_count(dome, "absorbed", 2)
	_shoot(LaneGraph.to_plane(dome.global_position) + Vector2(0, 5), LaneGraph.to_plane(dome.global_position), Side.PLAYER, "rifle")
	assert_lt(dome.health, full, "from inside")
	var foe := _unit(dome.center + Vector2(0, 16), Side.PLAYER)
	_shoot(dome.center, foe.plane_position(), Side.ENEMY, "rifle")
	assert_lt(foe.health, foe.max_health, "its own side shoots out")


func test_stops_strikes() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	var strike := Strike.new()
	strike.side = Side.PLAYER
	strike.position = dome.global_position
	map.add_child(strike)
	strike.set_physics_process(false)
	strike.tick(10.0)
	strike.tick(10.0)
	assert_eq(dome.health, dome.max_health)


func test_outsiders_dont_target_what_is_under_it() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	var spot := dome.center + Vector2(0, 13)
	assert_null(Damage.nearest_enemy(get_tree(), Side.PLAYER, LaneGraph.to_world(spot), 30.0, true))
	assert_not_null(Damage.nearest_enemy(get_tree(), Side.PLAYER, LaneGraph.to_world(dome.center + Vector2(0, 9)), 30.0, true))


func test_infantry_walks_in_and_destroys_it_while_tanks_wait_outside() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	var pad: Pad = map.sites[&"pad_sw"]
	var tank := _unit(dome.center + Vector2(2, 24), Side.PLAYER, Unit.VEHICLE)
	tank.march_to(map.graph, &"pad_sw")
	_simulate(6.0)
	assert_gt(tank.plane_position().distance_to(dome.center), dome.reach())
	assert_true(tank.has_arrived(), "it waits at the edge")
	assert_eq(dome.health, dome.max_health)
	for i in 5:
		_unit(dome.center + Vector2(i, 24), Side.PLAYER).march_to(map.graph, &"pad_sw")
	_simulate(25.0)
	assert_eq(pad.side, Side.NEUTRAL)
	assert_null(ShieldDome.over(pad_center(pad), Side.PLAYER))


func pad_center(pad: Pad) -> Vector2:
	return LaneGraph.to_plane(pad.global_position)


func test_a_tank_drives_round_a_dome_in_its_way() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	var tank := _unit(dome.center + Vector2(0.5, 18), Side.PLAYER, Unit.VEHICLE)
	tank.side_offset = 0.0
	tank.march_route([dome.center + Vector2(0, -18)] as Array[Vector2])
	_simulate(20.0)
	assert_lt(tank.plane_position().y, dome.center.y - 12.0, "got past it")


func test_a_new_dome_pushes_enemy_tanks_out_as_it_grows() -> void:
	var dome: ShieldDome = _build(&"pad_sw", Side.ENEMY, PadBuilding.SHIELD)
	assert_almost_eq(dome.reach(), 0.0, 0.01)
	assert_eq(ShieldDome.keep_out(dome.center + Vector2(3, 0), Side.PLAYER, 1.0), dome.center + Vector2(3, 0))
	dome.tick(60.0)
	assert_gt(ShieldDome.keep_out(dome.center + Vector2(3, 0), Side.PLAYER, 1.0).x, dome.center.x + 11.0)
	assert_eq(ShieldDome.keep_out(dome.center, Side.ENEMY, 1.0), dome.center, "its own drive through")


func test_the_enemy_raises_domes_once_it_has_a_few_buildings() -> void:
	_build(&"pad_ne", Side.ENEMY, PadBuilding.BARRACKS)
	assert_ne(ai.choose_building(map.sites[&"pad_ne"]), PadBuilding.SHIELD)
	for kind in [PadBuilding.BARRACKS, PadBuilding.SUPPLY, PadBuilding.CANNON]:
		_build(&"pad_nw", Side.ENEMY, kind)
	_build(&"depot_west", Side.ENEMY, PadBuilding.BARRACKS)
	assert_eq(ai.choose_building(map.sites[&"pad_ne"]), PadBuilding.SHIELD)
	_dome(&"pad_ne", Side.ENEMY)
	assert_ne(ai.choose_building(map.sites[&"pad_ne"]), PadBuilding.SHIELD, "one each")


func test_the_enemy_storms_a_dome_with_infantry_and_not_with_tanks_alone() -> void:
	var dome := _dome(&"pad_sw", Side.PLAYER)
	var tanks: Array[Unit] = []
	for i in 6:
		tanks.append(_unit(Vector2(-22 + i, -20), Side.ENEMY, Unit.VEHICLE))
	ai.push()
	for t in tanks:
		assert_true(t.path.is_empty() or ShieldDome.over(t.path[-1], Side.ENEMY) == null)
	var men: Array[Unit] = []
	for i in 6:
		men.append(_unit(Vector2(-22 + i, -18), Side.ENEMY))
	ai._attack(men, &"pad_sw")
	assert_eq(men[0].focus(), dome)


func test_a_heros_tank_is_stopped_but_the_hero_on_foot_is_not() -> void:
	var dome := _dome(&"pad_sw", Side.ENEMY)
	var hero: Hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	hero.position = LaneGraph.to_world(dome.center + Vector2(0, 16))
	add_child_autofree(hero)
	hero.set_physics_process(false)
	var tank := Tank.new()
	map.add_child(tank)
	tank.global_position = hero.global_position
	assert_true(hero.board(tank))
	for i in 90:
		hero.move_step(Vector2(0, -1), 1.0 / 30.0)
	assert_gt(LaneGraph.to_plane(tank.global_position).distance_to(dome.center), dome.reach())
	hero.leave_tank()
	for i in 45:
		hero.move_step(Vector2(0, -1), 1.0 / 30.0)
	assert_lt(LaneGraph.to_plane(hero.global_position).distance_to(dome.center), dome.reach() - 2.0)


func test_a_side_that_is_behind_raises_one_sooner() -> void:
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	_build(&"pad_nw", Side.ENEMY, PadBuilding.SUPPLY)
	assert_ne(ai.choose_building(map.sites[&"pad_nw"]), PadBuilding.SHIELD)
	for id in [&"pad_sw", &"pad_se"]:
		_build(id, Side.PLAYER, PadBuilding.BARRACKS)
	assert_eq(ai.choose_building(map.sites[&"pad_nw"]), PadBuilding.SHIELD)
