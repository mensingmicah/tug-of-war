class_name LaneGraph
extends RefCounted
## The waypoint graph units move on (D-030): nodes are bases, pads and junctions; edges are lane
## segments between them. Everything is on the ground plane, so positions are Vector2(x, z).
##
## Build one from map data with LaneGraph.load_file(path) or from_dict(data). Map data lists nodes
## and lanes; each lane is an ordered list of node ids, and consecutive ids become edges. An open map
## lists `links` (edges that belong to no lane) instead.

var _pos: Dictionary = {}        # id -> Vector2
var _kind: Dictionary = {}       # id -> StringName ("base", "pad", "junction")
var _side: Dictionary = {}       # id -> Side value
var _adjacent: Dictionary = {}   # id -> Array[StringName]
var _slots: Dictionary = {}      # id -> building spots, metres from the pad's center
var _income: Dictionary = {}     # id -> income multiple, for pads that pay more than one
var _lanes: Dictionary = {}      # lane name -> Array[StringName]


static func load_file(path: String) -> LaneGraph:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("LaneGraph: %s is not a JSON object" % path)
		return LaneGraph.new()
	return from_dict(parsed)


static func from_dict(data: Dictionary) -> LaneGraph:
	var graph := LaneGraph.new()
	var nodes: Dictionary = data.get("nodes", {})
	for id in nodes:
		var n: Dictionary = nodes[id]
		var p: Array = n.get("pos", [0, 0])
		graph.add_node(id, Vector2(p[0], p[1]), n.get("kind", "junction"), Side.from_name(n.get("side", "neutral")))
		var spots: Array[Vector2] = []
		for spot in n.get("slots", [[0, 0]]):
			spots.append(Vector2(spot[0], spot[1]))
		graph._slots[StringName(id)] = spots
		if n.has("income"):
			graph._income[StringName(id)] = float(n["income"])
	var lanes: Dictionary = data.get("lanes", {})
	for lane_name in lanes:
		graph.add_lane(lane_name, lanes[lane_name])
	for link in data.get("links", []):
		graph.add_edge(link[0], link[1])
	return graph


## Converts a ground-plane point to a world position at height y.
static func to_world(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Converts a world position to a ground-plane point (drops height).
static func to_plane(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func add_node(id: StringName, pos: Vector2, kind: StringName = &"junction", side: int = Side.NEUTRAL) -> void:
	_pos[id] = pos
	_kind[id] = kind
	_side[id] = side
	if not _adjacent.has(id):
		_adjacent[id] = [] as Array[StringName]


func add_edge(a: StringName, b: StringName) -> void:
	if not (_pos.has(a) and _pos.has(b)) or a == b:
		push_error("LaneGraph: bad edge %s-%s" % [a, b])
		return
	if b not in _adjacent[a]:
		_adjacent[a].append(b)
		_adjacent[b].append(a)


## Adds a named lane: an ordered node list whose consecutive nodes are joined by edges.
func add_lane(lane_name: StringName, ids: Array) -> void:
	var typed: Array[StringName] = []
	for id in ids:
		typed.append(StringName(id))
	for i in range(1, typed.size()):
		add_edge(typed[i - 1], typed[i])
	_lanes[lane_name] = typed


func has_node(id: StringName) -> bool:
	return _pos.has(id)


func node_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_pos.keys())
	return ids


## Node ids of one kind ("base", "pad" or "junction").
func nodes_of_kind(kind: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in _pos:
		if _kind[id] == kind:
			ids.append(id)
	return ids


func position_of(id: StringName) -> Vector2:
	return _pos.get(id, Vector2.ZERO)


func kind_of(id: StringName) -> StringName:
	return _kind.get(id, &"")


## Where a pad's buildings go, relative to its center. One in the middle unless the map says more.
func slots_of(id: StringName) -> Array[Vector2]:
	return _slots.get(id, [Vector2.ZERO] as Array[Vector2])


## A pad's income as a multiple of a normal pad's.
func income_of(id: StringName) -> float:
	return _income.get(id, 1.0)


func side_of(id: StringName) -> int:
	return _side.get(id, Side.NEUTRAL)


func neighbors(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_adjacent.get(id, []))
	return out


## Every edge once, as [a, b] pairs.
func edges() -> Array:
	var out := []
	for a in _adjacent:
		for b in _adjacent[a]:
			if str(a) < str(b):
				out.append([a, b])
	return out


func lane_names() -> Array[StringName]:
	var names: Array[StringName] = []
	names.assign(_lanes.keys())
	return names


func lane_nodes(lane_name: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_lanes.get(lane_name, []))
	return out


## The node closest to `pos`, optionally only nodes of one kind. Empty StringName if none match.
func nearest_node(pos: Vector2, kind: StringName = &"") -> StringName:
	var best: StringName = &""
	var best_d := INF
	for id in _pos:
		if kind != &"" and _kind[id] != kind:
			continue
		var d: float = pos.distance_squared_to(_pos[id])
		if d < best_d:
			best_d = d
			best = id
	return best


## Shortest path by distance from `from` to `to`, both ends included. Empty if either node is
## unknown or no path exists. The graph is tiny, so this is a plain O(n^2) Dijkstra.
func find_path(from: StringName, to: StringName) -> Array[StringName]:
	var path: Array[StringName] = []
	if not (_pos.has(from) and _pos.has(to)):
		return path
	var dist := {from: 0.0}
	var prev := {}
	var open := [from]
	var done := {}
	while not open.is_empty():
		var current: StringName = open[0]
		for id in open:
			if dist[id] < dist[current]:
				current = id
		open.erase(current)
		if current == to:
			break
		done[current] = true
		for next in _adjacent[current]:
			if done.has(next):
				continue
			var d: float = dist[current] + _pos[current].distance_to(_pos[next])
			if d < dist.get(next, INF):
				dist[next] = d
				prev[next] = current
				if next not in open:
					open.append(next)
	if not dist.has(to):
		return path
	var step: StringName = to
	while true:
		path.push_front(step)
		if step == from:
			break
		step = prev[step]
	return path


## Total length of a node path, in metres.
func path_length(path: Array[StringName]) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += _pos[path[i - 1]].distance_to(_pos[path[i]])
	return total


## The lane edge nearest to `pos` that runs roughly along `direction` (used by Charge, D-027).
## Each edge is considered in whichever direction better matches `direction`; it qualifies when
## the cosine between them is at least `min_alignment`. Edges within `tie_margin` metres of the
## nearest one count as equally near; among those, the one with the most lane left ahead of the
## closest point wins, so at a crossing the hero gets the edge leaving the crossing rather than the
## one arriving at it. Returns {"from": id, "to": id, "point": closest point on the edge}, or {}
## if none qualify.
func nearest_edge_in_direction(pos: Vector2, direction: Vector2, min_alignment: float = 0.5, tie_margin: float = 2.0) -> Dictionary:
	if direction.is_zero_approx():
		return {}
	var dir := direction.normalized()
	var candidates := []
	var nearest := INF
	for e in edges():
		var a: StringName = e[0]
		var b: StringName = e[1]
		var align: float = (_pos[b] - _pos[a]).normalized().dot(dir)
		if align < 0.0:
			var swap := a
			a = b
			b = swap
			align = -align
		if align < min_alignment:
			continue
		var point := Geometry2D.get_closest_point_to_segment(pos, _pos[a], _pos[b])
		var d := pos.distance_to(point)
		nearest = minf(nearest, d)
		candidates.append({"from": a, "to": b, "point": point, "d": d, "ahead": point.distance_to(_pos[b]), "align": align})
	var best := {}
	for c in candidates:
		if c.d > nearest + tie_margin:
			continue
		if best.is_empty() or c.ahead > best.ahead + 0.001 or (absf(c.ahead - best.ahead) <= 0.001 and c.align > best.align):
			best = c
	if best.is_empty():
		return {}
	return {"from": best.from, "to": best.to, "point": best.point}


## The rest of the lane that runs through the edge from `from` to `to`, walked in that direction:
## `to` and every later node to the lane's end (used by Charge, D-027). At a crossing the lane that
## owns the edge wins, so a charge goes straight through instead of turning. Just [to] when no lane
## lists the edge, and empty when `to` is unknown.
func lane_onward(from: StringName, to: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not _pos.has(to):
		return out
	for lane_name in _lanes:
		var ids: Array = _lanes[lane_name]
		for i in range(ids.size() - 1):
			if ids[i] == from and ids[i + 1] == to:
				for j in range(i + 1, ids.size()):
					out.append(ids[j])
				return out
			if ids[i] == to and ids[i + 1] == from:
				for j in range(i, -1, -1):
					out.append(ids[j])
				return out
	out.append(to)
	return out
