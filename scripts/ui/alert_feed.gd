class_name AlertFeed
extends VBoxContainer
## Short lines under the money readout about things the player should react to. Newest at the
## bottom, at most `MAX_LINES`, each fading out after a few seconds. A repeat replaces its old line.

const MAX_LINES := 4
const SHOW_S := 4.0
const GOOD := Color(1.0, 0.76, 0.35)
const BAD := Color(1.0, 0.42, 0.38)
const DIM := Color(0.8, 0.83, 0.87)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 2)


func say(text: String, color: Color = DIM) -> void:
	for old in get_children():
		if (old as Label).text == text:
			_drop(old)
	while get_child_count() >= MAX_LINES:
		_drop(get_child(0))
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", 22)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override(&"outline_size", 6)
	add_child(l)
	if is_inside_tree():
		var tween := l.create_tween()
		tween.tween_interval(SHOW_S)
		tween.tween_property(l, "modulate:a", 0.0, 0.6)
		tween.tween_callback(l.queue_free)


func _drop(line: Node) -> void:
	remove_child(line)
	line.queue_free()
