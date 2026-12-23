extends GutTest
## The tank a hero drives (issue #46). Stepped by hand on the open map.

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


func _tank_for(h: Hero) -> Tank:
	var tank := Tank.new()
	tank.side = h.side
	map.add_child(tank)
	tank.set_physics_process(false)
	tank.global_position = h.global_position
	assert_true(h.board(tank))
	return tank


func _soldier(side: int, at: Vector3, kind: StringName = Unit.INFANTRY) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	u.position = at
	map.units_root().add_child(u)
	u.set_physics_process(false)
	return u


func test_buying_a_tank_puts_the_hero_in_it_and_one_is_the_limit() -> void:
	hero.global_position = hands.base.global_position + Vector3(0, 0, -7)
	assert_false(hands.buy_here(Base.TANK), "too dear at the start")
	economy.add(Side.PLAYER, 1000.0)
	assert_true(hands.buy_here(Base.TANK))
	assert_not_null(hero.driving)
	assert_false(hero.visible)
	assert_does_not_have(hands.base.offers(), Base.TANK)
	hero.driving.take_damage(100000.0, &"explosives")
	await wait_physics_frames(1)
	assert_has(hands.base.offers(), Base.TANK, "a lost tank can be replaced")


func test_the_tank_drives_where_the_player_steers() -> void:
	hero.global_position = Vector3(0, 0, 30)
	var tank := _tank_for(hero)
	var from := hero.global_position
	for i in 90:
		hero.move_step(Vector2(1, 0), 1.0 / 60.0)
	assert_gt(hero.global_position.x - from.x, 4.0)
	assert_almost_eq(tank.global_position.distance_to(hero.global_position), 0.0, 0.01)


func test_the_tank_takes_the_hits_and_throws_the_driver_out_when_it_dies() -> void:
	var tank := _tank_for(hero)
	hero.take_damage(100.0, &"bullets")
	assert_eq(hero.health, hero.max_health)
	assert_almost_eq(tank.health, tank.max_health - 100.0 * _t("damage_multipliers.bullets.armored"), 0.01)
	var paid := economy.money(Side.ENEMY)
	hero.take_damage(100000.0, &"explosives")
	boss.credit_hit(hero, not hero.is_alive())
	assert_almost_eq(economy.money(Side.ENEMY) - paid, _t("bounties.tank"), 0.01)
	assert_null(hero.driving)
	assert_true(hero.is_alive())
	assert_true(hero.visible)
	assert_eq(hero.unit_class, &"soft")
	assert_almost_eq(hero.health, hero.max_health * _t("tank.wreck_health"), 0.01)


func test_driving_over_infantry_kills_it_but_not_armor() -> void:
	hero.global_position = Vector3(30, 0, 56)
	assert_true(Terrain.active.clear_walk(Vector2(30, 56), Vector2(30, 46), 1.2), "open ground")
	_tank_for(hero)
	var rifle := _soldier(Side.ENEMY, Vector3(30, 0, 50))
	var armor := _soldier(Side.ENEMY, Vector3(31, 0, 50), Unit.VEHICLE)
	for i in 90:
		hero.move_step(Vector2(0, -1), 1.0 / 60.0)
	assert_false(rifle.is_alive())
	assert_eq(armor.health, armor.max_health)


func test_an_empty_tank_belongs_to_whoever_climbs_in() -> void:
	var tank := _tank_for(hero)
	hands.press()
	assert_null(hero.driving)
	assert_true(tank.is_free())
	boss.global_position = tank.global_position
	assert_true(boss.board(tank))
	assert_eq(tank.side, Side.ENEMY)
	assert_false(hero.board(tank))


func test_it_is_repaired_at_home() -> void:
	hero.spawn_point = hero.global_position
	var tank := _tank_for(hero)
	hero.take_damage(100.0, &"explosives")
	var before := tank.health
	hero.tick(1.0)
	assert_almost_eq(tank.health - before, _t("tank.repair_per_s"), 0.01)


func test_turrets_use_armor_piercing_rounds_on_it() -> void:
	var turret: Turret = (map.sites[&"enemy_base"] as Base).turrets()[0]
	hero.global_position = turret.global_position + Vector3(0, 0, 6)
	assert_eq(turret.tick(10.0).damage_type, &"bullets")
	_tank_for(hero)
	assert_eq(turret.tick(10.0).damage_type, &"explosives")


func test_the_enemy_answers_a_tank_with_guns_that_hurt_it() -> void:
	_build(&"pad_nw", Side.ENEMY, PadBuilding.BARRACKS)
	var pad: Pad = map.sites[&"pad_nw"]
	assert_eq(ai.choose_building(pad), PadBuilding.SUPPLY)
	_tank_for(hero)
	assert_eq(ai.choose_building(pad), PadBuilding.CANNON)
	assert_gt(ai.opposing_power(), EnemyCommander.power_of(&"hero"))


func test_the_proctor_buys_and_drives_its_own_tank_to_meet_one() -> void:
	economy.add(Side.ENEMY, 1000.0)
	var base: Base = map.sites[&"enemy_base"]
	boss.global_position = base.global_position + Vector3(0, 0, 7)
	proctor.think()
	assert_null(Tank.of(get_tree(), Side.ENEMY), "not this early without a reason")
	_tank_for(hero)
	for i in 120:
		proctor.think()
		proctor.tick(1.0 / 60.0)
	assert_not_null(boss.driving)


func test_a_captured_tank_is_repainted_but_keeps_its_shape() -> void:
	var visual: MachineVisual = Tank.VISUAL.instantiate()
	visual.accent_side = "enemy"
	add_child_autofree(visual)
	var built := visual.get_node("Model").scene_file_path
	assert_string_contains(built, "enemy_tank")
	visual.accent_side = "neutral"
	visual.accent_side = "player"
	assert_eq(visual.get_node("Model").scene_file_path, built, "same model on our side")
