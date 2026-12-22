class_name MapDressing
extends RefCounted
## Visual-only map dressing (no colliders, no gameplay): the parkland ground shader, highway
## concrete on lane strips with curbs, and scattered trees, rocks, grass, road barriers, street
## lamps and a fogged skyline round the play area. GameMap calls these from its build steps.
## Placement is seeded, so every run of a map looks the same.

const GROUND_MAT := preload("res://art_kit/materials/mat_ground_parkland.tres")
const LANE_MAT := preload("res://art_kit/materials/mat_lane_concrete.tres")
const CONCRETE_MID := preload("res://art_kit/materials/mat_concrete_mid.tres")
const CONCRETE_DARK := preload("res://art_kit/materials/mat_concrete_dark.tres")
const MONOLITH_PALE := preload("res://art_kit/materials/mat_monolith_pale.tres")
const TOWER_SHADER := preload("res://art_kit/shaders/tower_windows.gdshader")
const FOLIAGE_SHADER := preload("res://art_kit/shaders/foliage.gdshader")

## Ground extends this far past the playable area on every side, so the camera never sees an edge.
const GROUND_MARGIN := 260.0
## Clear distance (m) kept free of props round lane centre lines and sites.
const LANE_CLEAR := 6.5
const PAD_CLEAR := 7.5
const BASE_CLEAR := 13.0
const CURB_HEIGHT := 0.22
const CURB_WIDTH := 0.45

## Pad and base centres (x, z, radius) and lane segments (ax, az, bx, bz), set by `dress`.
var _segs: Array[Vector4] = []
var _sites: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
## Set on an open map: no trees or rocks where units walk, no grass on terrain.
var _terrain: Terrain


## The ground plane: the play area plus a wide margin, with the parkland shader told where the
## lanes and sites are so it can wear the grass beside them.
static func build_ground(graph: LaneGraph, size: Vector2, lane_width: float, has_lanes := true) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size + Vector2.ONE * GROUND_MARGIN * 2.0
	var mat: ShaderMaterial = GROUND_MAT.duplicate()
	var segs := PackedVector4Array()
	var edges := graph.edges() if has_lanes else []
	for e in edges:
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		segs.append(Vector4(a.x, a.y, b.x, b.y))
	var pads := PackedVector4Array()
	for id in graph.node_ids():
		var p := graph.position_of(id)
		pads.append(Vector4(p.x, p.y, 4.0 if graph.kind_of(id) == &"pad" else 8.0, 0.0))
	segs.resize(16)
	pads.resize(12)
	mat.set_shader_parameter(&"lane_segs", segs)
	mat.set_shader_parameter(&"lane_count", mini(edges.size(), 16))
	mat.set_shader_parameter(&"lane_half_width", lane_width * 0.5)
	mat.set_shader_parameter(&"pads", pads)
	mat.set_shader_parameter(&"pad_count", mini(graph.node_ids().size(), 12))
	mesh.material = mat
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	return ground


## Concrete material for one lane strip running from `a` to `b` on the ground plane.
static func lane_material(a: Vector2, b: Vector2, width: float) -> ShaderMaterial:
	var mat: ShaderMaterial = LANE_MAT.duplicate()
	mat.set_shader_parameter(&"seg_a", a)
	mat.set_shader_parameter(&"seg_b", b)
	mat.set_shader_parameter(&"half_width", width * 0.5)
	return mat


## Low concrete curbs down both edges of a lane strip, stopping short of the sites at each end.
## `strip` is the lane strip node (local -Z runs along the lane), `length` its full length.
static func add_curbs(strip: Node3D, length: float, width: float, trim_a: float, trim_b: float) -> void:
	var run := length - trim_a - trim_b
	if run <= 1.0:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(CURB_WIDTH, CURB_HEIGHT, run)
	mesh.material = CONCRETE_MID
	# Strip origin is the lane midpoint; shift along the lane so the curb sits between the trims.
	var shift := (trim_a - trim_b) * 0.5
	for s in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		curb.name = "Curb" + ("L" if s < 0.0 else "R")
		curb.mesh = mesh
		curb.position = Vector3(s * (width * 0.5 + CURB_WIDTH * 0.5), CURB_HEIGHT * 0.5 - 0.03, -shift)
		strip.add_child(curb)


## Scatters trees, rocks, grass, barriers, street lamps and the skyline under a new
## "Dressing" node of `map`.
func dress(map: Node3D, graph: LaneGraph, size: Vector2, terrain: Terrain = null, seed_value: int = 1977) -> Node3D:
	_rng.seed = seed_value
	_terrain = terrain
	for e in (graph.edges() if terrain == null else []):
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		_segs.append(Vector4(a.x, a.y, b.x, b.y))
	for id in graph.node_ids():
		var p := graph.position_of(id)
		_sites.append(Vector3(p.x, p.y, PAD_CLEAR if graph.kind_of(id) == &"pad" else BASE_CLEAR))
	var root := Node3D.new()
	root.name = "Dressing"
	map.add_child(root)
	var area := Rect2(-size * 0.5 - Vector2(70, 50), size + Vector2(140, 80))
	_scatter_trees(root, area)
	_scatter_rocks(root, area)
	_scatter_grass(root, area)
	if terrain == null:
		_place_roadside(root, graph)
	_build_skyline(root, size)
	return root


## Distance from ground point `p` to the nearest lane centre line or site edge (negative inside).
## On an open map the whole play area counts as "beside the lane": grass grows, but nothing stands
## there that looks solid and isn't.
func clearance(p: Vector2) -> float:
	var d := INF
	if _terrain != null:
		if _terrain.distance(p) < 0.4 or _terrain.on_deck(p):
			return -INF
		var q := (p - _terrain.bounds.get_center()).abs() - _terrain.bounds.size * 0.5
		d = maxf(maxf(q.x, q.y), -1.0)
	for s in _segs:
		d = minf(d, _seg_dist(p, Vector2(s.x, s.y), Vector2(s.z, s.w)) - LANE_CLEAR)
	for c in _sites:
		d = minf(d, p.distance_to(Vector2(c.x, c.y)) - c.z)
	return d


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _random_point(area: Rect2) -> Vector2:
	return Vector2(_rng.randf_range(area.position.x, area.end.x), _rng.randf_range(area.position.y, area.end.y))


func _multimesh(root: Node3D, node_name: String, mesh: Mesh, xforms: Array, colors: Array = [], shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)
	return inst


# --- Trees -------------------------------------------------------------------------------------

## Dark conifers in clumps: dense in the margins, sparse between the lanes.
func _scatter_trees(root: Node3D, area: Rect2) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.035
	var conifer := _conifer_mesh()
	var round_tree := _round_tree_mesh()
	var xf_c: Array = []
	var col_c: Array = []
	var xf_r: Array = []
	var col_r: Array = []
	var tries := 9000
	while tries > 0:
		tries -= 1
		var p := _random_point(area)
		var clear := clearance(p)
		if clear < 3.0 + _rng.randf() * 3.0:
			continue
		# Clumps from noise; the open field between lanes stays sparse.
		var density := noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		var inner := absf(p.x) < 34.0 and absf(p.y) < 52.0
		var keep := density * (0.35 if inner else 1.0)
		if _rng.randf() > keep * keep * 1.6:
			continue
		var s := _rng.randf_range(0.75, 1.35) * (0.8 if inner else 1.0)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.85, 1.2), s))
		basis = basis.rotated(Vector3(_rng.randf() - 0.5, 0, _rng.randf() - 0.5).normalized(), _rng.randf() * 0.05)
		var tint := Color.from_hsv(_rng.randf_range(0.27, 0.36), _rng.randf_range(0.35, 0.6), _rng.randf_range(0.55, 1.0))
		if _rng.randf() < 0.78:
			xf_c.append(Transform3D(basis, Vector3(p.x, -0.1, p.y)))
			col_c.append(tint)
		else:
			xf_r.append(Transform3D(basis, Vector3(p.x, -0.1, p.y)))
			col_r.append(tint.lerp(Color(0.5, 0.45, 0.25), 0.25))
	_multimesh(root, "Conifers", conifer, xf_c, col_c)
	_multimesh(root, "Broadleaves", round_tree, xf_r, col_r)


func _foliage_material(base: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter(&"base_color", base)
	return mat


func _trunk_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.11, 0.085, 0.07)
	m.roughness = 1.0
	return m


## Three stacked faceted cones on a short trunk, about 9 m tall.
func _conifer_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var leaves := _foliage_material(Color(0.07, 0.12, 0.075))
	var mesh := ArrayMesh.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers := [[0.0, 4.2, 2.6], [1.0, 3.6, 3.4], [2.4, 3.0, 4.2], [3.8, 2.2, 4.4]]
	for t in tiers:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = t[2] * 0.5 + 0.6
		cone.height = t[1] + 1.4
		cone.radial_segments = 7
		cone.rings = 1
		cone.cap_bottom = true
		st.append_from(cone, 0, Transform3D(Basis(), Vector3(0, 1.5 + t[0] + cone.height * 0.5, 0)))
	st.generate_normals()
	st.commit(mesh)
	mesh.surface_set_material(0, leaves)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 2.2
	trunk.radial_segments = 6
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 1.1, 0)))
	st.commit(mesh)
	mesh.surface_set_material(1, _trunk_material())
	return mesh


## A broadleaf: a few lumpy low-poly blobs on a trunk.
func _round_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := [[Vector3(0, 4.6, 0), 2.4], [Vector3(1.1, 4.0, 0.4), 1.7], [Vector3(-0.9, 4.2, -0.6), 1.8], [Vector3(0.2, 5.8, 0.2), 1.6]]
	for b in blobs:
		var sph := SphereMesh.new()
		sph.radius = b[1]
		sph.height = b[1] * 1.7
		sph.radial_segments = 7
		sph.rings = 4
		st.append_from(sph, 0, Transform3D(Basis(), b[0]))
	st.generate_normals()
	st.commit(mesh)
	mesh.surface_set_material(0, _foliage_material(Color(0.09, 0.13, 0.07)))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.15
	trunk.bottom_radius = 0.3
	trunk.height = 3.6
	trunk.radial_segments = 6
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 1.8, 0)))
	st.commit(mesh)
	mesh.surface_set_material(1, _trunk_material())
	return mesh


# --- Rocks and grass -----------------------------------------------------------------------------

func _scatter_rocks(root: Node3D, area: Rect2) -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 6
	sph.rings = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sph, 0, Transform3D())
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.31, 0.3)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)
	var xf: Array = []
	var cols: Array = []
	var tries := 2500
	while tries > 0 and xf.size() < 420:
		tries -= 1
		var p := _random_point(area)
		if clearance(p) < 0.5:
			continue
		var s := _rng.randf_range(0.3, 1.0)
		if _rng.randf() < 0.08:
			s *= 2.6
		var basis := Basis.from_euler(Vector3(_rng.randf() * 0.4, _rng.randf() * TAU, _rng.randf() * 0.4))
		basis = basis.scaled(Vector3(s * _rng.randf_range(1.0, 1.8), s * _rng.randf_range(0.45, 0.8), s * _rng.randf_range(1.0, 1.5)))
		xf.append(Transform3D(basis, Vector3(p.x, s * 0.12, p.y)))
		var g := _rng.randf_range(0.6, 1.15)
		cols.append(Color(g, g, g * 1.03))
	_multimesh(root, "Rocks", mesh, xf, cols)


func _scatter_grass(root: Node3D, area: Rect2) -> void:
	# A tuft: five thin blades fanned round the centre.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var ang := TAU * i / 5.0 + 0.3
		var d := Vector3(cos(ang), 0, sin(ang))
		var side := d.cross(Vector3.UP) * 0.07
		var tip := d * 0.35 + Vector3.UP * (0.55 + 0.15 * (i % 2))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, 1))
		st.add_vertex(-side)
		st.set_uv(Vector2(1, 1))
		st.add_vertex(side)
		st.set_uv(Vector2(0.5, 0))
		st.add_vertex(tip)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter(&"base_color", Color(0.12, 0.15, 0.07))
	mat.set_shader_parameter(&"is_grass", true)
	mesh.surface_set_material(0, mat)
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.06
	var xf: Array = []
	var cols: Array = []
	var tries := 60000
	while tries > 0 and xf.size() < 14000:
		tries -= 1
		var p := _random_point(area)
		if noise.get_noise_2d(p.x, p.y) < -0.1:
			continue
		if clearance(p) < -1.5:
			continue
		var s := _rng.randf_range(0.6, 1.4)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.7, 1.3), s)), Vector3(p.x, 0, p.y)))
		cols.append(Color.from_hsv(_rng.randf_range(0.2, 0.3), _rng.randf_range(0.4, 0.7), _rng.randf_range(0.6, 1.1)))
	_multimesh(root, "Grass", mesh, xf, cols, false)


# --- Roadside: barriers and street lamps -------------------------------------------------------

func _place_roadside(root: Node3D, graph: LaneGraph) -> void:
	var width: float = Tuning.get_value("map.lane_width")
	var lamps := Node3D.new()
	lamps.name = "StreetLamps"
	root.add_child(lamps)
	var barrier := _barrier_mesh()
	var bx: Array = []
	var lamp_i := 0
	for e in graph.edges():
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var length := a.distance_to(b)
		var along := 9.0
		while along < length - 9.0:
			var s := -1.0 if lamp_i % 2 == 0 else 1.0
			var p := a + dir * along + side * s * (width * 0.5 + 1.4)
			if clearance(p) > -LANE_CLEAR + 0.5:
				_lamp(lamps, p, -side * s, lamp_i)
			lamp_i += 1
			along += 15.0
		# Barrier runs: short broken lines of jersey barriers on the shoulder.
		along = 7.0
		while along < length - 7.0:
			if _rng.randf() < 0.45:
				var s2 := -1.0 if _rng.randf() < 0.5 else 1.0
				var count := _rng.randi_range(2, 4)
				for k in count:
					var q := a + dir * (along + k * 2.1) + side * s2 * (width * 0.5 + 2.2 + _rng.randf() * 0.4)
					if clearance(q) < -LANE_CLEAR + 1.5:
						continue
					var yaw := atan2(dir.x, dir.y) + _rng.randf_range(-0.12, 0.12)
					if _rng.randf() < 0.15:
						yaw += _rng.randf_range(0.4, 1.2)
					bx.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, 0, q.y)))
			along += _rng.randf_range(8.0, 14.0)
	_multimesh(root, "Barriers", barrier, bx)


## A jersey barrier: wide foot, sloped waist, narrow top, 2 m long.
func _barrier_mesh() -> ArrayMesh:
	var prof := PackedVector2Array([Vector2(-0.3, 0), Vector2(-0.3, 0.08), Vector2(-0.2, 0.3), Vector2(-0.08, 0.82), Vector2(0.08, 0.82), Vector2(0.2, 0.3), Vector2(0.3, 0.08), Vector2(0.3, 0)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var p0 := prof[i]
		var p1 := prof[i + 1]
		var v := [Vector3(p0.x, p0.y, -1.0), Vector3(p1.x, p1.y, -1.0), Vector3(p1.x, p1.y, 1.0), Vector3(p0.x, p0.y, 1.0)]
		st.add_vertex(v[0]); st.add_vertex(v[2]); st.add_vertex(v[1])
		st.add_vertex(v[0]); st.add_vertex(v[3]); st.add_vertex(v[2])
	for z in [-1.0, 1.0]:
		for i in range(1, prof.size() - 1):
			var a := Vector3(prof[0].x, prof[0].y, z)
			var b := Vector3(prof[i].x, prof[i].y, z)
			var c := Vector3(prof[i + 1].x, prof[i + 1].y, z)
			if z > 0.0:
				st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			else:
				st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.generate_normals()
	var mesh := st.commit()
	var mat: StandardMaterial3D = CONCRETE_MID.duplicate()
	mat.albedo_color = Color(0.48, 0.49, 0.48)
	mesh.surface_set_material(0, mat)
	return mesh


## A tall highway lamp on the shoulder, its arm reaching over the lane, with a cool downlight.
## Every fifth lamp is dead.
func _lamp(parent: Node3D, p: Vector2, toward_lane: Vector2, i: int) -> void:
	var lamp := Node3D.new()
	lamp.name = "Lamp%d" % i
	lamp.position = Vector3(p.x, 0, p.y)
	parent.add_child(lamp)
	lamp.look_at(lamp.position + Vector3(toward_lane.x, 0, toward_lane.y), Vector3.UP)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.12
	pm.height = 7.0
	pm.radial_segments = 6
	pm.material = CONCRETE_DARK
	pole.mesh = pm
	pole.position.y = 3.5
	lamp.add_child(pole)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.12, 0.12, 2.4)
	am.material = CONCRETE_DARK
	arm.mesh = am
	arm.position = Vector3(0, 6.95, -1.1)
	lamp.add_child(arm)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.36, 0.14, 0.8)
	head.mesh = hm
	head.position = Vector3(0, 6.85, -2.2)
	var dead := i % 5 == 3
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.2, 0.2, 0.22)
	if not dead:
		hmat.emission_enabled = true
		hmat.emission = Color(0.82, 0.9, 1.0)
		hmat.emission_energy_multiplier = 4.0
	head.material_override = hmat
	lamp.add_child(head)
	if dead:
		return
	var light := SpotLight3D.new()
	light.position = Vector3(0, 6.7, -2.2)
	light.rotation_degrees = Vector3(-90, 0, 0)
	light.light_color = Color(0.78, 0.87, 1.0)
	light.light_energy = 5.0
	light.light_volumetric_fog_energy = 1.5
	light.spot_range = 11.0
	light.spot_angle = 52.0
	light.spot_attenuation = 0.8
	light.shadow_enabled = false
	lamp.add_child(light)


# --- Skyline -------------------------------------------------------------------------------------

## Brutalist towers with lit window grids, numbered concrete pylons and white spires with crimson
## beacons, in rows beyond the play area's sides and far end, fading into the fog.
func _build_skyline(root: Node3D, size: Vector2) -> void:
	var sky := Node3D.new()
	sky.name = "Skyline"
	root.add_child(sky)
	var half := size * 0.5
	var spots: Array = []
	# Sides: two staggered rows each.
	var z := -half.y - 40.0
	while z < half.y + 10.0:
		for sgn in [-1.0, 1.0]:
			spots.append(Vector3(sgn * (half.x + 22.0 + _rng.randf() * 14.0), 0, z + _rng.randf() * 8.0))
			spots.append(Vector3(sgn * (half.x + 52.0 + _rng.randf() * 20.0), 0, z + 12.0 + _rng.randf() * 8.0))
		z += 26.0
	# Far end.
	var x := -half.x - 30.0
	while x < half.x + 30.0:
		spots.append(Vector3(x + _rng.randf() * 10.0, 0, -half.y - 26.0 - _rng.randf() * 16.0))
		spots.append(Vector3(x + 14.0 + _rng.randf() * 10.0, 0, -half.y - 60.0 - _rng.randf() * 20.0))
		x += 28.0
	for i in spots.size():
		var at: Vector3 = spots[i]
		var r := _rng.randf()
		if r < 0.14:
			_spire(sky, at, i)
		else:
			_tower(sky, at, i)


func _tower(parent: Node3D, at: Vector3, i: int) -> void:
	var w := _rng.randf_range(12.0, 22.0)
	var d := _rng.randf_range(10.0, 18.0)
	var h := _rng.randf_range(26.0, 70.0)
	var node := Node3D.new()
	node.name = "Tower%d" % i
	node.position = at
	node.rotation.y = _rng.randf_range(-0.15, 0.15)
	parent.add_child(node)
	var mat := ShaderMaterial.new()
	mat.shader = TOWER_SHADER
	mat.set_shader_parameter(&"seed", float(i) * 7.31)
	mat.set_shader_parameter(&"lit_ratio", _rng.randf_range(0.04, 0.22))
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	body.mesh = bm
	body.material_override = mat
	body.position.y = h * 0.5
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(body)
	# Stepped crown or a heavy cantilevered slab on top.
	var crown := MeshInstance3D.new()
	var cm := BoxMesh.new()
	if _rng.randf() < 0.5:
		cm.size = Vector3(w * 0.6, _rng.randf_range(4.0, 10.0), d * 0.6)
	else:
		cm.size = Vector3(w * 1.15, 3.0, d * 1.15)
	cm.material = MONOLITH_PALE
	crown.mesh = cm
	crown.position.y = h + cm.size.y * 0.5
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(crown)
	# Plinth.
	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(w + 4.0, 3.0, d + 4.0)
	pm.material = CONCRETE_DARK
	plinth.mesh = pm
	plinth.position.y = 1.5
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(plinth)


func _spire(parent: Node3D, at: Vector3, i: int) -> void:
	var h := _rng.randf_range(60.0, 95.0)
	var node := Node3D.new()
	node.name = "Spire%d" % i
	node.position = at
	parent.add_child(node)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(10, 14, 10)
	bm.material = MONOLITH_PALE
	base.mesh = bm
	base.position.y = 7.0
	node.add_child(base)
	var needle := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.0
	nm.bottom_radius = 3.6
	nm.height = h
	nm.radial_segments = 4
	nm.material = MONOLITH_PALE
	needle.mesh = nm
	needle.position.y = 14.0 + h * 0.5
	needle.rotation.y = PI * 0.25
	node.add_child(needle)
	var beacon := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7
	sm.height = 1.4
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.9, 0.1, 0.08)
	bmat.emission_enabled = true
	bmat.emission = Color(1, 0.08, 0.05)
	bmat.emission_energy_multiplier = 6.0
	sm.material = bmat
	beacon.mesh = sm
	beacon.position.y = 14.0 + h * 0.62
	node.add_child(beacon)
	for m in [base, needle, beacon]:
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
