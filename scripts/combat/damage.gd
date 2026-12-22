class_name Damage
## Damage rules shared by every weapon and target (D-017). Anything that can be hit joins the
## "damageable" group and has `side: int`, `unit_class: StringName` (soft, armored or air),
## `is_alive() -> bool` and `take_damage(amount: float, damage_type: StringName)`.

const GROUP := &"damageable"


## Multiplier for a damage type against a unit class, from tuning ("damage_multipliers.*").
static func multiplier(damage_type: StringName, unit_class: StringName) -> float:
	return float(Tuning.get_value("damage_multipliers.%s.%s" % [damage_type, unit_class]))


## The live damageable node not on `side` nearest to `point` on the ground plane (D-030), among
## those within `radius` plus their own `radius`, regardless of lane. Null if none. Cheaper than
## enemies_near() when only the nearest one matters: no array, no sort. With `need_sight`, targets
## behind terrain that stops shots (open maps) are skipped.
static func nearest_enemy(tree: SceneTree, side: int, point: Vector3, radius: float, need_sight := false) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	var p := Vector2(point.x, point.z)
	for node in tree.get_nodes_in_group(GROUP):
		var target := node as Node3D
		if target == null or target.get("side") == side or target.is_queued_for_deletion() or not target.call("is_alive"):
			continue
		var d := Vector2(target.global_position.x, target.global_position.z).distance_to(p)
		var r: float = target.get("radius") if target.get("radius") != null else 0.0
		if d <= radius + r and d < best_d:
			if need_sight and Terrain.active != null and not Terrain.active.clear_shot(p, LaneGraph.to_plane(target.global_position)):
				continue
			best_d = d
			best = target
	return best


## Live damageable nodes not on `side` whose ground-plane distance to `point` is within
## `radius` plus their own `radius` (0 if they have none), nearest first.
static func enemies_near(tree: SceneTree, side: int, point: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var p := Vector2(point.x, point.z)
	for node in tree.get_nodes_in_group(GROUP):
		var target := node as Node3D
		if target == null or target.get("side") == side or not target.call("is_alive"):
			continue
		var r: float = radius + float(target.get("radius") if target.get("radius") != null else 0.0)
		if Vector2(target.global_position.x, target.global_position.z).distance_to(p) <= r:
			out.append(target)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return Vector2(a.global_position.x, a.global_position.z).distance_squared_to(p) \
			< Vector2(b.global_position.x, b.global_position.z).distance_squared_to(p))
	return out
