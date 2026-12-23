class_name CityVisuals
extends RefCounted
## Visual-only build of the temple city map: wet streets, the blocks on the terrain boxes, the
## paved temple square, and the city round the edge (the precinct wall, towers and the great temple).
## Models come from temple_city.py. Nothing solid-looking stands in the play area outside a box.

const MODELS := "res://art_kit/temple_city/models/"
const GROUND := preload("res://art_kit/temple_city/mat_city_ground.tres")
## Half size of the paved square round the middle pad.
const SQUARE := Vector2(23.5, 12.5)
const WALL_BAY := 16.0


static func ground(graph: LaneGraph, size: Vector2) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size + Vector2.ONE * MapDressing.GROUND_MARGIN * 2.0
	mesh.subdivide_width = 32
	mesh.subdivide_depth = 32
	var mat: ShaderMaterial = GROUND.duplicate()
	var sites := PackedVector4Array()
	for id in graph.node_ids():
		var p := graph.position_of(id)
		sites.append(Vector4(p.x, p.y, 4.0 if graph.kind_of(id) == &"pad" else 7.0, 0.0))
	mat.set_shader_parameter(&"site_count", mini(sites.size(), 12))
	sites.resize(12)
	mat.set_shader_parameter(&"sites", sites)
	mesh.material = mat
	var out := MeshInstance3D.new()
	out.name = "Ground"
	out.mesh = mesh
	return out


## The model standing on a "block" terrain box.
static func block(piece: Node3D, box: Dictionary) -> void:
	_model(piece, box["model"], Vector3.ZERO, PI if box["turn"] else 0.0)


static func dress(map: Node3D, size: Vector2, terrain: Terrain) -> Node3D:
	var root := Node3D.new()
	root.name = "Dressing"
	map.add_child(root)
	_square(root)
	_road_paint(root, size)
	_edges(root, size)
	_far_city(root, size)
	_litter(root, size, terrain)
	_lamps(root, size)
	_fires(root, terrain)
	CitySkin.cool(map)
	return root


static func _model(parent: Node3D, file: String, at: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = load(MODELS + file + ".glb").instantiate()
	n.position = at
	n.rotation.y = yaw
	CitySkin.apply(n)
	parent.add_child(n)
	return n


static func _slab(parent: Node3D, material: String, size: Vector3, at: Vector3, yaw := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = CitySkin.material(material)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.rotation.y = yaw
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)


## The temple square: pavers, a pale border and the Split Square laid into the floor, all flush.
static func _square(root: Node3D) -> void:
	var s := SQUARE
	_slab(root, "Paving", Vector3(s.x * 2, 0.05, s.y * 2), Vector3(0, 0.025, 0))
	for sgn in [-1.0, 1.0]:
		_slab(root, "Stone", Vector3(s.x * 2, 0.07, 0.8), Vector3(0, 0.035, sgn * (s.y - 0.4)))
		_slab(root, "Stone", Vector3(0.8, 0.07, s.y * 2), Vector3(sgn * (s.x - 0.4), 0.035, 0))
		for r: float in [9.5, 11.2]:
			_slab(root, "Stone", Vector3(r * 2 + 0.35, 0.065, 0.35), Vector3(0, 0.0325, sgn * r))
			_slab(root, "Stone", Vector3(0.35, 0.065, r * 2 + 0.35), Vector3(sgn * r, 0.0325, 0))
		# The processional: a dark red band from each side of the square to the middle.
		_slab(root, "RedStone", Vector3(12.0, 0.062, 3.0), Vector3(sgn * 17.2, 0.031, 0))


## Lane dashes, stop lines and crossings on the streets.
static func _road_paint(root: Node3D, size: Vector2) -> void:
	var xf: Array[Transform3D] = []
	var dash := func(x: float, z: float, w: float, d: float) -> void:
		xf.append(Transform3D(Basis.from_scale(Vector3(w, 1.0, d)), Vector3(x, 0.012, z)))
	var half := size * 0.5
	for sgn in [-1.0, 1.0]:
		# The cross avenue through the square, out to both edges.
		var x := SQUARE.x + 4.5
		while x < half.x + 40.0:
			dash.call(sgn * x, 0.0, 2.2, 0.18)
			x += 5.0
		for i in 7:
			dash.call(sgn * (SQUARE.x + 1.6), -3.6 + i * 1.2, 2.2, 0.55)
		# Side streets past the base.
		for along in [-15.0, 14.0]:
			var z := 23.0
			while z < half.y + 40.0:
				dash.call(along * sgn, sgn * z, 0.18, 2.2)
				z += 5.0
		for i in 9:
			dash.call(-4.8 + i * 1.2, sgn * 23.6, 0.55, 2.2)
		# The highway from base to base: solid edges, broken lanes.
		for lane: float in [-10.5, 10.5]:
			dash.call(lane, sgn * 45.0, 0.2, 62.0)
		for lane: float in [-5.2, 5.2]:
			var z := 16.0
			while z < half.y + 30.0:
				dash.call(lane, sgn * z, 0.16, 3.0)
				z += 7.5
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	mesh.material = CitySkin.material("Paint")
	_many(root, "RoadPaint", mesh, xf, false)


static func _many(root: Node3D, called: String, mesh: Mesh, xf: Array[Transform3D], shadows := true) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = called
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)


## What closes the play area in: road barriers, then the precinct wall down both sides and across
## the far end, with a gate where the cross avenue (and the Juggernaut) comes through.
static func _edges(root: Node3D, size: Vector2) -> void:
	var half := size * 0.5
	var xf: Array[Transform3D] = []
	for sgn in [-1.0, 1.0]:
		var z := -half.y - 1.0
		while z < half.y + 14.0:
			if absf(z) > 7.0:
				xf.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sgn * (half.x + 1.2), 0, z)))
			z += 2.1
	_many(root, "Barriers", MapDressing._glb_mesh("concrete_road_barrier_02.glb"), xf)
	for sgn in [-1.0, 1.0]:
		for i in range(-5, 5):
			var kind := "precinct_gate" if i == 0 else "precinct_wall"
			_wall(root, kind, Vector3(sgn * (half.x + 7.0), 0, i * WALL_BAY), -sgn * PI * 0.5)
	for i in range(-4, 5):
		_wall(root, "precinct_banner" if i == 0 else "precinct_wall", Vector3(i * WALL_BAY, 0, -half.y - 9.0), 0.0)


# The wall is out of play and the sky is overcast, so it doesn't throw the field into shadow.
static func _wall(root: Node3D, kind: String, at: Vector3, yaw: float) -> void:
	for m: MeshInstance3D in _model(root, kind, at, yaw).find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Chips of concrete and brick on the streets, thickest under the walls. Too small to look like cover.
static func _litter(root: Node3D, size: Vector2, terrain: Terrain) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1802
	var chips: Array[Transform3D] = []
	var bricks: Array[Transform3D] = []
	for i in 9000:
		var p := Vector2(rng.randf_range(-0.5, 0.5) * (size.x + 24.0), rng.randf_range(-0.5, 0.5) * (size.y + 20.0))
		var d := terrain.distance(p)
		if d < 0.15 or rng.randf() > 0.85 * exp(-d * 0.55) + 0.06:
			continue
		var s := rng.randf_range(0.08, 0.3)
		var basis := Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(s, s * 0.45, s * rng.randf_range(0.5, 1.0)))
		(chips if rng.randf() < 0.75 else bricks).append(Transform3D(basis, Vector3(p.x, 0.05, p.y)))
	for pair in [["Chips", "Concrete", chips], ["Bricks", "Rubble", bricks]]:
		var mesh := BoxMesh.new()
		mesh.material = CitySkin.material(pair[1])
		_many(root, pair[0], mesh, pair[2], false)


## Sodium street lamps along the edges: the only warm light in the city besides its windows.
static func _lamps(root: Node3D, size: Vector2) -> void:
	for sgn in [-1.0, 1.0]:
		for z: float in [-52.0, -28.0, -8.0, 14.0, 36.0, 56.0]:
			var x := size.x * 0.5 + 2.6
			var lamp: Node3D = load(MapDressing.GRITTY + "street_lamp_01.glb").instantiate()
			lamp.position = Vector3(sgn * x, 0, z)
			lamp.rotation.y = -sgn * PI * 0.5
			root.add_child(lamp)
			var glow := OmniLight3D.new()
			glow.position = Vector3(sgn * (x - 1.6), 3.6, z)
			glow.light_color = Color(1.0, 0.66, 0.34)
			glow.light_energy = 3.0
			glow.omni_range = 11.0
			root.add_child(glow)


## The wrecked buses still burn: a flame glow and a column of smoke, inside the wreck's box.
static func _fires(root: Node3D, terrain: Terrain) -> void:
	for b in terrain.boxes:
		if b.get("model", "") != "bus":
			continue
		var at: Vector2 = b["pos"] + Vector2(2.6, 0.0).rotated(b["yaw"])
		var glow := OmniLight3D.new()
		glow.position = Vector3(at.x, 2.6, at.y)
		glow.light_color = Color(1.0, 0.45, 0.14)
		glow.light_energy = 4.0
		glow.omni_range = 9.0
		root.add_child(glow)
		root.add_child(_plume(at, 40, 0.9, 1.3, Color(1.0, 0.42, 0.1), 2.6))
		root.add_child(_plume(at, 60, 7.0, 5.0, Color(0.03, 0.03, 0.032, 0.6), 2.4))


# Soft puffs rising from `at`: flame when short-lived and bright, smoke when long-lived and dark.
static func _plume(at: Vector2, amount: int, life: float, wide: float, color: Color, rise: float) -> CPUParticles3D:
	var flame := life < 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if flame else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Vfx._soft_texture()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	quad.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.set_color(1, Color(color, 0.0))
	fade.add_point(0.2, color)
	var grow := Curve.new()
	grow.add_point(Vector2(0, 1.0 if flame else 0.4))
	grow.add_point(Vector2(1, 0.3 if flame else 1.0))
	var p := CPUParticles3D.new()
	p.position = Vector3(at.x, 1.4 if flame else 2.8, at.y)
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8
	p.direction = Vector3(0.25, 1.0, -0.1)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise
	p.color_ramp = fade
	p.scale_amount_curve = grow
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Over the wall: the great temple, a stepped sanctuary and towers, fading into the fog.
## Nothing on the camera's side (+z).
static func _far_city(root: Node3D, size: Vector2) -> void:
	var half := size * 0.5
	_model(root, "great_temple", Vector3(30, 14, -half.y - 30.0))
	_model(root, "great_ziggurat", Vector3(-42, 10, -half.y - 58.0))
	for at in [Vector2(-92, -96), Vector2(-88, -40), Vector2(94, -70), Vector2(90, -18), Vector2(70, -130)]:
		_model(root, "frame_tower", Vector3(at.x, 0, at.y), -signf(at.x) * 0.3)
