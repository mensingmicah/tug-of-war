class_name Terrain
extends RefCounted
## Blocking terrain: boxes on the ground plane that funnel fights into choke points.
## A canal stops movement but not shots; a ridge, ruin or city block stops both. Also finds routes round them.
##
## GameMap sets `Terrain.active` while a map is in the tree. With no map (some tests) it is null, and
## the hero, shots and targeting treat the ground as empty. Positions are Vector2(x, z), like
## LaneGraph.

const CANAL := &"canal"
const RIDGE := &"ridge"
const RUIN := &"ruin"
## A city building, wreck or monument: like a ruin, with its own model ("model", "turn") and "height".
const BLOCK := &"block"

## The terrain of the map in play, or null when there is none.
static var active: Terrain
var _keep_off: Array[Vector3] = []

## The playable rectangle; routes and units stay inside it.
var bounds := Rect2()
## Every box: {"kind", "pos": Vector2, "half": Vector2, "yaw": radians, "sight": blocks shots,
## "height": metres it stands}; a block also has its "model" and "turn" (model spun half way round).
var boxes: Array[Dictionary] = []
## Bridge decks, same shape as boxes. They block nothing; they mark where grass must not grow.
var decks: Array[Dictionary] = []

var _grid := AStarGrid2D.new()
var _cell := 1.0
var _route_radius := 1.2
var _spread := 2.0


static func from_dict(data: Dictionary) -> Terrain:
	var t := Terrain.new()
	var size := Vector2(data["size"][0], data["size"][1])
	t.bounds = Rect2(-size * 0.5, size)
	for b in data.get("terrain", []):
		var box := _box_from(b)
		box["kind"] = StringName(b["kind"])
		box["sight"] = box["kind"] != CANAL
		box["height"] = float(b.get("height", 3.5))
		if box["kind"] == BLOCK:
			box["model"] = String(b["model"])
			box["turn"] = bool(b.get("turn", false))
		t.boxes.append(box)
	for d in data.get("decks", []):
		t.decks.append(_box_from(d))
	t._cell = Tuning.get_value("terrain.route_cell")
	t._route_radius = Tuning.get_value("terrain.route_radius")
	t._spread = Tuning.get_value("terrain.route_spread")
	t._build_grid()
	return t


static func _box_from(d: Dictionary) -> Dictionary:
	return {
		"pos": Vector2(d["pos"][0], d["pos"][1]),
		"half": Vector2(d["size"][0], d["size"][1]) * 0.5,
		"yaw": deg_to_rad(float(d.get("yaw_deg", 0.0))),
	}


# --- Shape queries ------------------------------------------------------------------------------

static func _to_local(b: Dictionary, p: Vector2) -> Vector2:
	return (p - b["pos"]).rotated(-b["yaw"])


## Distance from `p` to the nearest box, negative inside one. INF when there are none.
func distance(p: Vector2) -> float:
	var best := INF
	for b in boxes:
		var q := _to_local(b, p).abs() - (b["half"] as Vector2)
		best = minf(best, q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0))
	return best


func on_deck(p: Vector2) -> bool:
	return decks.any(func(d: Dictionary) -> bool:
		var q := _to_local(d, p).abs()
		return q.x < d["half"].x and q.y < d["half"].y)


## `p` moved the shortest way out so a circle of `radius` there touches no box and stays inside
## the bounds. Moving something and then resolving it makes it slide along walls.
func resolve(p: Vector2, radius: float) -> Vector2:
	# Two passes settle a corner between two boxes.
	var inner := bounds.grow(-radius)
	for i in 2:
		p = p.clamp(inner.position, inner.end)
		for b in boxes:
			var half: Vector2 = b["half"]
			var l := _to_local(b, p)
			var near := l.clamp(-half, half)
			var out := l - near
			if out.length_squared() >= radius * radius:
				continue
			if out.length_squared() > 0.000001:
				l = near + out.normalized() * radius
			else:
				var gap := half - l.abs()
				if gap.x < gap.y:
					l.x = (half.x + radius) * (1.0 if l.x >= 0.0 else -1.0)
				else:
					l.y = (half.y + radius) * (1.0 if l.y >= 0.0 else -1.0)
			p = l.rotated(b["yaw"]) + b["pos"]
	return p.clamp(inner.position, inner.end)


## Whether `box` stands within `reach` of `p` on the camera's side (+z), where it could hide someone at `p`.
static func hides(box: Dictionary, p: Vector2, reach: float) -> bool:
	var one := Terrain.new()
	one.boxes = [box]
	return one._hits(p, p + Vector2(0.0, reach), 0.3, false)


## True when a circle of `radius` can go straight from `a` to `b` without touching a box.
func clear_walk(a: Vector2, b: Vector2, radius: float) -> bool:
	return not _hits(a, b, radius, false)


## True when nothing that stops shots stands between `a` and `b`.
func clear_shot(a: Vector2, b: Vector2) -> bool:
	return not _hits(a, b, 0.0, true)


func blocks_shot(p: Vector2) -> bool:
	return _hits(p, p, 0.0, true)


# Segment against each box grown by `grow` (slab test in the box's own frame).
func _hits(a: Vector2, b: Vector2, grow: float, sight_only: bool) -> bool:
	for box in boxes:
		if sight_only and not box["sight"]:
			continue
		var half: Vector2 = box["half"] + Vector2.ONE * grow
		var from := _to_local(box, a)
		var d := _to_local(box, b) - from
		var t0 := 0.0
		var t1 := 1.0
		for axis in 2:
			if absf(d[axis]) < 0.00001:
				if absf(from[axis]) >= half[axis]:
					t0 = 2.0
			else:
				var u := (-half[axis] - from[axis]) / d[axis]
				var v := (half[axis] - from[axis]) / d[axis]
				t0 = maxf(t0, minf(u, v))
				t1 = minf(t1, maxf(u, v))
		if t0 < t1 or (a == b and t0 <= t1):
			return true
	return false


# --- Routes -------------------------------------------------------------------------------------

func _build_grid() -> void:
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((bounds.size / _cell).floor()))
	_grid.cell_size = Vector2.ONE * _cell
	_grid.offset = bounds.position + Vector2.ONE * _cell * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for y in _grid.region.size.y:
		for x in _grid.region.size.x:
			var id := Vector2i(x, y)
			_grid.set_point_solid(id, distance(_grid.get_point_position(id)) < _route_radius)


# The free grid cell nearest `p`, searched in growing rings.
func _free_cell(p: Vector2) -> Vector2i:
	var top := _grid.region.size - Vector2i.ONE
	var c := Vector2i(((p - bounds.position) / _cell).floor()).clamp(Vector2i.ZERO, top)
	for ring in 12:
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				var id := c + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != ring or not _grid.is_in_boundsv(id) or _grid.is_point_solid(id):
					continue
				var d := _grid.get_point_position(id).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = id
		if best.x >= 0:
			return best
	return c


## Waypoints from `from` (not included) to `to` (included), straight when nothing is in the way.
## `lateral` in -1..1 is the walker's place across a gap: each corner is passed that much of
## "terrain.route_spread" wider, so a squad fills a choke point instead of filing along its wall.
## Empty when there is no way through. `keep_off` lists circles to go round as well, as (x, z, radius),
## except one that `to` is in.
func find_route(from: Vector2, to: Vector2, lateral: float = -1.0, keep_off: Array[Vector3] = []) -> Array[Vector2]:
	_keep_off.clear()
	for c in keep_off:
		# Whoever stands at a circle's edge may start from there.
		var r := minf(c.z, from.distance_to(Vector2(c.x, c.y)) - 0.05)
		if to.distance_to(Vector2(c.x, c.y)) > r and r > 0.0:
			_keep_off.append(Vector3(c.x, c.y, r))
	var out := _route(from, to, lateral)
	_keep_off.clear()
	return out


# clear_walk() for a route: also stays off the circles.
func _open(a: Vector2, b: Vector2) -> bool:
	for c in _keep_off:
		var at := Vector2(c.x, c.y)
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < c.z:
			return false
	return clear_walk(a, b, _route_radius)


# The grid path with the circles closed off for the moment.
func _grid_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var closed: Array[Vector2i] = []
	for c in _keep_off:
		var at := Vector2(c.x, c.y)
		var low := Vector2i(((at - Vector2.ONE * c.z - bounds.position) / _cell).floor())
		var high := Vector2i(((at + Vector2.ONE * c.z - bounds.position) / _cell).ceil())
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var id := Vector2i(x, y)
				if _grid.is_in_boundsv(id) and not _grid.is_point_solid(id) and _grid.get_point_position(id).distance_to(at) < c.z:
					_grid.set_point_solid(id)
					closed.append(id)
	var cells := _grid.get_point_path(_free_cell(from), _free_cell(to))
	for id in closed:
		_grid.set_point_solid(id, false)
	return cells


func _route(from: Vector2, to: Vector2, lateral: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _open(from, to):
		out.append(to)
		return out
	var cells := _grid_path(from, to)
	if cells.is_empty():
		return out
	# String-pulling: keep only the corners needed to stay clear.
	var at := from
	for i in range(cells.size() - 1):
		if not _open(at, cells[i + 1]):
			# Off-grid starts beside a wall can fail even to the first cell; take the cell itself.
			at = _widen(cells[i], at, cells[i + 1], lateral)
			out.append(at)
	if _open(at, to):
		out.append(to)
	else:
		out.append(cells[cells.size() - 1])
		out.append(to)
	return out


# Moves a corner away from the wall it turns round, as far as this walker's place across the gap,
# while both the way in and the way on stay clear.
func _widen(corner: Vector2, from: Vector2, next: Vector2, lateral: float) -> Vector2:
	var push := (lateral + 1.0) * 0.5 * _spread
	if push < 0.1:
		return corner
	var e := 0.1
	var away := Vector2(distance(corner + Vector2(e, 0)) - distance(corner - Vector2(e, 0)),
		distance(corner + Vector2(0, e)) - distance(corner - Vector2(0, e)))
	if away.is_zero_approx():
		return corner
	away = away.normalized()
	while push > 0.25:
		var p := corner + away * push
		if distance(p) >= _route_radius and _open(from, p) and _open(p, next):
			return p
		push *= 0.5
	return corner
