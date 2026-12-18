class_name TacticalCamera
extends Camera3D
## Fixed high-angle tactical camera (D-026). Never rotates: it keeps a set pitch and distance and
## slides over the ground to follow its target, or holds on `focus` when there is no target yet.
## Pitch, distance, field of view and follow rate come from tuning ("camera.*").

## Node to follow (the hero, once it exists). Empty: hold on `focus`.
@export var target_path: NodePath
## Ground point to frame when there is no target.
@export var focus := Vector3.ZERO

var _offset := Vector3.ZERO
var _follow_rate := 8.0


func _ready() -> void:
	var pitch := deg_to_rad(float(Tuning.get_value("camera.pitch_deg")))
	var distance: float = Tuning.get_value("camera.distance")
	fov = Tuning.get_value("camera.fov_deg")
	_follow_rate = Tuning.get_value("camera.follow_rate")
	_offset = Vector3(0.0, sin(pitch), cos(pitch)) * distance
	rotation = Vector3(-pitch, 0.0, 0.0)
	snap_to(_aim_point())


func _process(delta: float) -> void:
	var desired := _aim_point() + _offset
	global_position = global_position.lerp(desired, 1.0 - exp(-_follow_rate * delta))


## Jumps straight to framing `point`, with no smoothing.
func snap_to(point: Vector3) -> void:
	global_position = point + _offset


## The ground point the camera is currently trying to frame.
func _aim_point() -> Vector3:
	var target := get_node_or_null(target_path) as Node3D if not target_path.is_empty() else null
	return target.global_position if target != null else focus
