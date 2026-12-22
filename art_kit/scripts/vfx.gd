class_name Vfx
## Visual-only combat feedback for the styled gray-box vibe pass (D-033): glowing tracers, rocket
## trails, brief white hit flashes, and simple muzzle and explosion flashes. Everything here is
## built from primitives, frees itself, and never touches gameplay state.
##
## Colors are passed in (the caller's side color), so the art kit stays independent of gameplay.

const TRACER_LENGTH := 1.6
const MUZZLE_S := 0.06
const TRAIL_LIFETIME := 0.45

static var _glow_cache := {}
static var _smoke: StandardMaterial3D
static var _rocket_body: StandardMaterial3D
static var _soft_tex: Texture2D
static var _scorch_tex: Texture2D
static var _debris_mat: StandardMaterial3D
static var _burst_mats := {}


## Emissive glow in `color` (bright enough to cross the environment's glow threshold).
static func glow_material(color: Color, energy: float = 4.0) -> StandardMaterial3D:
	var key := "%s/%s" % [color.to_html(), energy]
	if _glow_cache.has(key):
		return _glow_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	_glow_cache[key] = mat
	return mat


## The look of a shot in flight, facing -Z: a stretched glowing tracer for bullets, or a dark
## rocket with a glowing tail and a fading smoke trail for explosives.
static func shot_visual(color: Color, explosive: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "ShotVisual"
	if not explosive:
		root.add_child(_box("Tracer", Vector3(0.09, 0.09, TRACER_LENGTH), Vector3(0, 0, TRACER_LENGTH * 0.4),
				glow_material(color.lerp(Color.WHITE, 0.1), 2.6)))
		return root
	if _rocket_body == null:
		_rocket_body = StandardMaterial3D.new()
		_rocket_body.albedo_color = Color(0.12, 0.13, 0.14)
	root.add_child(_box("Body", Vector3(0.24, 0.24, 0.7), Vector3.ZERO, _rocket_body))
	root.add_child(_box("Tail", Vector3(0.2, 0.2, 0.22), Vector3(0, 0, 0.42), glow_material(color.lerp(Color.WHITE, 0.4), 6.0)))
	root.add_child(_rocket_trail(color))
	return root


## Detaches a shot's smoke trail so it fades out in place instead of vanishing with the shot.
static func release_trail(shot: Node3D) -> void:
	var trail := shot.get_node_or_null("ShotVisual/Trail") as CPUParticles3D
	var parent := shot.get_parent()
	if trail == null or parent == null or not trail.is_inside_tree():
		return
	var at := trail.global_transform
	trail.get_parent().remove_child(trail)
	parent.add_child(trail)
	trail.global_transform = at
	trail.emitting = false
	_free_after(trail, TRAIL_LIFETIME)


## A short flash at a muzzle, along `dir`. Bigger for explosive launchers.
static func muzzle_flash(parent: Node, at: Vector3, dir: Vector3, color: Color, explosive: bool) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var size := 0.55 if explosive else 0.32
	var flash := _box("MuzzleFlash", Vector3(size, size, size * 1.8), Vector3.ZERO, glow_material(color.lerp(Color.WHITE, 0.6), 6.0))
	parent.add_child(flash)
	flash.global_position = at + dir * 0.7
	if dir.length() > 0.001:
		flash.global_basis = Basis.looking_at(dir, Vector3.UP)
	_shrink_and_free(flash, MUZZLE_S)
	# A brief light on the ground round the shooter; rifles only now and then, to cap light count.
	if explosive or randf() < 0.35:
		var light := OmniLight3D.new()
		light.light_color = color.lerp(Color(1, 0.85, 0.6), 0.5)
		light.light_energy = 3.0 if explosive else 1.6
		light.omni_range = 5.0 if explosive else 3.0
		light.shadow_enabled = false
		parent.add_child(light)
		light.global_position = at + dir * 0.8
		var tween := light.create_tween()
		tween.tween_property(light, "light_energy", 0.0, MUZZLE_S * 1.5)
		tween.tween_callback(light.queue_free)


## A small spray of hot sparks where a bullet struck.
static func hit_spark(parent: Node, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var sparks := _burst("HitSpark", 7, 0.25, Vector3.ZERO, 0.05, 3.0, 7.0, Vector3(0, -9, 0), 0.09,
			[Color(1, 1, 0.9, 1), Color(1, 0.7, 0.35, 1), Color(1, 0.4, 0.1, 0)], true)
	parent.add_child(sparks)
	sparks.global_position = at
	_free_after(sparks, 0.5)


## An explosion sized to the splash radius: a white-hot flash and light, a rolling fireball that
## turns to smoke, flying debris and sparks, a ground shock ring and a scorch mark that fades.
static func explosion(parent: Node, at: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "Explosion"
	parent.add_child(root)
	root.global_position = Vector3(at.x, 0.0, at.z)
	var r := maxf(radius, 0.8)
	# Flash core.
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	core.mesh = sphere
	var core_mat := glow_material(Color(1.0, 0.85, 0.6), 10.0).duplicate() as StandardMaterial3D
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.position.y = 0.5
	core.scale = Vector3.ONE * r * 0.2
	root.add_child(core)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 9.0
	light.omni_range = r * 5.0
	light.light_volumetric_fog_energy = 2.0
	light.position.y = 1.5
	root.add_child(light)
	root.add_child(_burst("Fire", 16 + int(r * 5.0), 0.45, Vector3(0, 0.5, 0), r * 0.3, 1.5 * r, 4.0 * r, Vector3(0, 2.0, 0),
			r * 0.4, [Color(1, 0.95, 0.8, 1), Color(1, 0.5, 0.12, 0.85), Color(0.3, 0.12, 0.05, 0.0)], true))
	root.add_child(_burst("Smoke", 14 + int(r * 4.0), 2.4, Vector3(0, 0.8, 0), r * 0.45, 0.6, 2.2, Vector3(0, 1.4, 0),
			r * 0.55, [Color(0.18, 0.17, 0.16, 0.0), Color(0.16, 0.16, 0.17, 0.55), Color(0.35, 0.37, 0.4, 0.0)], false))
	root.add_child(_debris(10 + int(r * 3.0), r))
	root.add_child(_shock_ring(r))
	_scorch(parent, root.global_position, r)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(core, "scale", Vector3.ONE * r * 0.7, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_property(core_mat, "albedo_color:a", 0.0, 0.16)
	tween.tween_property(core_mat, "emission_energy_multiplier", 0.0, 0.16)
	tween.tween_property(light, "light_energy", 0.0, 0.45).set_ease(Tween.EASE_IN)
	tween.chain().tween_interval(2.8)
	tween.chain().tween_callback(root.queue_free)


## A unit going down: armor gets a full explosion and a burning wreck smoke; infantry a dust puff
## and a few shards in its side color.
static func unit_death(parent: Node, at: Vector3, vehicle: bool, color: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if vehicle:
		explosion(parent, at, 2.6)
		return
	var root := Node3D.new()
	root.name = "UnitDeath"
	parent.add_child(root)
	root.global_position = Vector3(at.x, 0.0, at.z)
	root.add_child(_burst("Dust", 8, 0.9, Vector3(0, 0.4, 0), 0.3, 0.6, 1.8, Vector3(0, 0.6, 0), 0.45,
			[Color(0.4, 0.38, 0.34, 0.0), Color(0.36, 0.34, 0.3, 0.55), Color(0.4, 0.4, 0.4, 0.0)], false))
	var shards := _burst("Shards", 6, 0.6, Vector3(0, 1.0, 0), 0.2, 2.0, 4.0, Vector3(0, -14, 0), 0.15,
			[Color(color, 1), color, Color(color, 0)], true)
	root.add_child(shards)
	_free_after(root, 1.2)


## A destroyed building: a big blast, a second blast a beat later and a smoke column.
static func building_collapse(parent: Node, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	explosion(parent, at + Vector3(0.6, 0, -0.4), 3.2)
	var ref: WeakRef = weakref(parent)
	parent.get_tree().create_timer(0.25).timeout.connect(func():
		var p: Node = ref.get_ref()
		if p != null:
			explosion(p, at + Vector3(-1.0, 0, 0.8), 2.4))


## Flashes `target`'s art kit visual white for a moment, if it has one (a child named "Visual").
static func flash_target(target: Node) -> void:
	if target == null or not is_instance_valid(target):
		return
	var visual := target.get_node_or_null("Visual")
	if visual != null and visual.has_method("flash"):
		visual.call("flash")


static func _rocket_trail(color: Color) -> CPUParticles3D:
	if _smoke == null:
		_smoke = StandardMaterial3D.new()
		_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke.vertex_color_use_as_albedo = true
		_smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var trail := CPUParticles3D.new()
	trail.name = "Trail"
	trail.local_coords = false
	trail.amount = 36
	trail.lifetime = TRAIL_LIFETIME
	trail.position = Vector3(0, 0, 0.5)
	trail.direction = Vector3(0, 0, 1)
	trail.spread = 8.0
	trail.initial_velocity_min = 0.3
	trail.initial_velocity_max = 0.8
	trail.gravity = Vector3(0, 0.6, 0)
	trail.scale_amount_min = 0.9
	trail.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 1.6))
	trail.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color.lerp(Color.WHITE, 0.5), 0.95))
	ramp.set_color(1, Color(0.55, 0.58, 0.62, 0.0))
	ramp.add_point(0.25, Color(0.7, 0.7, 0.72, 0.5))
	trail.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 0.35)
	quad.material = _smoke
	trail.mesh = quad
	return trail


## Soft round sprite for fire, smoke and dust billboards.
static func _soft_texture() -> Texture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.3, Color(1, 1, 1, 0.75))
		g.add_point(0.6, Color(1, 1, 1, 0.2))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_soft_tex = tex
	return _soft_tex


## A one-shot particle burst. `glow` makes it emissive (fire, sparks); otherwise it is lit
## smoke. `colors` are the start, middle and end of its color ramp.
static func _burst(n: String, amount: int, life: float, offset: Vector3, emit_radius: float, v_min: float, v_max: float,
		gravity: Vector3, size: float, colors: Array, glow: bool) -> CPUParticles3D:
	var key := "%s/%s" % [n, glow]
	var mat: StandardMaterial3D = _burst_mats.get(key)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = _soft_texture()
		if glow:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_burst_mats[key] = mat
	var p := CPUParticles3D.new()
	p.name = n
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = life
	p.randomness = 0.4
	p.lifetime_randomness = 0.4
	p.position = offset
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = emit_radius
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.gravity = gravity
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 1.4 if not glow else 0.3))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, colors[0])
	ramp.set_color(1, colors[2])
	ramp.add_point(0.35, colors[1])
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size) * 2.0
	quad.material = mat
	p.mesh = quad
	p.emitting = true
	return p


static func _debris(amount: int, r: float) -> CPUParticles3D:
	if _debris_mat == null:
		_debris_mat = StandardMaterial3D.new()
		_debris_mat.albedo_color = Color(0.16, 0.16, 0.17)
		_debris_mat.roughness = 0.9
	var p := CPUParticles3D.new()
	p.name = "Debris"
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 1.4
	p.position.y = 0.5
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 3.0 + r
	p.initial_velocity_max = 7.0 + r * 1.5
	p.gravity = Vector3(0, -18, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.14, 0.18)
	box.material = _debris_mat
	p.mesh = box
	p.emitting = true
	return p


## Warning marker for a strike: a ring of `radius` and a disc inside it. Returns the disc, which the
## caller grows from nothing to full size as the shells come in.
static func strike_marker(parent: Node, radius: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "WarningRing"
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.25
	torus.outer_radius = radius
	torus.rings = 48
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = glow_material(color, 3.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.15
	ring.scale.y = 0.2
	parent.add_child(ring)
	var disc := MeshInstance3D.new()
	disc.name = "WarningFill"
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	disc.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, 0.3)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = 0.12
	parent.add_child(disc)
	return disc


## A line of text that rises from `at` and fades, for money earned.
static func float_text(parent: Node, at: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = preload("res://art_kit/fonts/BarlowCondensed-Bold.ttf")
	l.font_size = 72
	l.pixel_size = 0.022
	l.outline_size = 16
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = Vector3(at.x, 2.4, at.z)
	var tween := l.create_tween().set_parallel(true)
	tween.tween_property(l, "position:y", 5.0, 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.chain().tween_callback(l.queue_free)


## A ring that closes on `at`: troops were sent here.
static func order_ping(parent: Node, at: Vector3) -> void:
	var ring := _shock_ring(1.0)
	parent.add_child(ring)
	ring.global_position = Vector3(at.x, 0.2, at.z)


static func _shock_ring(r: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.name = "ShockRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 4
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1, 0.75, 0.5, 0.6)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.15
	ring.scale = Vector3(r * 0.3, 0.05, r * 0.3)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(r * 1.6, 0.05, r * 1.6), 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	return ring


## A dark scorch mark projected on the ground that fades out over several seconds.
static func _scorch(parent: Node, at: Vector3, r: float) -> void:
	if _scorch_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.02, 0.02, 0.85))
		g.set_color(1, Color(0.05, 0.05, 0.05, 0.0))
		g.add_point(0.55, Color(0.04, 0.035, 0.03, 0.6))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_scorch_tex = tex
	if BrowserLook.active():
		_flat_scorch(parent, at, r)
		return
	var decal := Decal.new()
	decal.name = "Scorch"
	decal.texture_albedo = _scorch_tex
	decal.size = Vector3(r * 2.4, 2.0, r * 2.4)
	decal.cull_mask = 1
	decal.rotation.y = randf() * TAU
	parent.add_child(decal)
	decal.global_position = at
	var tween := decal.create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(decal, "modulate:a", 0.0, 4.0)
	tween.tween_callback(decal.queue_free)


## The scorch mark as a flat quad just above the lanes and ground, for the browser's renderer, which
## has no decals.
static func _flat_scorch(parent: Node, at: Vector3, r: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _scorch_tex
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(r * 2.4, r * 2.4)
	var quad := MeshInstance3D.new()
	quad.name = "Scorch"
	quad.mesh = mesh
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.rotation.y = randf() * TAU
	parent.add_child(quad)
	quad.global_position = Vector3(at.x, 0.08, at.z)
	var tween := quad.create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(mat, "albedo_color:a", 0.0, 4.0)
	tween.tween_callback(quad.queue_free)


static func _box(n: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _shrink_and_free(node: Node3D, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE * 0.05, seconds)
	tween.tween_callback(node.queue_free)


static func _free_after(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds).timeout.connect(node.queue_free)
