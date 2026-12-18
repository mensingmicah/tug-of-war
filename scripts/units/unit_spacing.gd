class_name UnitSpacing
extends RefCounted
## Light personal-space separation between units (D-030): no unit-to-unit physics, just a gentle
## push apart when two units overlap their personal space, so a squad fans out in combat and two
## squads meeting at a crossing don't collapse into one stack.
##
## Neighbor lookups use a uniform grid on the ground plane ("unit_ai.separation_cell" metres per
## cell), rebuilt at most once per physics frame from the "units" group, so 80 units cost about
## 80 small cell scans a frame instead of 80 x 80 distance checks. Positions are always read live;
## the grid only buckets candidates. Call invalidate() after moving units by hand within a frame
## (tests do this between manual steps).

const GROUP := &"units"

static var _grid: Dictionary = {}   # Vector2i cell -> Array[Node3D]
static var _frame := -1
static var _cell := 4.0


## Forces the next query to rebuild the grid.
static func invalidate() -> void:
	_frame = -1


## Ground-plane push for `unit`, in metres per second, away from every other unit (either side)
## inside its personal space. Personal space for a pair is (radius_a + radius_b) times
## "unit_ai.personal_space"; the push grows linearly from 0 at its edge to "unit_ai.separation_speed"
## when the two are on top of each other. Units exactly on top of each other are split along a
## fixed direction derived from their instance ids, so the result is deterministic.
static func push(unit: Node3D) -> Vector2:
	_ensure_grid(unit.get_tree())
	var space: float = Tuning.get_value("unit_ai.personal_space")
	var speed: float = Tuning.get_value("unit_ai.separation_speed")
	var p := Vector2(unit.global_position.x, unit.global_position.z)
	var r: float = unit.get("radius")
	var c := _cell_of(p)
	var out := Vector2.ZERO
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for other: Node3D in _grid.get(c + Vector2i(dx, dz), []):
				if other == unit or not is_instance_valid(other) or other.is_queued_for_deletion():
					continue
				var q := Vector2(other.global_position.x, other.global_position.z)
				var reach: float = (r + float(other.get("radius"))) * space
				var away := p - q
				var d := away.length()
				if d >= reach:
					continue
				if d < 0.001:
					var seed := float(unit.get_instance_id() % 6283) * 0.001 if unit.get_instance_id() > other.get_instance_id() \
						else float(other.get_instance_id() % 6283) * 0.001 + PI
					away = Vector2.from_angle(seed)
				else:
					away /= d
				out += away * speed * (1.0 - d / reach)
	return out.limit_length(speed)


static func _ensure_grid(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return
	_frame = frame
	_cell = Tuning.get_value("unit_ai.separation_cell")
	_grid.clear()
	for node in tree.get_nodes_in_group(GROUP):
		var u := node as Node3D
		if u == null or u.is_queued_for_deletion():
			continue
		var c := _cell_of(Vector2(u.global_position.x, u.global_position.z))
		if not _grid.has(c):
			_grid[c] = []
		_grid[c].append(u)


static func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / _cell), floori(p.y / _cell))
