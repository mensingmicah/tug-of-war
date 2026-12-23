class_name JuggernautVisual
extends ArtKitPiece
## Placeholder look of the mid-match boss, built from boxes in code: a slab-sided hull on four
## legs that plant and step on their own as the machine moves, a gun head that turns, glowing vents
## and one eye. A real model can replace it by keeping this interface: footfall, aim_turret,
## turret_yaw, set_vents, launch, rear_up, collapse and stand_up. Visual only.

signal footfall(at: Vector3)

const HULL_Y := 6.0
const WRECK_Y := 2.3
const STEP_S := 0.42
## How far a foot may lag behind its rest spot before it steps.
const STRIDE := 1.7
const HIPS: Array[Vector3] = [Vector3(-2.0, 0, -1.9), Vector3(2.0, 0, -1.9), Vector3(-2.0, 0, 1.9), Vector3(2.0, 0, 1.9)]
const FEET: Array[Vector3] = [Vector3(-4.4, 0, -3.6), Vector3(4.4, 0, -3.6), Vector3(-4.4, 0, 3.6), Vector3(4.4, 0, 3.6)]
const NEUTRAL_EYE := Color(1.0, 0.93, 0.8)

var _body := Node3D.new()
var _head := Node3D.new()
var _legs: Array[Dictionary] = []
var _vents: Array[MeshInstance3D] = []
var _eye: MeshInstance3D
var _lamp := OmniLight3D.new()
var _smoke: CPUParticles3D
var _height := HULL_Y
var _goal_height := HULL_Y
var _tilt := 0.0
var _rear_left := 0.0
var _down := false
var _hull_mat := _paint(Color(0.2, 0.19, 0.18), 0.55)
var _plate_mat := _paint(Color(0.34, 0.31, 0.27), 0.3)
var _dark_mat := _paint(Color(0.09, 0.09, 0.095), 0.7)


static func _paint(color: Color, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.75
	return m


func _init() -> void:
	bounding_box = Vector3(10.0, 9.5, 9.0)
	accent_side = "neutral"


func _ready() -> void:
	super()
	add_child(_body)
	_body.position.y = _height
	_box(_body, Vector3(4.2, 2.0, 6.0), Vector3.ZERO, _hull_mat)
	_box(_body, Vector3(4.8, 0.5, 4.6), Vector3(0, 0.9, 0.3), _plate_mat)
	_box(_body, Vector3(3.0, 0.9, 4.0), Vector3(0, -1.3, 0), _dark_mat)
	for x in [-1.0, 1.0]:
		_box(_body, Vector3(0.35, 1.5, 5.2), Vector3(x * 2.3, 0.1, 0), _plate_mat)
		# Shell racks on the back.
		_box(_body, Vector3(1.3, 1.3, 2.0), Vector3(x * 1.3, 1.8, 1.7), _dark_mat).rotation.x = 0.35
		for z in 3:
			_vents.append(_box(_body, Vector3(0.12, 0.75, 0.95), Vector3(x * 2.52, 0.1, -1.4 + z * 1.4), _dark_mat))
	_vents.append(_box(_body, Vector3(2.4, 0.9, 0.12), Vector3(0, 0.1, 3.05), _dark_mat))
	_body.add_child(_head)
	_head.position = Vector3(0, 1.3, -1.5)
	_box(_head, Vector3(2.4, 1.1, 2.4), Vector3(0, 0.4, 0), _plate_mat)
	_eye = _box(_head, Vector3(1.5, 0.22, 0.1), Vector3(0, 0.5, -1.24), _dark_mat)
	for x in [-1.7, 1.7]:
		_box(_head, Vector3(0.7, 0.7, 1.7), Vector3(x, 0.2, -0.1), _hull_mat)
		_box(_head, Vector3(0.28, 0.28, 2.6), Vector3(x, 0.2, -1.8), _dark_mat)
	_lamp.omni_range = 11.0
	_lamp.light_energy = 2.0
	_lamp.position = Vector3(0, -2.5, -3.0)
	_body.add_child(_lamp)
	_smoke = Vfx._burst("Exhaust", 24, 2.2, Vector3.ZERO, 0.5, 1.0, 2.4, Vector3(0.6, 1.4, 0), 1.6,
		[Color(0.16, 0.15, 0.14, 0.5), Color(0.22, 0.21, 0.2, 0.32), Color(0.3, 0.3, 0.3, 0)], false)
	_smoke.one_shot = false
	_smoke.explosiveness = 0.0
	_smoke.local_coords = false
	_smoke.position = Vector3(0, 1.8, 2.6)
	_body.add_child(_smoke)
	for i in 4:
		var at := _rest(i)
		_legs.append({"foot": at, "from": at, "to": at, "t": 1.0,
			"upper": _box(self, Vector3(0.95, 0.8, 1.0), Vector3.ZERO, _plate_mat),
			"lower": _box(self, Vector3(0.6, 0.6, 1.0), Vector3.ZERO, _hull_mat),
			"pad": _box(self, Vector3(1.9, 0.5, 1.9), Vector3.ZERO, _dark_mat)})
	_set_eye(NEUTRAL_EYE)
	_pose_legs()
	set_process(true)


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _rest(i: int) -> Vector3:
	var p := to_global(FEET[i] * (1.15 if _down else 1.0))
	return Vector3(p.x, 0.0, p.z)


func _process(delta: float) -> void:
	super(delta)
	set_process(true)  # the base class sleeps between hit flashes; this one walks
	_height = lerpf(_height, _goal_height, 1.0 - exp(-(7.0 if _down else 1.8) * delta))
	_rear_left = maxf(0.0, _rear_left - delta)
	_tilt = lerpf(_tilt, 0.3 if _rear_left > 0.1 else (-0.13 if _down else 0.0), 1.0 - exp(-7.0 * delta))
	var moving := 0
	for leg in _legs:
		if leg["t"] < 1.0:
			moving += 1
	for i in 4:
		var leg := _legs[i]
		var rest := _rest(i)
		if leg["t"] < 1.0:
			leg["t"] = minf(1.0, leg["t"] + delta / STEP_S)
			var k: float = leg["t"]
			leg["foot"] = (leg["from"] as Vector3).lerp(leg["to"], smoothstep(0.0, 1.0, k)) + Vector3.UP * sin(k * PI) * 1.5
			if k >= 1.0 and not _down:
				footfall.emit(leg["foot"])
		elif moving < 2 and (leg["foot"] as Vector3).distance_to(rest) > STRIDE and _may_step(i):
			# Land ahead of the rest spot, so the next step is a full stride away.
			leg["from"] = leg["foot"]
			leg["to"] = rest + (rest - (leg["foot"] as Vector3)).limit_length(STRIDE) * 0.8
			leg["t"] = 0.0
			moving += 1
	_body.position.y = _height + sin(Time.get_ticks_msec() * 0.002) * (0.0 if _down else 0.06)
	_body.rotation.x = _tilt
	_pose_legs()


# Only with the diagonal leg, so it never lifts both feet of one side.
func _may_step(i: int) -> bool:
	for j in 4:
		if j != i and j != 3 - i and _legs[j]["t"] < 1.0:
			return false
	return true


func _pose_legs() -> void:
	for i in 4:
		var leg := _legs[i]
		var foot: Vector3 = leg["foot"]
		var hip := _body.to_global(HIPS[i])
		var out := foot - hip
		out.y = 0.0
		var knee := hip.lerp(foot, 0.45) + Vector3.UP * (3.0 if not _down else 2.2) + out.normalized() * 0.8
		_span(leg["upper"], hip, knee)
		_span(leg["lower"], knee, foot + Vector3.UP * 0.3)
		(leg["pad"] as Node3D).global_position = foot + Vector3.UP * 0.25


static func _span(bone: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	bone.look_at_from_position((a + b) * 0.5, b, Vector3.FORWARD if absf((b - a).normalized().y) > 0.99 else Vector3.UP)
	bone.scale = Vector3(1, 1, a.distance_to(b))


func _set_eye(color: Color) -> void:
	_eye.material_override = Vfx.glow_material(color, 5.0)
	_lamp.light_color = color


# Only the head blinks when hit: under fire from two armies the whole machine would strobe.
func _set_overlay(mat: Material) -> void:
	for n in _head.get_children():
		(n as MeshInstance3D).material_overlay = mat


# --- What the machine tells it ------------------------------------------------------------------

func aim_turret(point: Variant) -> void:
	if point == null:
		_head.rotation.y = 0.0
		return
	var local := to_local(point)
	_head.rotation.y = atan2(-local.x, -local.z)


func turret_yaw() -> float:
	return _head.rotation.y


func set_vents(open: bool) -> void:
	for v in _vents:
		v.material_override = Vfx.glow_material(Color(1.0, 0.42, 0.1), 5.0) if open else _dark_mat
		v.scale = Vector3(1.6, 1.15, 1.15) if open else Vector3.ONE
	_lamp.light_energy = 5.0 if open else 2.0


## Smoke and flash from the racks as `count` shells leave.
func launch(count: int) -> void:
	for i in count:
		var at := _body.to_global(Vector3(-1.3 if i % 2 == 0 else 1.3, 2.8, 1.4))
		Vfx.muzzle_flash(get_parent(), at, Vector3(0.0, 1.0, 0.2).normalized(), Color(1.0, 0.6, 0.3), true)


func rear_up(seconds: float) -> void:
	_rear_left = seconds


func collapse() -> void:
	_down = true
	_goal_height = WRECK_Y
	_eye.material_override = _dark_mat
	_lamp.light_energy = 0.0


func stand_up(side: int) -> void:
	_down = false
	_goal_height = HULL_Y
	_lamp.light_energy = 2.0
	accent_side = ArtKitPiece.accent_name(side)
	_set_eye(Side.color_of(side))
	for i in _vents.size():
		_vents[i].material_override = _dark_mat
	_plate_mat.albedo_color = Color(0.34, 0.31, 0.27).lerp(Side.color_of(side), 0.35)
