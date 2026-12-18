class_name Damage
## Damage rules shared by every weapon and target (D-017). Anything that can be hit joins the
## "damageable" group and has `side: int`, `unit_class: StringName` (soft, armored or air),
## `is_alive() -> bool` and `take_damage(amount: float, damage_type: StringName)`.

const GROUP := &"damageable"


## Multiplier for a damage type against a unit class, from tuning ("damage_multipliers.*").
static func multiplier(damage_type: StringName, unit_class: StringName) -> float:
	return float(Tuning.get_value("damage_multipliers.%s.%s" % [damage_type, unit_class]))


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
