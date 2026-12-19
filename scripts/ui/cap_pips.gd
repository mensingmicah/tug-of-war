class_name CapPips
extends MeshInstance3D
## World-space cap pips over a production building, shown for both sides (D-010, D-031): one
## segment per cap slot, solid for each ready unit, with the next slot filling as its unit trains.
## Call show_state() whenever the count or training progress changes.

const SHADER := preload("res://scripts/ui/cap_pips.gdshader")
## World size of one pip cell.
const CELL := 0.9

var cap := 0
var filled := 0
var progress := 0.0

var _mat := ShaderMaterial.new()


static func create(slots: int, color: Color) -> CapPips:
	var pips := CapPips.new()
	pips.name = "CapPips"
	pips.cap = slots
	var quad := QuadMesh.new()
	quad.size = Vector2(CELL * slots, CELL)
	pips.mesh = quad
	pips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pips._mat.shader = SHADER
	pips._mat.set_shader_parameter(&"cap", slots)
	pips._mat.set_shader_parameter(&"color", color)
	pips.material_override = pips._mat
	pips.show_state(0, 0.0)
	return pips


## Shows `ready` of `cap` filled, and the next slot `train_fraction` (0 to 1) trained.
func show_state(ready: int, train_fraction: float) -> void:
	filled = clampi(ready, 0, cap)
	progress = clampf(train_fraction, 0.0, 1.0) if filled < cap else 0.0
	_mat.set_shader_parameter(&"filled", filled)
	_mat.set_shader_parameter(&"progress", progress)


## Text form, for tests and debugging: "3/5".
func text() -> String:
	return "%d/%d" % [filled, cap]
