class_name Cannon
extends PadBuilding
## A big gun in a base's building slot. Its crew fires it at the nearest enemy. The gun itself can't be
## destroyed: shooting it kills the crew (its health) and leaves it silent. Then any hero can take it
## by standing at it and holding Interact, wherever it is, so an enemy cannon can be turned on its own
## base. A hero of the owner's side can fire it in person, which is faster, stronger and reaches
## farther. Left silent, it gets a new crew from whoever owns the base after "cannon.recrew_s". Numbers
## in tuning ("cannon.*").

signal silenced
signal taken(by_side: int)

const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")

## The hero firing it, or null.
var gunner: Hero

var _cooldown := 0.0
var _silent_s := 0.0


static func cfg(key: String) -> Variant:
	return Tuning.get_value("cannon.%s" % key)


func is_silent() -> bool:
	return health <= 0.0


func tick(delta: float) -> Unit:
	_cooldown = maxf(0.0, _cooldown - delta)
	if is_silent():
		_silent_s += delta
		var pad := get_parent() as Pad
		if _silent_s >= float(cfg("recrew_s")) and pad != null and pad.side != Side.NEUTRAL:
			take(pad.side)
		return null
	if gunner != null or _cooldown > 0.0 or not is_inside_tree():
		return null
	var stats: Dictionary = cfg("weapon")
	var target := Damage.nearest_enemy(get_tree(), side, global_position, float(stats["range"]), true)
	if target != null:
		_shoot(Damage.aim_at(target, global_position, float(stats["projectile_speed"])), stats, null)
	return null


## The gunner's shot at `at`. Returns it, or null while reloading.
func fire_at(at: Vector3) -> Projectile:
	if gunner == null or _cooldown > 0.0:
		return null
	return _shoot(at, cfg("manned"), gunner)


## Turns the barrel toward `at`.
func aim(at: Vector3) -> void:
	if _visual != null:
		_visual.aim_turret(at)


func _shoot(at: Vector3, stats: Dictionary, shooter: Hero) -> Projectile:
	_cooldown = float(stats["fire_interval_s"])
	aim(at)
	if _visual != null:
		_visual.fire()
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	shot.setup(global_position, at, stats, side)
	shot.shooter = shooter
	var parent := units_parent if units_parent != null else get_parent()
	parent.add_child(shot)
	shot.global_position = Vector3(global_position.x, Projectile.HEIGHT, global_position.z)
	Sfx.play("explosion", global_position, 0.5)
	return shot


## Seconds until it can fire again.
func reload_left() -> float:
	return _cooldown


## Gives the gun a full crew of `new_side`'s.
func take(new_side: int) -> void:
	var changed := side != new_side
	side = new_side
	health = max_health
	_silent_s = 0.0
	if is_inside_tree():
		var maker: String = _visual.maker if _visual is MachineVisual else ""
		for old in [_visual, _bar, _label]:
			if old != null:
				old.free()
		_build_visual()
		if _visual is MachineVisual and maker != "":
			_visual.maker = maker
			_visual.apply_visuals()
	health_changed.emit(health)
	if changed:
		taken.emit(side)


func can_upgrade() -> bool:
	return false


func take_damage(amount: float, damage_type: StringName) -> void:
	if is_silent():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	health_changed.emit(health)
	if _bar != null:
		_bar.set_fraction(health / max_health)
	if is_silent():
		_silent_s = 0.0
		if gunner != null:
			gunner.dismount()
		if is_inside_tree():
			Vfx.unit_death(get_parent(), global_position, false, Side.color_of(side))
			_visual.accent_side = "neutral"
			_label.text = "Cannon: no crew"
		silenced.emit()
