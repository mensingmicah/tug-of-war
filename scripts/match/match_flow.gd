class_name MatchFlow
extends CanvasLayer
## Win, lose and restart (D-032, issue #14). The match ends the moment a base is destroyed: the
## player wins when the other side's base falls and loses when their own does. The game pauses
## behind an end screen with the result and match time; R, Enter or the gamepad's Start button
## reloads the scene for a fresh match.
##
## Each finished match appends one line to `log_path` (CSV: finished_at, result, length_s,
## player_pads, enemy_pads, hero_deaths, map) and prints it, for tuning match length (5 to 8 minutes).

signal ended(result: int, length_s: float)

enum Result { NONE, WIN, LOSE }

const LOG_PATH := "user://match_log.csv"
const LOG_HEADER := "finished_at,result,length_s,player_pads,enemy_pads,hero_deaths,map"

var player_side: int = Side.PLAYER
## Pads counted in the log line, and the hero whose deaths are logged. Both optional.
var pads: Array[Pad] = []
var hero: Hero
## The map being played, for the log line.
var map_name := ""
## Where match lines go; empty: don't write a file.
var log_path := LOG_PATH
## Pause the tree when the match ends (off in tests).
var pause_on_end := true

var result: int = Result.NONE
## Seconds of play so far; stops when the match ends.
var elapsed := 0.0

var _screen: Control
var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_screen()


## Ends the match when any of `bases` is destroyed.
func watch(bases: Array[Base]) -> void:
	for b in bases:
		b.destroyed.connect(_on_base_destroyed.bind(b))


## The result for the player when `fallen_side`'s base is destroyed.
static func result_for(fallen_side: int, for_side: int) -> int:
	return Result.LOSE if fallen_side == for_side else Result.WIN


## "m:ss", e.g. 372.4 -> "6:12".
static func format_time(seconds: float) -> String:
	var s := floori(seconds)
	return "%d:%02d" % [s / 60, s % 60]


func is_over() -> bool:
	return result != Result.NONE


func tick(delta: float) -> void:
	if not is_over():
		elapsed += delta


func _physics_process(delta: float) -> void:
	tick(delta)


func _on_base_destroyed(base: Base) -> void:
	finish(result_for(base.side, player_side))


## Ends the match with `r` (Result.WIN or Result.LOSE). Only the first call counts.
func finish(r: int) -> void:
	if is_over():
		return
	result = r
	var line := log_line()
	print("Match: ", line)
	if not log_path.is_empty():
		append_log(log_path, line)
	_show_screen()
	if pause_on_end and is_inside_tree():
		get_tree().paused = true
	ended.emit(result, elapsed)


## This match's log line (see LOG_HEADER).
func log_line() -> String:
	var counts := {Side.PLAYER: 0, Side.ENEMY: 0}
	for p in pads:
		if is_instance_valid(p) and counts.has(p.side):
			counts[p.side] += 1
	return "%s,%s,%.1f,%d,%d,%d,%s" % [
		Time.get_datetime_string_from_system(false, true),
		"win" if result == Result.WIN else "lose",
		elapsed,
		counts[Side.PLAYER],
		counts[Side.ENEMY],
		hero.deaths if hero != null and is_instance_valid(hero) else 0,
		map_name,
	]


## Appends `line` to the CSV at `path`, writing the header first if the file is new. A log
## from before the map column gets the new header; its old lines just have no map.
static func append_log(path: String, line: String) -> void:
	var exists := FileAccess.file_exists(path)
	if exists:
		var text := FileAccess.get_file_as_string(path)
		var head := text.get_slice("\n", 0)
		if head != LOG_HEADER and LOG_HEADER.begins_with(head):
			var fix := FileAccess.open(path, FileAccess.WRITE)
			if fix != null:
				fix.store_string(LOG_HEADER + text.substr(head.length()))
				fix.close()
	var f := FileAccess.open(path, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if f == null:
		push_warning("MatchFlow: cannot write %s" % path)
		return
	if exists:
		f.seek_end()
	else:
		f.store_line(LOG_HEADER)
	f.store_line(line)


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not is_over():
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if (key != null and key.pressed and not key.echo and key.keycode in [KEY_R, KEY_ENTER, KEY_KP_ENTER]) \
			or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		restart()


## The end screen text for the current result.
func screen_text() -> String:
	var head := "VICTORY" if result == Result.WIN else "DEFEAT"
	var sub := "The sect's base has fallen." if result == Result.WIN else "Your base has fallen."
	return "%s\n%s\nMatch time %s\n\nPress R, Enter or Start to play again, or M to change maps" % [head, sub, format_time(elapsed)]


func _build_screen() -> void:
	_screen = ColorRect.new()
	_screen.name = "EndScreen"
	(_screen as ColorRect).color = Color(0.05, 0.06, 0.08, 0.7)
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.visible = false
	add_child(_screen)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 40)
	_screen.add_child(_label)


func _show_screen() -> void:
	if _label == null:
		return
	_label.text = screen_text()
	_label.add_theme_color_override(&"font_color", Side.color_of(Side.PLAYER if result == Result.WIN else Side.ENEMY).lightened(0.2))
	_screen.visible = true
