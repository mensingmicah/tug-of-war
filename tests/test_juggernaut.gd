extends GutTest
## The mid-match boss (issue #49): both sides fight it, whoever holds its wreck gets it.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const OPEN_MAP := "res://data/maps/open_field.json"

var main: Node3D
var map: GameMap
var director: BossDirector
var hero: Hero
var _picked := ""


func before_each() -> void:
	_picked = MapPicker.selected
	MapPicker.selected = OPEN_MAP
	main = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	map = main.get_node("TestMap")
	director = main.get_node("BossDirector")
	hero = main.get_node("Hero")
	for n in main.find_children("*", "", true, false):
		n.set_physics_process(false)


func after_each() -> void:
	MapPicker.selected = _picked


# Brings the machine now and stands it at `at` with nothing to do.
func _boss_at(at := Vector2.ZERO) -> Juggernaut:
	director.elapsed = 1000.0
	director.tick(0.0)
	director.tick(0.0)
	var boss := director.boss
	boss.set_physics_process(false)
	boss.route.clear()
	boss.global_position = LaneGraph.to_world(at)
	return boss


func _unit(kind: StringName, side: int, at: Vector2) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	u.position = LaneGraph.to_world(at)
	map.units_root().add_child(u)
	u.set_physics_process(false)
	return u


func _down(boss: Juggernaut) -> void:
	boss.take_damage(1e6, &"explosives")


func test_it_comes_once_with_a_warning_first() -> void:
	watch_signals(director)
	director.tick(Juggernaut.cfg("arrive_s") - Juggernaut.cfg("warning_s") - 1.0)
	assert_signal_not_emitted(director, "warned")
	director.tick(1.5)
	assert_signal_emitted(director, "warned")
	assert_null(director.boss)
	director.tick(Juggernaut.cfg("warning_s"))
	assert_signal_emit_count(director, "arrived", 1)
	director.boss.free()
	director.tick(500.0)
	director.tick(500.0)
	assert_signal_emit_count(director, "arrived", 1)


func test_it_walks_in_along_the_canal_to_the_middle() -> void:
	for dir in [-1, 1]:
		var entry := director.entry_point(dir)
		assert_almost_eq(absf(entry.x), map.size.x * 0.5, 0.01)
		assert_lt(map.terrain.distance(entry), 0.0, "in the canal")
		assert_true(map.terrain.clear_shot(entry, Vector2.ZERO), "nothing hides it on the way in")


func test_both_sides_and_the_machine_are_enemies() -> void:
	var boss := _boss_at()
	for side in [Side.PLAYER, Side.ENEMY]:
		assert_eq(Damage.nearest_enemy(get_tree(), side, boss.global_position, 1.0), boss)
		var u := _unit(Unit.INFANTRY, side, Vector2(5, 0) if side == Side.PLAYER else Vector2(-5, 0))
		assert_true(u in boss._enemies(10.0))


func test_bullets_only_bite_while_the_vents_are_open() -> void:
	var boss := _boss_at()
	assert_lt(boss.damage_mult(&"bullets"), 0.5)
	boss.phase = Juggernaut.Phase.VENT
	assert_gte(boss.damage_mult(&"bullets"), 1.0)
	assert_gt(boss.damage_mult(&"explosives"), Damage.multiplier(&"explosives", &"armored"))


func test_a_salvo_is_marked_then_lands_then_the_vents_open() -> void:
	var boss := _boss_at()
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2(14, 0))
	watch_signals(boss)
	boss._salvo()
	assert_signal_emitted(boss, "salvo_fired")
	var shells := main.get_node("Projectiles").get_children().filter(func(n: Node) -> bool: return n is BossShell)
	assert_eq(shells.size(), int(Juggernaut.cfg("salvo_shells")))
	for s: BossShell in shells:
		s.tick(Juggernaut.cfg("shell_warning_s") * 0.9)
	assert_eq(u.health, u.max_health, "the warning gives time to move")
	for s: BossShell in shells:
		s.tick(5.0)
	assert_false(u.is_alive())
	boss.tick(5.0)
	assert_true(boss.is_venting())
	boss.tick(Juggernaut.cfg("vent_s") + 0.1)
	assert_eq(boss.phase, Juggernaut.Phase.WALK)


func test_it_stamps_on_a_crowd_at_its_feet() -> void:
	var boss := _boss_at()
	watch_signals(boss)
	boss.tick(0.1)
	assert_signal_not_emitted(boss, "stomped")
	_unit(Unit.INFANTRY, Side.ENEMY, Vector2(4, 0))
	boss.tick(0.1)
	assert_signal_emitted(boss, "stomped")


func test_the_side_holding_the_wreck_restarts_it() -> void:
	var boss := _boss_at()
	_down(boss)
	assert_true(boss.is_wreck())
	assert_false(boss.is_alive())
	hero.global_position = LaneGraph.to_world(Vector2(5, 0))
	var foe := _unit(Unit.INFANTRY, Side.ENEMY, Vector2(-5, 0))
	boss.tick(Juggernaut.cfg("claim_s") + 1.0)
	assert_true(boss.is_wreck(), "contested")
	foe.free()
	boss.tick(Juggernaut.cfg("claim_s") * 0.6)
	assert_true(boss.is_wreck())
	boss.tick(Juggernaut.cfg("claim_s") * 0.6)
	assert_eq(boss.side, Side.PLAYER)
	assert_true(boss.is_alive())
	director._think_left = 0.0
	director.tick(0.0)
	assert_eq((boss.quarry as Base).side, Side.ENEMY)
	assert_false(boss.route.is_empty())


func test_losing_the_wreck_to_the_other_side_starts_their_count_from_nothing() -> void:
	var boss := _boss_at()
	_down(boss)
	var a := _unit(Unit.INFANTRY, Side.PLAYER, Vector2(5, 0))
	boss.tick(Juggernaut.cfg("claim_s") * 0.8)
	a.free()
	_unit(Unit.INFANTRY, Side.ENEMY, Vector2(5, 0))
	boss.tick(Juggernaut.cfg("claim_s") * 0.5)
	assert_true(boss.is_wreck())
	assert_almost_eq(boss.claim, 0.5, 0.01)


func test_a_wreck_nobody_takes_blows_up() -> void:
	var boss := _boss_at()
	watch_signals(boss)
	_down(boss)
	boss.tick(Juggernaut.cfg("wreck_s") + 0.1)
	assert_eq(boss.phase, Juggernaut.Phase.BLOWING)
	boss.tick(Juggernaut.cfg("blast_warning_s") + 0.1)
	assert_signal_emitted(boss, "finished")
	assert_true(boss.is_queued_for_deletion())


func test_a_restarted_machine_burns_out_and_the_blast_spares_nobody() -> void:
	var boss := _boss_at()
	_down(boss)
	boss.restart(Side.PLAYER)
	boss.tick(Juggernaut.cfg("burnout_s") * 0.5)
	assert_true(boss.is_alive())
	boss.tick(Juggernaut.cfg("burnout_s") * 0.6)
	assert_eq(boss.phase, Juggernaut.Phase.BLOWING)
	var own := _unit(Unit.INFANTRY, Side.PLAYER, Vector2(6, 0))
	for s in main.get_node("Projectiles").get_children():
		if s is BossShell:
			s.tick(10.0)
	assert_false(own.is_alive())


func test_it_goes_for_the_side_that_is_ahead_and_never_for_a_base() -> void:
	var pads := map.pads()
	for i in 3:
		pads[i].side = Side.PLAYER
	pads[4].side = Side.ENEMY
	assert_eq(director.leader(), Side.PLAYER)
	var boss := _boss_at()
	director._linger = 0.0
	director._steer()
	assert_null(boss.quarry, "nothing built yet")
	main.get_node("Economy").add(Side.PLAYER, 1000.0)
	pads[1].build(PadBuilding.BARRACKS, Side.PLAYER, main.get_node("Economy"))
	director._steer()
	assert_eq(boss.quarry, pads[1].building)


func test_the_sect_sends_troops_at_it_and_to_the_wreck() -> void:
	var enemy: EnemyCommander = main.get_node("EnemyCommander")
	for u in map.units_root().get_children():
		u.free()
	var squad: Array[Unit] = []
	for i in 8:
		squad.append(_unit(Unit.INFANTRY, Side.ENEMY, Vector2(i - 4, -40)))
	var boss := _boss_at()
	director._answer(enemy)
	assert_true(squad.all(func(u: Unit) -> bool: return u.state == Unit.State.CHARGING))
	boss.restart(Side.ENEMY)
	for u in squad:
		u.state = Unit.State.IDLE
		u.move_along([] as Array[Vector2])
	director._answer(enemy)
	assert_true(squad.all(func(u: Unit) -> bool: return u.state == Unit.State.IDLE), "its own machine is left alone")


func test_the_player_is_told_what_to_do() -> void:
	var boss := _boss_at()
	assert_eq(BossBar.text_for(boss), "JUGGERNAUT")
	boss.phase = Juggernaut.Phase.VENT
	assert_string_contains(BossBar.text_for(boss), "VENTS OPEN")
	_down(boss)
	assert_string_contains(BossBar.text_for(boss), "STAND AT THE WRECK")
	boss.restart(Side.PLAYER)
	assert_string_contains(BossBar.text_for(boss), "YOUR JUGGERNAUT")


func test_it_can_be_turned_off() -> void:
	Tuning.data["boss"]["enabled"] = false
	var d := BossDirector.new()
	d.map = map
	add_child_autofree(d)
	d.tick(1000.0)
	d.tick(1000.0)
	assert_null(d.boss)
	Tuning.data["boss"]["enabled"] = true


func test_the_players_troops_can_be_ordered_onto_it() -> void:
	var boss := _boss_at()
	var command: SquadCommand = main.get_node("SquadCommand")
	assert_eq(command.enemy_at(Vector2(2, 1)), boss)
	var tank := _unit(Unit.VEHICLE, Side.PLAYER, Vector2(0, 30))
	tank.focus_on(boss)
	assert_eq(tank.focus(), boss)
	_down(boss)
	assert_null(tank.focus(), "a wreck is not a target")


func test_it_fights_a_hero_in_a_tank() -> void:
	var boss := _boss_at()
	var tank := Tank.new()
	main.add_child(tank)
	hero.global_position = LaneGraph.to_world(Vector2(12, 0))
	tank.global_position = hero.global_position
	assert_true(hero.board(tank))
	assert_true(hero in boss._enemies(20.0))
	assert_true(boss.salvo_points().any(func(p: Vector3) -> bool: return p.distance_to(hero.global_position) < 0.5))
	boss._salvo()
	for s in main.get_node("Projectiles").get_children():
		if s is BossShell:
			s.tick(10.0)
	assert_lt(tank.health, tank.max_health, "the tank takes the shells")
	assert_eq(hero.health, hero.max_health, "not its driver")
	var full := boss.health
	hero.aim_point = boss.global_position
	var shot := tank.fire_at(boss.global_position)
	shot.set_physics_process(false)
	for i in 60:
		if is_instance_valid(shot):
			shot.step(0.05)
	assert_lt(boss.health, full, "and its gun hurts the machine")
	boss._stomp_left = 0.0
	tank.global_position = boss.global_position + Vector3(4, 0, 0)
	hero.global_position = tank.global_position
	_down(boss)
	boss.tick(Juggernaut.cfg("claim_s") + 0.1)
	assert_eq(boss.side, Side.PLAYER, "a driver can restart the wreck from inside")


func test_a_dome_stops_its_shells_until_it_walks_in() -> void:
	var boss := _boss_at()
	var pad: Pad = map.get_node("Pads").get_children().filter(func(p: Pad) -> bool: return p.slots.size() > 1)[0]
	var economy: Economy = main.get_node("Economy")
	economy.add(Side.PLAYER, 5000.0)
	pad.side = Side.PLAYER
	var barracks := pad.build(PadBuilding.BARRACKS, Side.PLAYER, economy)
	var dome: ShieldDome = pad.build(&"shield", Side.PLAYER, economy)
	dome.tick(60.0)
	var edge := LaneGraph.to_plane(pad.global_position) + Vector2(dome.reach() + 1.0, 0)
	for inside in [false, true]:
		boss.global_position = LaneGraph.to_world(edge if not inside else dome.center)
		boss.quarry = barracks
		assert_eq(boss._in_reach(), inside, "keeps walking until it is under the dome")
		var before := barracks.health
		boss._drop_shell(barracks.global_position, 0.1, 4.0, 50.0, boss.side, true)
		var shells := main.get_node("Projectiles").get_children().filter(func(n: Node) -> bool: return n is BossShell and not n.is_queued_for_deletion())
		(shells[0] as BossShell).tick(1.0)
		assert_eq(barracks.health < before, inside)


func test_its_target_can_be_destroyed_just_before_a_salvo() -> void:
	var boss := _boss_at()
	var prey := Node3D.new()
	main.add_child(prey)
	boss.quarry = prey
	prey.free()
	_unit(Unit.INFANTRY, Side.PLAYER, Vector2(8, 0))
	assert_false(boss.salvo_points().is_empty(), "fires at whoever is left")
