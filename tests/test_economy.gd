extends GutTest
## Pad economy, claiming, building, pad reset, the Armory and base turrets (issue #10).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var map: GameMap
var economy: Economy
var hero: Hero
var interaction: HeroInteraction


func before_each() -> void:
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	add_child_autofree(hero)
	hero.set_physics_process(false)
	interaction = HeroInteraction.new()
	interaction.player_controlled = false
	interaction.hero = hero
	interaction.economy = economy
	interaction.pads = map.pads()
	interaction.base = map.sites[&"player_base"]
	add_child_autofree(interaction)
	interaction.set_physics_process(false)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)


func _t(path: String) -> float:
	return float(Tuning.get_value(path))


func _pad(id: StringName) -> Pad:
	return map.sites[id]


func _stand_on(id: StringName) -> void:
	hero.position = map.sites[id].position


func _claim(id: StringName) -> void:
	_stand_on(id)
	interaction.press()
	interaction.release()
	interaction.tick(Pad.claim_time() + 0.01)


func _hold_build() -> PadBuilding:
	interaction.press()
	interaction.tick(_t("pads.build_hold_s") + 0.01)
	interaction.release()
	return _pad_under_hero().building


func _pad_under_hero() -> Pad:
	return interaction.pad_here()


# --- Income (D-020) -----------------------------------------------------------------------------

func test_starting_money_and_base_trickle() -> void:
	assert_eq(economy.money(Side.PLAYER), _t("economy.start_money"))
	assert_eq(economy.income_per_s(Side.PLAYER), _t("economy.base_trickle_per_s"), "no pads: trickle only")
	economy.tick(10.0)
	assert_almost_eq(economy.money(Side.PLAYER), _t("economy.start_money") + 10.0 * _t("economy.base_trickle_per_s"), 0.001)


func test_each_owned_pad_adds_income_for_its_owner_only() -> void:
	_pad(&"pad_sw").side = Side.PLAYER
	_pad(&"pad_se").side = Side.PLAYER
	_pad(&"pad_nw").side = Side.ENEMY
	var trickle := _t("economy.base_trickle_per_s")
	var per_pad := _t("economy.pad_income_per_s")
	assert_almost_eq(economy.income_per_s(Side.PLAYER), trickle + 2.0 * per_pad, 0.001)
	assert_almost_eq(economy.income_per_s(Side.ENEMY), trickle + per_pad + _t("economy.comeback_per_pad_s"), 0.001,
		"one pad behind: a little extra")
	assert_eq(economy.income_per_s(Side.NEUTRAL), 0.0, "neutral earns nothing")
	economy.tick(5.0)
	assert_almost_eq(economy.money(Side.PLAYER), _t("economy.start_money") + 5.0 * (trickle + 2.0 * per_pad), 0.001)


func test_try_spend_refuses_what_a_side_cannot_afford() -> void:
	var start := economy.money(Side.PLAYER)
	assert_false(economy.try_spend(Side.PLAYER, start + 1.0))
	assert_eq(economy.money(Side.PLAYER), start, "nothing spent on a refusal")
	assert_true(economy.try_spend(Side.PLAYER, start))
	assert_eq(economy.money(Side.PLAYER), 0.0)


# --- Claiming (D-028) ---------------------------------------------------------------------------

func test_hero_claims_a_neutral_pad_by_staying_on_it() -> void:
	_stand_on(&"pad_sw")
	interaction.press()
	interaction.release()
	interaction.tick(Pad.claim_time() * 0.5)
	assert_eq(_pad(&"pad_sw").side, Side.NEUTRAL, "not claimed halfway")
	interaction.tick(Pad.claim_time() * 0.5 + 0.01)
	assert_eq(_pad(&"pad_sw").side, Side.PLAYER)
	assert_null(interaction.claiming())


func test_leaving_the_pad_cancels_the_claim() -> void:
	_stand_on(&"pad_sw")
	interaction.press()
	interaction.release()
	interaction.tick(Pad.claim_time() * 0.8)
	hero.position = Vector3(0, 0, 40)
	interaction.tick(0.1)
	assert_eq(_pad(&"pad_sw").claim_progress, 0.0)
	_stand_on(&"pad_sw")
	interaction.tick(Pad.claim_time())
	assert_eq(_pad(&"pad_sw").side, Side.NEUTRAL, "returning does not resume without pressing Interact")


func test_claim_costs_nothing() -> void:
	_claim(&"pad_mid")
	assert_eq(_pad(&"pad_mid").side, Side.PLAYER)
	assert_eq(economy.money(Side.PLAYER), _t("economy.start_money"))


# --- Building (D-025) ---------------------------------------------------------------------------

func test_hold_interact_builds_the_highlighted_building_and_charges_its_cost() -> void:
	_claim(&"pad_sw")
	var b := _hold_build()
	assert_not_null(b)
	assert_eq(b.kind, PadBuilding.BARRACKS, "Barracks is highlighted first")
	assert_eq(b.side, Side.PLAYER)
	assert_almost_eq(economy.money(Side.PLAYER), _t("economy.start_money") - PadBuilding.cost_of(&"barracks"), 0.001)
	assert_eq(_pad(&"pad_sw").buildings.count(null), _pad(&"pad_sw").slots.size() - 1, "one slot used")


func test_tap_interact_cycles_the_build_list() -> void:
	_claim(&"pad_sw")
	interaction.press()
	interaction.tick(0.05)
	interaction.release()
	assert_eq(interaction.selected_kind(), PadBuilding.MOTOR_POOL)
	assert_null(_pad(&"pad_sw").building, "a tap does not build")
	economy.tick(100.0)
	var b := _hold_build()
	assert_eq(b.kind, PadBuilding.MOTOR_POOL)


func test_cannot_build_without_the_money() -> void:
	_claim(&"pad_sw")
	economy.try_spend(Side.PLAYER, economy.money(Side.PLAYER) - 1.0)
	assert_null(_hold_build())
	assert_almost_eq(economy.money(Side.PLAYER), 1.0, 0.001, "nothing spent")


func test_cannot_build_on_a_pad_you_do_not_own() -> void:
	_pad(&"pad_nw").side = Side.ENEMY
	assert_null(_pad(&"pad_nw").build(&"barracks", Side.PLAYER, economy))
	assert_null(_pad(&"pad_mid").build(&"barracks", Side.PLAYER, economy), "neutral pad must be claimed first")
	assert_eq(economy.money(Side.PLAYER), _t("economy.start_money"))


# --- Losing pads (D-025, D-028) -----------------------------------------------------------------

func test_destroying_a_building_resets_the_pad_to_neutral() -> void:
	var pad := _pad(&"pad_nw")
	pad.side = Side.ENEMY
	var b := pad.build(&"barracks", Side.ENEMY, economy)
	assert_true(b.is_in_group(Damage.GROUP), "pad buildings can be shot")
	var mult := Damage.multiplier(&"explosives", b.unit_class)
	b.take_damage(b.max_health / mult * 0.5, &"explosives")
	assert_eq(pad.side, Side.ENEMY, "still enemy at half health")
	b.take_damage(b.max_health / mult, &"explosives")
	assert_eq(pad.side, Side.NEUTRAL)
	assert_null(pad.building)
	assert_eq(economy.income_per_s(Side.ENEMY), _t("economy.base_trickle_per_s"), "enemy lost the pad's income")


func test_a_neutralized_pad_can_be_claimed_and_rebuilt() -> void:
	var pad := _pad(&"pad_mid")
	pad.side = Side.ENEMY
	var b := pad.build(&"barracks", Side.ENEMY, economy)
	b.take_damage(1.0e6, &"explosives")
	_claim(&"pad_mid")
	assert_eq(pad.side, Side.PLAYER)
	assert_not_null(_hold_build())


func test_pad_flipped_another_way_loses_its_building() -> void:
	var pad := _pad(&"pad_se")
	pad.side = Side.PLAYER
	var b := pad.build(&"barracks", Side.PLAYER, economy)
	pad.side = Side.NEUTRAL
	assert_null(pad.building)
	assert_true(b.is_queued_for_deletion())


func test_hero_shots_damage_enemy_buildings_not_own() -> void:
	var enemy_pad := _pad(&"pad_nw")
	enemy_pad.side = Side.ENEMY
	var enemy_b := enemy_pad.build(&"barracks", Side.ENEMY, economy)
	var own_pad := _pad(&"pad_sw")
	own_pad.side = Side.PLAYER
	var own_b := own_pad.build(&"barracks", Side.PLAYER, economy)
	assert_eq(Damage.enemies_near(get_tree(), Side.PLAYER, enemy_b.global_position, 0.5), [enemy_b] as Array[Node3D])
	assert_true(Damage.enemies_near(get_tree(), Side.PLAYER, own_b.global_position, 0.5).is_empty())
	assert_not_null(own_b)


# --- Armory (D-029) -----------------------------------------------------------------------------

func test_armory_unlocks_the_launcher_for_its_cost() -> void:
	var base: Base = map.sites[&"player_base"]
	base.armory_unlocked.connect(hero.loadout.unlock.bind(WeaponLoadout.LAUNCHER))
	economy.tick(100.0)
	var before := economy.money(Side.PLAYER)
	hero.position = base.position + Vector3(0, 0, 5)
	assert_string_contains(interaction.prompt(), "Armory")
	interaction.press()
	interaction.release()
	assert_true(base.has_armory)
	assert_true(hero.loadout.is_unlocked(WeaponLoadout.LAUNCHER))
	assert_almost_eq(economy.money(Side.PLAYER), before - Base.armory_cost(), 0.001)
	assert_false(base.buy_armory(economy), "bought once per match")
	assert_almost_eq(economy.money(Side.PLAYER), before - Base.armory_cost(), 0.001)


func test_armory_needs_the_money() -> void:
	var base: Base = map.sites[&"player_base"]
	economy.try_spend(Side.PLAYER, economy.money(Side.PLAYER))
	assert_false(base.buy_armory(economy))
	assert_false(base.has_armory)


func test_armory_is_out_of_reach_away_from_base() -> void:
	hero.position = Vector3(0, 0, 0)
	economy.tick(100.0)
	_pad(&"pad_mid").side = Side.PLAYER
	interaction.press()
	interaction.release()
	assert_false((map.sites[&"player_base"] as Base).has_armory)


# --- Turrets ------------------------------------------------------------------------------------

func test_each_base_has_its_turrets_facing_the_center() -> void:
	for base in map.bases():
		var turrets := base.turrets()
		assert_eq(turrets.size(), int(Tuning.get_value("turrets.per_base")))
		for t in turrets:
			assert_eq(t.side, base.side)
			assert_true(t.is_in_group(Damage.GROUP), "turrets can be destroyed")
			assert_lt(absf(t.global_position.z), absf(base.position.z), "turret sits toward the map center")


func test_turret_fires_at_an_enemy_in_range_only() -> void:
	var base: Base = map.sites[&"enemy_base"]
	var t := base.turrets()[0]
	var holder := Node3D.new()
	add_child_autofree(holder)
	t.projectile_parent = holder
	hero.position = t.global_position + Vector3(0, 0, _t("turrets.range") + 5.0)
	assert_null(t.tick(0.1), "hero out of range")
	hero.position = t.global_position + Vector3(0, 0, _t("turrets.range") - 2.0)
	var shot := t.tick(0.1)
	assert_not_null(shot)
	assert_eq(shot.side, Side.ENEMY)
	assert_null(t.tick(0.01), "waits its fire interval")


# --- Main scene ---------------------------------------------------------------------------------

func test_main_scene_wires_economy_interaction_and_armory() -> void:
	var main: Node3D = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	var e: Economy = main.get_node("Economy")
	var hi: HeroInteraction = main.get_node("HeroInteraction")
	assert_eq(e.pads.size(), main.get_node("TestMap").pads().size())
	assert_eq(hi.pads.size(), e.pads.size())
	assert_eq(hi.base.side, Side.PLAYER)
	var h: Hero = main.get_node("Hero")
	assert_false(h.loadout.is_unlocked(WeaponLoadout.LAUNCHER))
	e.tick(100.0)
	assert_true(hi.base.buy_armory(e))
	assert_true(h.loadout.is_unlocked(WeaponLoadout.LAUNCHER))
	assert_string_contains(HeroHud.money_text(e, Side.PLAYER), "Money $")
