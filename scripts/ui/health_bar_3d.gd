class_name HealthBar3D
extends MeshInstance3D
## World-space health bar that always faces the camera (D-031): bases, pad buildings, turrets
## and armored units. Fill uses the owner's color so the bar also reads ownership. Call
## set_fraction() when health changes.

const SHADER := preload("res://scripts/ui/world_bar.gdshader")
const HEIGHT := 0.45

## Shown fill, 0 to 1.
var fraction := 1.0

var _mat := ShaderMaterial.new()


## A bar `width` metres wide filled with `color`.
static func create(width: float, color: Color) -> HealthBar3D:
	var bar := HealthBar3D.new()
	bar.name = "HealthBar"
	var quad := QuadMesh.new()
	quad.size = Vector2(width, HEIGHT)
	bar.mesh = quad
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar._mat.shader = SHADER
	bar._mat.set_shader_parameter(&"size", quad.size)
	bar._mat.set_shader_parameter(&"fill_color", color)
	bar.material_override = bar._mat
	bar.set_fraction(1.0)
	return bar


func set_fraction(value: float) -> void:
	fraction = clampf(value, 0.0, 1.0)
	_mat.set_shader_parameter(&"fill", fraction)


func set_color(color: Color) -> void:
	_mat.set_shader_parameter(&"fill_color", color)
