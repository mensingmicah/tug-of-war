extends Node3D
## Gritty-look proof scene (visual only, not part of the game yet). One stretch of contested
## highway in the new direction: Poly Haven CC0 photo-textured terrain and props, a modeled
## soldier with walk and fire animations, a modeled eight-wheeled carrier, dusty haze and a
## low hard sun. Built to look right in the browser's Compatibility renderer.
##
## Open it in the editor, or render it with the gameplay camera (default) or a closer one
## (`close_up = true`).

const T := "res://art_kit/gritty/textures/"
const M := "res://art_kit/gritty/models/"
const TERRAIN_SHADER := preload("res://art_kit/gritty/shaders/terrain.gdshader")
const WORN_SHADER := preload("res://art_kit/gritty/shaders/worn_paint.gdshader")
const SOLDIER := preload("res://art_kit/gritty/models/soldier.glb")
const APC := preload("res://art_kit/gritty/models/apc.glb")

const AMBER := Color(1.0, 0.55, 0.1)
const CRIMSON := Color(0.85, 0.08, 0.06)

@export var close_up := false
## Road runs corner to corner across the view.
var road_a := Vector2(-70, 46)
var road_b := Vector2(70, -46)
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4242
	_build_light()
	_build_terrain()
	_dress()
	_debris()
	_troops()
	_camera()


func _tex(name: String) -> Texture2D:
	return load(T + name)


func _build_light() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.44, 0.46)
	sky_mat.sky_horizon_color = Color(0.78, 0.7, 0.58)
	sky_mat.ground_horizon_color = Color(0.6, 0.53, 0.44)
	sky_mat.ground_bottom_color = Color(0.25, 0.22, 0.19)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.64, 0.52)
	env.fog_sun_scatter = 0.35
	env.fog_density = 0.85
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 140.0
	env.fog_depth_curve = 1.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0
	sun.rotation_degrees = Vector3(-32, -140, 0)
	add_child(sun)


func _build_terrain() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter(&"dry_albedo", _tex("dry_ground_01_diff_1k.jpg"))
	mat.set_shader_parameter(&"dry_normal", _tex("dry_ground_01_nor_gl_1k.jpg"))
	mat.set_shader_parameter(&"mud_albedo", _tex("muddy_tracks_diff_1k.jpg"))
	mat.set_shader_parameter(&"mud_normal", _tex("muddy_tracks_nor_gl_1k.jpg"))
	mat.set_shader_parameter(&"gravel_albedo", _tex("gravel_road_diff_1k.jpg"))
	mat.set_shader_parameter(&"gravel_normal", _tex("gravel_road_nor_gl_1k.jpg"))
	mat.set_shader_parameter(&"road_albedo", _tex("road_damaged_diff_1k.jpg"))
	mat.set_shader_parameter(&"road_normal", _tex("road_damaged_nor_gl_1k.jpg"))
	mat.set_shader_parameter(&"road_arm", _tex("road_damaged_arm_1k.jpg"))
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.01
	mat.set_shader_parameter(&"noise", noise)
	mat.set_shader_parameter(&"road_a", road_a)
	mat.set_shader_parameter(&"road_b", road_b)
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	plane.material = mat
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	add_child(ground)


func _prop(file: String, at: Vector3, yaw: float, s: float = 1.0) -> Node3D:
	var n: Node3D = load(M + file).instantiate()
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3.ONE * s
	add_child(n)
	return n


func _road_point(t: float, side: float) -> Vector3:
	var p := road_a.lerp(road_b, t)
	var dir := (road_b - road_a).normalized()
	var off := Vector2(-dir.y, dir.x) * side
	return Vector3(p.x + off.x, 0, p.y + off.y)


func _road_yaw() -> float:
	var dir := (road_b - road_a).normalized()
	return atan2(dir.x, dir.y)


func _dress() -> void:
	var yaw := _road_yaw()
	# Barrier lines on both shoulders, a few knocked askew.
	for i in 18:
		var t := 0.3 + i * 0.022
		for side in [-5.2, 5.2]:
			if _rng.randf() < 0.25:
				continue
			var kick := 0.0 if _rng.randf() > 0.2 else _rng.randf_range(-0.6, 0.6)
			_prop("concrete_road_barrier.glb" if i % 3 else "concrete_road_barrier_02.glb", _road_point(t, side), yaw + PI * 0.5 + kick)
	# A burned-out covered car half off the road.
	_prop("covered_car.glb", _road_point(0.47, 3.0), yaw + 0.35)
	# Supply dump by a checkpoint: crates, barrels, jerrycans, a utility box.
	var dump := _road_point(0.55, -10.0)
	var stack := [["old_military_crate.glb", Vector3(0, 0, 0)], ["old_military_crate.glb", Vector3(1.1, 0, 0.2)],
		["wooden_military_crate.glb", Vector3(-0.2, 0, 1.3)], ["Barrel_01.glb", Vector3(2.4, 0, -0.4)],
		["Barrel_01.glb", Vector3(2.9, 0, 0.4)], ["barrel_03.glb", Vector3(2.2, 0, 0.9)],
		["metal_jerrycan_green.glb", Vector3(-1.2, 0, -0.5)], ["metal_jerrycan_green.glb", Vector3(-1.4, 0, -0.1)],
		["utility_box_01.glb", Vector3(-2.6, 0, 1.6)]]
	for item in stack:
		_prop(item[0], dump + (item[1] as Vector3), _rng.randf() * TAU)
	# Street lamps, one leaning.
	for t in [0.36, 0.52, 0.68]:
		var l := _prop("street_lamp_01.glb", _road_point(t, 6.8), yaw - PI * 0.5)
		if t == 0.52:
			l.rotation.z = 0.25
	# Rocks, dead trunks, scrub and grass out in the field.
	for i in 60:
		var p := Vector3(_rng.randf_range(-45, 45), 0, _rng.randf_range(-35, 35))
		var d := _dist_to_road(Vector2(p.x, p.z))
		if d < 8.0:
			continue
		var r := _rng.randf()
		if r < 0.18:
			_prop("boulder_01.glb", p, _rng.randf() * TAU, _rng.randf_range(0.6, 1.6))
		elif r < 0.32:
			_prop("rock_moss_set_01.glb", p, _rng.randf() * TAU, _rng.randf_range(0.8, 1.4))
		elif r < 0.42:
			_prop("dead_tree_trunk.glb", p, _rng.randf() * TAU, _rng.randf_range(0.8, 1.2))
		elif r < 0.65:
			_prop("shrub_01.glb", p, _rng.randf() * TAU, _rng.randf_range(0.7, 1.3))
		else:
			_prop("grass_medium_01.glb", p, _rng.randf() * TAU, _rng.randf_range(0.8, 1.5))


## Small stones and scorched patches so the open ground is never an empty swatch.
func _debris() -> void:
	var stones: Array = []
	for i in 400:
		var p := Vector3(_rng.randf_range(-50, 50), 0, _rng.randf_range(-40, 40))
		if _dist_to_road(Vector2(p.x, p.z)) < 4.5:
			continue
		var s := _rng.randf_range(0.12, 0.5)
		stones.append(Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())).scaled(Vector3(s, s * 0.6, s)), p))
	var src: Node3D = load(M + "rock_moss_set_01.glb").instantiate()
	var mi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = stones.size()
	for i in stones.size():
		mm.set_instance_transform(i, stones[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	add_child(inst)
	src.free()


func _dist_to_road(p: Vector2) -> float:
	var ab := road_b - road_a
	var t := clampf((p - road_a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(road_a + ab * t)


func _worn(paint: Color, detail: String, chip: float, rough: float, metal: float, dust_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WORN_SHADER
	m.set_shader_parameter(&"paint", paint)
	m.set_shader_parameter(&"detail", _tex(detail))
	m.set_shader_parameter(&"chip", chip)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"metallic", metal)
	m.set_shader_parameter(&"dust_height", dust_h)
	return m


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


## Re-skins an imported model by material name: worn fabric and gear, side accents.
func _skin(root: Node, enemy: bool) -> void:
	var fabric := _worn(Color(0.6, 0.58, 0.54) if enemy else Color(0.27, 0.28, 0.21), "sandy_gravel_diff_1k.jpg", 0.0, 0.9, 0.0, 0.7)
	var fabric_dark := _worn(Color(0.2, 0.2, 0.21) if enemy else Color(0.2, 0.19, 0.15), "sandy_gravel_diff_1k.jpg", 0.0, 0.9, 0.0, 0.7)
	var helmet := _worn(Color(0.72, 0.71, 0.68) if enemy else Color(0.3, 0.29, 0.23), "rusty_painted_metal_diff_1k.jpg", 0.25, 0.6, 0.1, 0.0)
	var paint := _worn(Color(0.4, 0.4, 0.38) if enemy else Color(0.36, 0.32, 0.24), "concrete_wall_008_diff_1k.jpg", 0.28, 0.65, 0.3, 1.3)
	var accent := _glow(CRIMSON if enemy else AMBER, 3.0)
	var lens := _glow(CRIMSON if enemy else AMBER, 1.6)
	var wrap := _worn(Color(0.36, 0.35, 0.34) if enemy else Color(0.3, 0.27, 0.21), "sandy_gravel_diff_1k.jpg", 0.0, 0.95, 0.0, 0.6)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			var n := mat.resource_name if mat != null else ""
			match n:
				"Fabric":
					mi.set_surface_override_material(s, fabric)
				"FabricDark":
					mi.set_surface_override_material(s, fabric_dark)
				"Helmet":
					mi.set_surface_override_material(s, helmet)
				"Paint":
					mi.set_surface_override_material(s, paint)
				"Accent":
					mi.set_surface_override_material(s, accent)
				"Lens":
					mi.set_surface_override_material(s, lens)
				"Wrap":
					mi.set_surface_override_material(s, wrap)


func _soldier(at: Vector3, yaw: float, enemy: bool, anim: String) -> Node3D:
	var s: Node3D = SOLDIER.instantiate()
	s.position = at
	s.rotation.y = yaw
	add_child(s)
	_skin(s, enemy)
	var ap := s.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation(anim):
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
		ap.play(anim)
		ap.seek(_rng.randf() * ap.current_animation_length, true)
	return s


func _troops() -> void:
	var yaw := _road_yaw()
	# Task Force Danbury squad advancing up the road behind its carrier.
	var apc: Node3D = APC.instantiate()
	apc.position = _road_point(0.5, -1.6)
	apc.rotation.y = yaw + PI
	apc.scale = Vector3.ONE * 0.85
	add_child(apc)
	_skin(apc, false)
	var turret := apc.find_child("Turret", true, false) as Node3D
	if turret != null:
		turret.rotation.y = -0.5
	for i in 8:
		var p := _road_point(0.54 + (i / 2) * 0.012, -2.6 + (i % 2) * 2.6 + _rng.randf_range(-0.4, 0.4))
		_soldier(p, yaw + PI + _rng.randf_range(-0.15, 0.15), false, "Walk")
	# Two riflemen covering from the supply dump.
	_soldier(_road_point(0.55, -8.0), yaw + PI - 0.7, false, "Fire")
	_soldier(_road_point(0.565, -7.0), yaw + PI - 0.5, false, "Idle")
	# The Called: a Linekeeper section holding the far barricade.
	for i in 6:
		var p := _road_point(0.36 + _rng.randf_range(-0.01, 0.01), -3.5 + i * 1.4)
		_soldier(p, yaw + _rng.randf_range(-0.2, 0.2), true, "Fire" if i % 2 == 0 else "Idle")
	var enemy_apc: Node3D = APC.instantiate()
	enemy_apc.position = _road_point(0.31, 1.5)
	enemy_apc.rotation.y = yaw + 0.25
	enemy_apc.scale = Vector3.ONE * 0.85
	add_child(enemy_apc)
	_skin(enemy_apc, true)
	# Tracers crossing the gap.
	for i in 3:
		var from := _road_point(0.54 + i * 0.004, -2.0 + i * 0.6) + Vector3.UP * 1.2
		var to := _road_point(0.37, -3.0 + i * 0.9) + Vector3.UP * 1.0
		var frac := _rng.randf_range(0.2, 0.8)
		var tr := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 1.6)
		tr.mesh = bm
		tr.material_override = _glow(AMBER.lerp(Color.WHITE, 0.3), 6.0)
		add_child(tr)
		tr.look_at_from_position(from.lerp(to, frac), to, Vector3.UP)
	for i in 2:
		var from := _road_point(0.37, -3.0 + i * 1.8) + Vector3.UP * 1.1
		var to := _road_point(0.53, -2.0 + i * 1.2) + Vector3.UP * 1.0
		var tr := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.04, 0.04, 1.6)
		tr.mesh = bm
		tr.material_override = _glow(CRIMSON.lerp(Color.WHITE, 0.15), 6.0)
		add_child(tr)
		tr.look_at_from_position(from.lerp(to, _rng.randf_range(0.2, 0.8)), to, Vector3.UP)


func _camera() -> void:
	var cam := Camera3D.new()
	var pitch := deg_to_rad(55.0)
	var dist := 48.0
	if close_up:
		dist = 9.0 if OS.get_environment("CLOSE") == "2" else 22.0
	cam.fov = 50.0
	var focus := _road_point(0.47, -1.0)
	if OS.get_environment("CLOSE") == "2":
		focus = _road_point(0.55, -2.0)
	if OS.get_environment("CLOSE") == "3":
		# Character lineup: both sides side by side, low camera.
		focus = _road_point(0.3, 16.0)
		var anims := ["Idle", "Walk", "Fire"]
		for i in 6:
			var at := focus + Vector3((i - 2.5) * 1.3, 0, 0)
			_soldier(at, (-0.6 if i < 3 else 0.6), i >= 3, anims[i % 3])
		pitch = deg_to_rad(12.0)
		dist = 7.5
		focus.y = 0.9
	var side := 1.0
	cam.position = focus + Vector3(0, sin(pitch), cos(pitch) * side) * dist
	cam.rotation = Vector3(-pitch, PI if side < 0.0 else 0.0, 0)
	cam.current = true
	add_child(cam)
