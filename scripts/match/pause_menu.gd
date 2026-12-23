class_name PauseMenu
extends CanvasLayer
## Esc (or Start on a gamepad) during a match: resume, restart, change map or difficulty, volume,
## camera shake, and the controls (the start screen shows the same list). Volume and shake are kept in
## user://settings.cfg.

const SETTINGS := "user://settings.cfg"
const CONTROLS := [
	["WASD, Space", "Move, dash. Scroll to zoom, C for the wide view"],
	["Mouse", "Left button fires. Right button sends your troops there, or at the enemy you point at"],
	["1, 2, 3", "Stand on a pad to claim it, then pick a building by number or click"],
	["Squads", "To send just one, pick it with Tab, its number or its card first. X cancels its order"],
	["F", "Hold on your building to upgrade it. Tap at your base to buy the Armory"],
	["R", "Troops near you follow. Hold: call everyone on the map"],
	["E", "Artillery strike where you aim, $150"],
	["G, T", "Buy riflemen, buy a tank. Hold to keep buying"],
	["Q", "Swap weapon, once you buy the Armory at your base"],
]
const GOAL := "Claim pads for money, build on them, and lead the squads they train at the enemy base."

var picker: MapPicker
var flow: MatchFlow
## Where settings are saved; empty: don't touch the disk (tests).
var settings_path := SETTINGS

var _resume: Button
var _volume: HSlider
var _shake: CheckButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	visible = false
	_load_settings()
	_build()


func open() -> void:
	visible = true
	get_tree().paused = true
	_resume.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if (flow != null and flow.is_over()) or (picker != null and picker.visible):
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if (key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ESCAPE, KEY_P]) \
			or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()


func _change_map() -> void:
	close()
	picker.open()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func set_volume(value: float) -> void:
	Sfx.volume = value
	_save_settings()


func set_shake(on: bool) -> void:
	TacticalCamera.shake_scale = 1.0 if on else 0.0
	_save_settings()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if settings_path.is_empty() or cfg.load(settings_path) != OK:
		return
	Sfx.volume = float(cfg.get_value("sound", "volume", 1.0))
	TacticalCamera.shake_scale = float(cfg.get_value("camera", "shake", 1.0))


func _save_settings() -> void:
	if settings_path.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "volume", Sfx.volume)
	cfg.set_value("camera", "shake", TacticalCamera.shake_scale)
	cfg.save(settings_path)


## The controls as a two-column grid, for this menu and the start screen.
static func controls_grid(font_size := 20) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 20)
	grid.add_theme_constant_override(&"v_separation", 4)
	for row in CONTROLS:
		for i in 2:
			var l := Label.new()
			l.text = row[i]
			l.add_theme_font_size_override(&"font_size", font_size)
			l.add_theme_color_override(&"font_color", Side.color_of(Side.PLAYER) if i == 0 else Color(0.85, 0.88, 0.9))
			grid.add_child(l)
	return grid


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.05, 0.85)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 40)
	box.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	box.add_child(row)
	_resume = _button(row, "RESUME", close)
	_button(row, "RESTART", _restart)
	_button(row, "MAP / DIFFICULTY", _change_map)
	var settings := HBoxContainer.new()
	settings.alignment = BoxContainer.ALIGNMENT_CENTER
	settings.add_theme_constant_override(&"separation", 14)
	box.add_child(settings)
	var vol := Label.new()
	vol.text = "VOLUME"
	settings.add_child(vol)
	_volume = HSlider.new()
	_volume.max_value = 1.0
	_volume.step = 0.05
	_volume.value = Sfx.volume
	_volume.custom_minimum_size = Vector2(220, 30)
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.value_changed.connect(set_volume)
	settings.add_child(_volume)
	_shake = CheckButton.new()
	_shake.text = "CAMERA SHAKE"
	_shake.button_pressed = TacticalCamera.shake_scale > 0.0
	_shake.toggled.connect(set_shake)
	settings.add_child(_shake)
	box.add_child(controls_grid())


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 54)
	b.add_theme_font_size_override(&"font_size", 24)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.pressed.connect(action)
	parent.add_child(b)
	return b
