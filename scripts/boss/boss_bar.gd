class_name BossBar
extends Control
## The Juggernaut's bar under the money readout: its health and what it is doing, or how far
## along the side restarting its wreck is. Hidden while there is no machine on the map.

const SIZE := Vector2(460, 12)

var director: BossDirector
var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(0, 14)
	_label.size = Vector2(SIZE.x, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 19)
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override(&"outline_size", 6)
	add_child(_label)
	visible = false


## The line under the bar for `boss`, seen from the player's side.
static func text_for(boss: Juggernaut) -> String:
	match boss.phase:
		Juggernaut.Phase.WRECK:
			if boss.claimer == Side.PLAYER:
				return "YOU ARE RESTARTING THE JUGGERNAUT"
			if boss.claimer == Side.ENEMY:
				return "THE ENEMY IS RESTARTING THE JUGGERNAUT"
			return "JUGGERNAUT DOWN: STAND AT THE WRECK TO TAKE IT"
		Juggernaut.Phase.BLOWING:
			return "REACTOR FAILING: GET CLEAR"
	var who := "JUGGERNAUT"
	if boss.side == Side.PLAYER:
		who = "YOUR JUGGERNAUT"
	elif boss.side == Side.ENEMY:
		who = "ENEMY JUGGERNAUT"
	return who + (": VENTS OPEN, HIT IT NOW" if boss.is_venting() and boss.side != Side.PLAYER else "")


func _process(_delta: float) -> void:
	visible = director != null and is_instance_valid(director.boss)
	if visible:
		_label.text = text_for(director.boss)
		queue_redraw()


func _draw() -> void:
	if director == null or not is_instance_valid(director.boss):
		return
	var b := director.boss
	var share := b.claim if b.is_wreck() else b.health / b.max_health
	var color := Side.color_of(b.claimer) if b.is_wreck() else b.body_color()
	if b.is_venting():
		color = Color(1.0, 0.5, 0.15)
	draw_rect(Rect2(-2, -2, SIZE.x + 4, SIZE.y + 4), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(0, 0, SIZE.x * share, SIZE.y), color)
