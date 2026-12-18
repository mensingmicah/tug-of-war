class_name HeroHud
extends CanvasLayer
## Prototype text readout of the hero's state: health, weapon (and swap progress), dash and
## respawn timers, plus money, what Interact does here, and how many units follow. Gray-box only; the art pass replaces it.

var hero: Hero
var economy: Economy
var interaction: HeroInteraction
var command: SquadCommand
var _label := Label.new()


func _ready() -> void:
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override(&"font_size", 20)
	add_child(_label)


func _process(_delta: float) -> void:
	if hero == null:
		return
	var text := text_for(hero)
	if economy != null:
		text += "\n" + money_text(economy, hero.side)
	if interaction != null:
		var p := interaction.prompt()
		if not p.is_empty():
			text += "\n\n" + p
	if command != null:
		var c := command.status_text()
		if not c.is_empty():
			text += "\n\n" + c
	_label.text = text


## Money line, e.g. "Money $150 (+5.0/s)".
static func money_text(e: Economy, side: int) -> String:
	return "Money $%d (+%.1f/s)" % [floori(e.money(side)), e.income_per_s(side)]


## The readout for a hero's current state.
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
