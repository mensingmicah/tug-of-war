class_name MachineSkin
extends RefCounted
## Visual only: the material of a machine model (machine.gdshader) for one side. Colors match the
## table in art_kit/gritty/README.md. Materials are cached, so all vehicles of a side share one.

const SHADER := preload("res://art_kit/gritty/machines/shaders/machine.gdshader")
const GRUNGE := preload("res://art_kit/gritty/machines/textures/machine_grunge.png")
const GRUNGE_NORMAL := preload("res://art_kit/gritty/machines/textures/machine_normal.jpg")

## Per scheme: main paint, second paint, markings, cloth. "enemy_rank" is the white the Called keep for
## their commander.
const COLORS := {
	"player": [Color(0.49, 0.49, 0.36), Color(0.38, 0.39, 0.3), Color(0.8, 0.46, 0.12), Color(0.36, 0.34, 0.25)],
	"enemy": [Color(0.47, 0.48, 0.505), Color(0.3, 0.305, 0.32), Color(0.7, 0.07, 0.07), Color(0.5, 0.06, 0.06)],
	"enemy_rank": [Color(0.9, 0.9, 0.88), Color(0.3, 0.305, 0.32), Color(0.7, 0.07, 0.07), Color(0.5, 0.06, 0.06)],
	"neutral": [Color(0.42, 0.42, 0.4), Color(0.3, 0.3, 0.29), Color(0.5, 0.49, 0.46), Color(0.36, 0.35, 0.32)],
}
## Light strips: small amber on ours, thin crimson on theirs, dark on an empty machine.
const STRIPS := {
	"player": [Color(1.0, 0.45, 0.1), 2.2],
	"enemy": [Color(1.0, 0.06, 0.05), 4.0],
	"enemy_rank": [Color(1.0, 0.06, 0.05), 4.0],
	"neutral": [Color(0.3, 0.3, 0.3), 0.0],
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
	m.set_shader_parameter(&"dust", Color(0.44, 0.41, 0.36))
	paint(m, side_name)
	return m


static func paint(m: ShaderMaterial, side_name: String) -> void:
	var c: Array = COLORS[side_name]
	m.set_shader_parameter(&"paint", c[0])
	m.set_shader_parameter(&"side_paint", c[1])
	m.set_shader_parameter(&"mark", c[2])
	m.set_shader_parameter(&"cloth", c[3])
	m.set_shader_parameter(&"strip_color", STRIPS[side_name][0])
	m.set_shader_parameter(&"strip_glow", STRIPS[side_name][1])
	m.set_shader_parameter(&"lamp_glow", 0.0 if side_name == "neutral" else 1.6)
	var theirs := side_name.begins_with("enemy")
	m.set_shader_parameter(&"clean", 1.0 if theirs else 0.0)
	m.set_shader_parameter(&"gloss", 0.38 if theirs else 0.6)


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
		m.albedo_color = Color(1.0, 0.9, 0.75, 0.04)
		_cache["flash"] = m
	return _cache["flash"]
