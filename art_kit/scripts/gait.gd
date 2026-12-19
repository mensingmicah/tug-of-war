class_name Gait
extends Node
## Visual-only procedural walk (no gameplay): watches how fast its parent art kit piece moves
## and swings leg and arm pivots, bobs the body, and settles to a slow breathing idle when
## still. Vehicles get a low engine shudder and a nose dip instead of legs.

## Hip pivots, swung in alternation (rotation about X).
@export var legs: Array[NodePath] = []
## Shoulder pivots, swung against the legs.
@export var arms: Array[NodePath] = []
## Node that bobs up and down with each step.
@export var body_path: NodePath
@export var swing_deg := 34.0
@export var arm_swing_deg := 14.0
@export var bob := 0.06
## Metres covered per full stride cycle (two steps).
@export var stride_m := 1.7
@export var vehicle := false

var _last := Vector3.ZERO
var _phase := 0.0
var _speed := 0.0
var _time := 0.0
var _body: Node3D
var _body_rest := Vector3.ZERO
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []


func _ready() -> void:
	_body = get_node_or_null(body_path) as Node3D
	if _body != null:
		_body_rest = _body.position
	for p in legs:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			_legs.append(n)
	for p in arms:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			_arms.append(n)
	_phase = randf() * TAU
	_time = randf() * 10.0
	var parent := get_parent() as Node3D
	if parent != null and parent.is_inside_tree():
		_last = parent.global_position


func _process(delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent == null or delta <= 0.0:
		return
	var p := parent.global_position
	var step := Vector2(p.x - _last.x, p.z - _last.z).length() / delta
	_last = p
	if step > 25.0:
		step = 0.0  # a teleport or respawn, not a walk
	_speed = lerpf(_speed, step, 1.0 - exp(-8.0 * delta))
	_time += delta
	var moving := clampf(_speed / 1.5, 0.0, 1.0)
	_phase = fmod(_phase + delta * _speed / stride_m * TAU, TAU)
	if vehicle:
		if _body != null:
			_body.position = _body_rest + Vector3(0, sin(_time * 38.0) * 0.012 * moving + sin(_time * 1.7) * 0.004, 0)
			_body.rotation.x = -0.025 * moving + sin(_time * 7.0) * 0.004 * moving
		return
	var swing := sin(_phase) * deg_to_rad(swing_deg) * moving
	for i in _legs.size():
		_legs[i].rotation.x = swing * (1.0 if i % 2 == 0 else -1.0)
	var arm := sin(_phase) * deg_to_rad(arm_swing_deg) * moving
	for i in _arms.size():
		_arms[i].rotation.x = -arm * (1.0 if i % 2 == 0 else -1.0)
	if _body != null:
		var breathe := sin(_time * 2.2) * 0.012 * (1.0 - moving)
		_body.position = _body_rest + Vector3(0, absf(sin(_phase)) * bob * moving + breathe, 0)
		_body.rotation.x = -0.12 * moving
