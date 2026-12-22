class_name TerrainVisuals
extends RefCounted
## Visual-only meshes for an open map's terrain boxes: rock ridges, broken concrete ruins and a
## walled canal with bridge decks. Each piece fills its box's footprint, so what looks solid is
## solid, and stays low enough (about 3 m) that the tactical camera sees units behind it.

const ROCK_COLOR := Color(0.3, 0.31, 0.3)
const CONCRETE_MID := preload("res://art_kit/materials/mat_concrete_mid.tres")
const CONCRETE_DARK := preload("res://art_kit/materials/mat_concrete_dark.tres")
const MONOLITH_PALE := preload("res://art_kit/materials/mat_monolith_pale.tres")


## A "Terrain" node holding one child per box of `terrain` and one per bridge deck.
static func build(terrain: Terrain) -> Node3D:
	var root := Node3D.new()
	root.name = "Terrain"
	var rng := RandomNumberGenerator.new()
	rng.seed = 1802
	for b in terrain.boxes:
		var piece := _piece(root, b["pos"], b["yaw"])
		match b["kind"]:
			Terrain.CANAL:
				_canal(piece, b["half"])
			Terrain.RIDGE:
				_ridge(piece, b["half"], rng)
			_:
				_ruin(piece, b["half"], rng)
	for d in terrain.decks:
		_deck(_piece(root, d["pos"], d["yaw"]), d["half"])
	return root


# Local +X runs along the box. Ground-plane yaw turns +x toward +z, which is -Y rotation in 3D.
static func _piece(root: Node3D, pos: Vector2, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(pos.x, 0, pos.y)
	n.rotation.y = -yaw
	root.add_child(n)
	return n


static func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.rotation = turn
	parent.add_child(m)


## Faceted boulders shoulder to shoulder over the footprint, tallest along the spine.
static func _ridge(parent: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 7
	sph.rings = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat shading: unshared vertices, one normal per face.
	var arrays := sph.get_mesh_arrays()
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_smooth_group(-1)
		st.add_vertex(arrays[Mesh.ARRAY_VERTEX][i])
	st.generate_normals()
	var rock := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROCK_COLOR
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	rock.surface_set_material(0, mat)
	var xf: Array[Transform3D] = []
	var step := 1.5
	var nx := ceili(half.x * 2.0 / step)
	var nz := ceili(half.y * 2.0 / step)
	for ix in nx:
		for iz in nz:
			var x := lerpf(-half.x + 0.8, half.x - 0.8, ix / float(maxi(nx - 1, 1)))
			var z := lerpf(-half.y + 0.8, half.y - 0.8, iz / float(maxi(nz - 1, 1)))
			var spine := 1.0 - 0.55 * absf(z) / half.y - 0.35 * pow(absf(x) / half.x, 3.0)
			var tall := (1.6 + 3.6 * spine) * rng.randf_range(0.75, 1.1)
			var wide := rng.randf_range(2.2, 2.9)
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
			xf.append(Transform3D(turn * Basis.from_scale(Vector3(wide, tall, wide)), Vector3(x, 0.1, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = rock
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		var g := rng.randf_range(0.7, 1.25)
		mm.set_instance_color(i, Color(g, g, g * 1.04))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	parent.add_child(inst)


## The stump of a secular-era building: outer walls broken to uneven heights round a rubble floor.
static func _ruin(parent: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var t := 0.6
	_box(parent, Vector3(half.x * 2.0, 0.5, half.y * 2.0), Vector3(0, 0.25, 0), CONCRETE_DARK)
	for s in [-1.0, 1.0]:
		var n := roundi(half.x)
		for i in n:
			var h := rng.randf_range(1.3, 3.2)
			_box(parent, Vector3(half.x * 2.0 / n, h, t), Vector3(-half.x + (i + 0.5) * half.x * 2.0 / n, h * 0.5, s * (half.y - t * 0.5)), CONCRETE_MID)
		n = roundi(half.y)
		for i in n:
			var h := rng.randf_range(1.3, 3.2)
			_box(parent, Vector3(t, h, half.y * 2.0 / n), Vector3(s * (half.x - t * 0.5), h * 0.5, -half.y + (i + 0.5) * half.y * 2.0 / n), CONCRETE_MID)
	for i in roundi(half.x * half.y):
		var s := rng.randf_range(0.6, 1.6)
		_box(parent, Vector3(s, s * 0.6, s * 0.8), Vector3(rng.randf_range(-1, 1) * (half.x - 1.4), 0.7, rng.randf_range(-1, 1) * (half.y - 1.4)),
			MONOLITH_PALE if rng.randf() < 0.3 else CONCRETE_MID, Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6))


## Dark still water between low concrete walls.
static func _canal(parent: Node3D, half: Vector2) -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.03, 0.07, 0.1)
	water.metallic = 0.3
	water.roughness = 0.08
	var wall := 0.5
	_box(parent, Vector3(half.x * 2.0, 0.08, half.y * 2.0), Vector3(0, 0.04, 0), water)
	for s in [-1.0, 1.0]:
		_box(parent, Vector3(half.x * 2.0, 0.5, wall), Vector3(0, 0.25, s * (half.y - wall * 0.5)), CONCRETE_MID)
		_box(parent, Vector3(wall, 0.5, half.y * 2.0), Vector3(s * (half.x - wall * 0.5), 0.25, 0), CONCRETE_MID)


## A bridge deck flush with the ground, so units on it stay on the plane (D-026), with
## pale edge lines so it reads as the way across.
static func _deck(parent: Node3D, half: Vector2) -> void:
	_box(parent, Vector3(half.x * 2.0, 0.08, half.y * 2.0), Vector3(0, 0.04, 0), CONCRETE_MID)
	for s in [-1.0, 1.0]:
		_box(parent, Vector3(0.25, 0.1, half.y * 2.0), Vector3(s * (half.x - 0.5), 0.05, 0), MONOLITH_PALE)
