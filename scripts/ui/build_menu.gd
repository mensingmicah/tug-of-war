class_name BuildMenu
extends HBoxContainer
## The choice shown while the hero stands on its own empty pad: one card per building with its key,
## price, what it does, and what it is good and bad against. Click a card or press its number.

signal picked(kind: StringName)

var economy: Economy
var side: int = Side.PLAYER
var _cards := {}


func _init() -> void:
	visible = false  # the HUD shows it on a pad; until then the start menu is over it
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 10)
	var options := HeroInteraction.build_options()
	for i in options.size():
		var kind := options[i]
		var stats := PadBuilding.stats(kind)
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(250, 118)
		card.pressed.connect(func() -> void: picked.emit(kind))
		add_child(card)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override(&"separation", 1)
		card.add_child(box)
		_line(box, "%d   %s   $%d" % [i + 1, String(stats["display_name"]).to_upper(), roundi(stats["cost"])], 23, Side.color_of(Side.PLAYER))
		_line(box, stats["about"], 18, Color.WHITE)
		_line(box, "Good: %s" % stats["good"], 17, Color(0.62, 0.86, 0.55))
		_line(box, "Bad: %s" % stats["bad"], 17, Color(1.0, 0.56, 0.5))
		_cards[kind] = card


func _process(_delta: float) -> void:
	if not visible or economy == null:
		return
	for kind in _cards:
		_cards[kind].modulate.a = 1.0 if economy.can_afford(side, PadBuilding.cost_of(kind)) else 0.45


func _line(box: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	box.add_child(l)
