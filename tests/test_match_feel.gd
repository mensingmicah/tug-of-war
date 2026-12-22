extends GutTest
## Difficulty, alerts, sound, shake and the minimap (issue #37).

const MAIN_SCENE := preload("res://scenes/main.tscn")

var main: Node3D
var hero: Hero
var enemy: EnemyCommander
var alerts: AlertFeed


func before_each() -> void:
	main = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	hero = main.get_node("Hero")
	hero.player_controlled = false
	enemy = main.get_node("EnemyCommander")
	alerts = main.get_node("HeroHud").alerts


func after_each() -> void:
	Difficulty.selected = &"normal"


func _said(part: String) -> bool:
	return alerts.get_children().any(func(l: Node) -> bool: return (l as Label).text.contains(part))


func test_every_sound_file_the_code_plays_exists() -> void:
	var used := {}
	var pattern := RegEx.create_from_string('Sfx\\.play\\(("[a-z_]+"[^)]*)\\)')
	var names := RegEx.create_from_string('"([a-z_]+)"')
	for path in ["match/match_feel", "match/map_picker", "combat/projectile", "combat/strike", "units/unit", "map/pad_building", "map/base"]:
		var text := FileAccess.get_file_as_string("res://scripts/%s.gd" % path)
		for call in pattern.search_all(text):
			for n in names.search_all(call.get_string(1)):
				used[n.get_string(1)] = true
	assert_gt(used.size(), 12)
	for n in used:
		assert_true(ResourceLoader.exists("res://audio/%s.wav" % n), n)


func test_sounds_fade_with_distance() -> void:
	assert_eq(Sfx.loudness(5.0), 1.0)
	assert_eq(Sfx.loudness(200.0), 0.0)
	assert_false(Sfx.play("collapse", Sfx.focus + Vector3(500, 0, 0)), "too far to hear")


func test_shake_fades_with_distance_and_can_be_turned_off() -> void:
	var cam: TacticalCamera = main.get_node("Camera")
	TacticalCamera.shake_active(1.0, cam.ground_focus() + Vector3(300, 0, 0))
	assert_eq(cam._trauma, 0.0)
	TacticalCamera.shake_active(1.0, cam.ground_focus())
	assert_almost_eq(cam._trauma, 1.0, 0.001)
	TacticalCamera.shake_scale = 0.0
	cam._process(0.01)
	assert_eq(cam.h_offset, 0.0)
	TacticalCamera.shake_scale = 1.0


func test_difficulty_only_changes_the_sect() -> void:
	var economy: Economy = main.get_node("Economy")
	var proctor: Proctor = main.get_node("Proctor")
	var player_income := economy.income_per_s(Side.PLAYER)
	Difficulty.selected = &"easy"
	Difficulty.apply(enemy, proctor, economy)
	var easy := economy.income_per_s(Side.ENEMY)
	var easy_aim := proctor.aim_error_deg
	Difficulty.selected = &"hard"
	Difficulty.apply(enemy, proctor, economy)
	assert_gt(economy.income_per_s(Side.ENEMY), easy)
	assert_lt(proctor.aim_error_deg, easy_aim)
	assert_eq(economy.income_per_s(Side.PLAYER), player_income)


func test_no_attack_during_the_grace_period() -> void:
	assert_gt(enemy.grace_left, 0.0)
	watch_signals(enemy)
	var root := enemy.units_root
	for i in 12:
		var u := Unit.new()
		u.setup(Unit.INFANTRY, Side.ENEMY)
		root.add_child(u)
		u.global_position = Vector3(i, 0, -30)
	enemy.think()
	assert_signal_not_emitted(enemy, "pushed")
	enemy.grace_left = 0.0
	enemy.think()
	assert_signal_emitted(enemy, "pushed")


func test_alerts_say_what_happened() -> void:
	var pad: Pad = enemy.sites[&"pad_mid"]
	pad.side = Side.PLAYER
	assert_true(_said("Middle pad claimed"))
	pad.side = Side.NEUTRAL
	assert_true(_said("Middle pad lost"))
	enemy.hero.take_damage(1.0e6, &"bullets")
	assert_true(_said("Proctor down"))
	assert_true(alerts.get_child_count() <= AlertFeed.MAX_LINES)


func test_denied_purchases_say_the_price() -> void:
	var hi: HeroInteraction = main.get_node("HeroInteraction")
	hi.economy.try_spend(Side.PLAYER, hi.economy.money(Side.PLAYER))
	hero.position = hi.base.position + Vector3(0, 0, -6)
	hi.press()
	hi.release()
	assert_true(_said("Armory costs"))


func test_hero_hears_about_its_hits() -> void:
	watch_signals(hero)
	var foe := Unit.new()
	foe.setup(Unit.INFANTRY, Side.ENEMY)
	enemy.units_root.add_child(foe)
	foe.set_physics_process(false)
	foe.global_position = hero.global_position + Vector3(0, 0, -5)
	hero.aim_point = foe.global_position
	var shot := hero.fire()
	shot.step(0.2)
	assert_signal_emitted_with_parameters(hero, "landed_hit", [foe, false])


func test_minimap_puts_the_map_corners_in_its_corners() -> void:
	var m := main.find_child("*", true, false)
	for n in main.get_node("HeroHud").get_child(0).get_children():
		if n is Minimap:
			m = n
	var mm := m as Minimap
	assert_not_null(mm)
	assert_eq(mm.to_map(-mm.map.size * 0.5), Vector2.ZERO)
	assert_eq(mm.to_map(mm.map.size * 0.5), mm.size)
