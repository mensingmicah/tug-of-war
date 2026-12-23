class_name SquadBar
extends HFlowContainer
## One card per squad (SquadOrders) along the bottom: its key, where it comes from, how many units it
## has and whether they hold a spot. Click a card to select it. In a narrow window the cards wrap into more
## rows, so they never cover the health panel.

const REFRESH_S := 0.15
const GAP := 6
## Room kept free on the left for the health panel.
const LEFT_ROOM := 600.0
const CARD := Vector2(118, 58)

var orders: SquadOrders
var _left := 0.0
var _cards: Array[Button] = []
var _reserves: Reinforcements
## The buttons that buy troops, by unit kind.
var _buy := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = FlowContainer.ALIGNMENT_END
	add_theme_constant_override(&"h_separation", GAP)
	add_theme_constant_override(&"v_separation", GAP)


## The buttons that buy troops, lit when they can. Holding one keeps buying.
func add_reinforcements(reserves: Reinforcements) -> void:
	_reserves = reserves
	for kind in [Unit.VEHICLE, Unit.INFANTRY]:
		var b := add_action(Reinforcements.label(kind), func() -> void: pass)
		b.button_down.connect(reserves.hold.bind(kind))
		b.button_up.connect(reserves.release)
		_buy[kind] = b


## Puts a button in front of the squad cards.
func add_action(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD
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


## As wide as the cards need, up to the room there is.
func _fit() -> void:
	var need := -float(GAP)
	for c in get_children():
		if c.visible:
			need += c.custom_minimum_size.x + GAP
	custom_minimum_size.x = clampf(need, 0.0, maxf(get_viewport_rect().size.x - LEFT_ROOM, 2.0 * CARD.x + GAP + 32.0))


func refresh() -> void:
	for kind in _buy:
		_buy[kind].modulate = Color(1.0, 0.7, 0.3) if _reserves.problem(kind) == "" else Color(1, 1, 1, 0.55)
	var list := orders.squads()
	while _cards.size() < list.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = CARD
		b.add_theme_font_size_override(&"font_size", 17)
		b.pressed.connect(_pick.bind(_cards.size()))
		add_child(b)
		_cards.append(b)
	for i in _cards.size():
		_cards[i].visible = i < list.size()
		if i < list.size():
			_cards[i].text = card_text(i, list[i])
			_cards[i].modulate = Side.color_of(Side.PLAYER).lightened(0.3) if list[i] == orders.selected else Color.WHITE
	_fit()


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
