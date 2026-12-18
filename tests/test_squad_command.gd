extends GutTest
## Rally, Rally Horn and Charge, and squads neutralizing enemy pads (issue #13, D-027, D-028).
## Units, shots and the command are stepped by hand so results don't depend on frame rate.

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var map: GameMap
var economy: Economy
var hero: Hero
var command: SquadCommand


func before_each() -> void:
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
	command = SquadCommand.new()
	command.player_controlled = false
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	add_child_autofree(command)
	command.set_physics_process(false)


func _site(id: StringName) -> Vector3:
	return map.sites[id].position


## Builds `kind` on pad `id` for `side` and trains `count` units there, all by hand.
func _build(id: StringName, kind: StringName, side: int, count: int) -> PadBuilding:
	var pad: Pad = map.sites[id]
	pad.side = side
	economy.tick(1000.0)
	var b := pad.build(kind, side, economy)
	assert_not_null(b, "built %s on %s" % [kind, id])
	b.set_physics_process(false)
	for i in count:
		b.tick(b.train_time + 0.001)
	for u in b.ready_units():
		u.set_physics_process(false)
		u.lane_offset = 0.0
	return b


## Steps the command, every unit and every shot under the map's Units node by `delta`, `steps`
## times. Buildings are not ticked, so no new units appear.
func _simulate(steps: int, delta: float = 1.0 / 30.0) -> void:
	var root := map.units_root()
	for i in steps:
		UnitSpacing.invalidate()
		command.tick(delta)
		for n in root.get_children():
			n.set_physics_process(false)
			if n is Unit and not n.is_queued_for_deletion():
				n.tick(delta)
		for n in root.get_children():
			if n is Projectile:
				n.step(delta)


func _plane(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)


# --- Rally (D-027) ------------------------------------------------------------------------------

func test_rally_takes_ready_units_near_the_hero_only() -> void:
	var near := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 3)
	var far := _build(&"pad_nw", PadBuilding.BARRACKS, Side.PLAYER, 2)
	hero.position = _site(&"pad_sw") + Vector3(4, 0, 0)
	assert_eq(command.rally(), 3, "the three units near the hero join")
	assert_eq(command.followers.size(), 3)
	for u in command.followers:
		assert_eq(u.state, Unit.State.FOLLOWING)
	assert_eq(near.ready_count(), 0, "followers leave their slots, so the building trains again")
	assert_eq(far.ready_count(), 2, "units out of rally radius stay home")
	for u in far.ready_units():
		assert_eq(u.state, Unit.State.IDLE)


func test_rally_ignores_enemy_units() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.ENEMY, 3)
	hero.position = _site(&"pad_sw")
	assert_eq(command.rally(), 0)
	assert_true(command.followers.is_empty())


func test_rally_does_nothing_while_hero_is_dead() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 2)
	hero.position = _site(&"pad_sw")
	hero.take_damage(10000.0, &"explosives")
	assert_eq(command.rally(), 0)


func test_holding_rally_sounds_the_horn_for_every_ready_unit() -> void:
	var a := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 2)
	var b := _build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.PLAYER, 1)
	hero.position = _site(&"pad_sw")
	command.press_rally()
	assert_eq(command.followers.size(), 2, "pressing rallies the nearby units at once")
	var hold := float(Tuning.get_value("command.horn_hold_s"))
	command.tick(hold * 0.5)
	assert_eq(command.followers.size(), 2, "no horn before the hold time")
	command.tick(hold * 0.5 + 0.01)
	assert_eq(command.followers.size(), 3, "the horn calls the far Motor Pool too")
	assert_eq(a.ready_count() + b.ready_count(), 0)
	assert_string_contains(command.status_text(), "RALLY HORN")
	command.release_rally()


func test_a_short_rally_tap_does_not_sound_the_horn() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 2)
	_build(&"pad_ne", PadBuilding.BARRACKS, Side.PLAYER, 2)
	hero.position = _site(&"pad_sw")
	command.press_rally()
	command.tick(0.05)
	command.release_rally()
	command.tick(float(Tuning.get_value("command.horn_hold_s")) * 2.0)
	assert_eq(command.followers.size(), 2)


# --- Following ----------------------------------------------------------------------------------

func test_follow_slots_stand_behind_the_hero() -> void:
	var p := Vector2(5, 5)
	var facing := Vector2(0, -1)
	var back := float(Tuning.get_value("command.follow_back_offset"))
	var s0 := SquadCommand.follow_slot(0, p, facing, 1.5)
	assert_gt(s0.y, p.y + back - 0.01, "first row is behind the hero")
	var cols := int(Tuning.get_value("command.follow_columns"))
	var s_next_row := SquadCommand.follow_slot(cols, p, facing, 1.5)
	assert_almost_eq(s_next_row.y - s0.y, 1.5, 0.01, "rows step back by the spacing")
	var row_center := Vector2.ZERO
	for i in cols:
		row_center += SquadCommand.follow_slot(i, p, facing, 1.5)
	row_center /= cols
	assert_almost_eq(row_center.x, p.x, 0.01, "rows are centered on the hero")


func test_followers_form_up_and_follow_the_walking_hero() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 4)
	hero.position = _site(&"pad_sw") + Vector3(0, 0, -5)
	command.rally()
	_simulate(150)
	for u in command.followers:
		assert_lt(_plane(u).distance_to(_plane(hero)), 8.0, "%s formed up near the hero" % u.name)
	# Walk the hero up the west lane to the middle pad.
	var start := hero.position
	var goal := _site(&"pad_mid")
	for i in 60:
		hero.position = start.lerp(goal, (i + 1) / 60.0)
		_simulate(5)
	_simulate(150)
	for u in command.followers:
		assert_eq(u.state, Unit.State.FOLLOWING)
		assert_lt(_plane(u).distance_to(_plane(hero)), 8.0, "%s kept up" % u.name)
		assert_gt(u.global_position.z, hero.position.z, "%s stands behind the hero (toward home)" % u.name)


func test_horn_brings_far_units_along_the_lanes() -> void:
	_build(&"pad_ne", PadBuilding.BARRACKS, Side.PLAYER, 1)
	hero.position = _site(&"pad_sw")
	command.horn()
	var u: Unit = command.followers[0]
	var mid := map.graph.position_of(&"pad_mid")
	var path_has_mid := false
	for pt in u.path:
		if pt.distance_to(mid) < 0.01:
			path_has_mid = true
	assert_true(path_has_mid, "a far unit routes through the lane graph, not straight across")
	_simulate(30 * 25)
	assert_lt(_plane(u).distance_to(_plane(hero)), 8.0, "it arrives at the hero")


func test_dead_followers_drop_out() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 3)
	hero.position = _site(&"pad_sw")
	command.rally()
	var victim: Unit = command.followers[0]
	victim.take_damage(10000.0, &"explosives")
	command.update_followers()
	assert_eq(command.followers.size(), 2)
	assert_false(victim in command.followers)


# --- Charge (D-027) -----------------------------------------------------------------------------

func test_charge_route_follows_the_lane_in_the_aim_direction() -> void:
	var from := map.graph.position_of(&"pad_sw")
	var toward_ne := map.graph.position_of(&"pad_ne") - from
	var route := SquadCommand.charge_route(map.graph, from, toward_ne)
	assert_eq(route[route.size() - 1], map.graph.position_of(&"enemy_base"), "ends at the enemy base")
	assert_true(map.graph.position_of(&"pad_ne") in route, "west lane continues through the crossing to pad_ne")
	assert_false(map.graph.position_of(&"pad_nw") in route)
	# From the crossing, aiming up-left picks the east lane's far half.
	var mid := map.graph.position_of(&"pad_mid")
	route = SquadCommand.charge_route(map.graph, mid, map.graph.position_of(&"pad_nw") - mid)
	assert_true(map.graph.position_of(&"pad_nw") in route)
	assert_false(map.graph.position_of(&"pad_ne") in route)


func test_charge_sends_followers_down_the_lane_and_clears_the_squad() -> void:
	_build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 3)
	hero.position = _site(&"pad_sw")
	command.rally()
	var squad := command.followers.duplicate()
	hero.aim_point = _site(&"pad_mid")
	assert_eq(command.charge(), 3)
	assert_true(command.followers.is_empty(), "charging units no longer follow")
	for u in squad:
		assert_eq(u.state, Unit.State.CHARGING)
		assert_eq(u.path[u.path.size() - 1], map.graph.position_of(&"enemy_base"))
	command.update_followers()
	for u in squad:
		assert_eq(u.state, Unit.State.CHARGING, "the hero no longer pulls them back")


func test_charge_with_nobody_following_does_nothing() -> void:
	hero.position = _site(&"pad_sw")
	hero.aim_point = _site(&"pad_mid")
	assert_eq(command.charge(), 0)


func test_charge_only_sends_following_units_not_idle_ones() -> void:
	var home := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 2)
	hero.position = _site(&"pad_se")
	hero.aim_point = _site(&"pad_mid")
	assert_eq(command.charge(), 0)
	assert_eq(home.ready_count(), 2)


# --- Pad takeover (D-028), the issue's "done when" ----------------------------------------------

func test_gather_two_buildings_lead_charge_and_neutralize_an_enemy_pad() -> void:
	var sw := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER, 5)
	var se := _build(&"pad_se", PadBuilding.MOTOR_POOL, Side.PLAYER, 3)
	var enemy_pad: Pad = map.sites[&"pad_ne"]
	var enemy_building := _build(&"pad_ne", PadBuilding.BARRACKS, Side.ENEMY, 0)
	# Gather from both buildings with the horn, standing between them.
	hero.position = (_site(&"pad_sw") + _site(&"pad_se")) * 0.5
	assert_eq(command.horn(), 8)
	assert_eq(sw.ready_count() + se.ready_count(), 0)
	_simulate(30 * 8)
	# Lead them to the crossing, then charge toward the enemy pad up the west lane.
	var start := hero.position
	for i in 40:
		hero.position = start.lerp(_site(&"pad_mid") + Vector3(0, 0, 4), (i + 1) / 40.0)
		_simulate(6)
	_simulate(30 * 4)
	hero.aim_point = _site(&"pad_ne")
	assert_eq(command.charge(), 8)
	var broke := false
	for i in 30 * 60:
		_simulate(1)
		if not is_instance_valid(enemy_building) or not enemy_building.is_alive():
			broke = true
			break
	assert_true(broke, "the charging squad destroys the enemy pad building")
	assert_eq(enemy_pad.side, Side.NEUTRAL, "the pad is neutral again")
	assert_null(enemy_pad.building)
	# Squads never claim: the pad stays neutral with units all over it.
	_simulate(30 * 10)
	assert_eq(enemy_pad.side, Side.NEUTRAL, "only the hero claims a pad")
