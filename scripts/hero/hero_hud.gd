class_name HeroHud
extends CanvasLayer
## Prototype text readout of the hero's state: health, weapon (and swap progress), dash and
## respawn timers. Gray-box only; the art pass replaces it.

var hero: Hero
var _label := Label.new()


func _ready() -> void:
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override(&"font_size", 20)
	add_child(_label)


func _process(_delta: float) -> void:
	if hero == null:
		return
	_label.text = text_for(hero)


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
