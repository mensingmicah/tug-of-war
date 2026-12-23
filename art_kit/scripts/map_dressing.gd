class_name MapDressing
extends RefCounted
## Visual-only map dressing (no colliders, no gameplay): the parkland ground shader, and
## scattered trees, rocks, grass and a fogged skyline round the play area. GameMap calls these from its build steps.
## Placement is seeded, so every run of a map looks the same.

const GROUND_MAT := preload("res://art_kit/gritty/mat_battlefield_ground.tres")
const CONCRETE_DARK := preload("res://art_kit/materials/mat_concrete_dark.tres")
const MONOLITH_PALE := preload("res://art_kit/materials/mat_monolith_pale.tres")
const TOWER_SHADER := preload("res://art_kit/shaders/tower_windows.gdshader")

## Ground extends this far past the playable area on every side, so the camera never sees an edge.
const GROUND_MARGIN := 260.0
## Clear distance (m) kept free of props round sites.
const PAD_CLEAR := 7.5
const BASE_CLEAR := 13.0

## Pad and base centres (x, z, radius), set by `dress`.
var _sites: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()
## Keeps the play area clear: no trees or rocks where units walk, no grass on terrain.
var _terrain: Terrain


## The ground plane: the play area plus a wide margin, in desert photo textures, with vehicle
## tracks worn along the routes between sites and packed gravel round each site.
static func build_ground(graph: LaneGraph, size: Vector2) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size + Vector2.ONE * GROUND_MARGIN * 2.0
	# Enough vertices that per-vertex fog doesn't smear across the huge plane in the browser.
	mesh.subdivide_width = 32
	mesh.subdivide_depth = 32
	var mat: ShaderMaterial = GROUND_MAT.duplicate()
	var tracks := PackedVector4Array()
	for e in graph.edges():
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		tracks.append(Vector4(a.x, a.y, b.x, b.y))
	var sites := PackedVector4Array()
	for id in graph.node_ids():
		var p := graph.position_of(id)
		sites.append(Vector4(p.x, p.y, 5.0 if graph.kind_of(id) == &"pad" else 9.0, 0.0))
	var track_count := mini(tracks.size(), 16)
	var site_count := mini(sites.size(), 12)
	tracks.resize(16)
	sites.resize(12)
	mat.set_shader_parameter(&"tracks", tracks)
	mat.set_shader_parameter(&"track_count", track_count)
	mat.set_shader_parameter(&"sites", sites)
	mat.set_shader_parameter(&"site_count", site_count)
	mesh.material = mat
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	return ground


## Scatters trees, rocks, grass and the skyline under a new
## "Dressing" node of `map`.
func dress(map: Node3D, graph: LaneGraph, size: Vector2, terrain: Terrain, seed_value: int = 1977) -> Node3D:
	_rng.seed = seed_value
	_terrain = terrain
	for id in graph.node_ids():
		var p := graph.position_of(id)
		_sites.append(Vector3(p.x, p.y, PAD_CLEAR if graph.kind_of(id) == &"pad" else BASE_CLEAR))
	var root := Node3D.new()
	root.name = "Dressing"
	map.add_child(root)
	var area := Rect2(-size * 0.5 - Vector2(70, 50), size + Vector2(140, 80))
	_scatter_scrub(root, area)
	_scatter_rocks(root, area)
	_scatter_grass(root, area)
	_scatter_debris(root, area)
	_place_wrecks(root, area)
	_build_skyline(root, size)
	return root


## How clear of play ground point `p` is (negative inside a site). Anywhere in the play area counts
## as just inside: grass grows, but nothing stands there that looks solid and isn't.
func clearance(p: Vector2) -> float:
	if _terrain.distance(p) < 0.4 or _terrain.on_deck(p):
		return -INF
	var q := (p - _terrain.bounds.get_center()).abs() - _terrain.bounds.size * 0.5
	var d := maxf(maxf(q.x, q.y), -1.0)
	for c in _sites:
		d = minf(d, p.distance_to(Vector2(c.x, c.y)) - c.z)
	return d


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


# --- Desert dressing (Poly Haven CC0 scans, art_kit/gritty) ----------------------------------

const GRITTY := "res://art_kit/gritty/models/"


## The first mesh in a gritty model, with its own materials.
static func _glb_mesh(file: String) -> Mesh:
	var scene: Node = load(GRITTY + file).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	scene.free()
	return mesh


## Dead trunks and dry scrub in clumps: dense in the margins, sparse near play, none in it.
func _scatter_scrub(root: Node3D, area: Rect2) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.035
	var xf_t: Array = []
	var xf_s: Array = []
	var tries := 5000
	while tries > 0:
		tries -= 1
		var p := _random_point(area)
		if clearance(p) < 3.0 + _rng.randf() * 3.0:
			continue
		# Nothing tall on the camera's side: it sits low, right over that strip.
		if p.y > _terrain.bounds.end.y:
			continue
		var density := noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
		if _rng.randf() > density * density * 0.9:
			continue
		var s := _rng.randf_range(0.7, 1.3)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
		if _rng.randf() < 0.18:
			xf_t.append(Transform3D(basis, Vector3(p.x, 0, p.y)))
		else:
			xf_s.append(Transform3D(basis, Vector3(p.x, 0, p.y)))
	_multimesh(root, "DeadTrees", _glb_mesh("dead_tree_trunk.glb"), xf_t)
	_multimesh(root, "Scrub", _glb_mesh("shrub_01.glb"), xf_s)


## Scanned boulders and rock clusters off the play area.
func _scatter_rocks(root: Node3D, area: Rect2) -> void:
	var xf_b: Array = []
	var xf_r: Array = []
	var tries := 2500
	while tries > 0 and xf_b.size() + xf_r.size() < 260:
		tries -= 1
		var p := _random_point(area)
		if clearance(p) < 0.5:
			continue
		var s := _rng.randf_range(0.6, 1.5)
		if _rng.randf() < 0.08:
			s *= 2.2
		var basis := Basis.from_euler(Vector3(_rng.randf() * 0.3, _rng.randf() * TAU, _rng.randf() * 0.3)).scaled(Vector3.ONE * s)
		if _rng.randf() < 0.4:
			xf_b.append(Transform3D(basis, Vector3(p.x, -0.1 * s, p.y)))
		else:
			xf_r.append(Transform3D(basis, Vector3(p.x, 0, p.y)))
	_multimesh(root, "Boulders", _glb_mesh("boulder_01.glb"), xf_b)
	_multimesh(root, "Rocks", _glb_mesh("rock_moss_set_01.glb"), xf_r)


## Dry grass tufts, thinly, including at the edges of play.
func _scatter_grass(root: Node3D, area: Rect2) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.06
	var xf: Array = []
	var tries := 20000
	while tries > 0 and xf.size() < 2500:
		tries -= 1
		var p := _random_point(area)
		if noise.get_noise_2d(p.x, p.y) < 0.15:
			continue
		if clearance(p) < -1.5:
			continue
		var s := _rng.randf_range(0.5, 1.1)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.7, 1.2), s)), Vector3(p.x, 0, p.y)))
	_multimesh(root, "Grass", _glb_mesh("grass_medium_01.glb"), xf, [], false)


## Small stones everywhere, play area included (too small to look like cover).
func _scatter_debris(root: Node3D, area: Rect2) -> void:
	var xf: Array = []
	for i in 2200:
		var p := _random_point(area)
		if clearance(p) == -INF:
			continue
		var s := _rng.randf_range(0.1, 0.35)
		xf.append(Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())).scaled(Vector3(s, s * 0.6, s)), Vector3(p.x, 0, p.y)))
	_multimesh(root, "Stones", _glb_mesh("rock_moss_set_01.glb"), xf, [], false)


## Abandoned war junk off the play area: covered wrecks, barrier lines, crate and drum dumps.
func _place_wrecks(root: Node3D, area: Rect2) -> void:
	var junk := Node3D.new()
	junk.name = "Wrecks"
	root.add_child(junk)
	var kinds := ["old_military_crate.glb", "wooden_military_crate.glb", "Barrel_01.glb", "barrel_03.glb", "metal_jerrycan_green.glb"]
	var placed := 0
	var tries := 600
	while tries > 0 and placed < 26:
		tries -= 1
		var p := _random_point(area)
		if clearance(p) < 5.0 or p.y > _terrain.bounds.end.y:
			continue
		placed += 1
		var yaw := _rng.randf() * TAU
		var r := _rng.randf()
		if r < 0.3:
			_add_model(junk, "covered_car.glb", p, yaw)
		elif r < 0.6:
			for b in 4:
				var off := Vector2(cos(yaw), sin(yaw)) * (b * 2.0)
				_add_model(junk, "concrete_road_barrier.glb" if b % 2 else "concrete_road_barrier_02.glb", p + off, -yaw + PI * 0.5 + _rng.randf_range(-0.2, 0.2))
		else:
			for k in 6:
				_add_model(junk, kinds[_rng.randi() % kinds.size()], p + Vector2(_rng.randf_range(-2, 2), _rng.randf_range(-2, 2)), _rng.randf() * TAU)


func _add_model(parent: Node3D, file: String, p: Vector2, yaw: float) -> void:
	var n: Node3D = load(GRITTY + file).instantiate()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = yaw
	parent.add_child(n)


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
