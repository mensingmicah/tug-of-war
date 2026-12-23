class_name TerrainVisuals
extends RefCounted
## Visual-only meshes for an open map's terrain boxes: rock ridges, broken concrete ruins and a
## walled canal with bridge decks. Each piece fills its box's footprint, so what looks solid is
## solid, and stays low enough (about 3 m) that the tactical camera sees units behind it.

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
			Terrain.BLOCK:
				CityVisuals.block(piece, b)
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


## Scanned boulders shoulder to shoulder over the footprint, tallest along the spine.
static func _ridge(parent: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var rock := MapDressing._glb_mesh("boulder_01.glb")
	var aabb := rock.get_aabb()
	var unit := Vector3(1.0 / maxf(aabb.size.x, 0.01), 1.0 / maxf(aabb.size.y, 0.01), 1.0 / maxf(aabb.size.z, 0.01))
	var xf: Array[Transform3D] = []
	var step := 1.6
	var nx := ceili(half.x * 2.0 / step)
	var nz := ceili(half.y * 2.0 / step)
	for ix in nx:
		for iz in nz:
			var x := lerpf(-half.x + 0.8, half.x - 0.8, ix / float(maxi(nx - 1, 1)))
			var z := lerpf(-half.y + 0.8, half.y - 0.8, iz / float(maxi(nz - 1, 1)))
			var spine := 1.0 - 0.55 * absf(z) / half.y - 0.35 * pow(absf(x) / half.x, 3.0)
			var tall := (1.4 + 2.6 * spine) * rng.randf_range(0.75, 1.1)
			var wide := rng.randf_range(2.6, 3.4)
			var turn := Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)))
			var sc := Vector3(wide * unit.x, tall * unit.y, wide * unit.z)
			xf.append(Transform3D(turn * Basis.from_scale(sc), Vector3(x, -0.15 - aabb.position.y * sc.y, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rock
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	parent.add_child(inst)


## A fortified compound filling the footprint: concrete blast walls down the long sides (a few
## knocked askew or missing), sand-filled bastions across the ends, a watchtower in one corner
## and supply junk inside. Everything stays inside the box, so what looks solid is solid.
static func _ruin(parent: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	_box(parent, Vector3(half.x * 2.0, 0.15, half.y * 2.0), Vector3(0, 0.075, 0), CONCRETE_DARK)
	var n := floori(half.x * 2.0 / 1.2)
	for sgn in [-1.0, 1.0]:
		for i in n:
			if rng.randf() < 0.12:
				continue
			var x := -half.x + 0.6 + i * (half.x * 2.0 - 1.2) / maxf(n - 1, 1)
			var w := _kit(parent, "t_wall.glb", Vector3(x, 0, sgn * (half.y - 0.55)), 0.0 if sgn < 0.0 else PI)
			if rng.randf() < 0.15:
				w.rotation.x = rng.randf_range(0.12, 0.3)  # slumps inward, staying inside the box
				w.rotation.y += rng.randf_range(-0.15, 0.15)
	var m := floori(half.y * 2.0 - 2.2)
	for sgn in [-1.0, 1.0]:
		for i in m:
			var z := -half.y + 1.6 + i
			_kit(parent, "hesco.glb", Vector3(sgn * (half.x - 0.55), 0, z), 0.0)
			if rng.randf() < 0.5:
				_kit(parent, "hesco.glb", Vector3(sgn * (half.x - 0.55), 1.0, z), 0.0)
	if half.x >= 3.5 and half.y >= 2.4:
		_kit(parent, "watchtower.glb", Vector3(-half.x + 2.1, 0, 0), PI * 0.5)
	var junk := ["old_military_crate.glb", "wooden_military_crate.glb", "Barrel_01.glb", "metal_jerrycan_green.glb"]
	for i in roundi(half.x):
		_kit(parent, junk[rng.randi() % junk.size()], Vector3(rng.randf_range(-0.5, 1.0) * (half.x - 1.6), 0.15, rng.randf_range(-1, 1) * (half.y - 1.4)), rng.randf() * TAU)
	GrittySkin.apply(parent, "neutral")


static func _kit(parent: Node3D, file: String, at: Vector3, yaw: float) -> Node3D:
	var n: Node3D = load("res://art_kit/gritty/models/" + file).instantiate()
	n.position = at
	n.rotation.y = yaw
	parent.add_child(n)
	return n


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
