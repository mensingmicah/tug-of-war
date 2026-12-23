class_name MachineSkin
extends RefCounted
## Visual only: the material of a machine model (machine.gdshader) for one side. Colors match the
## table in art_kit/gritty/README.md. Materials are cached, so all vehicles of a side share one.

const SHADER := preload("res://art_kit/gritty/machines/shaders/machine.gdshader")
const GRUNGE := preload("res://art_kit/gritty/machines/textures/machine_grunge.png")
const GRUNGE_NORMAL := preload("res://art_kit/gritty/machines/textures/machine_normal.jpg")

## Per side: main paint, second paint, markings, cloth.
const COLORS := {
	"player": [Color(0.46, 0.4, 0.29), Color(0.3, 0.27, 0.2), Color(0.78, 0.45, 0.12), Color(0.42, 0.36, 0.26)],
	"enemy": [Color(0.62, 0.6, 0.55), Color(0.36, 0.07, 0.06), Color(0.42, 0.06, 0.05), Color(0.36, 0.07, 0.06)],
	"neutral": [Color(0.34, 0.31, 0.27), Color(0.27, 0.22, 0.18), Color(0.4, 0.38, 0.34), Color(0.36, 0.33, 0.28)],
}

static var _cache := {}


## The shared material for `side_name` with the model's baked `mask`.
static func material(side_name: String, mask: Texture2D, wear := 0.45) -> ShaderMaterial:
	var key := "%s|%s|%s" % [side_name, mask.resource_path, wear]
	if not _cache.has(key):
		_cache[key] = make(side_name, mask, wear)
	return _cache[key]


## A material of its own, for a machine that changes it while it lives (the Juggernaut's vents).
static func make(side_name: String, mask: Texture2D, wear := 0.45) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"mask", mask)
	m.set_shader_parameter(&"grunge", GRUNGE)
	m.set_shader_parameter(&"grunge_normal", GRUNGE_NORMAL)
	m.set_shader_parameter(&"wear", wear)
	paint(m, side_name)
	return m


static func paint(m: ShaderMaterial, side_name: String) -> void:
	var c: Array = COLORS[side_name]
	m.set_shader_parameter(&"paint", c[0])
	m.set_shader_parameter(&"side_paint", c[1])
	m.set_shader_parameter(&"mark", c[2])
	m.set_shader_parameter(&"cloth", c[3])


## Puts `mat` on every mesh under `root`.
static func apply(root: Node, mat: Material) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = mat


## The hit flash for machines: much fainter than the shared one, which hides the whole model.
static func flash_material() -> StandardMaterial3D:
	if not _cache.has("flash"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.9, 0.75, 0.16)
		_cache["flash"] = m
	return _cache["flash"]
