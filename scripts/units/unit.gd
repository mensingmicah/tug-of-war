class_name Unit
extends Node3D
## A unit trained by a production building (D-025, D-027): soft infantry from a Barracks or an
## armored vehicle from a Motor Pool, stats from tuning ("units.<kind>.*"). It can be shot by
## the other side (Damage "damageable" contract). While IDLE at its home building it holds one
## of that building's formation slots and counts toward its cap; Rally and Charge (a later
## issue) move it to FOLLOWING or CHARGING, which frees the slot.
##
## A state marker over the unit shows its state: dim for idle, the side's color for following,
## white for charging. Armored units also carry a health bar (D-031).

signal died
signal state_changed(new_state: int)

enum State { IDLE, FOLLOWING, CHARGING }

const INFANTRY := &"infantry"
const VEHICLE := &"vehicle"

var kind: StringName = INFANTRY
var side: int = Side.PLAYER
var unit_class: StringName = &"soft"
var radius := 0.4
var max_health := 60.0
var health := 60.0

## The building that trained this unit, or null once it is gone.
var home: PadBuilding
## Formation slot index at `home`, or -1.
var slot := -1

var state: int = State.IDLE:
	set(value):
		if value == state:
			return
		state = value
		_update_marker()
		state_changed.emit(state)

var _marker: MeshInstance3D
var _bar: HealthBar3D


## Sets the unit's kind and side and loads its stats. Call before adding it to the tree.
func setup(unit_kind: StringName, owner_side: int) -> void:
	kind = unit_kind
	side = owner_side
	var s := stats(kind)
	unit_class = StringName(s["unit_class"])
	radius = s["radius"]
	max_health = s["health"]
	health = max_health


static func stats(unit_kind: StringName) -> Dictionary:
	return Tuning.get_value("units.%s" % unit_kind)


static func state_name(s: int) -> String:
	return ["idle", "following", "charging"][s]


func _ready() -> void:
	add_to_group(Damage.GROUP)
	_build_visual()


func is_alive() -> bool:
	return health > 0.0


func shows_health_bar() -> bool:
	return unit_class == &"armored"


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	if _bar != null:
		_bar.set_fraction(health / max_health)
	if health <= 0.0:
		died.emit()
		queue_free()


## Points the unit's front (-Z) along `dir` on the ground plane.
func face(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.001:
		basis = Basis.looking_at(flat.normalized(), Vector3.UP)


# Gray-box silhouettes (design: Art direction): infantry as a block figure with a glowing visor
# bar; armor as a low wide hull with a turret box and a side-colored stripe.
func _build_visual() -> void:
	var c := Side.color_of(side)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.58, 0.59, 0.63) if kind == INFANTRY else Color(0.7, 0.7, 0.72)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = c
	glow.emission_enabled = true
	glow.emission = c
	glow.emission_energy_multiplier = 1.5
	var top := 0.0
	if kind == VEHICLE:
		_add_box("Hull", Vector3(1.6, 0.6, 2.2), Vector3(0, 0.4, 0), body_mat)
		_add_box("Turret", Vector3(0.9, 0.4, 0.9), Vector3(0, 0.9, 0.15), body_mat)
		_add_box("Stripe", Vector3(1.62, 0.14, 0.7), Vector3(0, 0.66, -0.5), glow)
		top = 1.1
	else:
		_add_box("Body", Vector3(0.7, 1.3, 0.5), Vector3(0, 0.65, 0), body_mat)
		_add_box("Head", Vector3(0.5, 0.45, 0.5), Vector3(0, 1.55, 0), body_mat)
		_add_box("Visor", Vector3(0.52, 0.14, 0.12), Vector3(0, 1.6, -0.25), glow)
		top = 1.8
	_marker = MeshInstance3D.new()
	_marker.name = "StateMarker"
	var m := BoxMesh.new()
	m.size = Vector3(0.35, 0.35, 0.35)
	_marker.mesh = m
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position.y = top + 0.45
	_marker.rotation = Vector3(PI / 4.0, 0.0, PI / 4.0)
	add_child(_marker)
	_update_marker()
	if shows_health_bar():
		_bar = HealthBar3D.create(2.0, c)
		_bar.position.y = top + 1.0
		add_child(_bar)
		_bar.set_fraction(health / max_health)


func _add_box(n: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	add_child(mi)


func _update_marker() -> void:
	if _marker == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match state:
		State.FOLLOWING:
			mat.albedo_color = Side.color_of(side)
		State.CHARGING:
			mat.albedo_color = Color.WHITE
		_:
			mat.albedo_color = Color(0.35, 0.36, 0.38)
	_marker.material_override = mat
