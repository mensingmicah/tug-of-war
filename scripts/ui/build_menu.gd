class_name BuildMenu
extends HBoxContainer
## The choice shown while the hero stands on its own pad with room to build, or at its main base: one
## card per entry with its key, price, what it does, and what it is good and bad against. Click a card
## or press its number.

signal picked(kind: StringName)

var economy: Economy
var side: int = Side.PLAYER
var _shown: Array[StringName] = []
var _costs := {}
var _cards := {}


func _init() -> void:
	visible = false  # the HUD shows it on a pad; until then the start menu is over it
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 10)


## Shows these entries, or hides when there are none.
func show_entries(kinds: Array[StringName]) -> void:
	visible = not kinds.is_empty()
	if kinds == _shown or kinds.is_empty():
		return
	_shown = kinds.duplicate()
	for card in _cards.values():
		card.queue_free()
	_cards.clear()
	for i in kinds.size():
		_add_card(i, kinds[i], entry_stats(kinds[i]))


## A building's or a base upgrade's texts and price.
static func entry_stats(kind: StringName) -> Dictionary:
	return Base.offer_stats(kind) if kind in [Base.ARMORY, Base.TANK] or kind in Base.UPGRADES else PadBuilding.stats(kind)


func _add_card(i: int, kind: StringName, stats: Dictionary) -> void:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	# Five cards only fit side by side when they are narrower.
	var narrow := _shown.size() > 4
	card.custom_minimum_size = Vector2(212, 128) if narrow else Vector2(250, 118)
	card.pressed.connect(func() -> void: picked.emit(kind))
	add_child(card)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 1)
	card.add_child(box)
	_line(box, "%d   %s   $%d" % [i + 1, String(stats["display_name"]).to_upper(), roundi(stats["cost"])], 19 if narrow else 22, Side.color_of(Side.PLAYER))
	_line(box, stats["about"], 15 if narrow else 17, Color.WHITE)
	_line(box, "Good: %s" % stats["good"], 16, Color(0.62, 0.86, 0.55))
	_line(box, "Bad: %s" % stats["bad"], 16, Color(1.0, 0.56, 0.5))
	_cards[kind] = card
	_costs[kind] = float(stats["cost"])


func _process(_delta: float) -> void:
	if not visible or economy == null:
		return
	for kind in _cards:
		_cards[kind].modulate.a = 1.0 if economy.can_afford(side, _costs[kind]) else 0.45


func _line(box: Control, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	box.add_child(l)
