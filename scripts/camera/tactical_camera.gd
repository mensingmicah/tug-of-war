class_name TacticalCamera
extends Camera3D
## Fixed high-angle tactical camera (D-026). Never rotates: it keeps a set pitch and distance and
## slides over the ground to follow its target, or holds on `focus` when there is no target yet.
## Impacts shake the picture (shake_active); the camera itself stays on its target.
## The mouse wheel zooms between "camera.zoom_min" and "camera.zoom_max"; the zoom lasts through a
## restart.
## Pitch, distance, field of view and follow rate come from tuning ("camera.*").

## Node to follow (the hero, once it exists). Empty: hold on `focus`.
@export var target_path: NodePath
## Ground point to frame when there is no target.
@export var focus := Vector3.ZERO

## Player setting, 0 turns shake off.
static var shake_scale := 1.0
## Distance the player zoomed to, 0 until they do.
static var zoom := 0.0
## At least this far back for now, while the hero fires a cannon. 0: no limit.
static var pull_back := 0.0
static var _active: TacticalCamera

var _trauma := 0.0
var _offset := Vector3.ZERO
var _back := Vector3.ZERO
var _follow_rate := 8.0


## Shakes the camera in play for an impact at `at`, 0 to 1. Weaker with distance; nothing when far
## off screen or when no camera is in the tree.
static func shake_active(strength: float, at: Vector3) -> void:
	if _active == null or not is_instance_valid(_active):
		return
	var d := Vector2(at.x - _active.ground_focus().x, at.z - _active.ground_focus().z).length()
	_active._trauma = clampf(_active._trauma + strength * clampf(1.0 - d / 45.0, 0.0, 1.0), 0.0, 1.0)


func _enter_tree() -> void:
	_active = self


func _exit_tree() -> void:
	pull_back = 0.0
	if _active == self:
		_active = null


## The ground point the camera frames right now.
func ground_focus() -> Vector3:
	return global_position - _offset


func _ready() -> void:
	var pitch := deg_to_rad(float(Tuning.get_value("camera.pitch_deg")))
	fov = Tuning.get_value("camera.fov_deg")
	_follow_rate = Tuning.get_value("camera.follow_rate")
	_back = Vector3(0.0, sin(pitch), cos(pitch))
	_offset = _back * distance()
	rotation = Vector3(-pitch, 0.0, 0.0)
	snap_to(_aim_point())


## How far back the camera sits, or is zooming to.
static func distance() -> float:
	return maxf(zoom if zoom > 0.0 else float(Tuning.get_value("camera.distance")), pull_back)


## Zooms by `steps` wheel clicks, closer when positive.
static func zoom_by(steps: float) -> void:
	zoom = clampf(distance() / pow(float(Tuning.get_value("camera.zoom_step")), steps),
		float(Tuning.get_value("camera.zoom_min")), float(Tuning.get_value("camera.zoom_max")))


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or wheel.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	# Trackpads send many small scrolls; `factor` is their size.
	var steps := wheel.factor if wheel.factor > 0.0 else 1.0
	zoom_by(steps if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -steps)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var at := ground_focus().lerp(_aim_point(), 1.0 - exp(-_follow_rate * delta))
	_offset = _offset.lerp(_back * distance(), 1.0 - exp(-10.0 * delta))
	global_position = at + _offset
	Sfx.focus = ground_focus()
	_trauma = maxf(0.0, _trauma - float(Tuning.get_value("camera.shake_decay_per_s")) * delta)
	# Squared, so small knocks barely register and big ones punch.
	var reach := _trauma * _trauma * float(Tuning.get_value("camera.shake_max_m")) * shake_scale
	h_offset = randf_range(-reach, reach)
	v_offset = randf_range(-reach, reach)


## Jumps straight to framing `point`, with no smoothing.
func snap_to(point: Vector3) -> void:
	global_position = point + _offset


## The ground point the camera is currently trying to frame.
func _aim_point() -> Vector3:
	var target := get_node_or_null(target_path) as Node3D if not target_path.is_empty() else null
	return target.global_position if target != null else focus
