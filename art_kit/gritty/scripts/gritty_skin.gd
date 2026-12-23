class_name GrittySkin
extends RefCounted
## Visual only: re-skins imported gritty models by material name with worn, dusty side colors.
## Task Force Danbury wears olive with amber lights; the Called wear pale coats with crimson.
## Materials are built once per side and shared by every unit.

const T := "res://art_kit/gritty/textures/"
const WORN_SHADER := preload("res://art_kit/gritty/shaders/worn_paint.gdshader")
const AMBER := Color(1.0, 0.55, 0.1)
const CRIMSON := Color(0.85, 0.08, 0.06)
const NEUTRAL := Color(0.75, 0.72, 0.66)

static var _cache := {}


## Applies the side's materials ("player", "enemy" or "neutral") to every mesh under `root`.
static func apply(root: Node, side_name: String) -> void:
	var mats := _materials(side_name)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			var key := src.resource_name if src != null else ""
			if mats.has(key):
				m.set_surface_override_material(s, mats[key])


## The shared accent glow for a side (lights, strobes, goggles).
static func accent(side_name: String, energy := 3.0) -> StandardMaterial3D:
	var key := "glow_%s_%s" % [side_name, energy]
	if not _cache.has(key):
		var c := AMBER if side_name == "player" else (CRIMSON if side_name == "enemy" else NEUTRAL)
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy if side_name != "neutral" else 0.3
		_cache[key] = m
	return _cache[key]


## A worn-paint material: base color broken up by a photo texture, chipped, dusty near the ground.
static func worn(paint: Color, detail: String, chip: float, rough: float, metal: float, dust_h: float,
		normal := "", normal_strength := 0.0, detail_scale := 0.6, photo := 0.0) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [paint, detail, chip, rough, metal, dust_h, normal, normal_strength, detail_scale, photo]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = WORN_SHADER
		m.set_shader_parameter(&"paint", paint)
		m.set_shader_parameter(&"detail", load(T + detail))
		m.set_shader_parameter(&"chip", chip)
		m.set_shader_parameter(&"roughness", rough)
		m.set_shader_parameter(&"metallic", metal)
		m.set_shader_parameter(&"dust_height", dust_h)
		m.set_shader_parameter(&"detail_scale", detail_scale)
		m.set_shader_parameter(&"photo_color", photo)
		if normal != "":
			m.set_shader_parameter(&"detail_normal", load(T + normal))
			m.set_shader_parameter(&"normal_strength", normal_strength)
		_cache[key] = m
	return _cache[key]


static func _materials(side_name: String) -> Dictionary:
	var key := "set_" + side_name
	if _cache.has(key):
		return _cache[key]
	var enemy := side_name == "enemy"
	var neutral := side_name == "neutral"
	var paint_c := Color(0.4, 0.4, 0.38) if enemy else (Color(0.3, 0.29, 0.27) if neutral else Color(0.33, 0.31, 0.23))
	var d := {
		"Fabric": worn(Color(0.55, 0.53, 0.49) if enemy else Color(0.25, 0.26, 0.2), "caban_diff_1k.jpg", 0.0, 0.92, 0.0, 0.9, "caban_nor_gl_1k.jpg", 1.2, 1.6),
		"FabricDark": worn(Color(0.17, 0.17, 0.18) if enemy else Color(0.17, 0.16, 0.13), "rough_linen_diff_1k.jpg", 0.0, 0.9, 0.0, 0.9, "rough_linen_nor_gl_1k.jpg", 1.0, 1.8),
		"Wrap": worn(Color(0.33, 0.31, 0.29) if enemy else Color(0.3, 0.26, 0.19), "hessian_230_diff_1k.jpg", 0.0, 0.97, 0.0, 0.6, "hessian_230_nor_gl_1k.jpg", 1.2, 2.5),
		"Gear": worn(Color(0.13, 0.13, 0.12), "brown_leather_albedo_1k.jpg", 0.0, 0.55, 0.0, 0.5, "brown_leather_nor_gl_1k.jpg", 0.8, 2.0),
		"Boots": worn(Color(0.09, 0.08, 0.07), "brown_leather_albedo_1k.jpg", 0.0, 0.5, 0.0, 0.4, "brown_leather_nor_gl_1k.jpg", 0.8, 2.0),
		"Helmet": worn(Color(0.66, 0.65, 0.62) if enemy else Color(0.28, 0.28, 0.22), "rusty_painted_metal_diff_1k.jpg", 0.3, 0.55, 0.15, 0.0),
		"Paint": worn(paint_c, "concrete_wall_008_diff_1k.jpg", 0.28, 0.65, 0.3, 1.3),
		"Accent": accent(side_name, 3.0),
		"Lens": accent(side_name, 1.6),
	}
	_cache[key] = d
	return d
