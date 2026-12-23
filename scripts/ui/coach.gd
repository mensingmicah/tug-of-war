class_name Coach
extends PanelContainer
## Teaches the basics during the match: one line at a time, top left, gone once the player has done
## it. Steps done stay done until the game is closed, so a restart doesn't repeat them. A hint is a line
## that only makes sense in one situation (hint_when), and goes before the steps while that lasts.

const STEPS := [
	[&"claim", "Walk onto a grey pad to claim it"],
	[&"build", "Stand on your pad and press a number to build"],
	[&"send", "Right-click the ground to send your troops there"],
	[&"wide", "Press C to see the whole battlefield, and again to come back"],
	[&"call", "Hold R to call all your troops to you"],
	[&"assault", "Save $300, then press G: reserves pour in and everyone attacks"],
	[&"cannon", "Shoot an enemy cannon's crew, then hold F there to take it"],
	[&"tank", "Save up, then buy a tank at your home base and drive it"],
]

const HINTS := {
	&"dome": "That dome stops shots and tanks: walk in on foot and shoot the generator",
	&"siege": "Their base is dug in: only an all-out attack (G) does full damage",
	&"focus": "Right-click an enemy: your troops attack that one until it is dead",
}
const CHECK_S := 0.3

static var done := {}

var _text := Label.new()
## When each hint applies, by hint: a function returning true.
var _when := {}
var _hint: StringName = &""
var _left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override(&"font_size", 24)
	add_child(_text)


func _ready() -> void:
	_refresh()


## Marks a step as done.
func finish(step: StringName) -> void:
	done[step] = true
	_refresh()


## Shows hint `step` whenever `when` returns true, until it is done.
func hint_when(step: StringName, when: Callable) -> void:
	_when[step] = when


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = CHECK_S
	if TacticalCamera.zoom > float(Tuning.get_value("camera.distance")) * 1.8:
		done[&"wide"] = true
	_hint = &""
	for step in _when:
		if not done.has(step) and _when[step].call():
			_hint = step
			break
	_refresh()


## The next step's text, or empty once all are done.
static func current() -> String:
	for step in STEPS:
		if not done.has(step[0]):
			return step[1]
	return ""


func watch(interaction: HeroInteraction, command: SquadCommand, orders: SquadOrders) -> void:
	interaction.claimed.connect(func(_p: Pad) -> void: finish(&"claim"))
	interaction.built.connect(func(_p: Pad, _b: PadBuilding) -> void: finish(&"build"))
	orders.ordered.connect(func(_b: OwnedSite, _at: Vector2, _n: int) -> void: finish(&"send"))
	command.charged.connect(func(_n: int) -> void: finish(&"send"))
	interaction.cannon_seized.connect(func(_c: Cannon) -> void: finish(&"cannon"))
	orders.focused.connect(func(_f: Node3D, _n: int) -> void: finish(&"focus"))
	command.focused.connect(func(_f: Node3D, _n: int) -> void: finish(&"focus"))
	var seen: Array[WeakRef] = []
	hint_when(&"dome", func() -> bool:
		var near := ShieldDome.nearest_against(interaction.hero, float(Tuning.get_value("shield.hint_m")))
		if near == null:
			if not seen.is_empty() and seen[0].get_ref() == null:
				finish(&"dome")
			return false
		seen.assign([weakref(near)])
		return true)
	hint_when(&"focus", func() -> bool: return done.has(&"send") and command.big_enemy_near())
	command.horn_sounded.connect(func(_n: int) -> void: finish(&"call"))
	interaction.hero.tank_changed.connect(func(_t: Tank) -> void: finish(&"tank"))


func watch_assault(assault: Assault) -> void:
	assault.called.connect(func(_at: OwnedSite) -> void:
		finish(&"assault")
		if _hint == &"siege":
			finish(&"siege"))
	hint_when(&"siege", func() -> bool:
		if assault.is_on():
			return false
		for site in assault.map.sites.values():
			if site is Base and site.side != assault.side and site.health < site.max_health:
				return true
		return false)


func _refresh() -> void:
	if done.has(_hint):
		_hint = &""
	_text.text = HINTS.get(_hint, current())
	visible = not _text.text.is_empty()
