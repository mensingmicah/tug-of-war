class_name Vfx
## Visual-only combat feedback for the styled gray-box vibe pass (D-033): glowing tracers, rocket
## trails, brief white hit flashes, and simple muzzle and explosion flashes. Everything here is
## built from primitives, frees itself, and never touches gameplay state.
##
## Colors are passed in (the caller's side color), so the art kit stays independent of gameplay.

const TRACER_LENGTH := 1.6
const MUZZLE_S := 0.06
const SPARK_S := 0.1
const EXPLOSION_S := 0.35
const TRAIL_LIFETIME := 0.45

static var _glow_cache := {}
static var _white: StandardMaterial3D
static var _smoke: StandardMaterial3D
static var _rocket_body: StandardMaterial3D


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


## A small white spark where a bullet struck.
static func hit_spark(parent: Node, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if _white == null:
		_white = glow_material(Color.WHITE, 5.0)
	var spark := _box("HitSpark", Vector3(0.4, 0.4, 0.4), Vector3.ZERO, _white)
	parent.add_child(spark)
	spark.global_position = at
	spark.rotation = Vector3(PI / 4.0, PI / 4.0, 0.0)
	_shrink_and_free(spark, SPARK_S)


## An expanding, fading fireball with a brief light, sized to the splash radius.
static func explosion(parent: Node, at: Vector3, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "Explosion"
	parent.add_child(root)
	root.global_position = Vector3(at.x, 0.0, at.z)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.62, 0.25, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.18)
	mat.emission_energy_multiplier = 4.0
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	ball.mesh = sphere
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.position.y = 0.4
	ball.scale = Vector3.ONE * radius * 0.25
	root.add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 6.0
	light.omni_range = radius * 4.0
	light.position.y = 1.5
	root.add_child(light)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(ball, "scale", Vector3.ONE * radius, EXPLOSION_S).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color", Color(0.5, 0.5, 0.52, 0.0), EXPLOSION_S)
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, EXPLOSION_S)
	tween.tween_property(light, "light_energy", 0.0, EXPLOSION_S)
	tween.chain().tween_callback(root.queue_free)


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
