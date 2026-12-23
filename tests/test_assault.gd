extends GutTest
## All-out attacks (Assault): saved up for, then reserves pour in and everyone charges.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var hero: Hero
var boss: Hero
var ai: EnemyCommander
var proctor: Proctor
var hands: HeroInteraction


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
	hero = _hero(Side.PLAYER, Vector3(50, 0, 60))
	boss = _hero(Side.ENEMY, Vector3(-50, 0, -60))
	hands = HeroInteraction.new()
	hands.player_controlled = false
	hands.hero = hero
	hands.economy = economy
	hands.pads = map.pads()
	hands.base = map.sites[&"player_base"]
	add_child_autofree(hands)
	hands.set_physics_process(false)
	ai = EnemyCommander.new()
	ai.economy = economy
	ai.graph = map.graph
	ai.sites = map.sites
	ai.units_root = map.units_root()
	add_child_autofree(ai)
	ai.set_physics_process(false)
	proctor = Proctor.new()
	proctor.setup(boss, ai)
	add_child_autofree(proctor)
	proctor.set_physics_process(false)


func _hero(side: int, at: Vector3) -> Hero:
	var h: Hero = HERO_SCENE.instantiate()
	h.side = side
	h.player_controlled = false
	h.economy = economy
	h.position = at
	add_child_autofree(h)
	h.set_physics_process(false)
	return h


func _build(id: StringName, side: int, kind: StringName) -> PadBuilding:
	var pad: Pad = map.sites[id]
	pad.side = side
	economy.add(side, 1000.0)
	var b := pad.build(kind, side, economy)
	b.set_physics_process(false)
	return b


func _t(key: String) -> float:
	return float(Tuning.get_value(key))


func _assault(side: int) -> Assault:
	var a := Assault.new()
	a.side = side
	a.economy = economy
	a.map = map
	add_child_autofree(a)
	a.set_physics_process(false)
	return a


func _run(a: Assault, seconds: float) -> void:
	for i in ceili(seconds / 0.1):
		a.tick(0.1)


func _army(side: int) -> Array:
	return map.units_root().get_children().filter(func(u): return u is Unit and u.side == side)


func test_it_costs_money_and_warns_before_it_starts() -> void:
	var a := _assault(Side.PLAYER)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	economy.try_spend(Side.PLAYER, economy.money(Side.PLAYER))
	assert_false(a.launch(), "no money")
	economy.add(Side.PLAYER, _t("assault.cost"))
	assert_true(a.launch())
	assert_almost_eq(economy.money(Side.PLAYER), 0.0, 0.01)
	assert_eq(_army(Side.PLAYER).size(), 0, "horns first")
	economy.add(Side.PLAYER, 1000.0)
	assert_false(a.launch(), "one at a time")


func test_reserves_come_past_the_cap_and_charge_the_goal() -> void:
	var a := _assault(Side.PLAYER)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	assert_true(a.launch(map.sites[&"pad_nw"]))
	_run(a, _t("assault.horns_s") + 5.0)
	# The Home Guard trains too, so it sends reserves as well.
	assert_eq(_army(Side.PLAYER).size(), 2 * int(_t("assault.reserve_infantry")))
	for u in _army(Side.PLAYER):
		assert_eq(u.state, Unit.State.CHARGING)
	assert_true(Unit.fury.has(Side.PLAYER))
	_run(a, _t("assault.duration_s"))
	assert_false(Unit.fury.has(Side.PLAYER))
	assert_eq(a.stage, Assault.Stage.SPENT)
	_run(a, _t("assault.cooldown_s") + 1.0)
	assert_eq(a.stage, Assault.Stage.READY)


func test_it_moves_on_when_the_goal_falls() -> void:
	var a := _assault(Side.PLAYER)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	var first := _build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	_build(&"pad_ne", Side.ENEMY, PadBuilding.BARRACKS)
	a.launch(map.sites[&"pad_nw"])
	_run(a, _t("assault.horns_s") + 1.0)
	first.take_damage(100000.0, &"explosives")
	_run(a, 2.0)
	assert_ne(a.goal, map.sites[&"pad_nw"])
	assert_eq(a.goal.side, Side.ENEMY)


func test_troops_following_the_hero_stay_with_the_hero() -> void:
	var a := _assault(Side.PLAYER)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	var u := Unit.new()
	u.setup(Unit.INFANTRY, Side.PLAYER)
	map.units_root().add_child(u)
	u.set_physics_process(false)
	u.state = Unit.State.FOLLOWING
	a.launch()
	_run(a, _t("assault.horns_s") + 1.0)
	assert_eq(u.state, Unit.State.FOLLOWING)


func test_the_enemy_saves_up_then_launches_and_regroups() -> void:
	ai.assault = _assault(Side.ENEMY)
	for id in [&"pad_nw", &"pad_ne"]:
		_build(id, Side.ENEMY, PadBuilding.BARRACKS)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	economy.try_spend(Side.ENEMY, economy.money(Side.ENEMY))
	assert_true(ai.is_saving())
	assert_null(ai.pad_to_build(), "no extra buildings while saving")
	economy.add(Side.ENEMY, _t("assault.cost"))
	ai.think()
	assert_false(ai.assault.is_on(), "not without an army")
	for i in 12:
		var u := Unit.new()
		u.setup(Unit.INFANTRY, Side.ENEMY)
		u.position = Vector3(i, 0, -50)
		map.units_root().add_child(u)
		u.set_physics_process(false)
	ai.think()
	assert_true(ai.assault.is_on())


func test_a_base_takes_full_damage_only_during_the_other_sides_attack() -> void:
	var base: Base = map.sites[&"enemy_base"]
	assert_true(base.is_dug_in())
	base.take_damage(100.0, &"explosives")
	var guarded := base.max_health - base.health
	Unit.fury[Side.ENEMY] = {"speed": 1.0, "fire": 1.0}
	assert_true(base.is_dug_in(), "its own attack doesn't expose it")
	Unit.fury = {Side.PLAYER: {"speed": 1.0, "fire": 1.0}}
	var before := base.health
	base.take_damage(100.0, &"explosives")
	assert_almost_eq(guarded, (before - base.health) * float(Tuning.get_value("bases.guarded_mult")), 0.01)
	Unit.fury.clear()


func test_the_attack_costs_less_for_the_side_that_is_behind() -> void:
	var a := _assault(Side.PLAYER)
	var full := a.cost()
	for id in [&"pad_nw", &"pad_ne"]:
		map.sites[id].side = Side.ENEMY
	assert_lt(a.cost(), full)
	assert_gte(a.cost(), full * _t("assault.min_price"))
