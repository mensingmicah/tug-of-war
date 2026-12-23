class_name HomingShot
extends Projectile
## An explosive shot that turns toward an enemy near where the hero aimed. It turns at a limited
## rate, so a dash or a wall still beats it. With no enemy there it flies to its aim point like any
## other explosive.

## Where to look for a target, and which one to take when several are there (0 = nearest), so a
## salvo spreads over a group.
var seek_point := Vector3.ZERO
var seek_rank := 0

var _turn_rate := 0.0
var _seek_radius := 0.0
var _fuel := 0.0
var _target: Node3D
var _looked := false


func setup(from: Vector3, target: Vector3, weapon_stats: Dictionary, shooter_side: int) -> void:
	super(from, target, weapon_stats, shooter_side)
	seek_point = target
	_turn_rate = deg_to_rad(float(weapon_stats["homing_deg_per_s"]))
	_seek_radius = weapon_stats["seek_radius"]
	_fuel = weapon_stats["range"]


func step(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not _looked:
		_looked = true
		var near := Damage.enemies_near(get_tree(), side, seek_point, _seek_radius)
		if not near.is_empty():
			_target = near[seek_rank % near.size()]
			_distance_left = _fuel
	if is_instance_valid(_target) and _target.call("is_alive"):
		var to := Vector2(_target.global_position.x - global_position.x, _target.global_position.z - global_position.z)
		var turn := clampf(Vector2(_dir.x, _dir.z).angle_to(to), -_turn_rate * delta, _turn_rate * delta)
		# Positive angles run from +x toward +z here, which is a negative turn about +y.
		_dir = _dir.rotated(Vector3.UP, -turn)
		basis = Basis.looking_at(_dir, Vector3.UP)
	super(delta)
