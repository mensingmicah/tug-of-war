class_name HeroHud
extends CanvasLayer
## The hero's HUD: a status panel bottom-left (health bar, weapon and swap progress, dash
## cooldown), money and income top-centre, what Interact does here as a prompt bottom-centre,
## squad status bottom-right, and a respawn countdown in the middle while dead. Built in code
## from plain Controls; colors are the side palette, the font comes from the project theme.

const PANEL_BG := Color(0.04, 0.05, 0.06, 0.72)
const RULE := Color(1.0, 0.65, 0.1, 0.9)
const DIM := Color(0.72, 0.76, 0.8)

var hero: Hero
var economy: Economy
var interaction: HeroInteraction
var command: SquadCommand
var orders: SquadOrders
var build_menu: BuildMenu

var _health_fill: ColorRect
var _health_back: ColorRect
var _health_text: Label
var _weapon: Label
var _swap_fill: ColorRect
var _dash: Label
var _dash_fill: ColorRect
var _strike: Label
var _strike_fill: ColorRect
var _money: Label
var _income: Label
var _prompt: Label
var _prompt_panel: PanelContainer
var _squad: Label
var _respawn: Label
var _health_shown := 1.0
var _hurt: TextureRect
var _marked: Pad
var _hurt_flash := 0.0
var _last_health := INF
## Alert lines under the money readout (MatchFeel writes to it).
var alerts := AlertFeed.new()


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hurt(root)
	_build_status(root)
	alerts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	alerts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	alerts.offset_top = 92
	root.add_child(alerts)
	_build_money(root)
	_build_prompt(root)
	_build_squad(root)
	_respawn = _label(root, "", 44, Color.WHITE)
	_respawn.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_respawn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_respawn.grow_vertical = Control.GROW_DIRECTION_BOTH


func _process(delta: float) -> void:
	if hero == null:
		return
	var accent := Side.color_of(hero.side)
	if hero.health < _last_health and _last_health != INF:
		_hurt_flash = 1.0
	_last_health = hero.health
	_hurt_flash = maxf(0.0, _hurt_flash - delta * 2.5)
	var low := clampf(1.0 - hero.health / (hero.max_health * 0.4), 0.0, 1.0) if hero.is_alive() else 0.0
	_hurt.modulate.a = maxf(_hurt_flash * 0.45, low * 0.7)
	var tank := hero.driving
	var shown := tank.health if tank != null else hero.health
	var full := tank.max_health if tank != null else hero.max_health
	var frac := clampf(shown / maxf(full, 1.0), 0.0, 1.0) if hero.is_alive() else 0.0
	_health_shown = lerpf(_health_shown, frac, 1.0 - exp(-10.0 * delta))
	_health_fill.size.x = _health_back.size.x * _health_shown
	_health_fill.color = accent if frac > 0.3 else Color(0.9, 0.2, 0.15)
	_health_text.text = "%d / %d" % [ceili(shown), roundi(full)] if hero.is_alive() else "DOWN"
	var weapon := "TANK GUN" if tank != null else "CANNON" if hero.mounted != null else hero.loadout.label().to_upper()
	if hero.loadout.is_swapping():
		weapon = "%s  >  %s" % [weapon, WeaponLoadout.display_name(hero.loadout.swap_target()).to_upper()]
		var total: float = Tuning.get_value("hero.weapon_swap_s")
		_swap_fill.size.x = 150.0 * (1.0 - clampf(hero.loadout.swap_remaining() / maxf(total, 0.01), 0.0, 1.0))
	else:
		_swap_fill.size.x = 0.0
	_weapon.text = weapon
	var dash_left := hero.dash_cooldown_left()
	var dash_total: float = Tuning.get_value("hero.dash_cooldown_s" if tank == null else "tank.boost_cooldown_s")
	var dash_word := "DASH" if tank == null else "RAM"
	_dash.text = "%s  READY" % dash_word if dash_left <= 0.0 else "%s  %.1f" % [dash_word, dash_left]
	_dash.modulate = Color.WHITE if dash_left <= 0.0 else Color(1, 1, 1, 0.55)
	_dash_fill.size.x = 150.0 * (1.0 - clampf(dash_left / maxf(dash_total, 0.01), 0.0, 1.0))
	_dash_fill.color = accent
	var strike_left := hero.strike_cooldown_left()
	var cost: float = Tuning.get_value("strike.cost")
	var affordable := economy != null and economy.can_afford(hero.side, cost)
	_strike.text = "STRIKE  $%d" % roundi(cost) if strike_left <= 0.0 else "STRIKE  %.0f" % ceilf(strike_left)
	_strike.modulate = Color.WHITE if strike_left <= 0.0 and affordable else Color(1, 1, 1, 0.55)
	_strike_fill.size.x = 150.0 * (1.0 - clampf(strike_left / float(Tuning.get_value("strike.cooldown_s")), 0.0, 1.0))
	_strike_fill.color = accent
	if economy != null:
		_money.text = "$%d" % floori(economy.money(hero.side))
		_income.text = "+%.1f / s" % economy.income_per_s(hero.side)
	var entries: Array[StringName] = interaction.menu() if interaction != null else [] as Array[StringName]
	if build_menu != null:
		build_menu.show_entries(entries)
	_mark_slot()
	# The cards say it all, unless there is a cannon to use.
	var p := interaction.prompt() if interaction != null and (entries.is_empty() or interaction.cannon_here() != null or interaction.tank_here() != null) else ""
	_prompt_panel.visible = not p.is_empty()
	_prompt.text = p
	_squad.text = command.status_text() if command != null else ""
	if orders != null and orders.selected != null:
		_squad.text = "Right click: send this squad, or attack what you point at   X: cancel its order\n" + _squad.text
	elif orders != null and _squad.text.is_empty():
		_squad.text = "Right click: send everyone, or attack what you point at\nTab: pick one squad"
	_respawn.text = "" if hero.is_alive() else "RESPAWNING  %.1f" % hero.respawn_left()


# Lights the footing the next building would go on.
func _mark_slot() -> void:
	var pad := interaction.pad_here() if interaction != null and interaction.can_build_here() else null
	if _marked != null and is_instance_valid(_marked) and _marked != pad:
		_marked.show_slot(-1)
	_marked = pad
	if pad != null:
		pad.show_slot(pad.free_slot_near(hero.global_position))


## Money line, e.g. "Money $150 (+5.0/s)".
static func money_text(e: Economy, side: int) -> String:
	return "Money $%d (+%.1f/s)" % [floori(e.money(side)), e.income_per_s(side)]


## A plain-text readout of a hero's current state.
static func text_for(h: Hero) -> String:
	var lines: Array[String] = []
	if h.is_alive():
		lines.append("Health %d / %d" % [ceili(h.health), roundi(h.max_health)])
	else:
		lines.append("Respawning in %.1f s" % h.respawn_left())
	var weapon := String(h.loadout.current()).capitalize()
	if h.loadout.is_swapping():
		weapon = "%s -> %s (%.1f s)" % [weapon, String(h.loadout.swap_target()).capitalize(), h.loadout.swap_remaining()]
	lines.append("Weapon: " + weapon)
	lines.append("Dash: ready" if h.dash_cooldown_left() <= 0.0 else "Dash: %.1f s" % h.dash_cooldown_left())
	return "\n".join(lines)


func _panel_style(left_rule := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = RULE
	sb.border_width_left = 3 if left_rule else 0
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _bar(parent: Control, width: float, height: float, back: Color) -> Array:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, height)
	parent.add_child(holder)
	var bg := ColorRect.new()
	bg.color = back
	bg.size = Vector2(width, height)
	holder.add_child(bg)
	var fill := ColorRect.new()
	fill.size = Vector2(width, height)
	holder.add_child(fill)
	return [bg, fill]


## Adds the minimap, top right.
func add_minimap(map: GameMap, rival: Hero) -> void:
	var m := Minimap.new()
	m.map = map
	m.hero = hero
	m.rival = rival
	m.orders = orders
	get_child(0).add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 20)


## Arrows at the screen edge toward enemies and open pads just out of view.
func add_edge_marks(map: GameMap) -> void:
	var marks := EdgeMarks.new()
	marks.hero = hero
	marks.map = map
	get_child(0).add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The mid-match boss's bar. The alert lines move down to make room for it.
func add_boss_bar(director: BossDirector) -> void:
	var bar := BossBar.new()
	bar.director = director
	get_child(0).add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	bar.offset_top = 108
	bar.visibility_changed.connect(func() -> void: alerts.offset_top = 156 if bar.visible else 92)


## Squad cards, build cards and the front bar.
func add_command_ui(map_orders: SquadOrders, reserves: Reinforcements = null) -> void:
	orders = map_orders
	var root := get_child(0)
	var bar := SquadBar.new()
	bar.orders = orders
	if command != null:
		bar.add_action("CALL ALL\nhold R", func() -> void: command.horn())
	if reserves != null:
		bar.add_reinforcements(reserves)
	root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -28
	bar.offset_bottom = -28
	# The hint sits on top of the cards, however many rows they take.
	bar.resized.connect(func() -> void:
		_squad.offset_bottom = -42.0 - bar.size.y
		_squad.offset_top = _squad.offset_bottom - _squad.get_minimum_size().y)
	build_menu = BuildMenu.new()
	build_menu.economy = economy
	build_menu.side = hero.side
	build_menu.picked.connect(func(kind: StringName) -> void: interaction.pick(kind))
	root.add_child(build_menu)
	build_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	build_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	build_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	build_menu.offset_bottom = -150
	var front := FrontBar.new()
	front.economy = economy
	root.add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	front.offset_top = 84
	front.offset_bottom = 94
	alerts.offset_top = 104
	var coach := Coach.new()
	coach.add_theme_stylebox_override(&"panel", _panel_style())
	root.add_child(coach)
	coach.position = Vector2(28, 28)
	coach.watch(interaction, command, orders)
	if reserves != null:
		coach.watch_reinforcements(reserves)


## A button under the minimap, so pausing doesn't depend on knowing the key.
func add_pause_button(action: Callable) -> void:
	var b := Button.new()
	b.text = "PAUSE  (P)"
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", 20)
	b.pressed.connect(action)
	get_child(0).add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	b.offset_top += 244
	b.offset_bottom += 244


# Red edges when hit, and steady while badly hurt.
func _build_hurt(root: Control) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.8, 0.05, 0.05, 0.0))
	g.set_color(1, Color(0.8, 0.05, 0.05, 0.9))
	g.set_offset(0, 0.62)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	_hurt = TextureRect.new()
	_hurt.texture = tex
	_hurt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.modulate.a = 0.0
	root.add_child(_hurt)


func _build_status(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _panel_style())
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.position = Vector2(28, -28)
	panel.offset_left = 28
	panel.offset_bottom = -28
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	panel.add_child(box)
	_label(box, "TASK FORCE DANBURY  //  COMMANDER", 14, DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	box.add_child(row)
	var bars := _bar(row, 260, 14, Color(1, 1, 1, 0.1))
	_health_back = bars[0]
	_health_fill = bars[1]
	_health_text = _label(row, "", 18, Color.WHITE)
	_health_text.custom_minimum_size.x = 90
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override(&"separation", 24)
	box.add_child(row2)
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override(&"separation", 2)
	row2.add_child(wcol)
	_weapon = _label(wcol, "", 24, Color.WHITE)
	_swap_fill = _bar(wcol, 150, 3, Color(1, 1, 1, 0.08))[1]
	_swap_fill.color = Color.WHITE
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override(&"separation", 2)
	row2.add_child(dcol)
	_dash = _label(dcol, "", 24, Color.WHITE)
	_dash_fill = _bar(dcol, 150, 3, Color(1, 1, 1, 0.08))[1]
	var scol := VBoxContainer.new()
	scol.add_theme_constant_override(&"separation", 2)
	row2.add_child(scol)
	_strike = _label(scol, "", 24, Color.WHITE)
	_strike_fill = _bar(scol, 150, 3, Color(1, 1, 1, 0.08))[1]


func _build_money(root: Control) -> void:
	var panel := PanelContainer.new()
	var sb := _panel_style(false)
	sb.border_width_bottom = 2
	panel.add_theme_stylebox_override(&"panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 18
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	_label(row, "SUPPLY", 16, DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_money = _label(row, "", 32, Color.WHITE)
	_income = _label(row, "", 18, RULE)
	_income.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_prompt(root: Control) -> void:
	_prompt_panel = PanelContainer.new()
	var sb := _panel_style(false)
	sb.border_width_top = 2
	_prompt_panel.add_theme_stylebox_override(&"panel", sb)
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_bottom = -150
	root.add_child(_prompt_panel)
	_prompt = _label(_prompt_panel, "", 24, Color.WHITE)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_squad(root: Control) -> void:
	_squad = _label(root, "", 22, Color.WHITE)
	_squad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_squad.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_squad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_squad.offset_right = -32
	_squad.offset_bottom = -32
	_squad.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
