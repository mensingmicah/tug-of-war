class_name JuggernautVisual
extends ArtKitPiece
## Look of the mid-match boss: an old four-legged war machine (model and generator in
## art_kit/gritty/machines). The legs plant and step on their own as the machine moves and bend at the
## knee, the gun head turns, and armored flaps swing up from the glowing vents when it can be hurt.
## Visual only: the machine calls aim_turret, turret_yaw, set_vents, launch, rear_up, collapse and
## stand_up, and listens to footfall.

signal footfall(at: Vector3)

const MODEL := preload("res://art_kit/gritty/machines/models/juggernaut.glb")
const MASK := preload("res://art_kit/gritty/machines/models/juggernaut_mask.png")

const HULL_Y := 6.0
const WRECK_Y := 2.3
const STEP_S := 0.42
## How far a foot may lag behind its rest spot before it steps.
const STRIDE := 1.7
## The hull is drawn this much larger than modeled; its hips are in modeled metres.
const BODY_SCALE := 1.15
const HIPS: Array[Vector3] = [Vector3(-2.45, 0, -1.9), Vector3(2.45, 0, -1.9), Vector3(-2.45, 0, 1.9), Vector3(2.45, 0, 1.9)]
const FEET: Array[Vector3] = [Vector3(-4.4, 0, -3.6), Vector3(4.4, 0, -3.6), Vector3(-4.4, 0, 3.6), Vector3(4.4, 0, 3.6)]
## Lengths of thigh and shin, and the ankle's height, as modeled.
const THIGH := 3.4
const SHIN := 5.75
const ANKLE_Y := 0.85
const VENT_Z: Array[float] = [-1.4, 0.0, 1.4]
## Folded right up, so the glow shows from the high camera.
const FLAP_OPEN := 2.65
const LAMP_COLOR := Color(1.0, 0.9, 0.72)
## Paint of the hung plates and banner once a side has restarted it.
const CLAIMED := {"player": Color(0.6, 0.31, 0.05), "enemy": Color(0.42, 0.045, 0.035)}

var _body: Node3D
var _head: Node3D
var _barrels: Array[Node3D] = []
var _flaps: Array[Node3D] = []
var _legs: Array[Dictionary] = []
var _mat: ShaderMaterial
var _lamp := OmniLight3D.new()
var _heat := OmniLight3D.new()
var _smoke: CPUParticles3D
var _steam: CPUParticles3D
var _height := HULL_Y
var _goal_height := HULL_Y
var _tilt := 0.0
var _roll := 0.0
var _rear_left := 0.0
var _down := false
var _open := false
var _flap := 0.0
var _glow := 0.0
var _spin := 0.0


func _init() -> void:
	bounding_box = Vector3(10.0, 9.5, 9.0)
	accent_side = "neutral"


func _ready() -> void:
	super()
	_mat = MachineSkin.make("neutral", MASK, 0.5)
	_mat.set_shader_parameter(&"paint", Color(0.47, 0.46, 0.42))
	_mat.set_shader_parameter(&"side_paint", Color(0.29, 0.29, 0.29))
	_mat.set_shader_parameter(&"mark", Color(0.66, 0.42, 0.14))
	_mat.set_shader_parameter(&"strip_color", LAMP_COLOR)
	_mat.set_shader_parameter(&"strip_glow", 4.0)
	_mat.set_shader_parameter(&"lamp_glow", 3.0)
	_mat.set_shader_parameter(&"dust_height", 2.2)
	var parts := MODEL.instantiate()
	MachineSkin.apply(parts, _mat)
	_body = _take(parts, "Body", self)
	_body.position = Vector3(0.0, _height, 0.0)
	_body.scale = Vector3.ONE * BODY_SCALE
	_head = _body.get_node("Head")
	_barrels = [_head.get_node("BarrelsL"), _head.get_node("BarrelsR")]
	for z in VENT_Z:
		for s in ["L", "R"]:
			var flap: Node3D = parts.get_node("Flap" + s).duplicate()
			_body.add_child(flap)
			flap.position.z = z
			_flaps.append(flap)
	_flaps.append(_take(parts, "FlapB", _body))
	for i in 4:
		var at := _rest(i)
		var leg := {"foot": at, "from": at, "to": at, "t": 1.0}
		for bone in ["Upper", "Lower", "Foot"]:
			var n: Node3D = parts.get_node(bone).duplicate()
			add_child(n)
			leg[bone] = n
		_legs.append(leg)
	parts.free()
	_lamp.omni_range = 11.0
	_lamp.light_energy = 2.0
	_lamp.light_color = LAMP_COLOR
	_lamp.position = Vector3(0, -2.5, -3.0)
	_body.add_child(_lamp)
	_heat.omni_range = 13.0
	_heat.light_color = Color(1.0, 0.4, 0.12)
	_heat.light_energy = 0.0
	_heat.position = Vector3(0, -2.2, 0.6)
	_body.add_child(_heat)
	_smoke = Vfx._burst("Exhaust", 14, 3.2, Vector3.ZERO, 0.4, 1.0, 2.8, Vector3(0.6, 1.6, 0), 1.7,
		[Color(0.2, 0.18, 0.16, 0.2), Color(0.28, 0.25, 0.22, 0.14), Color(0.3, 0.29, 0.27, 0)], false)
	_stream(_smoke, Vector3(0.1, 3.5, 3.2))
	_steam = Vfx._burst("Steam", 40, 1.5, Vector3(2.4, 0.4, 2.0), 0.5, 1.5, 3.5, Vector3(0.3, 2.5, 0), 1.3,
		[Color(1.0, 0.75, 0.5, 0.35), Color(0.8, 0.75, 0.7, 0.25), Color(0.75, 0.72, 0.68, 0)], false)
	_stream(_steam, Vector3(0, 0.6, 0.4))
	_steam.emitting = false
	_pose_legs()
	set_process(true)


# Moves one part of the model under `parent`, keeping its place.
func _take(from: Node, part: String, parent: Node3D) -> Node3D:
	var n := from.get_node(part) as Node3D
	from.remove_child(n)
	n.owner = null
	parent.add_child(n)
	return n


func _stream(p: CPUParticles3D, at: Vector3) -> void:
	p.one_shot = false
	p.explosiveness = 0.0
	p.local_coords = false
	p.position = at
	_body.add_child(p)
	p.emitting = true


func _rest(i: int) -> Vector3:
	var p := to_global(FEET[i] * (1.15 if _down else 1.0))
	return Vector3(p.x, 0.0, p.z)


func _process(delta: float) -> void:
	super(delta)
	set_process(true)  # the base class sleeps between hit flashes; this one walks
	_height = lerpf(_height, _goal_height, 1.0 - exp(-(7.0 if _down else 1.8) * delta))
	_rear_left = maxf(0.0, _rear_left - delta)
	_tilt = lerpf(_tilt, 0.3 if _rear_left > 0.1 else (-0.13 if _down else 0.0), 1.0 - exp(-7.0 * delta))
	_roll = lerpf(_roll, 0.12 if _down else 0.0, 1.0 - exp(-5.0 * delta))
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
	_body.rotation.z = _roll
	_pose_legs()
	_pose_vents(delta)
	_spin = maxf(0.0, _spin - delta * 1.5)
	for b in _barrels:
		b.rotate_z(_spin * 26.0 * delta)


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
		var ankle := foot + Vector3.UP * ANKLE_Y
		var out := foot - _body.global_position
		out.y = 0.0
		out = out.normalized()
		var knee := _knee(hip, ankle, out)
		(leg["Upper"] as Node3D).look_at_from_position(hip, knee, Vector3.UP if absf((knee - hip).normalized().y) < 0.98 else -out)
		(leg["Lower"] as Node3D).look_at_from_position(knee, ankle, out)
		var pad := leg["Foot"] as Node3D
		pad.global_position = foot
		pad.global_rotation = Vector3(0.0, atan2(-out.x, -out.z), 0.0)


# Where the knee goes for fixed bone lengths, bending up and outward.
func _knee(hip: Vector3, ankle: Vector3, out: Vector3) -> Vector3:
	var to := ankle - hip
	var d := clampf(to.length(), absf(SHIN - THIGH) + 0.05, SHIN + THIGH - 0.05)
	var dir := to.normalized()
	var a := (THIGH * THIGH - SHIN * SHIN + d * d) / (2.0 * d)
	var side := (out + Vector3.UP * 0.6).slide(dir).normalized()
	return hip + dir * a + side * sqrt(maxf(0.0, THIGH * THIGH - a * a))


# The flaps swing up and the core glows; a wreck keeps a dying ember.
func _pose_vents(delta: float) -> void:
	_flap = move_toward(_flap, 1.0 if _open else (0.25 if _down else 0.0), delta * 4.0)
	var beat := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.018)
	var goal := 12.0 * beat if _open else (0.7 * beat if _down else 0.25)
	_glow = lerpf(_glow, goal, 1.0 - exp(-9.0 * delta))
	_mat.set_shader_parameter(&"vent_glow", _glow)
	_heat.light_energy = 9.0 * _glow / 12.0 if _open else 0.0
	for i in _flaps.size():
		var turn := FLAP_OPEN * _flap
		if i == _flaps.size() - 1:
			_flaps[i].rotation.x = -turn
		else:
			_flaps[i].rotation.z = turn * (-1.0 if i % 2 == 0 else 1.0)


# Only the head blinks when hit: under fire from two armies the whole machine would strobe.
func _set_overlay(mat: Material) -> void:
	(_head as MeshInstance3D).material_overlay = MachineSkin.flash_material() if mat != null else null


# --- What the machine tells it ------------------------------------------------------------------

func aim_turret(point: Variant) -> void:
	if point == null:
		_head.rotation.y = 0.0
		return
	var local := to_local(point)
	_head.rotation.y = atan2(-local.x, -local.z)
	_spin = 1.0


func turret_yaw() -> float:
	return _head.rotation.y


func set_vents(open: bool) -> void:
	_open = open
	_steam.emitting = open


## Smoke and flash from the racks as `count` shells leave.
func launch(count: int) -> void:
	for i in count:
		var at := _body.to_global(Vector3(-1.42 if i % 2 == 0 else 1.42, 2.9, 0.6))
		Vfx.muzzle_flash(get_parent(), at, Vector3(0.0, 1.0, 0.2).normalized(), Color(1.0, 0.6, 0.3), true)


func rear_up(seconds: float) -> void:
	_rear_left = seconds


func collapse() -> void:
	_down = true
	_goal_height = WRECK_Y
	_mat.set_shader_parameter(&"lamp_glow", 0.0)
	_mat.set_shader_parameter(&"strip_glow", 0.0)
	_lamp.light_energy = 0.0


func stand_up(side: int) -> void:
	_down = false
	_goal_height = HULL_Y
	accent_side = ArtKitPiece.accent_name(side)
	_mat.set_shader_parameter(&"side_paint", CLAIMED[accent_side])
	_mat.set_shader_parameter(&"mark", CLAIMED[accent_side])
	_mat.set_shader_parameter(&"cloth", CLAIMED[accent_side])
	_mat.set_shader_parameter(&"lamp_glow", 3.0)
	_mat.set_shader_parameter(&"strip_glow", 4.0)
	_mat.set_shader_parameter(&"strip_color", LAMP_COLOR.lerp(Side.color_of(side), 0.8))
	_mat.set_shader_parameter(&"lamp_color", LAMP_COLOR.lerp(Side.color_of(side), 0.5))
	_lamp.light_color = Side.color_of(side)
	_lamp.light_energy = 2.0
