class_name ChargePreview
extends MultiMeshInstance3D
## Open map only: dots on the ground from the hero to the pad or base a Charge would head for now,
## shown while units follow. Without lanes to look at, this is how the player sees where the squad
## will go before sending it.

const MAX_DOTS := 60

var command: SquadCommand
var _left := 0.0


func _ready() -> void:
	var dot := CylinderMesh.new()
	dot.top_radius = 0.22
	dot.bottom_radius = 0.22
	dot.height = 0.04
	dot.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Side.color_of(Side.PLAYER)
	dot.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = dot
	multimesh.instance_count = MAX_DOTS
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = Tuning.get_value("command.open_charge_preview_s")
	show_dots(command.charge_preview())


## Places a dot every "command.open_charge_preview_step" metres along `points`.
func show_dots(points: Array[Vector2]) -> void:
	var step: float = Tuning.get_value("command.open_charge_preview_step")
	var n := 0
	var carry := step
	for i in range(1, points.size()):
		var a := points[i - 1]
		var length := a.distance_to(points[i])
		while carry <= length and n < MAX_DOTS:
			multimesh.set_instance_transform(n, Transform3D(Basis(), LaneGraph.to_world(a.move_toward(points[i], carry), 0.12)))
			n += 1
			carry += step
		carry -= length
	multimesh.visible_instance_count = n
