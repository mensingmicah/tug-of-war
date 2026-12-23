extends GutTest
## Bases with several building slots, cannons that can be taken and fired by hand, and main base
## upgrades (issue #45). Stepped by hand on the open map.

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


func _kill(b: PadBuilding) -> void:
	b.take_damage(100000.0, &"explosives")


func _t(key: String) -> float:
	return float(Tuning.get_value(key))


# --- Slots --------------------------------------------------------------------------------------

func test_a_base_stands_until_its_last_building_falls() -> void:
	var pad: Pad = map.sites[&"pad_sw"]
	var first := _build(&"pad_sw", Side.ENEMY, PadBuilding.BARRACKS)
	var second := _build(&"pad_sw", Side.ENEMY, PadBuilding.SUPPLY)
	assert_gt(first.global_position.distance_to(second.global_position), 4.0)
	_kill(first)
	assert_eq(pad.side, Side.ENEMY)
	assert_eq(pad.free_slot_near(pad.global_position), 0, "the slot is free again")
	_kill(second)
	assert_eq(pad.side, Side.NEUTRAL)


func test_builds_on_the_slot_nearest_the_hero() -> void:
	var pad: Pad = map.sites[&"pad_sw"]
	pad.side = Side.PLAYER
	economy.add(Side.PLAYER, 1000.0)
	hero.global_position = pad.slot_position(2)
	var b := hands.build_here(PadBuilding.BARRACKS)
	assert_almost_eq(b.global_position.distance_to(pad.slot_position(2)), 0.0, 0.01)


func test_an_undefended_base_can_be_claimed_from_its_owner() -> void:
	var pad: Pad = map.sites[&"pad_sw"]
	pad.side = Side.ENEMY
	assert_true(pad.is_open_to(Side.PLAYER))
	assert_true(pad.advance_claim(Side.PLAYER, Pad.claim_time()))
	_build(&"pad_sw", Side.PLAYER, PadBuilding.BARRACKS)
	assert_false(pad.is_open_to(Side.ENEMY))


func test_supply_posts_and_supply_works_add_income() -> void:
	(map.sites[&"pad_sw"] as Pad).side = Side.PLAYER
	var before := economy.income_per_s(Side.PLAYER)
	_build(&"pad_sw", Side.PLAYER, PadBuilding.SUPPLY)
	assert_almost_eq(economy.income_per_s(Side.PLAYER) - before, _t("buildings.supply.income_per_s"), 0.01)
	before = economy.income_per_s(Side.PLAYER)
	assert_true(hands.base.buy(Base.WORKS, economy))
	assert_almost_eq(economy.income_per_s(Side.PLAYER) - before, _t("base_upgrades.works.income_per_s"), 0.01)
	assert_false(hands.base.buy(Base.WORKS, economy), "once per match")


# --- Cannons ------------------------------------------------------------------------------------

func test_killing_the_crew_silences_a_cannon_and_loses_the_base() -> void:
	var pad: Pad = map.sites[&"pad_sw"]
	var gun: Cannon = _build(&"pad_sw", Side.ENEMY, PadBuilding.CANNON)
	_kill(gun)
	assert_true(gun.is_silent())
	assert_eq(pad.side, Side.NEUTRAL)
	assert_eq(pad.cannons(), [gun] as Array[Cannon], "the gun itself stays")
	pad.advance_claim(Side.PLAYER, Pad.claim_time())
	assert_eq(gun.side, Side.PLAYER, "and goes to whoever claims the base")
	assert_false(gun.is_silent())


func test_a_stolen_cannon_shoots_its_old_base() -> void:
	var barracks := _build(&"pad_sw", Side.ENEMY, PadBuilding.BARRACKS)
	var gun: Cannon = _build(&"pad_sw", Side.ENEMY, PadBuilding.CANNON)
	hero.global_position = gun.global_position
	hands.press()
	hands.tick(5.0)
	assert_null(hero.mounted, "not while its crew lives")
	hands.release()
	_kill(gun)
	hands.press()
	hands.tick(_t("cannon.take_s") + 0.01)
	hands.release()
	assert_eq(hero.mounted, gun)
	assert_eq((map.sites[&"pad_sw"] as Pad).side, Side.ENEMY, "their barracks still holds the base")
	hero.aim_point = barracks.global_position
	var shot := hero.fire()
	assert_not_null(shot)
	shot.set_physics_process(false)
	assert_null(hero.fire(), "reloading")
	var before := barracks.health
	for i in 60:
		if is_instance_valid(shot) and not shot.is_queued_for_deletion():
			shot.step(0.05)
	assert_lt(barracks.health, before)


func test_a_gunner_stands_still_has_cover_and_can_leave() -> void:
	var gun: Cannon = _build(&"pad_sw", Side.PLAYER, PadBuilding.CANNON)
	hero.global_position = gun.global_position
	hands.press()
	hands.release()
	assert_eq(hero.mounted, gun)
	var at := hero.global_position
	hero.move_step(Vector2.RIGHT, 1.0)
	assert_eq(hero.global_position, at)
	var before := hero.health
	hero.take_damage(20.0, &"bullets")
	assert_almost_eq(before - hero.health, 20.0 * _t("cannon.cover_mult"), 0.01)
	hands.press()
	hands.release()
	assert_null(hero.mounted)
	hands.press()
	hero.take_damage(100000.0, &"bullets")
	assert_null(gun.gunner, "a dead gunner lets go")


func test_a_silent_cannon_gets_a_new_crew_in_time() -> void:
	_build(&"pad_sw", Side.ENEMY, PadBuilding.BARRACKS)
	var gun: Cannon = _build(&"pad_sw", Side.ENEMY, PadBuilding.CANNON)
	_kill(gun)
	gun.tick(_t("cannon.recrew_s") * 0.5)
	assert_true(gun.is_silent())
	gun.tick(_t("cannon.recrew_s"))
	assert_false(gun.is_silent())
	assert_eq(gun.side, Side.ENEMY)


func test_a_crewed_cannon_fires_at_enemies_in_range() -> void:
	var gun: Cannon = _build(&"pad_sw", Side.PLAYER, PadBuilding.CANNON)
	boss.global_position = gun.global_position + Vector3(0, 0, -12)
	gun.tick(0.1)
	assert_gt(gun.reload_left(), 0.0)


# --- Main base ----------------------------------------------------------------------------------

func test_walls_and_turrets_make_the_main_base_tougher() -> void:
	economy.add(Side.PLAYER, 1000.0)
	var base := hands.base
	var health := base.max_health
	assert_true(base.buy(Base.WALLS, economy))
	assert_almost_eq(base.health, health + _t("base_upgrades.walls.health_add"), 0.01)
	base.turrets()[0].free()
	assert_true(base.buy(Base.TURRETS, economy))
	assert_eq(base.turrets().size(), 2, "a lost turret comes back")
	assert_gt(base.turrets()[0].max_health, _t("turrets.health"))


func test_the_menu_fits_where_the_hero_stands() -> void:
	assert_eq(hands.menu().size(), 0)
	hero.global_position = hands.base.global_position
	assert_eq(hands.menu(), hands.base.offers())
	economy.add(Side.PLAYER, 1000.0)
	hands.pick(Base.WALLS)
	assert_does_not_have(hands.menu(), Base.WALLS)
	var pad: Pad = map.sites[&"pad_sw"]
	pad.side = Side.PLAYER
	hero.global_position = pad.global_position
	assert_eq(hands.menu(), HeroInteraction.build_options())
	for kind in hands.menu() + hands.base.offers():
		assert_ne(BuildMenu.entry_stats(kind)["about"], "")


# --- The enemy ----------------------------------------------------------------------------------

func test_the_sect_mixes_troops_money_and_defense() -> void:
	var pad: Pad = map.sites[&"pad_ne"]
	pad.side = Side.ENEMY
	assert_eq(ai.choose_building(pad), PadBuilding.BARRACKS)
	_build(&"pad_ne", Side.ENEMY, PadBuilding.BARRACKS)
	assert_eq(ai.choose_building(pad), PadBuilding.SUPPLY)
	_build(&"pad_ne", Side.ENEMY, PadBuilding.SUPPLY)
	assert_eq(ai.choose_building(pad), PadBuilding.CANNON)


func test_the_proctor_takes_a_loose_cannon() -> void:
	_build(&"pad_mid", Side.PLAYER, PadBuilding.BARRACKS)
	var gun: Cannon = _build(&"pad_mid", Side.PLAYER, PadBuilding.CANNON)
	_kill(gun)
	economy.try_spend(Side.ENEMY, economy.money(Side.ENEMY))
	boss.global_position = gun.global_position + Vector3(0, 0, -2)
	proctor.think()
	assert_eq(gun.side, Side.ENEMY)


func test_the_proctor_spends_spare_money_at_its_base() -> void:
	var base: Base = map.sites[&"enemy_base"]
	for pad in map.pads():
		pad.side = Side.PLAYER
	economy.add(Side.ENEMY, 2000.0)
	boss.global_position = base.global_position + Vector3(0, 0, 6)
	for i in 4:
		proctor.think()
	assert_true(base.has_armory)
	assert_eq(base.offers(), [Base.TANK] as Array[StringName], "too early for a tank")
