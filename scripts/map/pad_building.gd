class_name PadBuilding
extends Node3D
## A building on a pad (D-025, D-028): Barracks or Motor Pool for now, stats from tuning
## ("buildings.<kind>.*"). It can be shot by the other side; at zero health it emits `destroyed`
## and frees itself, and its pad resets to neutral. Unit production arrives in a later issue.

signal destroyed
signal health_changed(health: float)

const BARRACKS := &"barracks"
const MOTOR_POOL := &"motor_pool"

var kind: StringName = BARRACKS
var side: int = Side.PLAYER
var unit_class: StringName = &"armored"
var radius := 2.0
var max_health := 400.0
var health := 400.0

var _label: Label3D


## Sets the building's kind and side and loads its stats. Call before adding it to the tree.
func setup(building_kind: StringName, owner_side: int) -> void:
	kind = building_kind
	side = owner_side
	var s: Dictionary = stats(kind)
	unit_class = StringName(s["unit_class"])
	radius = s["radius"]
	max_health = s["health"]
	health = max_health


static func stats(building_kind: StringName) -> Dictionary:
	return Tuning.get_value("buildings.%s" % building_kind)


static func cost_of(building_kind: StringName) -> float:
	return float(stats(building_kind)["cost"])


static func display_name(building_kind: StringName) -> String:
	return String(stats(building_kind)["display_name"])


func _ready() -> void:
	add_to_group(Damage.GROUP)
	_build_visual()


func is_alive() -> bool:
	return health > 0.0


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	health_changed.emit(health)
	_update_label()
	if health <= 0.0:
		destroyed.emit()
		queue_free()


# Gray-box bunker tinted with the owner's color, with a text health readout until the
# readability pass adds real health bars.
func _build_visual() -> void:
	var mesh := BoxMesh.new()
	var w := radius * 1.6
	var h := 2.2 if kind == BARRACKS else 1.6
	mesh.size = Vector3(w, h, w)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Side.color_of(side).darkened(0.45)
	mesh.material = mat
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	body.position.y = 0.3 + h * 0.5
	add_child(body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.02
	_label.outline_size = 12
	_label.position.y = h + 1.6
	add_child(_label)
	_update_label()


func _update_label() -> void:
	if _label != null:
		_label.text = "%s %d" % [display_name(kind), ceili(health)]
