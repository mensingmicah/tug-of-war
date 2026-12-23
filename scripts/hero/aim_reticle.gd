extends MeshInstance3D
## Ring at the hero's aim point. Top-level, so it does not turn with the hero. It snaps
## wider for a moment when a shot lands, and wider still on a kill.

var _pop := 0.0


func _ready() -> void:
	var hero := get_parent() as Hero
	if hero != null:
		hero.landed_hit.connect(func(_target: Node3D, killed: bool) -> void: _pop = maxf(_pop, 1.0 if killed else 0.4))


func _process(delta: float) -> void:
	var hero := get_parent() as Hero
	if hero == null:
		return
	visible = hero.is_alive() and hero.player_controlled
	_pop = maxf(0.0, _pop - delta * 5.0)
	scale = Vector3.ONE * (1.0 + _pop)
	global_position = Vector3(hero.aim_point.x, Hero.AIM_HEIGHT, hero.aim_point.z)
