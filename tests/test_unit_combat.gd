extends GutTest
## Unit movement, soft separation, ground-plane targeting and the damage table (issue #12).
## Units and shots are stepped by hand with tick()/step() so results don't depend on frame rate.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")

var map: GameMap
## Holder for units and their shots in tests that don't need the map.
var field: Node3D


class Dummy:
	extends Node3D
	var side: int = Side.ENEMY
	var unit_class: StringName = &"soft"
	var radius := 0.5
	var alive := true

	func _ready() -> void:
		add_to_group(Damage.GROUP)

	func is_alive() -> bool:
		return alive

	func take_damage(_amount: float, _damage_type: StringName) -> void:
		pass


func before_each() -> void:
	field = Node3D.new()
	add_child_autofree(field)
	UnitSpacing.invalidate()


func _map() -> GameMap:
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)
	return map


func _unit(kind: StringName, side: int, pos: Vector2, parent: Node = null) -> Unit:
	var u := Unit.new()
	u.setup(kind, side)
	u.side_offset = 0.0
	(parent if parent != null else field).add_child(u)
	u.set_physics_process(false)
	u.global_position = Vector3(pos.x, 0.0, pos.y)
	return u


func _dummy(pos: Vector2, side: int = Side.ENEMY) -> Dummy:
	var d := Dummy.new()
	d.side = side
	field.add_child(d)
	d.global_position = Vector3(pos.x, 0.0, pos.y)
	return d


## Steps every unit and shot under `root` by `delta`, `steps` times.
func _simulate(root: Node, steps: int, delta: float = 1.0 / 30.0) -> void:
	for i in steps:
		UnitSpacing.invalidate()
		for n in root.get_children():
			n.set_physics_process(false)
			if n is Unit and not n.is_queued_for_deletion():
				n.tick(delta)
		for n in root.get_children():
			if n is Projectile:
				n.step(delta)


func _live_units(root: Node, side: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for n in root.get_children():
		if n is Unit and n.side == side and n.is_alive() and not n.is_queued_for_deletion():
			out.append(n)
	return out


# --- Damage table (D-017) -----------------------------------------------------------------------

func test_damage_multipliers_match_the_design_table() -> void:
	# The table in docs/design.md is the spec; the tuning file must carry the same numbers.
	var doc := FileAccess.get_file_as_string("res://docs/design.md")
	var rows := {}
	for line in doc.split("\n"):
		for dtype in ["Bullets", "Explosives", "Flak"]:
			if line.begins_with("| %s |" % dtype):
				var cells := line.split("|", false)
				rows[dtype.to_lower()] = [cells[1], cells[2], cells[3]]
	assert_eq(rows.size(), 3, "found the three damage rows in design.md")
	var classes := ["soft", "armored", "air"]
	for dtype in rows:
		for i in 3:
			var pct := float(String(rows[dtype][i]).strip_edges().trim_suffix("%")) / 100.0
			assert_almost_eq(Damage.multiplier(dtype, classes[i]), pct, 0.0001, "%s vs %s" % [dtype, classes[i]])


func test_units_take_damage_through_the_table() -> void:
	var inf := _unit(Unit.INFANTRY, Side.ENEMY, Vector2.ZERO)
	var veh := _unit(Unit.VEHICLE, Side.ENEMY, Vector2(10, 0))
	inf.take_damage(10.0, &"bullets")
	veh.take_damage(10.0, &"bullets")
	assert_almost_eq(inf.health, inf.max_health - 10.0 * Damage.multiplier(&"bullets", &"soft"), 0.001)
	assert_almost_eq(veh.health, veh.max_health - 10.0 * Damage.multiplier(&"bullets", &"armored"), 0.001)
	veh.take_damage(10.0, &"explosives")
	assert_almost_eq(veh.health, veh.max_health - 10.0 * (0.15 + 1.5), 0.001, "explosives hit armor hard")


func test_infantry_shoot_bullets_and_vehicles_shoot_explosives() -> void:
	assert_eq(StringName(_unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO).weapon["damage_type"]), &"bullets")
	assert_eq(StringName(_unit(Unit.VEHICLE, Side.PLAYER, Vector2(5, 0)).weapon["damage_type"]), &"explosives")


# --- Targeting (D-030) --------------------------------------------------------------------------

func test_targets_nearest_enemy_in_range() -> void:
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	var near := _dummy(Vector2(6, 0))
	_dummy(Vector2(0, 9))
	assert_eq(u.find_target(), near)


func test_ignores_enemies_out_of_range_friends_and_the_dead() -> void:
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	var reach := u.weapon_range()
	_dummy(Vector2(reach + 0.5 + 0.2, 0))   # just past range plus its radius
	_dummy(Vector2(2, 0), Side.PLAYER)
	var dead := _dummy(Vector2(3, 0))
	dead.alive = false
	assert_null(u.find_target())
	var edge := _dummy(Vector2(0, reach + 0.4))   # inside range once its radius counts
	assert_eq(u.find_target(), edge, "range is measured to the target's edge")


func test_range_is_a_circle_on_the_ground_plane() -> void:
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	var d := _dummy(Vector2(8, 0))
	d.global_position.y = 50.0
	assert_eq(u.find_target(), d, "height is ignored")
	var diag := u.weapon_range() / sqrt(2.0) - 0.1
	d.global_position = Vector3(diag, 0, diag)
	assert_eq(u.find_target(), d, "a diagonal enemy at range is in range")


func test_targets_enemies_coming_from_another_direction_at_the_middle_pad() -> void:
	_map()
	var g := map.graph
	var mid := g.position_of(&"pad_mid")
	# A player unit just short of the middle pad; an enemy arriving from the far side.
	var u := _unit(Unit.INFANTRY, Side.PLAYER, mid.lerp(g.position_of(&"pad_sw"), 0.15), map.units_root())
	var enemy := _unit(Unit.INFANTRY, Side.ENEMY, mid.lerp(g.position_of(&"pad_nw"), 0.15), map.units_root())
	assert_lt(u.plane_position().distance_to(enemy.plane_position()), u.weapon_range())
	assert_eq(u.find_target(), enemy)


func test_unit_stops_and_shoots_then_walks_on() -> void:
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	u.state = Unit.State.CHARGING
	u.move_along([Vector2(0, -40)] as Array[Vector2])
	var d := _dummy(Vector2(0, -u.weapon_range()))
	var shot := u.tick(0.1)
	assert_eq(u.target, d)
	assert_not_null(shot, "fires as soon as a target is in range")
	assert_eq(u.plane_position(), Vector2.ZERO, "holds position while shooting")
	d.alive = false
	u.tick(0.1)
	assert_null(u.target)
	assert_lt(u.plane_position().y, 0.0, "walks on once nothing is in range")


func test_idle_units_shoot_but_hold_their_slot() -> void:
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	u.move_along([Vector2(0, -40)] as Array[Vector2])
	_dummy(Vector2(0, 5))
	assert_not_null(u.tick(0.1))
	_unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)   # a friend on top of it
	_simulate(field, 10)
	assert_eq(u.plane_position(), Vector2.ZERO)


# --- Movement (D-030) ---------------------------------------------------------------------------

func test_unit_marches_to_a_site_round_the_terrain() -> void:
	_map()
	var g := map.graph
	var u := _unit(Unit.INFANTRY, Side.PLAYER, g.position_of(&"pad_sw"), map.units_root())
	u.state = Unit.State.CHARGING
	u.march_to(g, &"pad_ne")
	assert_gt(u.path.size(), 1, "terrain stands on the straight line, so the route has corners")
	for i in 600:
		u.tick(0.1)
		assert_gt(map.terrain.distance(u.plane_position()), u.radius - 0.05)
		if u.has_arrived():
			break
	assert_true(u.has_arrived(), "reached the end of the path")
	assert_lt(u.plane_position().distance_to(g.position_of(&"pad_ne")), float(Tuning.get_value("terrain.stop_radius")) + 0.5)


func test_side_offset_spreads_a_squad_where_it_stops() -> void:
	_map()
	var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2(0, 12), map.units_root())
	u.side_offset = 1.5
	u.march_route([Vector2(0, 5)] as Array[Vector2])
	assert_almost_eq(absf(u.path[-1].x), 1.5, 0.001, "stops to one side of the point")
	u.march_route([Vector2(0, 5)] as Array[Vector2], true)
	assert_eq(u.path[-1], Vector2(0, 5), "an exact stop ignores the offset")
	var spread: float = Tuning.get_value("unit_ai.side_spread")
	for i in 20:
		var fresh := Unit.new()
		fresh.setup(Unit.INFANTRY, Side.PLAYER)
		assert_between(fresh.side_offset, -spread, spread)
		fresh.free()


# --- Separation (D-030) -------------------------------------------------------------------------

func test_stacked_units_spread_to_personal_space() -> void:
	var units: Array[Unit] = []
	for i in 6:
		var u := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
		u.state = Unit.State.CHARGING
		units.append(u)
	_simulate(field, 90)
	var space: float = Tuning.get_value("unit_ai.personal_space")
	for a in units:
		for b in units:
			if a != b:
				assert_gt(a.plane_position().distance_to(b.plane_position()), (a.radius + b.radius) * space * 0.8)


func test_separation_is_gentle() -> void:
	var a := _unit(Unit.INFANTRY, Side.PLAYER, Vector2.ZERO)
	_unit(Unit.INFANTRY, Side.PLAYER, Vector2(0.1, 0))
	assert_lte(UnitSpacing.push(a).length(), float(Tuning.get_value("unit_ai.separation_speed")) + 0.001)
	var far := _unit(Unit.INFANTRY, Side.PLAYER, Vector2(20, 0))
	assert_eq(UnitSpacing.push(far), Vector2.ZERO, "no push outside personal space")


# --- Done-when scenario -------------------------------------------------------------------------

func test_two_groups_meet_in_the_middle_fight_and_dont_stack() -> void:
	_map()
	var g := map.graph
	var root := map.units_root()
	var players: Array[Unit] = []
	var enemies: Array[Unit] = []
	for i in 5:
		# Player infantry come from pad_sw and enemies from pad_nw; both make for the middle pad.
		var p := _unit(Unit.INFANTRY, Side.PLAYER, g.position_of(&"pad_sw") + Vector2(i * 0.9 - 1.8, 1.0), root)
		var e := _unit(Unit.INFANTRY, Side.ENEMY, g.position_of(&"pad_nw") + Vector2(i * 0.9 - 1.8, -1.0), root)
		for u in [p, e]:
			u.side_offset = (i - 2) * 0.8
			u.state = Unit.State.CHARGING
		p.march_to(g, &"pad_mid")
		e.march_to(g, &"pad_mid")
		players.append(p)
		enemies.append(e)
	var hurt := false
	var min_gap := INF
	# Someone walking may squeeze past a friend who stopped to shoot; staying that close is a stack.
	var close_for := {}
	var longest_close := 0
	for frame in 30 * 60:
		_simulate(root, 1)
		var live := _live_units(root, Side.PLAYER) + _live_units(root, Side.ENEMY)
		for u in live:
			hurt = hurt or u.health < u.max_health
		if frame > 30 * 3:
			for a in live:
				for b in live:
					if a != b:
						var gap := a.plane_position().distance_to(b.plane_position())
						min_gap = minf(min_gap, gap)
						var pair := [a.get_instance_id(), b.get_instance_id()]
						close_for[pair] = close_for.get(pair, 0) + 1 if gap < 2 * 0.4 * 0.8 else 0
						longest_close = maxi(longest_close, close_for[pair])
		if _live_units(root, Side.PLAYER).is_empty() or _live_units(root, Side.ENEMY).is_empty():
			break
	assert_true(hurt, "the groups engaged")
	var p_left := _live_units(root, Side.PLAYER).size()
	var e_left := _live_units(root, Side.ENEMY).size()
	assert_true(p_left == 0 or e_left == 0, "the fight ended with one side wiped out (%d v %d left)" % [p_left, e_left])
	assert_lt(longest_close, 30, "no two units stayed stacked for a second (longest %d steps)" % longest_close)
	assert_gt(min_gap, 0.2, "no two units ever stood on one spot (closest %.2f m)" % min_gap)


# --- Performance (design: about 80 active units) ------------------------------------------------

func test_eighty_units_fighting_fit_in_a_frame() -> void:
	_map()
	var root := map.units_root()
	for i in 40:
		var row := floori(i / 8.0)
		var col := i % 8
		for side in [Side.PLAYER, Side.ENEMY]:
			var z := (6.0 + row * 1.5) * (1.0 if side == Side.PLAYER else -1.0)
			var kind := Unit.VEHICLE if i % 5 == 0 else Unit.INFANTRY
			var u := _unit(kind, side, Vector2((col - 3.5) * 1.6, z), root)
			u.state = Unit.State.CHARGING
			u.march_to(map.graph, &"enemy_base" if side == Side.PLAYER else &"player_base")
	_simulate(root, 30)   # warm up until shots are flying
	var frames := 120
	var start := Time.get_ticks_usec()
	_simulate(root, frames, 1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
	gut.p("80 units: %.2f ms per simulation step" % ms)
	assert_lt(ms, 1000.0 / 60.0, "simulation step fits a 60 fps frame")
