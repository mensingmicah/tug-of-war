extends GutTest
## Pausing, resuming and the saved settings (issue #37).

const FILE := "user://test_settings.cfg"

var menu: PauseMenu


func before_each() -> void:
	menu = PauseMenu.new()
	menu.settings_path = FILE
	add_child_autofree(menu)


func after_each() -> void:
	get_tree().paused = false
	Sfx.volume = 1.0
	TacticalCamera.shake_scale = 1.0
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


func _press(key: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	menu._unhandled_input(e)


func test_escape_pauses_and_resumes() -> void:
	_press(KEY_ESCAPE)
	assert_true(menu.visible)
	assert_true(get_tree().paused)
	_press(KEY_ESCAPE)
	assert_false(menu.visible)
	assert_false(get_tree().paused)


func test_stays_shut_after_the_match_ends() -> void:
	var flow := MatchFlow.new()
	flow.log_path = ""
	flow.pause_on_end = false
	add_child_autofree(flow)
	flow.finish(MatchFlow.Result.WIN)
	menu.flow = flow
	_press(KEY_ESCAPE)
	assert_false(menu.visible)


func test_settings_are_remembered() -> void:
	menu.set_volume(0.4)
	menu.set_shake(false)
	Sfx.volume = 1.0
	TacticalCamera.shake_scale = 1.0
	menu._load_settings()
	assert_almost_eq(Sfx.volume, 0.4, 0.001)
	assert_eq(TacticalCamera.shake_scale, 0.0)
