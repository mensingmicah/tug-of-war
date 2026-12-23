extends GutTest
## Aimed orders: right click on an enemy sends troops to kill that one first (issue #47). Units and
## shots are stepped by hand on the open map.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var hero: Hero
var command: SquadCommand
var orders: SquadOrders


func before_each() -> void:
	seed(5)
	UnitSpacing.invalidate()
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	for base in map.bases():
		base.guard.set_physics_process(false)
		for t in base.turrets():
			t.set_physics_process(false)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	hero.position = Vector3(-22, 0, 38)
	add_child_autofree(hero)
	hero.set_physics_process(false)
	orders = SquadOrders.new()
	orders.pads = map.pads()
	orders.base = map.sites[&"player_base"]
	orders.enemy_base = map.sites[&"enemy_base"]
	add_child_autofree(orders)
	orders.set_process(false)
	command = SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	command.orders = orders
	add_child_autofree(command)
	command.set_physics_process(false)


func _squad(count: int) -> Array[Unit]:
	var pad: Pad = map.sites[&"pad_sw"]
	pad.side = Side.PLAYER
	economy.add(Side.PLAYER, 1000.0)
	var b := pad.build(PadBuilding.BARRACKS, Side.PLAYER, economy)
	b.set_physics_process(false)
	for i in count:
		b.tick(b.train_time + 0.001)
	return b.squad()


func _enemy(at: Vector2, kind := Unit.INFANTRY) -> Unit:
	var u := Unit.new()
	u.setup(kind, Side.ENEMY)
	map.units_root().add_child(u)
	u.global_position = LaneGraph.to_world(at)
	u.set_physics_process(false)
	return u


func _simulate(seconds: float, stop := Callable()) -> void:
	var delta := 1.0 / 30.0
	for i in ceili(seconds / delta):
		UnitSpacing.invalidate()
		command.tick(delta)
		for n in map.units_root().get_children():
			n.set_physics_process(false)
			if n is Unit and n.side == Side.PLAYER and not n.is_queued_for_deletion():
				n.tick(delta)
			elif n is Projectile:
				n.step(delta)
		if stop.is_valid() and stop.call():
			return


func test_only_a_click_on_an_enemy_names_one() -> void:
	var foe := _enemy(Vector2(-22, 10))
	assert_eq(command.enemy_at(Vector2(-21, 10.5)), foe)
	assert_null(command.enemy_at(Vector2(-15, 10)))


func test_followers_kill_the_named_enemy_past_a_nearer_one_and_come_back() -> void:
	var units := _squad(4)
	command.horn()
	var near := _enemy(Vector2(-24, 14), Unit.VEHICLE)
	var foe := _enemy(Vector2(-20, 9))
	watch_signals(command)
	assert_eq(command.send(Vector2(-20, 9)), 4)
	assert_signal_emitted(command, "focused")
	assert_signal_not_emitted(command, "charged")
	_simulate(25.0, func() -> bool: return not is_instance_valid(foe) or not foe.is_alive())
	assert_true(not is_instance_valid(foe) or not foe.is_alive(), "the named one is dead")
	assert_true(near.is_alive())
	near.free()
	_simulate(12.0)
	assert_eq(command.followers.size(), 4)
	for u in units:
		assert_null(u.focus())
		assert_lt(u.plane_position().distance_to(LaneGraph.to_plane(hero.global_position)), 9.0, "back with the hero")


func test_everyone_goes_and_then_holds_the_ground() -> void:
	var units := _squad(3)
	var foe := _enemy(Vector2(-20, 9))
	watch_signals(orders)
	assert_gt(command.send(Vector2(-20.5, 9)), 2)
	assert_signal_emitted(orders, "focused")
	assert_eq(command.focused_enemies(), [foe] as Array[Node3D])
	_simulate(30.0)
	assert_false(is_instance_valid(foe) and foe.is_alive())
	for u in units:
		assert_lt(u.plane_position().distance_to(Vector2(-20, 9)), 16.0)
		assert_true(u.has_arrived())


func test_a_selected_squad_goes_alone() -> void:
	var units := _squad(2)
	orders.base.guard.tick(100.0)
	orders.select(map.sites[&"pad_sw"])
	var foe := _enemy(Vector2(-20, 9))
	hero.aim_point = foe.global_position
	command.press_send()
	assert_eq(units[0].focus(), foe)
	for u in orders.base.squad():
		assert_null(u.focus())


func test_rally_and_new_orders_call_it_off() -> void:
	var units := _squad(2)
	command.horn()
	var foe := _enemy(Vector2(-20, 5))
	command.send(Vector2(-20, 5))
	assert_eq(units[0].focus(), foe)
	command.horn()
	assert_null(units[0].focus())
	units[0].focus_on(foe)
	units[0].march_route([Vector2(0, 40)] as Array[Vector2])
	assert_null(units[0].focus())


func test_the_hint_shows_only_while_it_fits() -> void:
	var before := Coach.done
	Coach.done = {&"send": true}
	var coach := Coach.new()
	add_child_autofree(coach)
	var fits := [false]
	coach.hint_when(&"focus", func() -> bool: return fits[0])
	coach._process(1.0)
	assert_eq(coach._text.text, Coach.current())
	fits[0] = true
	coach._process(1.0)
	assert_eq(coach._text.text, Coach.HINTS[&"focus"])
	coach.finish(&"focus")
	assert_eq(coach._text.text, Coach.current())
	Coach.done = before
