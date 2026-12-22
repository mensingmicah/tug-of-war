extends MeshInstance3D
## Ground ring at the hero's aim point. Top-level, so it does not turn with the hero.

func _process(_delta: float) -> void:
	var hero := get_parent() as Hero
	if hero == null:
		return
	visible = hero.is_alive() and hero.player_controlled
	global_position = Vector3(hero.aim_point.x, 0.08, hero.aim_point.z)
