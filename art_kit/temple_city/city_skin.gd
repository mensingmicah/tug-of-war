class_name CitySkin
extends RefCounted
## Visual only: materials for the temple city models, by material name. Cold wet concrete for the
## old city, clean pale stone for the Called, and small crimson and lamp-lit accents.

const WALL := preload("res://art_kit/temple_city/city_wall.gdshader")

static var _cache := {}


static func apply(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null and src.resource_name != "":
				mi.set_surface_override_material(s, material(src.resource_name))


## Swaps the desert kit's sandy concrete for the city's under `root` (pad slabs, pool walls).
static func cool(root: Node) -> void:
	var swap := {MapDressing.CONCRETE_DARK: material("ConcreteDark"), TerrainVisuals.CONCRETE_MID: material("Kerb")}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if swap.has(mi.material_override):
			mi.material_override = swap[mi.material_override]
		for s in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var used := mi.get_surface_override_material(s)
			if used == null:
				used = mi.mesh.surface_get_material(s)
			if swap.has(used):
				mi.set_surface_override_material(s, swap[used])


static func material(key: String) -> Material:
	if not _cache.has(key):
		_cache[key] = _make(key)
	return _cache[key]


static func _make(key: String) -> Material:
	match key:
		"Concrete":
			return _worn(Color(0.47, 0.475, 0.47), "concrete_layers_02", 0.2, 0.8, 0.45, 1.2)
		"ConcreteDark":
			return _worn(Color(0.3, 0.305, 0.3), "concrete_layers_02", 0.2, 0.9, 0.4, 1.0)
		"Stone":
			return _worn(Color(0.68, 0.68, 0.66), "concrete_slab_wall", 0.22, 0.7, 0.6, 1.0)
		"StoneDark":
			return _worn(Color(0.36, 0.36, 0.37), "concrete_slab_wall", 0.22, 0.75, 0.5, 0.6)
		"Paving":
			return _worn(Color(0.52, 0.525, 0.52), "concrete_tiles_02", 0.3, 0.6, 0.15, 0.0)
		"Kerb":
			return _worn(Color(0.6, 0.6, 0.6), "concrete_wall_008", 0.4, 0.85, 0.3, 0.0)
		"Roof":
			return _worn(Color(0.24, 0.25, 0.27), "concrete_debris", 0.4, 0.95, 0.2, 0.0)
		"Rubble":
			return _worn(Color(0.42, 0.34, 0.31), "concrete_debris", 0.5, 0.95, 0.6, 0.3)
		"Asphalt":
			return _worn(Color(0.2, 0.21, 0.22), "asphalt_02", 0.2, 0.7, 0.7, 0.0)
		"Bus":
			return GrittySkin.worn(Color(0.34, 0.3, 0.27), "rusty_painted_metal_diff_1k.jpg", 0.42, 0.7, 0.4, 0.5)
		"RedStone":
			return _worn(Color(0.42, 0.1, 0.085), "concrete_tiles_02", 0.3, 0.6, 0.2, 0.0)
		"Water":
			return _flat(Color(0.03, 0.04, 0.045), 0.04)
		"Steel":
			return GrittySkin.worn(Color(0.17, 0.16, 0.16), "rusty_painted_metal_diff_1k.jpg", 0.3, 0.6, 0.5, 0.0)
		"Banner":
			return GrittySkin.worn(Color(0.4, 0.035, 0.035), "rough_linen_diff_1k.jpg", 0.0, 0.95, 0.0, 0.0, "rough_linen_nor_gl_1k.jpg", 1.0, 1.0)
		"Lit":
			return _flat(Color(1.0, 0.78, 0.5), 0.5, Color(1.0, 0.66, 0.34), 1.6)
		"Neon":
			return _flat(Color(1.0, 0.12, 0.1), 0.4, Color(1.0, 0.07, 0.06), 5.0)
		"Beacon":
			return _flat(Color(1.0, 0.15, 0.1), 0.4, Color(1.0, 0.09, 0.05), 6.0)
		"Tube":
			return _flat(Color(0.85, 1.0, 1.0), 0.4, Color(0.62, 0.95, 1.0), 2.2)
		"RedPaint":
			return _flat(Color(0.4, 0.05, 0.04), 0.5)
		"Glass":
			var glass := _flat(Color(0.035, 0.045, 0.055), 0.12)
			glass.metallic = 0.5
			return glass
		"Paint":
			return _flat(Color(0.55, 0.55, 0.52), 0.8)
	return _flat(Color(0.02, 0.022, 0.025), 0.95)


# Photo-textured concrete with soot, not desert dust, rising from the street.
static func _worn(paint: Color, texture: String, scale: float, rough: float, photo: float, soot_height: float) -> Material:
	var m := ShaderMaterial.new()
	m.shader = WALL
	m.set_shader_parameter(&"paint", paint)
	m.set_shader_parameter(&"detail", load(GrittySkin.T + texture + "_diff_1k.jpg"))
	m.set_shader_parameter(&"detail_normal", load(GrittySkin.T + texture + "_nor_gl_1k.jpg"))
	m.set_shader_parameter(&"noise", _noise())
	m.set_shader_parameter(&"detail_scale", scale)
	m.set_shader_parameter(&"photo_color", photo)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"soot_height", soot_height)
	return m


static func _noise() -> Texture2D:
	if not _cache.has("noise"):
		_cache["noise"] = (load("res://art_kit/temple_city/mat_city_ground.tres") as ShaderMaterial).get_shader_parameter(&"noise")
	return _cache["noise"]


static func _flat(color: Color, rough: float, glow := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = energy
	return m
