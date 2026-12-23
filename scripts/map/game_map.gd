class_name GameMap
extends Node3D
## A gray-box map built from map data (data/maps/*.json): ground, lane strips, and a pad or base
## scene on each graph node. The lane graph is the single source for where everything sits.
##
## A map whose data has "terrain" is an open map: it draws no lanes, its graph edges ("links") only
## say which sites are neighbors, and it sets `Terrain.active` so units path freely round the
## terrain. Every other map is a lane map.

const PAD_SCENE := preload("res://scenes/map/pad.tscn")
const BASE_SCENE := preload("res://scenes/map/base.tscn")

@export_file("*.json") var map_path: String = "res://data/maps/test_map.json"

var graph: LaneGraph
var size := Vector2(60, 100)
## Name shown to the player and written to the match log.
var display_name := ""
## Blocking terrain, on an open map only; null on a lane map.
var terrain: Terrain

## Pad and base nodes by graph id, filled in _ready.
var sites: Dictionary = {}


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("GameMap: cannot read %s" % map_path)
		return
	graph = LaneGraph.from_dict(data)
	if data.has("size"):
		size = Vector2(data["size"][0], data["size"][1])
	display_name = data.get("name", "")
	if data.has("terrain"):
		terrain = Terrain.from_dict(data)
	Terrain.active = terrain
	_build_ground()
	if terrain == null:
		_build_lanes()
	else:
		add_child(TerrainVisuals.build(terrain))
	_build_sites()
	_build_units_root()
	_build_backdrop()


func _exit_tree() -> void:
	if terrain != null and Terrain.active == terrain:
		Terrain.active = null


## World position of the map's center, on the ground.
func center() -> Vector3:
	return Vector3.ZERO


func pads() -> Array[Pad]:
	var out: Array[Pad] = []
	for id in sites:
		if sites[id] is Pad:
			out.append(sites[id])
	return out


func bases() -> Array[Base]:
	var out: Array[Base] = []
	for id in sites:
		if sites[id] is Base:
			out.append(sites[id])
	return out


## The node every trained unit is added to.
func units_root() -> Node3D:
	return get_node("Units")


func _build_units_root() -> void:
	var root := Node3D.new()
	root.name = "Units"
	add_child(root)
	for pad in pads():
		pad.units_parent = root
		for base in bases():
			var d := base.position - pad.position
			pad.base_dirs[base.side] = Vector3(d.x, 0.0, d.z).normalized()
	for base in bases():
		if base.guard != null:
			base.guard.units_parent = root


func _build_ground() -> void:
	add_child(MapDressing.build_ground(graph, size, Tuning.get_value("map.lane_width"), terrain == null))


func _build_lanes() -> void:
	var root := Node3D.new()
	root.name = "Lanes"
	add_child(root)
	var width: float = Tuning.get_value("map.lane_width")
	for e in graph.edges():
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, 0.05, a.distance_to(b))
		mesh.material = MapDressing.lane_material(a, b, width)
		var strip := MeshInstance3D.new()
		strip.name = "%s-%s" % [e[0], e[1]]
		strip.mesh = mesh
		root.add_child(strip)
		var mid := LaneGraph.to_world((a + b) * 0.5, 0.03)
		strip.look_at_from_position(mid, LaneGraph.to_world(b, 0.03), Vector3.UP)
		MapDressing.add_curbs(strip, a.distance_to(b), width, _site_trim(e[0]), _site_trim(e[1]))


## How far a lane's curbs stop short of the site at one end.
func _site_trim(id: StringName) -> float:
	return 4.6 if graph.kind_of(id) == &"pad" else 8.0


func _build_sites() -> void:
	for kind in [&"pad", &"base"]:
		var root := Node3D.new()
		root.name = "Pads" if kind == &"pad" else "Bases"
		add_child(root)
		for id in graph.nodes_of_kind(kind):
			var site: OwnedSite = (PAD_SCENE if kind == &"pad" else BASE_SCENE).instantiate()
			site.name = str(id)
			site.node_id = id
			site.side = graph.side_of(id)
			site.position = LaneGraph.to_world(graph.position_of(id))
			if site is Pad:
				site.income_mult = graph.income_of(id)
				site.slots = graph.slots_of(id)
			root.add_child(site)
			sites[id] = site


## Trees, rocks, grass, roadside props and a fogged skyline round the play area (visual only).
## Nothing is placed beyond the player base (+Z), so nothing stands between the camera and play.
func _build_backdrop() -> void:
	MapDressing.new().dress(self, graph, size, terrain)
