extends GutTest
## Special weapons: the loadout's ammo, how each one fires, and the crates that bring them (#48).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const HERO_SCENE := preload("res://scenes/hero/hero.tscn")

var root: Node3D
var hero: Hero


class Dummy extends Node3D:
	var side := Side.ENEMY
	var unit_class: StringName = &"soft"
	var radius := 0.5
	var hits := 0
	func _ready() -> void: add_to_group(Damage.GROUP)
	func is_alive() -> bool: return true
	func take_damage(_amount: float, _type: StringName) -> void: hits += 1


func before_each() -> void:
	Terrain.active = null
	root = Node3D.new()
	add_child_autofree(root)
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	root.add_child(hero)
	hero.set_physics_process(false)
	hero.aim_point = Vector3(0, 0, -10)


func _dummy(at: Vector3) -> Dummy:
	var d := Dummy.new()
	d.position = at
	root.add_child(d)
	return d


func _shots() -> Array:
	return root.get_children().filter(func(n: Node) -> bool: return n is Projectile and not n.is_queued_for_deletion())


func _fly(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		for s in _shots():
			s.set_physics_process(false)
			s.step(1.0 / 60.0)


func test_a_special_goes_straight_in_hand_and_runs_out() -> void:
	var l := WeaponLoadout.new()
	l.take_special(&"scattergun")
	assert_eq(l.current(), &"scattergun")
	var rounds: int = WeaponLoadout.stats(&"scattergun")["ammo"]
	assert_eq(l.label(), "Scattergun %d" % rounds)
	for i in rounds:
		assert_true(l.try_fire())
		l.tick(10.0)
	assert_eq(l.current(), WeaponLoadout.RIFLE)
	assert_eq(l.special, &"")
	assert_false(l.request_swap(), "only the rifle is left")


func test_swapping_away_keeps_the_special_and_its_ammo() -> void:
	var l := WeaponLoadout.new()
	l.take_special(&"autocannon")
	l.try_fire()
	var left := l.ammo
	l.request_swap()
	l.tick(10.0)
	assert_eq(l.current(), WeaponLoadout.RIFLE)
	l.try_fire()
	assert_eq(l.ammo, left, "the rifle costs no ammo")
	l.request_swap()
	l.tick(10.0)
	assert_eq(l.current(), &"autocannon")


func test_the_same_special_adds_ammo_and_another_replaces_it() -> void:
	var l := WeaponLoadout.new()
	l.unlock(WeaponLoadout.LAUNCHER)
	l.request_swap()
	l.tick(10.0)
	l.take_special(&"missile_rack")
	l.take_special(&"missile_rack")
	assert_eq(l.ammo, 2 * int(WeaponLoadout.stats(&"missile_rack")["ammo"]))
	l.take_special(&"scattergun")
	assert_eq(l.unlocked, [WeaponLoadout.RIFLE, WeaponLoadout.LAUNCHER, &"scattergun"] as Array[StringName])
	l.drop_special()
	assert_eq(l.current(), WeaponLoadout.LAUNCHER, "back to what was in hand before")


func test_losing_a_special_mid_swap_to_it_leaves_a_working_weapon() -> void:
	var l := WeaponLoadout.new()
	l.take_special(&"scattergun")
	l.request_swap()
	l.tick(10.0)
	l.request_swap()
	l.drop_special()
	assert_false(l.is_swapping())
	assert_true(l.try_fire())


func test_dying_loses_it() -> void:
	hero.loadout.take_special(&"scattergun")
	hero.take_damage(100000.0, &"bullets")
	assert_eq(hero.loadout.special, &"")


func test_the_scattergun_fires_a_fan_that_hits_several() -> void:
	hero.loadout.take_special(&"scattergun")
	var foes := [_dummy(Vector3(-2, 0, -9)), _dummy(Vector3(0, 0, -9)), _dummy(Vector3(2, 0, -9))]
	hero.fire()
	assert_eq(_shots().size(), int(WeaponLoadout.stats(&"scattergun")["pellets"]))
	_fly(0.5)
	for f in foes:
		assert_gt(f.hits, 0)


func test_the_last_round_still_fires_the_special() -> void:
	hero.loadout.take_special(&"scattergun")
	hero.loadout.ammo = 1
	hero.fire()
	assert_eq(_shots().size(), int(WeaponLoadout.stats(&"scattergun")["pellets"]))
	assert_eq(hero.loadout.current(), WeaponLoadout.RIFLE)


func test_missiles_curve_onto_one_target_and_spread_over_several() -> void:
	hero.loadout.take_special(&"missile_rack")
	hero.aim_point = Vector3(0, 0, -20)
	var one := _dummy(Vector3(3, 0, -20))
	hero.fire()
	_fly(2.0)
	assert_eq(one.hits, 3, "all three home in")
	assert_true(_shots().is_empty())
	one.hits = 0
	var far := _dummy(Vector3(-5, 0, -21))
	hero.loadout.tick(10.0)
	hero.fire()
	_fly(2.0)
	assert_gt(one.hits, 0)
	assert_gt(far.hits, 0)


func test_missiles_with_no_target_burst_at_the_aim_distance() -> void:
	hero.loadout.take_special(&"missile_rack")
	hero.fire()
	_fly(1.0)
	assert_true(_shots().is_empty())


func test_a_crate_lands_then_arms_whoever_touches_it() -> void:
	var crate := WeaponCrate.new()
	crate.weapon = &"autocannon"
	crate.takers = [hero]
	root.add_child(crate)
	crate.set_physics_process(false)
	crate.tick(0.1)
	assert_eq(hero.loadout.special, &"", "still in the air")
	crate.tick(WeaponCrate.cfg("fall_s"))
	assert_true(crate.has_landed())
	crate.tick(0.1)
	assert_eq(hero.loadout.special, &"autocannon")
	assert_true(crate.is_queued_for_deletion())


func test_a_crate_nobody_wants_goes_away() -> void:
	var crate := WeaponCrate.new()
	crate.weapon = &"autocannon"
	root.add_child(crate)
	crate.set_physics_process(false)
	watch_signals(crate)
	crate.tick(WeaponCrate.cfg("fall_s"))
	crate.tick(WeaponCrate.cfg("stay_s") + 0.1)
	assert_signal_emitted(crate, "expired")


func test_drops_land_on_fair_reachable_ground_and_move_around() -> void:
	var map: GameMap = MAP_SCENE.instantiate()
	map.map_path = "res://data/maps/open_field.json"
	root.add_child(map)
	var drops := WeaponDrops.new()
	drops.map = map
	drops.rng.seed = 3
	root.add_child(drops)
	drops.set_physics_process(false)
	var ends := map.bases().map(func(b: Base) -> Vector3: return b.global_position)
	var before := Vector3.INF
	var seen := {}
	for i in 30:
		var crate := drops.drop()
		assert_not_null(crate)
		var at := crate.global_position
		seen[crate.weapon] = true
		assert_lt(absf(at.distance_to(ends[0]) - at.distance_to(ends[1])), WeaponCrate.cfg("fair_within") + 0.01)
		assert_gt(map.terrain.distance(Vector2(at.x, at.z)), hero.radius)
		for pad in map.pads():
			assert_false(pad.contains(at), "never on a pad, where going for it would also claim")
		if before != Vector3.INF:
			assert_gt(at.distance_to(before), WeaponCrate.cfg("apart") - 0.01)
		before = at
		if i == 2:
			assert_eq(seen.size(), 3, "each weapon once before any repeats")
		crate.free()


func test_drops_stop_at_the_limit() -> void:
	var map: GameMap = MAP_SCENE.instantiate()
	map.map_path = "res://data/maps/open_field.json"
	root.add_child(map)
	var drops := WeaponDrops.new()
	drops.map = map
	root.add_child(drops)
	drops.set_physics_process(false)
	drops.tick(0.1)
	assert_eq(drops.crates().size(), 0)
	for i in 5:
		drops.tick(1000.0)
	assert_eq(drops.crates().size(), int(WeaponCrate.cfg("max_on_map")))


func test_every_special_has_its_words_and_sound() -> void:
	for w in Tuning.get_value("weapon_drops.weapons"):
		var s := WeaponLoadout.stats(w)
		assert_true(s.has("ammo") and s.has("about") and s.has("display_name"), w)
		if s.has("sound"):
			assert_true(ResourceLoader.exists("res://audio/%s.wav" % s["sound"]), w)
	for n in ["weapon_drop", "weapon_pickup"]:
		assert_true(ResourceLoader.exists("res://audio/%s.wav" % n), n)
