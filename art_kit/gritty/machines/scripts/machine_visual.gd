@tool
class_name MachineVisual
extends ArtKitPiece
## Visual only: a modeled machine (tank, armored vehicle, cannon) as an art kit piece. It paints
## the model for its side, turns the turret, kicks the gun back on fire(), and rolls its wheels and
## tracks from how it moves. Node names it looks for in the model: Turret, Gun, Link, Wheel*,
## MarkPlayer, MarkEnemy.

@export var model: PackedScene
@export var mask: Texture2D
## The enemy's own model, if it has one.
@export var enemy_model: PackedScene
@export var enemy_mask: Texture2D
## The enemy flies this one in its commander's white.
@export var enemy_rank := false
@export var wear := 0.45
@export var recoil_m := 0.35
## Circles the track runs round, as (forward, up, radius). Empty: no tracks.
@export var track_wheels: Array[Vector3] = []
@export var track_x := 1.36
@export var link_pitch := 0.165
## Where the tail strip throws its color on the ground. Zero: no light. PC only, since the browser
## renderer allows few lights on the ground mesh.
@export var tail_light := Vector3.ZERO

const RECOIL_S := 0.45

## Which side built it ("player" or "enemy"). Set by the first side to own it: a captured machine is
## repainted but keeps its shape.
var maker := ""

var _model: Node3D
var _tail: OmniLight3D
var _gun: Node3D
var _gun_home := Vector3.ZERO
var _recoil := 0.0
var _wheels: Array[Node3D] = []
var _tracks: Array[MultiMesh] = []
var _track_at := [0.0, 0.0]
var _path: PackedVector2Array
var _length := 0.0
var _last := Transform3D()


func _ready() -> void:
	_build()
	super()
	_last = global_transform
	set_physics_process(not Engine.is_editor_hint())


func apply_visuals() -> void:
	_build()
	super()


## Kicks the gun back; it eases forward again.
func fire() -> void:
	_recoil = 1.0


func _set_overlay(mat: Material) -> void:
	super(MachineSkin.flash_material() if mat != null else null)


func _build() -> void:
	if maker == "" and accent_side != "neutral":
		maker = accent_side
	var enemy := maker == "enemy" and enemy_model != null
	var scene := enemy_model if enemy else model
	if scene == null:
		return
	if _model == null or _model.scene_file_path != scene.resource_path:
		var aim := 0.0
		if _model != null:
			var old := get_node_or_null(turret_path) as Node3D
			aim = old.rotation.y if old != null else 0.0
			_model.free()
		_model = scene.instantiate()
		_model.name = "Model"
		add_child(_model)
		var turret := _model.find_child("Turret", true, false) as Node3D
		turret_path = get_path_to(turret) if turret != null else NodePath("")
		if turret != null:
			turret.rotation.y = aim
		_gun = _model.find_child("Gun", true, false) as Node3D
		if _gun != null:
			_gun_home = _gun.position
		_wheels.assign(_model.find_children("Wheel*", "Node3D", true, false))
		_lay_tracks()
	var side_mask := enemy_mask if enemy else mask
	var scheme := "enemy_rank" if enemy_rank and accent_side == "enemy" else accent_side
	var mat := MachineSkin.material(scheme, side_mask, wear)
	MachineSkin.apply(_model, mat)
	for t in _model.find_children("Track*", "MultiMeshInstance3D", true, false):
		(t as MultiMeshInstance3D).material_override = mat
	_light_tail(scheme)
	for side_name in ["Player", "Enemy"]:
		var mark := _model.find_child("Mark" + side_name, true, false) as Node3D
		if mark != null:
			mark.visible = accent_side == side_name.to_lower()


func _light_tail(scheme: String) -> void:
	if tail_light == Vector3.ZERO or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	if _tail == null:
		_tail = OmniLight3D.new()
		_tail.position = tail_light
		_tail.omni_range = 3.2
		_tail.light_energy = 0.7
		_tail.distance_fade_enabled = true
		_tail.distance_fade_begin = 60.0
		add_child(_tail)
	_tail.light_color = MachineSkin.STRIPS[scheme][0]
	_tail.visible = scheme != "neutral"


# Copies the link mesh along the belt round `track_wheels`, on both sides.
func _lay_tracks() -> void:
	_tracks.clear()
	var link := _model.find_child("Link", true, false) as MeshInstance3D
	if link == null:
		return
	link.visible = false
	if track_wheels.is_empty():
		return
	var points := PackedVector2Array()
	for w in track_wheels:
		for i in 24:
			points.append(Vector2(w.x, w.y) + Vector2.from_angle(TAU * i / 24.0) * w.z)
	_path = Geometry2D.convex_hull(points)
	_length = 0.0
	for i in _path.size() - 1:
		_length += _path[i].distance_to(_path[i + 1])
	for s in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = link.mesh
		mm.instance_count = roundi(_length / link_pitch)
		var inst := MultiMeshInstance3D.new()
		inst.name = "Track%d" % s
		inst.multimesh = mm
		inst.position.x = track_x * (1.0 if s == 1 else -1.0)
		_model.add_child(inst)
		_tracks.append(mm)
		_run_track(s)


func _run_track(s: int) -> void:
	var mm := _tracks[s]
	var gap := _length / mm.instance_count
	var seg := 0
	var before := 0.0
	var seg_len := _path[0].distance_to(_path[1])
	for i in mm.instance_count:
		var at := fposmod(_track_at[s], gap) + i * gap
		while at > before + seg_len and seg < _path.size() - 2:
			before += seg_len
			seg += 1
			seg_len = _path[seg].distance_to(_path[seg + 1])
		var dir := (_path[seg + 1] - _path[seg]).normalized()
		var p := _path[seg] + dir * (at - before)
		# The belt runs counter-clockwise seen from the right, so its outside is on the right of travel.
		var out := Vector3(0.0, -dir.x, -dir.y)
		var along := Vector3(0.0, dir.y, -dir.x)
		mm.set_instance_transform(i, Transform3D(Basis(out.cross(-along), out, -along), Vector3(0.0, p.y, -p.x)))


func _physics_process(delta: float) -> void:
	if _recoil > 0.0 and _gun != null:
		_recoil = maxf(0.0, _recoil - delta / RECOIL_S)
		_gun.position = _gun_home + Vector3(0.0, 0.0, recoil_m * _recoil * _recoil)
	if _wheels.is_empty() and _tracks.is_empty():
		return
	var now := global_transform
	var step := now.origin - _last.origin
	var forward := -now.basis.z.normalized()
	var ahead := step.dot(forward) / maxf(0.01, now.basis.get_scale().x)
	var turned := wrapf(now.basis.get_euler().y - _last.basis.get_euler().y, -PI, PI)
	_last = now
	if absf(ahead) > 3.0 or (absf(ahead) < 0.0005 and absf(turned) < 0.0005):
		return
	for w in _wheels:
		w.rotate_x(-ahead / maxf(0.1, w.position.y))
	for s in _tracks.size():
		# The outer track runs faster in a turn.
		_track_at[s] += ahead + turned * track_x * (1.0 if s == 1 else -1.0)
		_run_track(s)
