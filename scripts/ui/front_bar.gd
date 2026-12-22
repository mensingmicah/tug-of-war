class_name FrontBar
extends Control
## The tug-of-war itself, top of the screen: how much of the fight each side holds, from pads and
## living armies. The line between the colors slides as the match swings.

const SIZE := Vector2(420, 10)

var economy: Economy
var _share := 0.5


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE


## The player's share, 0 to 1. Even when neither side has anything.
static func share(own_pads: float, their_pads: float, own_army: float, their_army: float) -> float:
	var own := own_pads * 3.0 + own_army + 3.0
	var theirs := their_pads * 3.0 + their_army + 3.0
	return own / (own + theirs)


func _process(delta: float) -> void:
	if economy == null:
		return
	var goal := share(economy.pads_owned(Side.PLAYER), economy.pads_owned(Side.ENEMY),
		Unit.count_of(Side.PLAYER), Unit.count_of(Side.ENEMY))
	_share = lerpf(_share, goal, 1.0 - exp(-3.0 * delta))
	queue_redraw()


func _draw() -> void:
	var x := size.x * _share
	draw_rect(Rect2(-2, -2, size.x + 4, size.y + 4), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(0, 0, x, size.y), Side.color_of(Side.PLAYER))
	draw_rect(Rect2(x, 0, size.x - x, size.y), Side.color_of(Side.ENEMY))
	draw_rect(Rect2(x - 2, -5, 4, size.y + 10), Color.WHITE)
	draw_rect(Rect2(size.x * 0.5 - 0.5, 0, 1, size.y), Color(1, 1, 1, 0.5))
