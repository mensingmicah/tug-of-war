class_name Strike
extends Node3D
## A call-in barrage (D-011): a warning ring on the ground, then a burst of shells landing inside
## it. A shield dome stops shells that fall on it. The warning is the counterplay: both sides can see it and walk out. Bought through
## Hero.call_strike; numbers in tuning ("strike.*").

const GROUP := &"strikes"

signal shell_landed(at: Vector3)
signal finished

var side: int = Side.PLAYER
## The hero that bought it, credited with what it hits. Optional.
var caller: Hero

var _warning_left := 0.0
var _next_shell := 0.0
var _shells_left := 0
var _fill: MeshInstance3D


static func cfg(key: String) -> Variant:
	return Tuning.get_value("strike.%s" % key)


func _ready() -> void:
	add_to_group(GROUP)
	_warning_left = cfg("warning_s")
	_shells_left = int(cfg("shells"))
	_fill = Vfx.strike_marker(self, float(cfg("radius")), Side.color_of(side))


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _shells_left <= 0:
		return
	if _warning_left > 0.0:
		_warning_left -= delta
		var done := 1.0 - clampf(_warning_left / float(cfg("warning_s")), 0.0, 1.0)
		_fill.scale = Vector3(maxf(done, 0.02), 1.0, maxf(done, 0.02))
		return
	_next_shell -= delta
	while _next_shell <= 0.0 and _shells_left > 0:
		_next_shell += float(cfg("shell_interval_s"))
		_land()
	if _shells_left <= 0:
		finished.emit()
		queue_free()


func _land() -> void:
	# The first shell hits the center, the rest scatter evenly round it.
	var i := int(cfg("shells")) - _shells_left
	_shells_left -= 1
	var at := global_position
	if i > 0:
		var r := float(cfg("radius")) * 0.65
		at += Vector3(r, 0.0, 0.0).rotated(Vector3.UP, TAU * i * 0.382)
	var dome := ShieldDome.over(LaneGraph.to_plane(at), side)
	if dome != null:
		at.y = ShieldDome.cfg("height") * 0.8
		dome.absorb(at)
		Vfx.explosion(get_parent(), at, 1.5)
		Sfx.play("explosion", at, 0.6)
		shell_landed.emit(at)
		return
	for target in Damage.enemies_near(get_tree(), side, at, float(cfg("splash_radius"))):
		if ShieldDome.blocks(LaneGraph.to_plane(at), LaneGraph.to_plane(target.global_position), side) != null:
			continue
		target.call("take_damage", float(cfg("damage")), StringName(cfg("damage_type")))
		Vfx.flash_target(target)
		if caller != null and is_instance_valid(caller):
			caller.credit_hit(target, not target.call("is_alive"))
	Vfx.explosion(get_parent(), Vector3(at.x, Projectile.HEIGHT, at.z), float(cfg("splash_radius")))
	Sfx.play("explosion", at)
	TacticalCamera.shake_active(0.35, at)
	shell_landed.emit(at)
