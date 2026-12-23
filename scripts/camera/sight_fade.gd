class_name SightFade
extends Node
## Sees through whatever stands between the low camera and the hero, or troops near the hero: ridges,
## ruins and buildings turn translucent while they are in the way. Looks only; they still block shots.
## Nothing fades in the command view, which looks down on the field.

const CHECK_S := 0.12
const NEAR := 24.0
const FADED := 0.84
## A main base stays plainly there: it is the thing you defend.
const FADED_BASE := 0.45

var map: GameMap
var hero: Hero

var _left := 0.0
var _faded := {}
static var _ghosts := {}


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = CHECK_S
	var wanted := in_the_way()
	for node in _faded.keys():
		if not is_instance_valid(node):
			_faded.erase(node)
		elif node not in wanted:
			_show(node, true)
			_faded.erase(node)
	for node in wanted:
		if not _faded.has(node):
			_show(node, false)
			_faded[node] = true


## How far in front of someone (toward the camera) a thing can hide them, per metre it stands: the lower
## the close camera looks, the farther.
static func shade_per_m() -> float:
	return 1.0 / tan(deg_to_rad(TacticalCamera.setting("pitch_deg")))


## Zoomed out to the steep view of the field.
static func commanding() -> bool:
	return TacticalCamera.distance() >= float(Tuning.get_value("camera.command_distance"))


## Every node hiding the hero or troops near it right now.
func in_the_way() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if hero == null or map == null or not hero.is_alive() or commanding():
		return out
	var at := LaneGraph.to_plane(hero.global_position)
	var people: Array[Vector2] = [at]
	for u in map.units_root().get_children():
		if u is Unit and u.plane_position().distance_to(at) < NEAR:
			people.append(u.plane_position())
	var pieces := map.get_node_or_null("Terrain")
	if pieces != null and map.terrain != null:
		for i in mini(map.terrain.boxes.size(), pieces.get_child_count()):
			var box: Dictionary = map.terrain.boxes[i]
			if box["sight"] and people.any(func(p: Vector2) -> bool: return Terrain.hides(box, p, float(box["height"]) * shade_per_m())):
				out.append(pieces.get_child(i))
	for node in get_tree().get_nodes_in_group(Damage.GROUP):
		if not (node is PadBuilding or node is Base):
			continue
		var visual := node.get_node_or_null("Visual") as ArtKitPiece
		if visual == null:
			continue
		var off := at - LaneGraph.to_plane(node.global_position)
		var r: float = node.radius
		# The camera looks from +z, so only what stands south of the hero can hide it.
		if absf(off.x) < r and off.y < 0.0 and -off.y < r * 0.5 + visual.bounding_box.y * 0.7 * shade_per_m():
			out.append(visual)
	return out


static func _show(node: Node3D, solid: bool) -> void:
	var faded := FADED_BASE if node.get_parent() is Base else FADED
	var meshes := node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		meshes.append(node)
	for m in meshes:
		if not BrowserLook.active():
			m.transparency = 0.0 if solid else faded
			continue
		# The browser renderer ignores `transparency`, so the piece wears a see-through material instead.
		if solid:
			m.material_override = m.get_meta(&"solid") if m.has_meta(&"solid") else null
			m.remove_meta(&"solid")
		else:
			if m.material_override != null:
				m.set_meta(&"solid", m.material_override)
			m.material_override = _ghost_material(faded)


static func _ghost_material(faded: float) -> StandardMaterial3D:
	if not _ghosts.has(faded):
		var ghost := StandardMaterial3D.new()
		ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost.albedo_color = Color(0.52, 0.46, 0.36) if faded == FADED_BASE else Color(0.3, 0.29, 0.27)
		ghost.albedo_color.a = 1.0 - faded
		ghost.roughness = 1.0
		_ghosts[faded] = ghost
	return _ghosts[faded]
