class_name TacticalCamera
extends Camera3D
## Tactical camera with a fixed heading (D-026): up on screen is always toward the enemy. It slides over
## the ground to follow its target, or holds on `focus` when there is no target yet.
## Close in it sits low, to fight as the hero; zoomed out it rises to a steep view of the whole field, to
## command. C or the middle button jumps between the two. It leans toward where the player aims, so there
## is more to see on that side.
## Impacts shake the picture (shake_active); the camera itself stays on its target.
## The mouse wheel zooms between "camera.zoom_min" and "camera.zoom_max"; the zoom lasts through a
## restart.
## Pitches, distances, distance, field of view and follow rate come from tuning ("camera.*").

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
## The same, while the boss is close: it is nearly as tall as the close camera is high.
static var boss_back := 0.0
## The map in play's own values for "camera.*" tuning ("camera" in map data), set by GameMap.
static var map_settings := {}
static var _active: TacticalCamera

var _trauma := 0.0
var _offset := Vector3.ZERO
var _follow_rate := 8.0
var _lean := Vector3.ZERO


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
	boss_back = 0.0
	if _active == self:
		_active = null


## A "camera.*" number, as the map in play has it.
static func setting(key: String) -> float:
	return float(map_settings[key]) if map_settings.has(key) else float(Tuning.get_value("camera." + key))


## The ground point the camera frames right now.
func ground_focus() -> Vector3:
	return global_position - _offset


## Pitch in radians for a camera `at_distance` away: low up close, steep from "camera.command_distance" on.
static func pitch_at(at_distance: float) -> float:
	var near := setting("distance")
	var far := float(Tuning.get_value("camera.command_distance"))
	var t := clampf(inverse_lerp(near, far, at_distance), 0.0, 1.0)
	return deg_to_rad(lerpf(setting("pitch_deg"), float(Tuning.get_value("camera.command_pitch_deg")), t))


static func offset_at(at_distance: float) -> Vector3:
	var pitch := pitch_at(at_distance)
	return Vector3(0.0, sin(pitch), cos(pitch)) * at_distance


## Jumps between the close view and the command view.
static func toggle_command_view() -> void:
	var near := setting("distance")
	var far := float(Tuning.get_value("camera.command_distance"))
	zoom = near if (zoom if zoom > 0.0 else near) > (near + far) * 0.5 else far


func _ready() -> void:
	fov = setting("fov_deg")
	_follow_rate = Tuning.get_value("camera.follow_rate")
	_offset = offset_at(distance())
	rotation = Vector3(-pitch_at(distance()), 0.0, 0.0)
	snap_to(_aim_point())


## How far back the camera sits, or is zooming to.
static func distance() -> float:
	return maxf(zoom if zoom > 0.0 else setting("distance"), maxf(pull_back, boss_back))


## Zooms by `steps` wheel clicks, closer when positive.
static func zoom_by(steps: float) -> void:
	zoom = clampf(distance() / pow(float(Tuning.get_value("camera.zoom_step")), steps),
		setting("zoom_min"), float(Tuning.get_value("camera.zoom_max")))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var wheel := event as InputEventMouseButton
	if (key != null and key.pressed and not key.echo and key.physical_keycode == KEY_C) \
			or (wheel != null and wheel.pressed and wheel.button_index == MOUSE_BUTTON_MIDDLE):
		toggle_command_view()
		get_viewport().set_input_as_handled()
		return
	if wheel == null or not wheel.pressed or wheel.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	# Trackpads send many small scrolls; `factor` is their size.
	var steps := wheel.factor if wheel.factor > 0.0 else 1.0
	zoom_by(steps if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -steps)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var at := (ground_focus() - _lean).lerp(_aim_point(), 1.0 - exp(-_follow_rate * delta))
	_lean = _lean.lerp(_wanted_lean(), 1.0 - exp(-4.0 * delta))
	var back := lerpf(_offset.length(), distance(), 1.0 - exp(-10.0 * delta))
	_offset = offset_at(back)
	rotation.x = -pitch_at(back)
	global_position = at + _lean + _offset
	Sfx.focus = ground_focus()
	_trauma = maxf(0.0, _trauma - float(Tuning.get_value("camera.shake_decay_per_s")) * delta)
	# Squared, so small knocks barely register and big ones punch.
	var reach := _trauma * _trauma * float(Tuning.get_value("camera.shake_max_m")) * shake_scale * minf(_offset.length() / 42.0, 1.0)
	h_offset = randf_range(-reach, reach)
	v_offset = randf_range(-reach, reach)


## Jumps straight to framing `point`, with no smoothing.
func snap_to(point: Vector3) -> void:
	_lean = Vector3.ZERO
	global_position = point + _offset


# Part of the way from the middle of the screen to where the player aims.
func _wanted_lean() -> Vector3:
	var hero := get_node_or_null(target_path) as Hero if not target_path.is_empty() else null
	if hero == null or not hero.player_controlled or not hero.is_alive():
		return Vector3.ZERO
	var off := hero.aim_point - ground_focus()
	return Vector3(off.x, 0.0, off.z).limit_length(_offset.length()) * float(Tuning.get_value("camera.aim_shift"))


## The ground point the camera is currently trying to frame.
func _aim_point() -> Vector3:
	var target := get_node_or_null(target_path) as Node3D if not target_path.is_empty() else null
	return target.global_position if target != null else focus
