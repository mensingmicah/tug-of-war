extends GutTest
## Free timed production up to caps, formation slots and readouts (issue #11).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")

var map: GameMap
var economy: Economy


func before_each() -> void:
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	economy = Economy.new()
	economy.pads = map.pads()
	add_child_autofree(economy)
	economy.set_process(false)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)


func _pad(id: StringName) -> Pad:
	return map.sites[id]


## Builds `kind` on pad `id` for `side`, with production driven only by tick().
func _build(id: StringName, kind: StringName, side: int) -> PadBuilding:
	var pad := _pad(id)
	pad.side = side
	economy.tick(1000.0)
	var b := pad.build(kind, side, economy)
	assert_not_null(b, "built %s" % kind)
	b.set_physics_process(false)
	return b


func _stat(kind: StringName, key: String) -> float:
	return float(PadBuilding.stats(kind)[key])


# --- Timer and cap (D-010, D-025) ---------------------------------------------------------------

func test_barracks_trains_one_infantry_per_train_time() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	assert_null(b.tick(t * 0.5), "nothing at half time")
	assert_eq(b.ready_count(), 0)
	var u := b.tick(t * 0.5 + 0.001)
	assert_not_null(u, "a unit at the full train time")
	assert_eq(u.kind, Unit.INFANTRY)
	assert_eq(u.unit_class, &"soft")
	assert_eq(u.side, Side.PLAYER)
	assert_eq(u.state, Unit.State.IDLE)
	assert_eq(u.home, b)
	assert_eq(b.ready_count(), 1)
	assert_eq(u.get_parent(), map.units_root(), "units live under the map's Units node")


func test_motor_pool_trains_armored_vehicles() -> void:
	var b := _build(&"pad_se", PadBuilding.MOTOR_POOL, Side.PLAYER)
	var u := b.tick(_stat(PadBuilding.MOTOR_POOL, "train_s") + 0.001)
	assert_not_null(u)
	assert_eq(u.kind, Unit.VEHICLE)
	assert_eq(u.unit_class, &"armored")
	assert_true(u.shows_health_bar(), "armored units carry a health bar")
	assert_gt(_stat(PadBuilding.MOTOR_POOL, "train_s"), _stat(PadBuilding.BARRACKS, "train_s"), "armor is slower")


func test_building_fills_to_cap_then_stops() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	var cap := int(_stat(PadBuilding.BARRACKS, "cap"))
	for i in cap:
		assert_not_null(b.tick(t + 0.001), "unit %d" % (i + 1))
	assert_eq(b.ready_count(), cap)
	assert_true(b.is_capped())
	for i in 5:
		assert_null(b.tick(t), "a capped building trains nothing")
	assert_eq(b.ready_count(), cap)
	assert_eq(map.units_root().get_child_count(), cap)
	assert_eq(b.train_progress, 0.0, "capped time is wasted, not banked")


func test_production_resumes_from_zero_when_a_slot_frees() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	var cap := int(_stat(PadBuilding.BARRACKS, "cap"))
	for i in cap:
		b.tick(t + 0.001)
	b.tick(t * 10.0)
	var leaving: Unit = b.ready_units()[0]
	leaving.state = Unit.State.FOLLOWING
	assert_eq(b.ready_count(), cap - 1, "a unit that leaves idle frees its slot")
	assert_eq(leaving.slot, -1)
	assert_false(b.is_capped())
	assert_null(b.tick(t * 0.9), "no banked time from the capped stretch")
	assert_not_null(b.tick(t * 0.1 + 0.001))
	assert_eq(b.ready_count(), cap)


func test_a_dead_unit_frees_its_slot() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var u := b.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	u.take_damage(10000.0, &"bullets")
	assert_false(u.is_alive())
	await wait_physics_frames(1)
	assert_eq(b.ready_count(), 0)


func test_units_outlive_a_destroyed_building() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var u := b.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	b.take_damage(1.0e6, &"explosives")
	await wait_physics_frames(1)
	assert_true(is_instance_valid(u), "the unit stays")
	assert_null(u.home, "and loses its home")


func test_enemy_side_produces_by_the_same_rules() -> void:
	var b := _build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY)
	var u := b.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	assert_eq(u.side, Side.ENEMY)
	assert_true(u.is_in_group(Damage.GROUP), "units can be shot")


# --- Formation slots (D-027) --------------------------------------------------------------------

func test_ready_units_stand_in_distinct_slots_toward_their_own_base() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	var cap := int(_stat(PadBuilding.BARRACKS, "cap"))
	for i in cap:
		b.tick(t + 0.001)
	var pad_pos := b.global_position
	var base_pos: Vector3 = map.sites[&"player_base"].global_position
	var to_base := (base_pos - pad_pos).normalized()
	var min_gap := INF
	var units := b.ready_units()
	for i in units.size():
		var p := units[i].global_position
		assert_almost_eq(p, b.slot_position(units[i].slot), Vector3.ONE * 0.001, "on its slot")
		assert_gt((p - pad_pos).dot(to_base), 0.0, "behind the building, toward the player base")
		for j in range(i + 1, units.size()):
			min_gap = minf(min_gap, p.distance_to(units[j].global_position))
	assert_gt(min_gap, 2.0 * float(Unit.stats(Unit.INFANTRY)["radius"]), "no two units overlap")


func test_enemy_formation_faces_the_other_way() -> void:
	var b := _build(&"pad_nw", PadBuilding.BARRACKS, Side.ENEMY)
	var u := b.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	assert_lt(u.global_position.z, b.global_position.z, "toward the enemy base at -Z")


func test_a_freed_slot_is_reused() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	for i in 3:
		b.tick(t + 0.001)
	var first: Unit = b.ready_units()[0]
	var slot := first.slot
	first.state = Unit.State.CHARGING
	var u := b.tick(t + 0.001)
	assert_eq(u.slot, slot)


# --- Readouts (D-031) ---------------------------------------------------------------------------

func test_cap_pips_track_ready_units_and_training() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var cap := int(_stat(PadBuilding.BARRACKS, "cap"))
	var t := _stat(PadBuilding.BARRACKS, "train_s")
	var pips: CapPips = b.get_node("CapPips")
	assert_eq(pips.text(), "0/%d" % cap)
	b.tick(t * 0.5)
	assert_almost_eq(pips.progress, 0.5, 0.01, "the next pip shows training progress")
	b.tick(t * 0.5 + 0.001)
	b.tick(t + 0.001)
	assert_eq(pips.text(), "2/%d" % cap)
	b.ready_units()[0].state = Unit.State.FOLLOWING
	assert_eq(pips.text(), "1/%d" % cap)


func test_enemy_buildings_show_cap_pips_too() -> void:
	var b := _build(&"pad_ne", PadBuilding.MOTOR_POOL, Side.ENEMY)
	b.tick(_stat(PadBuilding.MOTOR_POOL, "train_s") + 0.001)
	var pips: CapPips = b.get_node("CapPips")
	assert_eq(pips.text(), "1/%d" % int(_stat(PadBuilding.MOTOR_POOL, "cap")))


func test_health_bars_follow_damage() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	b.take_damage(b.max_health * 0.25 / Damage.multiplier(&"explosives", b.unit_class), &"explosives")
	assert_almost_eq((b.get_node("HealthBar") as HealthBar3D).fraction, 0.75, 0.001)
	var base: Base = map.sites[&"enemy_base"]
	assert_true(base.is_in_group(Damage.GROUP), "owned bases can be shot")
	Unit.fury[Side.PLAYER if base.side == Side.ENEMY else Side.ENEMY] = {"speed": 1.0, "fire": 1.0}  # full damage
	base.take_damage(base.max_health * 0.5 / Damage.multiplier(&"explosives", base.unit_class), &"explosives")
	assert_almost_eq((base.get_node("HealthBar") as HealthBar3D).fraction, 0.5, 0.001)
	Unit.fury.clear()
	var mp := _build(&"pad_se", PadBuilding.MOTOR_POOL, Side.PLAYER)
	var v := mp.tick(_stat(PadBuilding.MOTOR_POOL, "train_s") + 0.001)
	v.take_damage(v.max_health * 0.4 / Damage.multiplier(&"explosives", v.unit_class), &"explosives")
	assert_almost_eq((v.get_node("HealthBar") as HealthBar3D).fraction, 0.6, 0.001)
	var bb := _build(&"pad_mid", PadBuilding.BARRACKS, Side.PLAYER)
	var soldier := bb.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	assert_null(soldier.get_node_or_null("HealthBar"), "soft infantry has no bar")


func test_pad_ownership_markers_differ_by_side() -> void:
	var pad := _pad(&"pad_mid")
	var marker := pad.get_node("OwnerMarker") as MeshInstance3D
	var colors := {}
	for s in [Side.NEUTRAL, Side.PLAYER, Side.ENEMY]:
		pad.side = s
		colors[s] = (marker.material_override as StandardMaterial3D).albedo_color
	assert_ne(colors[Side.PLAYER], colors[Side.ENEMY])
	assert_ne(colors[Side.PLAYER], colors[Side.NEUTRAL])
	assert_ne(colors[Side.ENEMY], colors[Side.NEUTRAL])
	assert_almost_eq(colors[Side.NEUTRAL].s, 0.0, 0.1, "neutral stays gray")


func test_unit_state_marker_changes_with_state() -> void:
	var b := _build(&"pad_sw", PadBuilding.BARRACKS, Side.PLAYER)
	var u := b.tick(_stat(PadBuilding.BARRACKS, "train_s") + 0.001)
	var marker := u.get_node("StateMarker") as MeshInstance3D
	var seen := {}
	for s in [Unit.State.IDLE, Unit.State.FOLLOWING, Unit.State.CHARGING]:
		u.state = s
		seen[(marker.material_override as StandardMaterial3D).albedo_color] = true
	assert_eq(seen.size(), 3, "idle, following and charging each look different")
