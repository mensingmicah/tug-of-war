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


## "dusk" (low hard sun), "night" (fire and floodlights) or "storm" (blowing dust). The MOOD
## environment variable overrides it when rendering mock-ups.
@export var mood := "dusk"
var _pc := true


func _ready() -> void:
	_rng.seed = 4242
	if OS.get_environment("MOOD") != "":
		mood = OS.get_environment("MOOD")
	_pc = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_build_light()
	_build_terrain()
	_dress()
	_clutter()
	_debris()
	_troops()
	_moments()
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
	if _pc:
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 2.2
		env.ssil_enabled = true
		env.ssil_intensity = 0.8
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.006
		env.volumetric_fog_albedo = Color(0.8, 0.7, 0.56)
		env.volumetric_fog_anisotropy = 0.6
		env.volumetric_fog_length = 120.0
		env.ambient_light_energy = 0.5
		sun.light_volumetric_fog_energy = 1.5
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	match mood:
		"night":
			sky_mat.sky_top_color = Color(0.015, 0.02, 0.035)
			sky_mat.sky_horizon_color = Color(0.06, 0.055, 0.06)
			sky_mat.ground_horizon_color = Color(0.05, 0.045, 0.045)
			sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.01)
			env.ambient_light_energy = 0.7 if _pc else 0.9
			env.tonemap_exposure = 1.4
			env.fog_light_color = Color(0.07, 0.065, 0.07)
			env.fog_sun_scatter = 0.0
			env.fog_depth_begin = 25.0
			env.fog_depth_end = 110.0
			env.glow_intensity = 0.9
			env.glow_bloom = 0.08
			env.adjustment_saturation = 0.85
			env.volumetric_fog_density = 0.012
			env.volumetric_fog_albedo = Color(0.5, 0.48, 0.46)
			sun.light_color = Color(0.55, 0.65, 0.9)
			sun.light_energy = 0.55
			sun.rotation_degrees = Vector3(-55, -60, 0)
		"storm":
			sky_mat.sky_top_color = Color(0.5, 0.4, 0.3)
			sky_mat.sky_horizon_color = Color(0.62, 0.48, 0.34)
			sky_mat.ground_horizon_color = Color(0.55, 0.42, 0.3)
			env.fog_light_color = Color(0.58, 0.44, 0.3)
			env.fog_density = 1.0
			env.fog_depth_begin = 20.0
			env.fog_depth_end = 120.0
			env.fog_depth_curve = 1.0
			env.adjustment_saturation = 0.7
			env.adjustment_contrast = 1.0
			env.volumetric_fog_density = 0.011
			env.volumetric_fog_albedo = Color(0.78, 0.6, 0.42)
			sun.light_color = Color(1.0, 0.72, 0.45)
			sun.light_energy = 1.1
			sun.shadow_blur = 2.5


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
	# Floodlight masts over the checkpoint, one knocked over.
	for t in [0.42, 0.5, 0.57]:
		_mast(_road_point(t, 7.2 if t != 0.5 else -7.5), yaw if t != 0.5 else yaw + PI, t != 0.42)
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


## Re-skins an imported model by material name (shared with the game's unit visuals).
func _skin(root: Node, enemy: bool) -> void:
	GrittySkin.apply(root, "enemy" if enemy else "player")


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
	if OS.get_environment("CAM_PITCH") != "":
		pitch = deg_to_rad(float(OS.get_environment("CAM_PITCH")))
	if OS.get_environment("CAM_DIST") != "":
		dist = float(OS.get_environment("CAM_DIST"))
	cam.fov = 50.0
	var focus := _road_point(0.485, -0.5)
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

## A steel floodlight mast with a lamp head aimed at the road (lit at night and in the storm).
func _mast(at: Vector3, yaw: float, standing: bool) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	# Face the road centre line (the lamp head looks along -Z).
	var c := road_a.lerp(road_b, 0.5)
	var dir := (road_b - road_a).normalized()
	var rel := Vector2(at.x, at.z) - c
	var foot := c + dir * rel.dot(dir)
	root.look_at(Vector3(foot.x, 0, foot.y), Vector3.UP)
	var steel := GrittySkin.worn(Color(0.32, 0.31, 0.29), "rusty_painted_metal_diff_1k.jpg", 0.35, 0.6, 0.6, 0.8)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.14
	cyl.height = 8.0
	cyl.material = steel
	pole.mesh = cyl
	pole.position.y = 4.0
	root.add_child(pole)
	var head := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 0.5, 0.35)
	bm.material = steel
	head.mesh = bm
	head.position = Vector3(0, 8.0, -0.2)
	head.rotation.x = 0.5
	root.add_child(head)
	var lens := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.4, 0.36, 0.04)
	lens.mesh = lm
	var lit := mood != "dusk" and standing
	lens.material_override = _glow(Color(1.0, 0.9, 0.75), 8.0) if lit else _glow(Color(0.2, 0.2, 0.2), 0.0)
	lens.position = Vector3(0, 0, -0.19)
	head.add_child(lens)
	if lit:
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.9, 0.76)
		spot.light_energy = 14.0 if mood == "night" else 5.0
		spot.spot_range = 34.0
		spot.spot_angle = 50.0
		spot.spot_attenuation = 0.8
		spot.shadow_enabled = true
		spot.light_volumetric_fog_energy = 2.0
		spot.position = Vector3(0, 7.9, -0.4)
		spot.rotation.x = -0.95
		root.add_child(spot)
	if not standing:
		root.rotation.z = 1.35
		root.position.y = 0.3


## Denser battlefield clutter: crate stacks, fuel drums and barrier strongpoints along the road.
func _clutter() -> void:
	var yaw := _road_yaw()
	var spots := [[0.4, -8.5], [0.44, 8.0], [0.6, 9.0], [0.62, -9.5], [0.33, -7.5], [0.7, -8.0], [0.28, 8.5]]
	var kinds := ["old_military_crate.glb", "wooden_military_crate.glb", "Barrel_01.glb", "barrel_03.glb", "metal_jerrycan_green.glb"]
	for sp in spots:
		var c := _road_point(sp[0], sp[1])
		for k in 6:
			var off := Vector3(_rng.randf_range(-2.2, 2.2), 0, _rng.randf_range(-2.2, 2.2))
			_prop(kinds[_rng.randi() % kinds.size()], c + off, _rng.randf() * TAU)
		# An L of barriers as a firing position.
		for b in 3:
			_prop("concrete_road_barrier.glb", c + Vector3(-3.0 + b * 1.9, 0, -3.0), yaw + _rng.randf_range(-0.1, 0.1))
	for i in 6:
		_prop("utility_box_01.glb", _road_point(0.3 + i * 0.08, -7.0 + (i % 2) * 14.0), yaw)


func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


## Billboard particles: additive glowing (fire, sparks) or alpha (smoke, dust).
func _particles(at: Vector3, amount: int, life: float, ramp: Gradient, size: float, vel: Vector3,
		spread: float, extents: Vector3, additive: bool, grow := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.preprocess = life * 2.0
	p.randomness = 0.6
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if additive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = vel.normalized() if vel.length() > 0.0 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vel.length() * 0.6
	p.initial_velocity_max = vel.length()
	p.gravity = Vector3.ZERO
	p.color_ramp = ramp
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, grow))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	for i in colors.size():
		offs.append(float(i) / (colors.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(colors)
	return g


func _fire(at: Vector3, scale_m: float, light := true) -> void:
	var hot := _ramp([Color(1.0, 0.85, 0.5, 0.0), Color(1.0, 0.6, 0.15, 0.55), Color(0.9, 0.25, 0.05, 0.35), Color(0.3, 0.05, 0.0, 0.0)])
	_particles(at, 70, 0.8, hot, 0.55 * scale_m, Vector3(0, 2.2 * scale_m, 0), 18.0, Vector3(0.7, 0.2, 0.7) * scale_m, true, 0.4)
	var smoke_c := Color(0.12, 0.11, 0.1) if mood != "storm" else Color(0.25, 0.2, 0.16)
	var smoke := _ramp([Color(smoke_c, 0.0), Color(smoke_c, 0.75), Color(smoke_c.lightened(0.2), 0.35), Color(smoke_c, 0.0)])
	_particles(at + Vector3(0, 1.5 * scale_m, 0), 50, 5.0, smoke, 2.6 * scale_m, Vector3(1.2, 2.2, -0.6) * scale_m, 12.0, Vector3(0.5, 0.2, 0.5) * scale_m, false, 2.6)
	if light:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.55, 0.2)
		o.light_energy = 3.0 if mood == "night" else 1.4
		o.omni_range = 9.0 * scale_m
		o.shadow_enabled = mood == "night"
		o.position = at + Vector3(0, 1.0 * scale_m, 0)
		add_child(o)


## A shell burst caught mid-blast: fireball, flying sparks, dirt and a flash of light.
func _explosion(at: Vector3, scale_m: float) -> void:
	var ball := _ramp([Color(1.0, 0.8, 0.45, 0.5), Color(1.0, 0.5, 0.12, 0.45), Color(0.6, 0.15, 0.02, 0.3), Color(0.1, 0.05, 0.03, 0.0)])
	_particles(at + Vector3(0, 1.2, 0), 70, 0.7, ball, 0.9 * scale_m, Vector3(0, 3.0, 0), 80.0, Vector3(1.0, 0.6, 1.0) * scale_m, true, 1.6)
	var plume := _ramp([Color(0.1, 0.09, 0.08, 0.0), Color(0.1, 0.09, 0.08, 0.8), Color(0.2, 0.18, 0.15, 0.4), Color(0.2, 0.18, 0.15, 0.0)])
	_particles(at + Vector3(0, 1.8, 0), 40, 2.5, plume, 2.4 * scale_m, Vector3(0, 3.0, 0), 50.0, Vector3(1.2, 0.8, 1.2) * scale_m, false, 2.2)
	var sparks := _ramp([Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.5, 0.1, 0.0)])
	var sp := _particles(at + Vector3(0, 0.8, 0), 70, 0.6, sparks, 0.18, Vector3(0, 14.0, 0), 70.0, Vector3(0.3, 0.3, 0.3), true, 0.3)
	sp.gravity = Vector3(0, -18, 0)
	var dirt := _ramp([Color(0.25, 0.2, 0.15, 0.9), Color(0.35, 0.28, 0.2, 0.0)])
	var d := _particles(at, 40, 1.2, dirt, 1.4 * scale_m, Vector3(0, 7.0, 0), 35.0, Vector3(0.8, 0.1, 0.8), false, 2.2)
	d.gravity = Vector3(0, -9, 0)
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.6, 0.25)
	o.light_energy = 5.0 if mood == "night" else 3.0
	o.omni_range = 22.0
	o.position = at + Vector3(0, 2.0, 0)
	add_child(o)
	# Scorch on the ground.
	var scorch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 6) * scale_m
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _soft_dot()
	sm.albedo_color = Color(0.02, 0.02, 0.02, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.material = sm
	scorch.mesh = pm
	scorch.position = at + Vector3(0, 0.03, 0)
	add_child(scorch)


## The spectacular bits: a burning wreck, burning drums, a shell landing near the Called's carrier,
## carrier headlights, and blowing dust in the storm.
func _moments() -> void:
	_fire(_road_point(0.47, 3.0) + Vector3(0, 0.6, 0), 1.3)
	_fire(_road_point(0.62, -9.5) + Vector3(1, 0.8, 0), 0.6)
	_fire(_road_point(0.44, -8.0), 0.5, mood == "night")
	# The commander (hero) in the middle of the push.
	var hero := _soldier(_road_point(0.485, -0.5), _road_yaw() + PI - 0.4, false, "Fire")
	hero.scale = Vector3.ONE * 1.2
	_explosion(_road_point(0.42, 4.0), 1.4)
	if mood == "storm":
		var dust := _ramp([Color(0.62, 0.48, 0.33, 0.0), Color(0.62, 0.48, 0.33, 0.14), Color(0.62, 0.48, 0.33, 0.0)])
		var center := _road_point(0.47, -1.0)
		_particles(center + Vector3(0, 2.0, 0), 500, 3.0, dust, 3.5, Vector3(14, 0.5, 4), 8.0, Vector3(40, 2.0, 30), false, 1.5)
		var streak := _ramp([Color(0.8, 0.68, 0.5, 0.0), Color(0.8, 0.68, 0.5, 0.5), Color(0.8, 0.68, 0.5, 0.0)])
		_particles(center + Vector3(0, 1.0, 0), 1500, 1.2, streak, 0.25, Vector3(22, 0.2, 6), 4.0, Vector3(40, 1.0, 30), false, 1.0)
