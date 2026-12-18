class_name GameMap
extends Node3D
## A gray-box map built from map data (data/maps/*.json): ground, lane strips, and a pad or base
## scene on each graph node. The lane graph is the single source for where everything sits.

const PAD_SCENE := preload("res://scenes/map/pad.tscn")
const BASE_SCENE := preload("res://scenes/map/base.tscn")

@export_file("*.json") var map_path: String = "res://data/maps/test_map.json"

var graph: LaneGraph
var size := Vector2(60, 100)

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
	_build_ground()
	_build_lanes()
	_build_sites()
	_build_units_root()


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


func _build_ground() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.19, 0.14)
	mesh.material = mat
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = mesh
	add_child(ground)


func _build_lanes() -> void:
	var root := Node3D.new()
	root.name = "Lanes"
	add_child(root)
	var width: float = Tuning.get_value("map.lane_width")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.43, 0.45)
	for e in graph.edges():
		var a := graph.position_of(e[0])
		var b := graph.position_of(e[1])
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, 0.05, a.distance_to(b))
		mesh.material = mat
		var strip := MeshInstance3D.new()
		strip.name = "%s-%s" % [e[0], e[1]]
		strip.mesh = mesh
		root.add_child(strip)
		var mid := LaneGraph.to_world((a + b) * 0.5, 0.03)
		strip.look_at_from_position(mid, LaneGraph.to_world(b, 0.03), Vector3.UP)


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
			root.add_child(site)
			sites[id] = site
