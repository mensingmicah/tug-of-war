extends GutTest
## The full pass's first step (issue #37): the Home Guard, pad upgrades, depots that pay double, the
## hero's strike and healing. Everything is stepped by hand.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var hero: Hero


func before_each() -> void:
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	map.map_path = "res://data/maps/open_field.json"
	add_child_autofree(map)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	for base in map.bases():
		base.guard.economy = economy
		base.guard.set_physics_process(false)
		for t in base.turrets():
			t.set_physics_process(false)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	hero.economy = economy
	add_child_autofree(hero)
	hero.set_physics_process(false)


func _t(path: String) -> float:
	return float(Tuning.get_value(path))


func _pad(id: StringName) -> Pad:
	return map.sites[id]


func _foe(at: Vector3) -> Unit:
	var u := Unit.new()
	u.setup(Unit.VEHICLE, Side.ENEMY)
	map.units_root().add_child(u)
	u.set_physics_process(false)
	u.global_position = at
	return u


# --- Comebacks ----------------------------------------------------------------------------------

func test_home_guard_trains_free_infantry_in_front_of_the_base() -> void:
	var guard: HomeGuard = map.sites[&"player_base"].guard
	var money := economy.money(Side.PLAYER)
	for i in guard.cap + 2:
		guard.tick(guard.train_time + 0.01)
	assert_eq(guard.ready_count(), guard.cap)
	assert_eq(economy.money(Side.PLAYER), money, "free")
	assert_false(guard.is_in_group(Damage.GROUP), "nothing to shoot")
	for u in guard.ready_units():
		assert_eq(u.side, Side.PLAYER)
		assert_lt(u.global_position.z, map.sites[&"player_base"].position.z, "in front of the base")
		assert_gt(map.terrain.distance(u.plane_position()), u.radius)


func test_home_guard_trains_faster_the_further_behind() -> void:
	var guard: HomeGuard = map.sites[&"player_base"].guard
	guard.tick(0.1)
	assert_eq(guard.train_rate, 1.0)
	_pad(&"pad_nw").side = Side.ENEMY
	_pad(&"pad_ne").side = Side.ENEMY
	assert_eq(economy.pads_behind(Side.PLAYER), 2)
	assert_eq(economy.pads_behind(Side.ENEMY), 0)
	guard.tick(0.1)
	assert_gt(guard.train_rate, 1.5)


func test_rally_at_the_base_calls_the_home_guard() -> void:
	var command := SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	command.base = map.sites[&"player_base"]
	add_child_autofree(command)
	command.set_physics_process(false)
	command.base.guard.tick(command.base.guard.train_time + 0.01)
	hero.position = Vector3(0, 0, -40)
	assert_eq(command.rally(), 0, "too far away")
	assert_eq(command.horn(), 1, "the horn reaches everyone")


# --- Spending -----------------------------------------------------------------------------------

func test_depots_pay_double() -> void:
	var before := economy.income_per_s(Side.PLAYER)
	_pad(&"depot_east").side = Side.PLAYER
	assert_almost_eq(economy.income_per_s(Side.PLAYER) - before, 2.0 * _t("economy.pad_income_per_s"), 0.001)


func test_holding_interact_upgrades_a_building_once() -> void:
	economy.tick(1000.0)
	var pad := _pad(&"pad_sw")
	pad.side = Side.PLAYER
	var b := pad.build(PadBuilding.BARRACKS, Side.PLAYER, economy)
	b.set_physics_process(false)
	var cap := b.cap
	var train := b.train_time
	var money := economy.money(Side.PLAYER)
	var hi := HeroInteraction.new()
	hi.player_controlled = false
	hi.hero = hero
	hi.economy = economy
	hi.pads = map.pads()
	add_child_autofree(hi)
	hi.set_physics_process(false)
	hero.position = pad.position
	assert_string_contains(hi.prompt(), "upgrade")
	hi.press()
	hi.tick(_t("pads.build_hold_s") + 0.01)
	hi.release()
	assert_eq(b.level, 2)
	assert_eq(b.cap, cap + int(_t("buildings.barracks.upgrade_cap")))
	assert_lt(b.train_time, train)
	assert_almost_eq(economy.money(Side.PLAYER), money - PadBuilding.upgrade_cost_of(PadBuilding.BARRACKS), 0.001)
	assert_true(b.has_node("GuardTurret"))
	assert_lt((b.get_node("GuardTurret") as Node3D).global_position.z, pad.position.z, "facing the enemy")
	assert_false(pad.upgrade(Side.PLAYER, economy), "one upgrade only")
	for i in b.cap:
		b.tick(b.train_time + 0.01)
	assert_true(b.is_capped())


func test_upgrade_needs_the_money_and_the_pad() -> void:
	var pad := _pad(&"pad_sw")
	pad.side = Side.PLAYER
	pad.build(PadBuilding.BARRACKS, Side.PLAYER, economy)
	economy.try_spend(Side.PLAYER, economy.money(Side.PLAYER))
	assert_false(pad.upgrade(Side.PLAYER, economy))
	assert_false(pad.can_upgrade(Side.ENEMY))
	assert_eq(pad.building.level, 1)


# --- Hero ---------------------------------------------------------------------------------------

func test_strike_warns_then_hits_only_enemies() -> void:
	hero.position = Vector3(0, 0, 10)
	var foe := _foe(Vector3(0, 0, -5))
	var money := economy.money(Side.PLAYER)
	var strike := hero.call_strike(foe.global_position)
	assert_not_null(strike)
	strike.set_physics_process(false)
	assert_almost_eq(economy.money(Side.PLAYER), money - _t("strike.cost"), 0.001)
	assert_null(hero.call_strike(foe.global_position), "cooling down")
	strike.tick(_t("strike.warning_s") - 0.05)
	assert_eq(foe.health, foe.max_health, "still a warning")
	strike.tick(0.1)
	strike.tick(3.0)
	assert_lt(foe.health, foe.max_health)
	assert_true(strike.is_queued_for_deletion())
	assert_eq(hero.health, hero.max_health)


func test_strike_is_clamped_to_range_and_needs_money() -> void:
	hero.position = Vector3.ZERO
	var strike := hero.call_strike(Vector3(0, 0, -500))
	assert_almost_eq(strike.position.z, -_t("strike.range"), 0.01)
	hero.tick(_t("strike.cooldown_s"))
	economy.try_spend(Side.PLAYER, economy.money(Side.PLAYER))
	assert_null(hero.call_strike(Vector3.ZERO), "broke")


func test_hero_heals_once_out_of_the_fight() -> void:
	hero.take_damage(100.0, &"bullets")
	var hurt := hero.health
	hero.tick(_t("hero.regen_delay_s") - 0.1)
	assert_eq(hero.health, hurt, "not yet")
	hero.tick(1.0)
	assert_gt(hero.health, hurt)
	for i in 60:
		hero.tick(1.0)
	assert_eq(hero.health, hero.max_health)
