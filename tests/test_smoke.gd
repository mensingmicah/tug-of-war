extends GutTest
## Smoke tests for the project skeleton (issue #7).

const ACTIONS := [
	"move_left", "move_right", "move_forward", "move_back",
	"aim_left", "aim_right", "aim_up", "aim_down",
	"fire", "dash", "swap_weapon", "ability", "interact", "rally", "charge",
]
# Mouse aim is read from the cursor in code, so aim_* actions are gamepad-only.
const GAMEPAD_ONLY := ["aim_left", "aim_right", "aim_up", "aim_down"]


func test_engine_is_pinned_4_6() -> void:
	var v := Engine.get_version_info()
	assert_eq([v.major, v.minor], [4, 6], "ADR 0001 pins Godot 4.6.x")


func test_tuning_loads_placeholder_values() -> void:
	assert_true(Tuning.data.size() > 0, "tuning.json parsed")
	assert_gt(float(Tuning.get_value("hero.weapon_swap_s")), 0.0)
	assert_eq(Tuning.get_value("hero.respawn_cap_s"), 10.0)
	assert_eq(Tuning.get_value("damage_multipliers.explosives.armored"), 1.5)
	assert_false(Tuning.has_value("hero.no_such_key"))


func test_input_map_has_every_control() -> void:
	for action in ACTIONS:
		assert_true(InputMap.has_action(action), "input action %s exists" % action)
		if not InputMap.has_action(action):
			continue
		var has_pad := false
		var has_kbm := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
			elif ev is InputEventKey or ev is InputEventMouseButton:
				has_kbm = true
		assert_true(has_pad, "%s has a gamepad binding" % action)
		if action not in GAMEPAD_ONLY:
			assert_true(has_kbm, "%s has a keyboard or mouse binding" % action)


func test_main_scene_loads() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	assert_not_null(scene, "main scene loads")
