extends GutTest
## The sect's commander (issue #14, D-031): claim, build, defend and push rules on set-up boards.
## Everything is stepped by hand; nothing runs on its own.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var hero: Hero
var ai: EnemyCommander
## The push rules are tested against fixed numbers, so tuning the game doesn't change the boards below.
var _tuned := {}


func before_each() -> void:
	_tuned = Tuning.data
	Tuning.data = _tuned.duplicate(true)
	Tuning.data.enemy_ai.push_min_power = 8.0
	Tuning.data.enemy_ai.push_advantage = 1.1
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	add_child_autofree(hero)
	hero.set_physics_process(false)
	_put_hero(Vector3(0, 0, 60))  # behind the player base, away from everything
	ai = EnemyCommander.new()
	ai.side = Side.ENEMY
	ai.economy = economy
	ai.graph = map.graph
	ai.sites = map.sites
	ai.units_root = map.units_root()
	add_child_autofree(ai)
	ai.set_physics_process(false)


func after_each() -> void:
	Tuning.data = _tuned


func _put_hero(at: Vector3) -> void:
	hero.position = at


func _pad(id: StringName) -> Pad:
	return map.sites[id]


## Builds `kind` on pad `id` for `side` and trains `count` units there, all by hand.
func _build(id: StringName, kind: StringName, side: int, count: int) -> PadBuilding:
	var pad := _pad(id)
	pad.side = side
	economy.tick(1000.0)
	var b := pad.build(kind, side, economy)
	assert_not_null(b, "built %s on %s" % [kind, id])
	b.set_physics_process(false)
	for i in count:
		b.tick(b.train_time + 0.001)
	for u in b.ready_units():
		u.set_physics_process(false)
	return b


func _units(side: int) -> Array[Unit]:
	return ai.units_of(side)


## True when the last place `u` is headed is site `id`. Units stop a little to one side of it.
func _ends_at(u: Unit, id: StringName) -> bool:
	if u.path.is_empty():
		return false
	var last: Vector2 = u.path[-1] if u.stops.is_empty() else u.stops[-1]
	return last.distance_to(map.graph.position_of(id)) <= float(Tuning.get_value("unit_ai.side_spread")) + 0.01


# --- Static rules -------------------------------------------------------------------------------

func test_push_needs_minimum_power_and_an_advantage() -> void:
	var min_power: float = Tuning.get_value("enemy_ai.push_min_power")
	var adv: float = Tuning.get_value("enemy_ai.push_advantage")
	var capped_adv: float = Tuning.get_value("enemy_ai.capped_push_advantage")
	assert_false(EnemyCommander.wants_push(min_power - 1.0, 0.0, false), "too small to push")
	assert_true(EnemyCommander.wants_push(min_power, 0.0, false), "unopposed push")
	assert_false(EnemyCommander.wants_push(10.0, 10.0 / adv + 1.0, false), "not enough advantage")
	assert_true(EnemyCommander.wants_push(10.0, 10.0 / adv, false), "enough advantage")
	assert_true(EnemyCommander.wants_push(10.0, 10.0 / capped_adv, true), "capped: settles for less")


func test_builds_barracks_then_a_motor_pool_by_ratio() -> void:
	var ratio: int = Tuning.get_value("enemy_ai.barracks_per_motor_pool")
	assert_eq(EnemyCommander.next_building(0, 0), PadBuilding.BARRACKS)
	assert_eq(EnemyCommander.next_building(ratio - 1, 0), PadBuilding.BARRACKS)
	assert_eq(EnemyCommander.next_building(ratio, 0), PadBuilding.MOTOR_POOL)
	assert_eq(EnemyCommander.next_building(ratio, 1), PadBuilding.BARRACKS)


# --- Rule 1: claim ------------------------------------------------------------------------------

func test_claims_its_own_side_first_and_never_past_the_middle() -> void:
	var first := ai.claim_target()
	assert_true(first.node_id in [&"pad_nw", &"pad_ne"], "starts next to its base, got %s" % first.node_id)
	_pad(&"pad_nw").side = Side.ENEMY
	_pad(&"pad_ne").side = Side.ENEMY
	assert_eq(ai.claim_target().node_id, &"depot_west", "then the depot on its half")
	_pad(&"depot_west").side = Side.ENEMY
	assert_eq(ai.claim_target().node_id, &"pad_mid", "then the middle")
	_pad(&"pad_mid").side = Side.ENEMY
	assert_null(ai.claim_target(), "never the player's half")


func test_claims_a_pad_after_the_delay_and_claim_time() -> void:
	ai.think()
	var pad := ai.claiming
	assert_not_null(pad)
	var wait: float = Tuning.get_value("enemy_ai.claim_delay_s")
	ai.tick(wait - 0.1)
	ai.tick(Pad.claim_time())
	assert_eq(pad.side, Side.NEUTRAL, "still walking there")
	ai.tick(0.2)
	ai.tick(Pad.claim_time())
	assert_eq(pad.side, Side.ENEMY)
	assert_ne(ai.claiming, pad, "moves on to the next pad")


func test_hero_on_the_pad_stops_the_claim() -> void:
	ai.think()
	var pad := ai.claiming
	_put_hero(pad.global_position)
	for i in 40:
		ai.tick(0.5)
	assert_eq(pad.side, Side.NEUTRAL, "contested pad stays neutral")
	_put_hero(Vector3(0, 0, 60))
	for i in 40:
		ai.tick(0.5)
	assert_eq(pad.side, Side.ENEMY, "claimed once the hero leaves")


# --- Rule 2: build ------------------------------------------------------------------------------

func test_builds_on_an_owned_pad_when_it_can_afford_it() -> void:
	var pad := _pad(&"pad_nw")
	pad.side = Side.ENEMY
	ai.tick(0.1)
	assert_null(pad.building, "waits the build delay")
	ai.tick(float(Tuning.get_value("enemy_ai.build_delay_s")))
	assert_not_null(pad.building)
	assert_eq(pad.building.kind, PadBuilding.BARRACKS)
	assert_eq(pad.building.side, Side.ENEMY)
	assert_almost_eq(economy.money(Side.ENEMY),
		float(Tuning.get_value("economy.start_money")) - PadBuilding.cost_of(PadBuilding.BARRACKS), 0.01)


func test_waits_for_money_to_build() -> void:
	var pad := _pad(&"pad_nw")
	pad.side = Side.ENEMY
	economy.try_spend(Side.ENEMY, economy.money(Side.ENEMY))
	ai.tick(10.0)
	assert_null(pad.building, "broke: nothing built")
	economy.tick(1000.0)
	ai.tick(0.1)
	assert_not_null(pad.building, "built once it can pay")


# --- Rule 4: push -------------------------------------------------------------------------------

func test_pushes_the_nearest_player_pad_building_when_strong_enough() -> void:
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY, 1)  # power 5 + 3 = 8 vs hero 4
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 0)
	assert_eq(ai.push_target(), &"pad_sw")
	assert_eq(ai.push(), 6)
	for u in _units(Side.ENEMY):
		assert_eq(u.state, Unit.State.CHARGING)
		assert_true(_ends_at(u, &"pad_sw"), "marches on the player's pad")


func test_pushes_the_base_when_the_player_has_no_pad_buildings() -> void:
	_pad(&"pad_sw").side = Side.PLAYER  # claimed but empty: nothing to break
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY, 1)
	assert_eq(ai.push_target(), &"player_base")
	ai.push()
	for u in _units(Side.ENEMY):
		assert_true(_ends_at(u, &"player_base"))


func test_holds_while_the_player_army_is_stronger() -> void:
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY, 1)  # 8
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 5)  # 5 + hero 4 = 9
	assert_eq(ai.push(), 0)
	for u in _units(Side.ENEMY):
		assert_eq(u.state, Unit.State.IDLE, "waits at its building")


func test_capped_buildings_push_at_a_smaller_edge() -> void:
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY, 3)  # 14, all capped
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 5)
	_build(&"pad_se", PadBuilding.BARRACKS, Side.PLAYER, 5)  # 10 + hero 4 = 14
	var mid := _build(&"pad_mid", PadBuilding.BARRACKS, Side.ENEMY, 0)
	assert_false(ai.all_capped(), "the empty barracks is still training")
	assert_eq(ai.push(), 0, "even fight, still producing: hold")
	mid.queue_free()
	_pad(&"pad_mid").building = null
	assert_true(ai.all_capped())
	assert_eq(ai.push(), 8, "even fight, capped: go")


func test_sent_units_that_arrived_join_the_next_push() -> void:
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY, 1)
	ai.push()
	for u in _units(Side.ENEMY):
		u.stops.clear()
		u.path_index = u.path.size()  # arrived
	assert_eq(ai.free_units().size(), 6)
	_build(&"pad_se", PadBuilding.BARRACKS, Side.PLAYER, 0)
	assert_eq(ai.push(), 6)
	for u in _units(Side.ENEMY):
		assert_true(_ends_at(u, &"pad_se"))


# --- Rule 3: defend -----------------------------------------------------------------------------

func test_scrambles_defense_when_the_hero_attacks_a_pad() -> void:
	_build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY, 0)
	_build(&"pad_ne", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_build(&"pad_mid", PadBuilding.BARRACKS, Side.ENEMY, 5)
	_put_hero(_pad(&"pad_nw").global_position + Vector3(0, 0, 6))
	var list := ai.threats()
	assert_eq(list.size(), 1)
	assert_eq(list[0]["site"], &"pad_nw")
	assert_eq(list[0]["power"], EnemyCommander.power_of(&"hero"))
	ai.think()
	var need: float = EnemyCommander.power_of(&"hero") * float(Tuning.get_value("enemy_ai.defend_ratio"))
	var sent := _units(Side.ENEMY).filter(func(u): return u.state == Unit.State.CHARGING)
	assert_eq(sent.size(), ceili(need), "sends just enough infantry, nearest first")
	assert_eq(sent.filter(func(u): return u.home == _pad(&"pad_mid").building).size(), 5, "the middle pad is nearer")
	for u in sent:
		assert_true(_ends_at(u, &"pad_nw"), "toward the threatened pad")


func test_no_threat_near_empty_pads() -> void:
	_pad(&"pad_nw").side = Side.ENEMY
	_put_hero(_pad(&"pad_nw").global_position)
	assert_true(ai.threats().is_empty(), "nothing to defend on an empty pad")


func test_hero_near_the_base_is_a_threat() -> void:
	_put_hero(map.sites[&"enemy_base"].global_position + Vector3(0, 0, 10))
	var list := ai.threats()
	assert_eq(list.size(), 1)
	assert_eq(list[0]["site"], &"enemy_base")
