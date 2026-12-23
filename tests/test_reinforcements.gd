extends GutTest
## Troops for money (Reinforcements): what saving up buys, for the player and the enemy commander.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")

var map: GameMap
var economy: Economy
var ai: EnemyCommander
var shop: Reinforcements


func before_each() -> void:
	seed(3)
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	map.map_path = "res://data/maps/open_field.json"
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
	shop = _shop(Side.PLAYER)


func _shop(side: int) -> Reinforcements:
	var r := Reinforcements.new()
	r.side = side
	r.economy = economy
	r.map = map
	add_child_autofree(r)
	r.set_physics_process(false)
	return r


func _build(id: StringName, side: int, kind: StringName) -> PadBuilding:
	var pad: Pad = map.sites[id]
	pad.side = side
	economy.add(side, 1000.0)
	var b := pad.build(kind, side, economy)
	b.set_physics_process(false)
	return b


func _money(side: int, amount: float) -> void:
	economy.try_spend(side, economy.money(side))
	economy.add(side, amount)


func _run(r: Reinforcements, seconds: float) -> void:
	for i in ceili(seconds / 0.1):
		r.tick(0.1)


func _army(side: int) -> Array:
	return map.units_root().get_children().filter(func(u): return u is Unit and u.side == side)


func _place(side: int, count: int, at: Vector3) -> void:
	for i in count:
		var u := Unit.new()
		u.setup(Unit.INFANTRY, side)
		u.position = at + Vector3(i % 8, 0, floori(i / 8.0))
		map.units_root().add_child(u)
		u.set_physics_process(false)


func test_savings_turn_into_an_army_past_the_buildings_cap() -> void:
	var b := _build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	_money(Side.PLAYER, Reinforcements.cost_of(Unit.INFANTRY) * 4.0)
	watch_signals(shop)
	for i in 4:
		assert_true(shop.buy(Unit.INFANTRY))
	assert_false(shop.buy(Unit.INFANTRY), "money gone")
	assert_signal_emit_count(shop, "army_raised", 1)
	_run(shop, 15.0)
	assert_eq(_army(Side.PLAYER).size(), 4 * Reinforcements.count_of(Unit.INFANTRY))
	assert_gt(b.squad().size(), b.cap)


func test_holding_keeps_buying_until_the_money_is_gone() -> void:
	_money(Side.PLAYER, Reinforcements.cost_of(Unit.INFANTRY) * 3.0)
	shop.hold(Unit.INFANTRY)
	_run(shop, 3.0)
	assert_lt(economy.money(Side.PLAYER), Reinforcements.cost_of(Unit.INFANTRY))
	_money(Side.PLAYER, 1000.0)
	_run(shop, 3.0)
	assert_almost_eq(economy.money(Side.PLAYER), 1000.0, 0.01, "stopped by itself")


func test_tanks_need_a_motor_pool() -> void:
	_money(Side.PLAYER, 1000.0)
	assert_false(shop.buy(Unit.VEHICLE))
	assert_almost_eq(economy.money(Side.PLAYER), 1000.0, 0.01)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.MOTOR_POOL)
	assert_true(shop.buy(Unit.VEHICLE))


func test_money_comes_back_when_the_buildings_fall_first() -> void:
	var b := _build(&"pad_sw", Side.PLAYER, PadBuilding.MOTOR_POOL)
	_money(Side.PLAYER, Reinforcements.cost_of(Unit.VEHICLE))
	shop.buy(Unit.VEHICLE)
	b.health = 0.0
	shop.tick(0.1)
	assert_almost_eq(economy.money(Side.PLAYER), Reinforcements.cost_of(Unit.VEHICLE), 0.01)


func test_an_army_has_a_limit() -> void:
	_money(Side.PLAYER, 100000.0)
	while shop.buy(Unit.INFANTRY):
		pass
	assert_lte(shop.queued(), int(Reinforcements.cfg("army_max")))
	assert_ne(shop.problem(Unit.INFANTRY), "")


func test_bought_troops_go_where_the_squad_was_sent() -> void:
	var b := _build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	b.deploy_to(Vector2(0, 10))
	assert_eq(b.call_up().state, Unit.State.CHARGING)


func test_a_main_base_only_takes_full_damage_from_an_army() -> void:
	var base: Base = map.sites[&"enemy_base"]
	var beside := base.global_position + Vector3(-4, 0, 12)
	_place(Side.PLAYER, 4, beside)
	assert_true(base.is_dug_in(), "raiders")
	base.take_damage(100.0, &"explosives")
	var guarded := base.max_health - base.health
	_place(Side.PLAYER, int(Tuning.get_value("bases.breach_power")), beside)
	assert_false(base.is_dug_in(), "an army")
	var before := base.health
	base.take_damage(100.0, &"explosives")
	assert_almost_eq(guarded, (before - base.health) * float(Tuning.get_value("bases.guarded_mult")), 0.01)


func test_the_enemy_saves_then_buys_an_army_and_marches() -> void:
	ai.reinforcements = _shop(Side.ENEMY)
	ai.save_goal = 400.0
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	_money(Side.ENEMY, 100.0)
	assert_true(ai.is_saving())
	assert_null(ai.pad_to_build(), "no extra buildings while saving")
	ai.think()
	assert_eq(ai.reinforcements.queued(), 0, "not yet")
	economy.add(Side.ENEMY, 600.0)
	ai.think()
	assert_gt(ai.reinforcements.queued(), 15)
	assert_true(ai.is_gathering())
	_run(ai.reinforcements, 30.0)
	for i in 60:
		ai._think_left = 1.0
		ai.tick(0.1)
	assert_true(ai.is_marching())
	ai.think()
	var out := _army(Side.ENEMY).filter(func(u: Unit) -> bool: return u.state == Unit.State.CHARGING)
	assert_eq(out.size(), _army(Side.ENEMY).size(), "everyone goes")


func test_the_enemy_spends_early_when_an_army_is_at_its_door() -> void:
	ai.reinforcements = _shop(Side.ENEMY)
	ai.save_goal = 5000.0
	_money(Side.ENEMY, 300.0)
	var base: Base = map.sites[&"enemy_base"]
	_place(Side.PLAYER, 12, base.global_position + Vector3(-4, 0, 9))
	ai.think()
	assert_gt(ai.reinforcements.queued(), 0)
	assert_false(ai.is_gathering(), "to defend, not to march")
