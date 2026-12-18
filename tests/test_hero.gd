extends GutTest
## Hero movement, dash, aim, weapons, damage and respawn (issue #9).

const HERO_SCENE := preload("res://scenes/hero/hero.tscn")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var hero: Hero


class Dummy:
	extends Node3D
	var side: int = Side.ENEMY
	var unit_class: StringName = &"soft"
	var radius := 0.5
	var damage_taken := 0.0

	func _ready() -> void:
		add_to_group(Damage.GROUP)

	func is_alive() -> bool:
		return true

	func take_damage(amount: float, damage_type: StringName) -> void:
		damage_taken += amount * Damage.multiplier(damage_type, unit_class)


func before_each() -> void:
	hero = HERO_SCENE.instantiate()
	hero.player_controlled = false
	add_child_autofree(hero)
	# Shots and blasts go in a holder that is freed with the test.
	hero.projectile_parent = Node3D.new()
	add_child_autofree(hero.projectile_parent)


func _dummy_at(pos: Vector3, side: int = Side.ENEMY) -> Dummy:
	var d := Dummy.new()
	d.side = side
	d.position = pos
	add_child_autofree(d)
	return d


func _run_shot(shot: Projectile, seconds: float) -> void:
	var steps := int(seconds * 60.0)
	for i in steps:
		if not is_instance_valid(shot) or shot.is_queued_for_deletion():
			return
		shot.step(1.0 / 60.0)


# --- Respawn timer (D-032) ---------------------------------------------------------------------

func test_respawn_delay_grows_per_death_and_caps() -> void:
	var base: float = Tuning.get_value("hero.respawn_base_s")
	var step: float = Tuning.get_value("hero.respawn_per_death_s")
	var cap: float = Tuning.get_value("hero.respawn_cap_s")
	assert_eq(Hero.respawn_delay(1), base)
	assert_eq(Hero.respawn_delay(2), minf(base + step, cap))
	assert_eq(Hero.respawn_delay(3), minf(base + 2.0 * step, cap))
	assert_eq(Hero.respawn_delay(20), cap)
	# With today's tuning that is 4, 6, 8, 10, 10 s.
	assert_eq([1, 2, 3, 4, 5].map(Hero.respawn_delay), [4.0, 6.0, 8.0, 10.0, 10.0])


func test_hero_dies_at_zero_health_and_respawns_at_spawn_after_delay() -> void:
	hero.spawn_point = Vector3(0, 0, 38)
	hero.position = Vector3(5, 0, 5)
	watch_signals(hero)
	hero.take_damage(hero.max_health * 10.0, &"bullets")
	assert_false(hero.is_alive())
	assert_eq(hero.deaths, 1)
	assert_signal_emitted_with_parameters(hero, "died", [4.0])
	hero.move_step(Vector2.RIGHT, 1.0)
	assert_eq(hero.position, Vector3(5, 0, 5), "dead hero does not move")
	assert_null(hero.fire(), "dead hero does not fire")
	for i in 39:
		hero.tick(0.1)
	assert_false(hero.is_alive(), "still down at 3.9 s")
	hero.tick(0.2)
	assert_true(hero.is_alive())
	assert_eq(hero.health, hero.max_health)
	assert_eq(hero.position, hero.spawn_point)
	assert_signal_emitted(hero, "respawned")


func test_second_death_waits_longer() -> void:
	hero.take_damage(hero.max_health * 10.0, &"bullets")
	hero.tick(Hero.respawn_delay(1) + 0.01)
	hero.take_damage(hero.max_health * 10.0, &"bullets")
	assert_eq(hero.deaths, 2)
	assert_almost_eq(hero.respawn_left(), 6.0, 0.001)


# --- Weapon swap (D-029) -----------------------------------------------------------------------

func test_swap_takes_the_equip_delay_and_blocks_fire() -> void:
	var swap_s: float = Tuning.get_value("hero.weapon_swap_s")
	var loadout := WeaponLoadout.new()
	assert_eq(loadout.current(), WeaponLoadout.RIFLE, "hero starts with the rifle")
	loadout.unlock(WeaponLoadout.LAUNCHER)
	assert_true(loadout.request_swap())
	assert_true(loadout.is_swapping())
	assert_false(loadout.can_fire(), "cannot fire mid-swap")
	assert_false(loadout.request_swap(), "second swap press is ignored mid-swap")
	loadout.tick(swap_s - 0.05)
	assert_eq(loadout.current(), WeaponLoadout.RIFLE, "old weapon until the delay ends")
	assert_false(loadout.try_fire())
	loadout.tick(0.1)
	assert_eq(loadout.current(), WeaponLoadout.LAUNCHER)
	assert_false(loadout.is_swapping())
	assert_true(loadout.try_fire(), "fires as soon as the swap ends")


func test_swap_cycles_back_to_rifle() -> void:
	var loadout := WeaponLoadout.new()
	loadout.unlock(WeaponLoadout.LAUNCHER)
	loadout.request_swap()
	loadout.tick(10.0)
	loadout.request_swap()
	loadout.tick(10.0)
	assert_eq(loadout.current(), WeaponLoadout.RIFLE)


func test_launcher_is_locked_until_the_armory() -> void:
	var loadout := WeaponLoadout.new()
	assert_eq(loadout.unlocked, [WeaponLoadout.RIFLE] as Array[StringName])
	assert_false(loadout.is_unlocked(WeaponLoadout.LAUNCHER))
	assert_false(loadout.request_swap(), "no swap with only the rifle")
	assert_false(loadout.is_swapping())


func test_launcher_fires_slower_than_rifle() -> void:
	var rifle: float = WeaponLoadout.stats(WeaponLoadout.RIFLE)["fire_interval_s"]
	var launcher: float = WeaponLoadout.stats(WeaponLoadout.LAUNCHER)["fire_interval_s"]
	assert_gt(launcher, rifle)
	var loadout := WeaponLoadout.new()
	assert_true(loadout.try_fire())
	assert_false(loadout.try_fire(), "fire interval gates the next shot")
	loadout.tick(rifle + 0.001)
	assert_true(loadout.try_fire())


# --- Movement and dash (D-026) -----------------------------------------------------------------

func test_moves_on_the_plane_at_move_speed() -> void:
	var speed: float = Tuning.get_value("hero.move_speed")
	hero.move_step(Vector2(1, 1), 1.0)
	assert_almost_eq(hero.position.length(), speed, 0.001, "diagonal is not faster")
	assert_eq(hero.position.y, 0.0, "stays on the ground plane")


func test_stays_inside_bounds() -> void:
	hero.bounds = Rect2(-10, -10, 20, 20)
	hero.move_step(Vector2.RIGHT, 100.0)
	assert_almost_eq(hero.position.x, 10.0 - hero.radius, 0.001)


func test_dash_covers_more_ground_then_goes_on_cooldown() -> void:
	var cooldown: float = Tuning.get_value("hero.dash_cooldown_s")
	var dash_dist: float = float(Tuning.get_value("hero.dash_speed")) * float(Tuning.get_value("hero.dash_duration_s"))
	assert_true(hero.dash(Vector2.LEFT))
	for i in 30:
		hero.move_step(Vector2.ZERO, 1.0 / 60.0)
	assert_almost_eq(hero.position.x, -dash_dist, 0.01)
	assert_false(hero.is_dashing())
	assert_false(hero.dash(Vector2.LEFT), "on cooldown")
	hero.tick(cooldown + 0.01)
	assert_true(hero.dash(Vector2.LEFT), "ready again after the cooldown")


func test_dash_without_move_input_goes_toward_aim() -> void:
	hero.aim_point = Vector3(0, 0, -20)
	hero.dash()
	hero.move_step(Vector2.ZERO, 0.05)
	assert_lt(hero.position.z, 0.0)
	assert_almost_eq(hero.position.x, 0.0, 0.001)


# --- Aim (D-029) -------------------------------------------------------------------------------

func test_mouse_ray_meets_the_ground_plane() -> void:
	var hit: Variant = Hero.ground_point_from_ray(Vector3(0, 10, 10), Vector3(0, -1, -1).normalized())
	assert_almost_eq((hit as Vector3).distance_to(Vector3(0, 0, 0)), 0.0, 0.001)
	assert_null(Hero.ground_point_from_ray(Vector3(0, 10, 0), Vector3(1, 0, 0)), "level ray never lands")


func test_mouse_aim_through_the_tactical_camera_lands_under_the_cursor() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	add_child_autofree(vp)
	var cam := TacticalCamera.new()
	vp.add_child(cam)
	cam.snap_to(Vector3(5, 0, 5))
	var center := Vector2(960, 540)
	var hit: Vector3 = Hero.ground_point_from_ray(cam.project_ray_origin(center), cam.project_ray_normal(center))
	assert_almost_eq(hit.y, 0.0, 0.001)
	assert_almost_eq(hit.x, 5.0, 0.01)
	assert_almost_eq(hit.z, 5.0, 0.01, "screen center is the framed ground point")


func test_right_stick_aims_a_fixed_distance_from_the_hero() -> void:
	var d: float = Tuning.get_value("hero.aim_stick_distance")
	hero.position = Vector3(2, 0, 3)
	var p := hero.aim_from_stick(Vector2(0.3, 0))
	assert_almost_eq(p.distance_to(Vector3(2 + d, 0, 3)), 0.0, 0.001, "direction only; stick tilt does not change range")


# --- Firing ------------------------------------------------------------------------------------

func test_rifle_bullet_hits_the_first_enemy_in_line() -> void:
	var near := _dummy_at(Vector3(0, 0, -8))
	var far := _dummy_at(Vector3(0, 0, -16))
	var friend := _dummy_at(Vector3(0, 0, -4), Side.PLAYER)
	hero.aim_point = Vector3(0, 0, -20)
	var shot := hero.fire()
	assert_not_null(shot)
	_run_shot(shot, 1.0)
	assert_eq(near.damage_taken, float(WeaponLoadout.stats(WeaponLoadout.RIFLE)["damage"]))
	assert_eq(far.damage_taken, 0.0, "a bullet stops at its first hit")
	assert_eq(friend.damage_taken, 0.0, "no friendly fire")


func test_launcher_bursts_at_the_aim_point_with_splash() -> void:
	var stats := WeaponLoadout.stats(WeaponLoadout.LAUNCHER)
	var splash: float = stats["splash_radius"]
	var in_blast := _dummy_at(Vector3(splash * 0.5, 0, -12))
	var outside := _dummy_at(Vector3(splash + 2.0, 0, -12))
	hero.loadout.unlock(WeaponLoadout.LAUNCHER)
	hero.loadout.request_swap()
	hero.tick(10.0)
	hero.aim_point = Vector3(0, 0, -12)
	var shot := hero.fire()
	assert_true(shot.is_explosive())
	_run_shot(shot, 2.0)
	assert_almost_eq(in_blast.damage_taken, float(stats["damage"]) * Damage.multiplier(&"explosives", &"soft"), 0.001)
	assert_eq(outside.damage_taken, 0.0)


func test_rifle_bullet_does_not_reach_past_its_range() -> void:
	var rng: float = WeaponLoadout.stats(WeaponLoadout.RIFLE)["range"]
	var beyond := _dummy_at(Vector3(0, 0, -(rng + 3.0)))
	hero.aim_point = Vector3(0, 0, -100)
	_run_shot(hero.fire(), 3.0)
	assert_eq(beyond.damage_taken, 0.0)


# --- Main scene --------------------------------------------------------------------------------

func test_main_scene_spawns_hero_in_front_of_player_base_with_camera_following() -> void:
	var main: Node3D = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	var h: Hero = main.get_node("Hero")
	var map: GameMap = main.get_node("TestMap")
	var base_pos := LaneGraph.to_world(map.graph.position_of(&"player_base"))
	assert_almost_eq(h.position.distance_to(base_pos), float(Tuning.get_value("hero.spawn_offset")), 0.001)
	assert_lt(h.position.z, base_pos.z, "spawned on the map side of the base")
	assert_eq(main.get_node("Camera").get_node(main.get_node("Camera").target_path), h)
	assert_ne(HeroHud.text_for(h), "")
