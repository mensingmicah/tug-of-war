extends GutTest
## The sect's field commander (Proctor) and the commander's wider rules: guarded targets, flanks,
## raids, routes and falling back (issue #37). Everything is stepped by hand.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var player: Hero
var boss: Hero
var ai: EnemyCommander
var proctor: Proctor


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
	player = _hero(Side.PLAYER, Vector3(50, 0, 60))
	boss = _hero(Side.ENEMY, Vector3(0, 0, -42))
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
	h.spawn_point = at
	h.projectile_parent = map.units_root()
	add_child_autofree(h)
	h.set_physics_process(false)
	return h


func _pad(id: StringName) -> Pad:
	return map.sites[id]


func _built(id: StringName, side: int) -> PadBuilding:
	_pad(id).side = side
	economy.tick(1000.0)
	var b := _pad(id).build(PadBuilding.BARRACKS, side, economy)
	b.set_physics_process(false)
	return b


func _squad(at: Vector2, side: int, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in count:
		var u := Unit.new()
		u.setup(Unit.INFANTRY, side)
		map.units_root().add_child(u)
		u.set_physics_process(false)
		u.global_position = LaneGraph.to_world(at + Vector2(i % 4, floori(i / 4.0)))
		out.append(u)
	return out


func _step(seconds: float) -> void:
	for i in ceili(seconds * 20.0):
		ai.tick(0.05)
		boss.tick(0.05)
		proctor.tick(0.05)


# --- The Proctor --------------------------------------------------------------------------------

func test_walks_to_a_pad_then_claims_and_builds_there() -> void:
	ai.think()
	var pad := ai.claiming
	assert_not_null(pad)
	_step(1.0)
	assert_eq(pad.side, Side.NEUTRAL, "not there yet")
	_step(12.0)
	assert_eq(pad.side, Side.ENEMY)
	assert_not_null(pad.building, "and builds on it")


func test_a_dead_proctor_claims_nothing() -> void:
	ai.think()
	boss.take_damage(1.0e6, &"bullets")
	for i in 100:
		ai.tick(0.1)
	assert_true(map.pads().all(func(p: Pad) -> bool: return p.side == Side.NEUTRAL))


func test_gives_up_a_standoff_and_claims_elsewhere() -> void:
	ai.think()
	var pad := ai.claiming
	boss.position = pad.global_position
	player.position = pad.global_position + Vector3(2, 0, 0)
	for i in 70:
		ai.tick(0.1)
	assert_ne(ai.claiming, pad)
	assert_eq(pad.side, Side.NEUTRAL)


func test_goes_home_when_badly_hurt() -> void:
	boss.position = Vector3.ZERO
	boss.take_damage(boss.max_health * 0.8, &"bullets")
	proctor.think()
	assert_eq(proctor.errand, &"heal")
	assert_lt(proctor.goal.y, -40.0)


func test_steps_out_of_a_strike() -> void:
	boss.position = Vector3(0, 0, 5)
	player.position = Vector3(0, 0, 20)
	var strike := player.call_strike(boss.position)
	strike.set_physics_process(false)
	for i in 24:
		boss.tick(0.05)
		proctor.tick(0.05)
	assert_gt(boss.position.distance_to(strike.position), float(Strike.cfg("radius")))


func test_strikes_a_crowd() -> void:
	economy.tick(1000.0)
	boss.position = Vector3(0, 0, 0)
	_squad(Vector2(0, 14), Side.PLAYER, 6)
	proctor._maybe_strike()
	assert_gt(boss.strike_cooldown_left(), 0.0)


func test_shoots_enemies_in_sight() -> void:
	var foe := _squad(Vector2(0, 5), Side.PLAYER, 1)[0]
	boss.position = Vector3(0, 0, -5)
	proctor.tick(0.05)
	assert_eq(boss.target_in_hand, foe)


# --- Pushes -------------------------------------------------------------------------------------

func test_prefers_the_unguarded_target() -> void:
	_built(&"pad_sw", Side.PLAYER)
	_built(&"pad_se", Side.PLAYER)
	_squad(map.graph.position_of(&"pad_sw") + Vector2(0, 3), Side.PLAYER, 8)
	assert_eq(ai.push_target(), &"pad_se")


func test_a_big_army_splits_to_flank() -> void:
	_built(&"pad_sw", Side.PLAYER)
	_built(&"pad_se", Side.PLAYER)
	for u in _squad(Vector2(0, -36), Side.ENEMY, 20):
		u.state = Unit.State.IDLE
	watch_signals(ai)
	assert_eq(ai.push(), 20)
	assert_signal_emit_count(ai, "pushed", 2)


func test_goes_round_a_guarded_crossing() -> void:
	_squad(Vector2(-2, 0), Side.PLAYER, 16)
	for i in 5:
		assert_true(ai.pick_route(Vector2(0, -36), &"player_base") in [&"depot_west", &"depot_east", &"pad_nw", &"pad_ne", &"pad_sw", &"pad_se"],
			"not straight through the middle")


func test_raids_a_soft_pad() -> void:
	_built(&"depot_east", Side.PLAYER)
	var size := int(EnemyCommander.cfg("raid_size"))
	_squad(Vector2(0, -36), Side.ENEMY, size)
	assert_eq(ai.raid(), size)


func test_an_outweighed_push_falls_back_and_keeps_walking() -> void:
	_built(&"pad_nw", Side.ENEMY)
	_built(&"pad_sw", Side.PLAYER)
	var squad := _squad(Vector2(-22, 12), Side.ENEMY, 4)
	ai._attack(squad, &"pad_sw")
	_squad(Vector2(-22, 20), Side.PLAYER, 14)
	assert_eq(ai.fall_back(), 4)
	var u := squad[0]
	assert_true(u.falling_back)
	var before := u.plane_position()
	for i in 20:
		UnitSpacing.invalidate()
		u.tick(0.05)
	assert_not_null(u.target, "still shooting")
	assert_gt(u.plane_position().distance_to(before), 1.5, "while walking away")


func test_with_nothing_to_do_it_goes_looking_for_trouble() -> void:
	economy.try_spend(Side.ENEMY, economy.money(Side.ENEMY))
	_built(&"pad_se", Side.PLAYER)
	economy.try_spend(Side.ENEMY, economy.money(Side.ENEMY))
	for pad in map.pads():
		if pad.side == Side.NEUTRAL:
			pad.side = Side.PLAYER
	proctor.think()
	assert_eq(proctor.errand, &"prowl")
	var from := boss.global_position
	for i in 60:
		proctor._walk(0.05)
	assert_gt(boss.global_position.distance_to(from), 10.0)


func test_plans_a_new_way_when_a_wall_is_in_front_of_it() -> void:
	# Its old path runs straight through the ruin in front of its base.
	boss.global_position = Vector3(0, 0, -32)
	proctor.goal = Vector2(0, -20)
	proctor._path_goal = proctor.goal
	proctor._path = [Vector2(0, -20)] as Array[Vector2]
	for i in 160:
		proctor._walk(0.05)
	assert_lt(LaneGraph.to_plane(boss.global_position).distance_to(proctor.goal), 2.0)


# --- Weapon crates ------------------------------------------------------------------------------

func _crate(at: Vector2, weapon: StringName = &"scattergun") -> WeaponCrate:
	var c := WeaponCrate.new()
	c.weapon = weapon
	c.takers = [boss, player]
	c.position = LaneGraph.to_world(at)
	map.add_child(c)
	c.set_physics_process(false)
	c.tick(WeaponCrate.cfg("fall_s"))
	return c


func test_goes_for_a_close_crate_before_claiming_and_takes_it() -> void:
	ai.think()
	assert_not_null(ai.claiming)
	var crate := _crate(Vector2(8, -36), &"autocannon")
	proctor.think()
	assert_eq(proctor.errand, &"crate")
	for i in 100:
		proctor.tick(0.05)
		crate.tick(0.05)
	assert_eq(boss.loadout.special, &"autocannon")
	proctor.think()
	assert_ne(proctor.errand, &"crate")


func test_claims_before_going_for_a_far_crate() -> void:
	ai.think()
	_crate(Vector2(34, -20))
	proctor.think()
	assert_eq(proctor.errand, &"claim")
	ai.claiming = null
	proctor.think()
	assert_eq(proctor.errand, &"crate")


func test_leaves_crates_alone_when_badly_hurt_or_already_armed() -> void:
	_crate(Vector2(8, -36))
	boss.loadout.take_special(&"missile_rack")
	proctor.think()
	assert_ne(proctor.errand, &"crate")
	boss.loadout.drop_special()
	boss.health = boss.max_health * 0.1
	proctor.think()
	assert_eq(proctor.errand, &"heal")


func test_keeps_a_special_in_hand_and_saves_it_for_targets_in_range() -> void:
	boss.loadout.unlock(WeaponLoadout.LAUNCHER)
	boss.loadout.take_special(&"scattergun")
	var full := boss.loadout.ammo
	boss.position = Vector3(10, 0, -42)
	player.position = Vector3(27, 0, -42)  # inside engage range, past the scattergun's
	for i in 60:
		boss.tick(0.05)
		proctor._fight(0.05)
	assert_eq(boss.target_in_hand, player, "sees it")
	assert_eq(boss.loadout.ammo, full)
	player.position = Vector3(18, 0, -42)
	for i in 60:
		boss.tick(0.05)
		proctor._fight(0.05)
	assert_lt(boss.loadout.ammo, full)
	assert_false(boss.loadout.is_swapping())


func test_uses_the_launcher_on_armor_only_when_the_special_cannot_hurt_it() -> void:
	boss.loadout.unlock(WeaponLoadout.LAUNCHER)
	var turret: Turret = map.bases()[0].turrets()[0]
	for case in [[&"scattergun", WeaponLoadout.LAUNCHER], [&"autocannon", &"autocannon"]]:
		boss.loadout.take_special(case[0])
		for i in 40:
			proctor._pick_weapon(turret)
			boss.loadout.tick(0.1)
		assert_eq(boss.loadout.current(), case[1])


func test_a_driver_ignores_crates() -> void:
	_crate(Vector2(8, -36))
	assert_not_null(proctor._crate_within(45.0))
	var tank := Tank.new()
	boss.driving = tank
	assert_null(proctor._crate_within(45.0))
	boss.driving = null
	tank.free()
