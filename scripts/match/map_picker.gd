class_name MapPicker
extends CanvasLayer
## The start screen: map and difficulty. Shown over a paused match at launch, and any time with M. Picking a map
## starts a fresh match on it; the choice then holds for every restart until it is changed.

## Every map, in menu order: its data file, name and one line about it, and its own light if it has one.
const MAPS := [
	{"path": "res://data/maps/open_field.json", "name": "OPEN BATTLEFIELD", "about": "No roads. Ridges, ruins and canal crossings shape the fight."},
	{"path": "res://data/maps/temple_city.json", "name": "TEMPLE CITY", "about": "Street fighting in the Called's capital. Concrete bastions, alleys and the temple square.", "lighting": "res://art_kit/temple_city/city_lighting.tscn"},
]

## Map data file for the next match. Static, so it survives the scene reload a restart does.
static var selected: String = MAPS[0]["path"]
## True once the player has picked a map since launch, so restarts skip the screen.
static var has_picked := false

var _buttons: Array[Button] = []
var _levels := {}


## The picked map's own lighting scene, or null for the default daylight.
static func lighting() -> PackedScene:
	for entry in MAPS:
		if entry["path"] == selected and entry.has("lighting"):
			return load(entry["lighting"])
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	visible = false
	_build()
	# Only for a real run of the game: tests and timing scenes put the main scene inside their own.
	if not has_picked and get_tree().current_scene == get_parent():
		open.call_deferred()


func open() -> void:
	visible = true
	get_tree().paused = true
	_show_level()
	for i in MAPS.size():
		if MAPS[i]["path"] == selected:
			_buttons[i].grab_focus()


## Sets how hard the next match is. Picking a map starts it.
func set_difficulty(level: StringName) -> void:
	Difficulty.selected = level
	Sfx.play("click")
	_show_level()


func _show_level() -> void:
	for level in _levels:
		(_levels[level] as Button).button_pressed = level == Difficulty.selected


## Starts a fresh match on map `index`.
func pick(index: int) -> void:
	selected = MAPS[index]["path"]
	has_picked = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var toggle := (key != null and key.pressed and not key.echo and key.physical_keycode == KEY_M) \
		or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_BACK)
	if not visible:
		if toggle:
			get_viewport().set_input_as_handled()
			open()
		return
	if key != null and key.pressed and not key.echo and key.keycode >= KEY_1 and key.keycode < KEY_1 + MAPS.size():
		get_viewport().set_input_as_handled()
		pick(key.keycode - KEY_1)
	elif has_picked and toggle:
		# Back to the match it was opened over. An ended match stays paused behind its end screen.
		get_viewport().set_input_as_handled()
		visible = false
		var flow := get_parent().get_node_or_null("MatchFlow") as MatchFlow
		get_tree().paused = flow != null and flow.is_over()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.05, 0.82)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 14)
	center.add_child(box)
	_label(box, "CHOOSE DIFFICULTY, THEN A MAP", 40, Color.WHITE)
	_label(box, PauseMenu.GOAL, 20, Color(0.72, 0.76, 0.8))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	box.add_child(row)
	for level in Difficulty.LEVELS:
		var choice := Button.new()
		choice.text = String(level).to_upper()
		choice.toggle_mode = true
		choice.custom_minimum_size = Vector2(160, 48)
		choice.add_theme_font_size_override(&"font_size", 22)
		choice.pressed.connect(set_difficulty.bind(level))
		row.add_child(choice)
		_levels[level] = choice
	_show_level()
	for i in MAPS.size():
		var b := Button.new()
		b.text = "%d   %s" % [i + 1, MAPS[i]["name"]]
		b.custom_minimum_size = Vector2(620, 64)
		b.add_theme_font_size_override(&"font_size", 28)
		b.pressed.connect(pick.bind(i))
		box.add_child(b)
		_buttons.append(b)
		_label(box, MAPS[i]["about"], 20, Color(0.72, 0.76, 0.8))
	box.add_child(HSeparator.new())
	var grid := PauseMenu.controls_grid(18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	_label(box, "Esc or P pauses. M changes map or difficulty.", 18, Color(0.72, 0.76, 0.8))


func _label(parent: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	parent.add_child(l)
