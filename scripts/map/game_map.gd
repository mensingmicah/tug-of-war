class_name GameMap
extends Node3D
## A map built from map data (data/maps/*.json): ground, blocking terrain, and a pad or base scene
## on each graph node. The site graph is the single source for where everything sits; its edges
## ("links") only say which sites are neighbors. While in the tree the map sets `Terrain.active`,
## so units path freely round the terrain.

const DESERT := &"desert"
const CITY := &"city"

const PAD_SCENE := preload("res://scenes/map/pad.tscn")
const BASE_SCENE := preload("res://scenes/map/base.tscn")

@export_file("*.json") var map_path: String = "res://data/maps/open_field.json"

var graph: LaneGraph
var size := Vector2(60, 100)
## Name shown to the player and written to the match log.
var display_name := ""
## How the map is dressed and lit ("look" in map data): &"desert" or &"city".
var look := DESERT
## How hard it rains, 0 (dry) to 1 ("rain" in map data). Shaders read it as the global "wetness".
var rain := 0.0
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
	TacticalCamera.map_settings = data.get("camera", {})
	look = StringName(data.get("look", DESERT))
	rain = float(data.get("rain", 0.0))
	RenderingServer.global_shader_parameter_set(&"wetness", rain)
	terrain = Terrain.from_dict(data)
	Terrain.active = terrain
	_build_ground()
	add_child(TerrainVisuals.build(terrain))
	_build_sites()
	_build_units_root()
	_build_backdrop()


func _exit_tree() -> void:
	if terrain != null and Terrain.active == terrain:
		Terrain.active = null
		TacticalCamera.map_settings = {}
		RenderingServer.global_shader_parameter_set(&"wetness", 0.0)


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
	add_child(CityVisuals.ground(graph, size) if look == CITY else MapDressing.build_ground(graph, size))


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


## The scenery round the play area (visual only): desert scrub and skyline, or the city.
## Nothing is placed beyond the player base (+Z), so nothing stands between the camera and play.
func _build_backdrop() -> void:
	if look == CITY:
		CityVisuals.dress(self, size, terrain, rain)
	else:
		MapDressing.new().dress(self, graph, size, terrain)
