class_name Coach
extends PanelContainer
## Teaches the basics during the match: one line at a time, top left, gone once the player has done
## it. Steps done stay done until the game is closed, so a restart doesn't repeat them.

const STEPS := [
	[&"claim", "Walk onto a grey pad to claim it"],
	[&"build", "Stand on your pad and press 1, 2 or 3 to build"],
	[&"send", "Right-click the ground to send your troops there"],
	[&"call", "Hold R to call all your troops to you"],
]

static var done := {}

var _text := Label.new()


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


## The next step's text, or empty once all are done.
static func current() -> String:
	for step in STEPS:
		if not done.has(step[0]):
			return step[1]
	return ""


func watch(interaction: HeroInteraction, command: SquadCommand, orders: SquadOrders) -> void:
	interaction.claimed.connect(func(_p: Pad) -> void: finish(&"claim"))
	interaction.built.connect(func(_p: Pad, _b: PadBuilding) -> void: finish(&"build"))
	orders.ordered.connect(func(_b: PadBuilding, _at: Vector2, _n: int) -> void: finish(&"send"))
	command.charged.connect(func(_n: int) -> void: finish(&"send"))
	command.horn_sounded.connect(func(_n: int) -> void: finish(&"call"))


func _refresh() -> void:
	_text.text = current()
	visible = not _text.text.is_empty()
