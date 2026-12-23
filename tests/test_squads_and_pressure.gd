extends GutTest
## What the first playtest asked for (issue #37): squads you can send somewhere, troops that guard
## their ground, less snowball, a hunted hero, and building without waiting. Stepped by hand on the
## open map.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")
const STEP := 1.0 / 30.0

var map: GameMap
var economy: Economy
var hero: Hero
var ai: EnemyCommander


func before_each() -> void:
	seed(7)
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
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	hero.economy = economy
	hero.position = Vector3(50, 0, 60)
	add_child_autofree(hero)
	hero.set_physics_process(false)
	ai = EnemyCommander.new()
	ai.economy = economy
	ai.graph = map.graph
	ai.sites = map.sites
	ai.units_root = map.units_root()
	add_child_autofree(ai)
	ai.set_physics_process(false)


func _t(key: String) -> float:
	return float(Tuning.get_value(key))


func _unit(at: Vector2, side: int, kind: StringName = Unit.INFANTRY) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	map.units_root().add_child(u)
	u.set_physics_process(false)
	u.global_position = LaneGraph.to_world(at)
	return u


func _build(id: StringName, side: int, kind: StringName = PadBuilding.BARRACKS) -> PadBuilding:
	var pad: Pad = map.sites[id]
	pad.side = side
	economy.add(side, 1000.0)
	var b := pad.build(kind, side, economy)
	b.set_physics_process(false)
	for t in b.find_children("*", "Turret", false, false):
		t.set_physics_process(false)
	return b


func _train(b: PadBuilding, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		var u := b.tick(STEP)
		if u != null:
			u.set_physics_process(false)


func _walk(units: Array, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		UnitSpacing.invalidate()
		for u in units:
			u.tick(STEP)


# --- Guarding -----------------------------------------------------------------------------------

func test_waiting_troops_go_for_an_enemy_near_their_post_and_return() -> void:
	var post := Vector2(0, 44)
	var guard := _unit(post, Side.PLAYER)
	var foe := _unit(post + Vector2(0, -20), Side.ENEMY)
	_walk([guard], 2.0)
	assert_lt(guard.plane_position().distance_to(foe.plane_position()), 19.0, "walks toward the attacker")
	foe.take_damage(10000.0, &"bullets")
	_walk([guard], 6.0)
	assert_lt(guard.plane_position().distance_to(post), 1.5, "then goes back to its post")


func test_waiting_troops_ignore_a_far_enemy() -> void:
	var guard := _unit(Vector2(0, 44), Side.PLAYER)
	_unit(Vector2(0, 44 - _t("unit_ai.guard_radius") - 6.0), Side.ENEMY)
	_walk([guard], 2.0)
	assert_lt(guard.plane_position().distance_to(Vector2(0, 44)), 0.5)


# --- Squads -------------------------------------------------------------------------------------

func test_a_new_building_musters_its_first_squad_quickly() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	b.muster()
	_train(b, _t("muster_gap_s") * 3.0 + 0.2)
	assert_eq(b.squad().size(), int(_t("buildings.barracks.first_squad")))


func test_a_squad_goes_where_it_is_sent_and_recruits_follow() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	b.muster()
	_train(b, 2.0)
	var to := LaneGraph.to_plane(map.sites[&"pad_se"].global_position)
	assert_eq(b.deploy_to(to), 3)
	_train(b, _t("buildings.barracks.train_s") + 0.1)
	assert_eq(b.squad().size(), 4)
	assert_eq(b.ready_count(), 0, "the recruit left for the spot too")
	_walk(b.squad(), 20.0)
	for u in b.squad():
		assert_lt(u.plane_position().distance_to(to), 9.0)
	b.recall()
	_train(b, _t("buildings.barracks.train_s") + 0.1)
	assert_eq(b.ready_count(), 1, "after a recall, recruits wait at home")


func test_a_squad_stops_growing_at_its_limit() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	b.deploy_to(Vector2(0, 30))
	_train(b, _t("buildings.barracks.train_s") * 20.0)
	assert_eq(b.squad().size(), roundi(b.cap * _t("squads.living_mult")))
	assert_true(b.is_army_full())


func test_orders_pick_squads_and_snap_to_pads() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	_build(&"pad_se", Side.PLAYER, PadBuilding.GUN_TOWER)
	var orders := SquadOrders.new()
	orders.pads = map.pads()
	orders.base = map.sites[&"player_base"]
	add_child_autofree(orders)
	assert_eq(orders.squads(), [orders.base.guard, b] as Array[PadBuilding], "a gun tower has no squad")
	assert_eq(orders.order_to(Vector2.ZERO), -1, "nothing selected")
	orders.select(b)
	var pad := LaneGraph.to_plane(map.sites[&"pad_se"].global_position)
	orders.order_to(pad + Vector2(2, 1))
	assert_eq(b.deploy_point(), pad)
	orders.recall()
	assert_false(b.is_deployed())
	orders.cycle()
	assert_null(orders.selected, "after the last squad comes none")


func test_gun_tower_has_two_guns_and_trains_nobody() -> void:
	var b := _build(&"pad_sw", Side.PLAYER, PadBuilding.GUN_TOWER)
	assert_eq(b.find_children("*", "Turret", false, false).size(), 2)
	_train(b, 30.0)
	assert_eq(b.squad().size(), 0)


# --- Snowball -----------------------------------------------------------------------------------

func test_losing_a_building_pays_part_of_its_price_back() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	var before := economy.money(Side.PLAYER)
	b.take_damage(100000.0, &"explosives")
	assert_almost_eq(economy.money(Side.PLAYER) - before, PadBuilding.cost_of(PadBuilding.BARRACKS) * _t("economy.loss_refund"), 0.01)


func test_pads_past_the_limit_pay_less() -> void:
	var gains: Array[float] = []
	var last := economy.income_per_s(Side.PLAYER)
	for id in [&"pad_sw", &"pad_se", &"pad_mid", &"pad_nw"]:
		map.sites[id].side = Side.PLAYER
		gains.append(economy.income_per_s(Side.PLAYER) - last)
		last = economy.income_per_s(Side.PLAYER)
	assert_almost_eq(gains[0], _t("economy.pad_income_per_s"), 0.01)
	assert_almost_eq(gains[3], _t("economy.pad_income_per_s") * _t("economy.extra_pad_pay"), 0.01)


# --- The hero -----------------------------------------------------------------------------------

func test_the_hero_is_paid_for_its_own_kills_only() -> void:
	var foe := _unit(Vector2(0, 0), Side.ENEMY)
	var before := economy.money(Side.PLAYER)
	hero.credit_hit(foe, false)
	assert_eq(economy.money(Side.PLAYER), before)
	hero.credit_hit(foe, true)
	assert_almost_eq(economy.money(Side.PLAYER) - before, _t("bounties.infantry"), 0.01)


func test_standing_on_a_pad_claims_it_and_a_number_builds() -> void:
	var it := HeroInteraction.new()
	it.player_controlled = false
	it.auto_claim = true
	it.hero = hero
	it.economy = economy
	it.pads = map.pads()
	add_child_autofree(it)
	it.set_physics_process(false)
	var pad: Pad = map.sites[&"pad_sw"]
	hero.global_position = pad.global_position
	it.tick(0.01)
	it.tick(Pad.claim_time())
	assert_eq(pad.side, Side.PLAYER)
	assert_true(it.can_build_here())
	assert_not_null(it.build_here(PadBuilding.BARRACKS))
	assert_null(it.build_here(PadBuilding.BARRACKS), "one building per pad")


func test_shots_lead_a_moving_hero_but_not_troops() -> void:
	hero.global_position = Vector3(10, 0, 0)
	hero.velocity = Vector3(0, 0, 8)
	assert_gt(Damage.aim_at(hero, Vector3.ZERO, 20.0).z, 0.5)
	var u := _unit(Vector2(10, 0), Side.PLAYER)
	assert_eq(Damage.aim_at(u, Vector3.ZERO, 20.0), u.global_position)


func test_the_sect_hunts_the_hero_and_keeps_following() -> void:
	var squad: Array[Unit] = []
	for i in 4:
		squad.append(_unit(Vector2(i * 2, -30), Side.ENEMY))
	assert_eq(ai.hunt(), 0, "hunting is off without a difficulty")
	ai.hunt_interval_s = 20.0
	ai.hunt_size = 3
	assert_eq(ai.hunt(), 3)
	assert_eq(ai.hunt(), 0, "not again before the interval")
	var sent := squad.filter(func(u: Unit) -> bool: return u.state == Unit.State.CHARGING)
	assert_eq(sent.size(), 3)
	var from: float = sent[0].plane_position().distance_to(LaneGraph.to_plane(hero.global_position))
	_walk(sent, 3.0)
	assert_lt(sent[0].plane_position().distance_to(LaneGraph.to_plane(hero.global_position)), from - 5.0)


func test_the_sect_needs_a_moment_on_a_pad_and_builds_before_moving_on() -> void:
	var boss: Hero = HERO_SCENE.instantiate()
	boss.side = Side.ENEMY
	boss.economy = economy
	add_child_autofree(boss)
	boss.set_physics_process(false)
	var proctor := Proctor.new()
	proctor.setup(boss, ai)
	add_child_autofree(proctor)
	proctor.set_physics_process(false)
	var pad: Pad = map.sites[&"pad_ne"]
	pad.side = Side.ENEMY
	boss.global_position = pad.global_position
	ai.claiming = map.sites[&"pad_nw"]
	proctor.think()
	assert_eq(proctor.errand, &"build")
	ai.tick(Proctor.cfg("build_s") * 0.5)
	assert_null(pad.building)
	ai.tick(Proctor.cfg("build_s"))
	assert_not_null(pad.building)
	proctor.think()
	assert_eq(proctor.errand, &"claim")


func test_front_bar_is_even_at_the_start_and_follows_the_match() -> void:
	assert_almost_eq(FrontBar.share(0, 0, 0, 0), 0.5, 0.001)
	assert_gt(FrontBar.share(4, 3, 20, 10), 0.5)
	assert_lt(FrontBar.share(1, 5, 5, 20), 0.35)


func test_build_cards_stay_hidden_until_the_hero_is_on_a_pad() -> void:
	var menu := BuildMenu.new()
	add_child_autofree(menu)
	assert_false(menu.visible)


# --- The front ----------------------------------------------------------------------------------

func _orders() -> SquadOrders:
	var orders := SquadOrders.new()
	orders.pads = map.pads()
	orders.base = map.sites[&"player_base"]
	orders.enemy_base = map.sites[&"enemy_base"]
	add_child_autofree(orders)
	orders.set_process(false)
	return orders


func test_new_troops_gather_at_the_front_and_move_up_with_it() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	var orders := _orders()
	orders.update_front()
	b.muster()
	_train(b, 2.0)
	assert_eq(b.ready_count(), 0, "nobody waits at the building")
	_walk(b.squad(), 6.0)
	_build(&"pad_nw", Side.PLAYER)
	orders.update_front()
	var goal := LaneGraph.to_plane(map.sites[&"pad_nw"].global_position)
	_walk(b.squad(), 20.0)
	for u in b.squad():
		assert_lt(u.plane_position().distance_to(goal), 20.0)


func test_sending_everyone_overrides_the_front_until_cancelled() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	var orders := _orders()
	orders.base.guard.muster()
	_train(orders.base.guard, 2.0)
	b.muster()
	_train(b, 2.0)
	var command := SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.orders = orders
	add_child_autofree(command)
	command.set_physics_process(false)
	assert_eq(command.send(Vector2(0, 10)), 6, "nobody follows, so every squad goes")
	assert_ne(b.deploy_point(), orders.base.guard.deploy_point(), "side by side, not in a heap")
	var spot := b.deploy_point()
	orders.update_front()
	assert_eq(b.deploy_point(), spot)
	assert_eq(command.horn(), 6, "the horn calls troops that are out in the field too")
	orders.recall()
	orders.update_front()
	assert_ne(b.deploy_point(), spot)


func test_tips_come_one_at_a_time_and_stop_when_done() -> void:
	var before := Coach.done
	Coach.done = {}
	var coach := Coach.new()
	add_child_autofree(coach)
	var first := Coach.current()
	coach.finish(&"claim")
	assert_ne(Coach.current(), first)
	for step in Coach.STEPS:
		coach.finish(step[0])
	assert_false(coach.visible)
	Coach.done = before


func test_calling_everyone_brings_back_troops_already_sent() -> void:
	var b := _build(&"pad_sw", Side.PLAYER)
	var orders := _orders()
	b.muster()
	_train(b, 2.0)
	var command := SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.orders = orders
	add_child_autofree(command)
	command.set_physics_process(false)
	orders.select(b)
	orders.order_to(Vector2(-20, -10))
	assert_eq(command.horn(), 3)
	assert_null(orders.selected, "so the next right click moves the troops just called")
