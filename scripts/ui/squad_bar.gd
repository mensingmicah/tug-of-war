class_name SquadBar
extends HBoxContainer
## One card per squad (SquadOrders) along the bottom: its key, where it comes from, how many units it
## has and whether they hold a spot. Click a card to select it.

const REFRESH_S := 0.15

var orders: SquadOrders
var _left := 0.0
var _cards: Array[Button] = []
var _assault: Assault
var _assault_card: Button


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 6)


## The all-out attack's button, lit when it can be bought.
func add_assault(assault: Assault) -> void:
	_assault = assault
	_assault_card = add_action(assault.label(), func() -> void: assault.launch())
	_assault_card.custom_minimum_size.x = 150


## Puts a button in front of the squad cards.
func add_action(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(118, 58)
	b.add_theme_font_size_override(&"font_size", 17)
	b.pressed.connect(action)
	add_child(b)
	move_child(b, 0)
	return b


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0 or orders == null:
		return
	_left = REFRESH_S
	refresh()


func refresh() -> void:
	if _assault != null:
		_assault_card.text = _assault.label()
		_assault_card.modulate = Color(1.0, 0.7, 0.3) if _assault.can_launch() or _assault.is_on() else Color(1, 1, 1, 0.55)
	var list := orders.squads()
	while _cards.size() < list.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(118, 58)
		b.add_theme_font_size_override(&"font_size", 17)
		b.pressed.connect(_pick.bind(_cards.size()))
		add_child(b)
		_cards.append(b)
	for i in _cards.size():
		_cards[i].visible = i < list.size()
		if i < list.size():
			_cards[i].text = card_text(i, list[i])
			_cards[i].modulate = Side.color_of(Side.PLAYER).lightened(0.3) if list[i] == orders.selected else Color.WHITE


static func card_text(i: int, site: OwnedSite) -> String:
	var place := "Home" if site is Base else MatchFeel.site_name(site.node_id).replace(" pad", "")
	var tanks := 0
	var units := site.squad()
	for u in units:
		tanks += int(u.kind == Unit.VEHICLE)
	var what := "%d rifles" % (units.size() - tanks)
	if tanks > 0:
		what = "%d tanks" % tanks if tanks == units.size() else "%s, %d tanks" % [what, tanks]
	return "%d  %s\n%s%s" % [i + 1, place, what, "  >" if site.is_ordered() else ""]


func _pick(i: int) -> void:
	var list := orders.squads()
	if i < list.size():
		orders.select(list[i])
