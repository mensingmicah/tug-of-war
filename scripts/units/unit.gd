class_name Unit
extends Node3D
## A unit trained by a production building (D-025, D-027): soft infantry from a Barracks or an
## armored vehicle from a Motor Pool, stats from tuning ("units.<kind>.*"). It can be shot by
## the other side (Damage "damageable" contract). While IDLE at its home building it holds one
## of that building's formation slots and counts toward its cap; Rally and Charge (SquadCommand)
## move it to FOLLOWING or CHARGING, which frees the slot. It never goes back to IDLE.
##
## Movement and combat (D-030, D-035): a unit is given stops and finds its own way round terrain to
## each in turn (`march_route`), spread out from its squad by its own `side_offset`. Whenever an
## enemy is within weapon range on the ground plane, the unit stops and shoots the nearest one with
## its weapon ("units.<kind>.weapon"), then walks on once nothing is in range. Idle units hold
## their slot but still shoot. Away from its slot, a unit is nudged apart from its neighbors by
## UnitSpacing, so squads fan out instead of stacking.
##
## Waiting units guard their post: when an enemy comes within "unit_ai.guard_radius" of where they
## stand, idle units and units that have finished a charge go and meet it, up to "unit_ai.guard_leash"
## from the post, then walk back. An idle unit stays idle (and rallies) while it does.
##
## An aimed order (`focus_on`) names one enemy: the unit walks until it can hit that one and shoots it
## before anything else until it is dead. On the way it shoots at whatever is near without stopping.
##
## A state marker over the unit shows its state: dim for idle, the side's color for following,
## white for charging. Armored units also carry a health bar (D-031).

const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")
const INFANTRY_VISUAL := preload("res://art_kit/units/infantry_visual.tscn")
const ARMOR_VISUAL := preload("res://art_kit/units/armor_visual.tscn")
## Art kit visuals are scaled to fit each class's footprint (radius and slot spacing in tuning).
const INFANTRY_VISUAL_SCALE := 0.9
const ARMOR_VISUAL_SCALE := 0.8

signal died
signal state_changed(new_state: int)

enum State { IDLE, FOLLOWING, CHARGING }

const INFANTRY := &"infantry"
const VEHICLE := &"vehicle"

var kind: StringName = INFANTRY
var side: int = Side.PLAYER
var unit_class: StringName = &"soft"
var radius := 0.4
var max_health := 60.0
var health := 60.0
var move_speed := 3.5
## Weapon stats in the same shape as hero weapons and turrets (see Projectile.setup).
var weapon: Dictionary = {}
## How far to one side of a stop this unit halts, in metres. Random within "unit_ai.side_spread", so
## a squad arrives spread out.
var side_offset := 0.0
## Ground-plane waypoints the unit is walking, and the index of the next one.
var path: Array[Vector2] = []
var path_index := 0
## When true, the last waypoint is reached exactly, without the side offset (a follow slot).
var exact_last := false
## Places still to visit after the current path, in order.
var stops: Array[Vector2] = []
## Falling back: keeps walking under fire instead of stopping to shoot. Cleared by the next order.
var falling_back := false
## The enemy being shot at, or null.
var target: Node3D
## The enemy an aimed order named, or null. Read it through focus().
var _focus: Node3D
## Set while such an order runs, and until the unit has noticed that the enemy is gone.
var _focusing := false
var _focus_then := Vector2.INF
var _focus_at := Vector2.INF
var _focus_left := 0.0
## Node that fired projectiles are added to. Empty: the unit's parent.
var projectile_parent: Node

## The building that trained this unit, or null once it is gone.
var home: PadBuilding
## Formation slot index at `home`, or -1.
var slot := -1

var state: int = State.IDLE:
	set(value):
		if value == state:
			return
		state = value
		_post = Vector2.INF
		_guard_path.clear()
		_update_marker()
		state_changed.emit(state)

# Guarding: the spot this unit holds, the way it is walking, and the time to the next look round.
var _post := Vector2.INF
static var _alive := {}
## Sides in an all-out attack (Assault): {"speed", "fire"} multipliers.
static var fury := {}
var _guard_path: Array[Vector2] = []
var _guard_left := 0.0

var _marker: MeshInstance3D
var _visual: ArtKitPiece
var _bar: HealthBar3D
var _cooldown := 0.0
var _retarget_left := 0.0
# Where this unit walks within a squad's width, -1 to 1, and whether `path` came from
# the terrain route finder (its points already include that offset).
var _lateral := 0.0
var _routed := false
var _reroute_left := 0.0


## Sets the unit's kind and side and loads its stats. Call before adding it to the tree.
func setup(unit_kind: StringName, owner_side: int) -> void:
	kind = unit_kind
	side = owner_side
	var s := stats(kind)
	unit_class = StringName(s["unit_class"])
	radius = s["radius"]
	max_health = s["health"]
	health = max_health
	move_speed = s["move_speed"]
	weapon = s["weapon"]
	var spread: float = Tuning.get_value("unit_ai.side_spread")
	side_offset = randf_range(-spread, spread)
	_lateral = side_offset / spread if spread > 0.0 else 0.0
	# Stagger target searches so a whole squad doesn't search on the same frame.
	_retarget_left = randf() * float(Tuning.get_value("unit_ai.retarget_interval_s"))


static func stats(unit_kind: StringName) -> Dictionary:
	return Tuning.get_value("units.%s" % unit_kind)


static func state_name(s: int) -> String:
	return ["idle", "following", "charging"][s]


## Units of `for_side` on the map right now.
static func count_of(for_side: int) -> int:
	return _alive.get(for_side, 0)


func _enter_tree() -> void:
	_alive[side] = count_of(side) + 1


func _exit_tree() -> void:
	_alive[side] = maxi(count_of(side) - 1, 0)


func _ready() -> void:
	add_to_group(Damage.GROUP)
	add_to_group(UnitSpacing.GROUP)
	_build_visual()


func _physics_process(delta: float) -> void:
	tick(delta)


# --- Movement (D-030) ---------------------------------------------------------------------------

## Walks the given ground-plane waypoints in order, exactly as given, with no routing round terrain.
## Does not change the unit's state.
func move_along(points: Array[Vector2], exact_end: bool = false) -> void:
	stops.clear()
	_focus = null
	_focusing = false
	_post = Vector2.INF
	_guard_path.clear()
	falling_back = false
	_routed = false
	path = points.duplicate()
	path_index = 0
	exact_last = exact_end


## Walks to each of `points` in order, finding the way round terrain to one at a time.
## Unless `exact_end`, the unit stops beside each point by its own offset, so a squad arrives
## spread out.
func march_route(points: Array[Vector2], exact_end: bool = false) -> void:
	move_along([] as Array[Vector2], exact_end)
	stops = points.duplicate()
	_next_leg()


## Aimed order: go after `foe` until it is dead, then walk to `then_at` (Vector2.INF: stay put). Any
## later order replaces it.
func focus_on(foe: Node3D, then_at := Vector2.INF) -> void:
	move_along([] as Array[Vector2])
	_focus = foe
	_focusing = true
	_focus_then = then_at
	_focus_at = Vector2.INF
	_focus_left = 0.0
	_retarget_left = 0.0


## The live enemy this unit was ordered to attack, or null.
func focus() -> Node3D:
	if not _focusing or not is_instance_valid(_focus) or _focus.is_queued_for_deletion() \
			or not _focus.call("is_alive") or _focus.get("side") == side:
		return null
	return _focus


# Keeps walking toward the named enemy, which may move, until this unit can hit it.
func _chase_focus(delta: float) -> void:
	var foe := focus()
	if foe == null:
		var then := _focus_then
		move_along([] as Array[Vector2])
		if then != Vector2.INF:
			march_route([then] as Array[Vector2])
		return
	_focus_left -= delta
	if target == foe or _focus_left > 0.0:
		return
	_focus_left = Tuning.get_value("unit_ai.focus_repath_s")
	var at := LaneGraph.to_plane(foe.global_position)
	if has_arrived() or at.distance_to(_focus_at) > 1.5:
		_focus_at = at
		stops.assign([at])
		path.clear()
		path_index = 0
		exact_last = false
		_next_leg()


func _find_route(from: Vector2, to: Vector2) -> Array[Vector2]:
	var round_domes: Array[Vector3] = []
	if kind == VEHICLE:
		round_domes = ShieldDome.circles_against(side, radius)
	return Terrain.active.find_route(from, to, _lateral, round_domes)


# Routes to the next stop, if any is left.
func _next_leg() -> void:
	if stops.is_empty():
		return
	var stop: Vector2 = stops.pop_front()
	var here := plane_position()
	if not (exact_last and stops.is_empty()):
		var along := (stop - here).normalized()
		stop = Terrain.active.resolve(stop + Vector2(-along.y, along.x) * side_offset, radius)
	path = _find_route(here, stop)
	path_index = 0
	_routed = true


# Fighting and crowding can shove a unit until a wall stands between it and its next waypoint.
# Checked a couple of times a second; routes to the current stop again when it happens.
func _check_route(delta: float) -> void:
	_reroute_left -= delta
	if _reroute_left > 0.0 or not _routed or path_index >= path.size():
		return
	_reroute_left = Tuning.get_value("terrain.reroute_check_s")
	var here := plane_position()
	if Terrain.active.clear_walk(here, path[path_index], radius * 0.9):
		return
	path = _find_route(here, path[path.size() - 1])
	path_index = 0


## Walks to site `node_id`, round the terrain.
func march_to(graph: LaneGraph, node_id: StringName) -> void:
	march_route([graph.position_of(node_id)] as Array[Vector2])


## True when the unit has no waypoints left to walk.
func has_arrived() -> bool:
	return path_index >= path.size() and stops.is_empty()


func plane_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


# A unit nudged off its line by neighbors may never get within arrive distance of a waypoint, so
# it also counts as reached once the unit is beyond it toward the next one.
func _is_past(goal: Vector2) -> bool:
	if path_index + 1 >= path.size():
		return false
	var next := path[path_index + 1] - path[path_index]
	if (plane_position() - goal).dot(next) <= 0.0:
		return false
	return not _routed or Terrain.active.clear_walk(plane_position(), path[path_index + 1], radius)


# --- Combat (D-017, D-030) ----------------------------------------------------------------------

## One simulation step: pick a target, walk if nothing is in range, separate, then shoot. Returns
## the shot fired this step, or null.
func tick(delta: float) -> Projectile:
	if not is_alive() or not is_inside_tree():
		return null
	var rage: Dictionary = fury.get(side, {})
	_cooldown = maxf(0.0, _cooldown - delta * float(rage.get("fire", 1.0)))
	if _focusing:
		_chase_focus(delta)
	_update_target(delta)
	var p := plane_position()
	var heading := Vector2.ZERO
	var pressing := _focusing and target != _focus
	var walking := state != State.IDLE and (target == null or pressing or (falling_back and not has_arrived()))
	if walking:
		_check_route(delta)
		if path_index >= path.size():
			_next_leg()
	if walking and path_index < path.size():
		var goal := path[path_index]
		var to_goal := goal - p
		var step := move_speed * float(rage.get("speed", 1.0)) * delta
		var near: float = Tuning.get_value("unit_ai.arrive_distance")
		if _routed and not exact_last and path_index == path.size() - 1:
			# A whole squad heads for one spot; close is enough, or it would jostle there forever.
			near = Tuning.get_value("terrain.stop_radius")
		if to_goal.length() <= maxf(step, near) or _is_past(goal):
			path_index += 1
		heading = to_goal.normalized() if to_goal.length() > 0.001 else Vector2.ZERO
		p += heading * minf(step, to_goal.length())
	var guarding := state == State.IDLE or (state == State.CHARGING and has_arrived())
	if guarding:
		_guard(delta)
		if target == null and not _guard_path.is_empty():
			var to := _guard_path[0] - p
			heading = to.normalized()
			p += heading * minf(move_speed * delta, to.length())
			if to.length() < 0.3:
				_guard_path.remove_at(0)
	if state != State.IDLE or _away_from_post():
		p += UnitSpacing.push(self) * delta
		if Terrain.active != null:
			p = Terrain.active.resolve(p, radius)
	if kind == VEHICLE:
		p = _stay_out_of_domes(p)
	global_position = Vector3(p.x, global_position.y, p.y)
	if target != null:
		var tp := target.global_position
		_face_target(tp)
		if _cooldown <= 0.0:
			return _fire(Damage.aim_at(target, global_position, float(weapon["projectile_speed"])))
	elif heading != Vector2.ZERO:
		face(Vector3(heading.x, 0.0, heading.y))
		if kind == VEHICLE and _visual != null:
			_visual.aim_turret(null)
	return null


# Armor can't enter the other side's dome. One bound for somewhere inside it waits at the edge.
func _stay_out_of_domes(p: Vector2) -> Vector2:
	var out := ShieldDome.keep_out(p, side, radius)
	if out == p:
		return p
	if not _focusing and not path.is_empty() and stops.is_empty() and ShieldDome.over(path[-1], side) != null:
		path.clear()
		path_index = 0
	elif _routed and _reroute_left <= 0.0 and path_index < path.size():
		# A dome went up across its way.
		_reroute_left = Tuning.get_value("terrain.reroute_check_s")
		path = _find_route(out, path[-1])
		path_index = 0
	return Terrain.active.resolve(out, radius) if Terrain.active != null else out


# Looks for enemies near the post a few times a second and walks to the nearest, or home.
func _guard(delta: float) -> void:
	if _post == Vector2.INF:
		_post = plane_position()
	_guard_left -= delta
	if _guard_left > 0.0:
		return
	_guard_left = Tuning.get_value("unit_ai.guard_check_s")
	if target != null:
		return
	var foe := Damage.nearest_enemy(get_tree(), side, LaneGraph.to_world(_post), float(Tuning.get_value("unit_ai.guard_radius")))
	var goal := _post
	if foe != null:
		goal = _post + (LaneGraph.to_plane(foe.global_position) - _post).limit_length(float(Tuning.get_value("unit_ai.guard_leash")))
	elif not _away_from_post():
		_guard_path.clear()
		if state != State.IDLE:
			_post = plane_position()  # let the squad spread out where it stands
		return
	_guard_path = _find_route(plane_position(), goal)


func _away_from_post() -> bool:
	return _post != Vector2.INF and plane_position().distance_to(_post) > (0.4 if state == State.IDLE else 3.0)


## Weapon range in metres, measured on the ground plane to the target's edge.
func weapon_range() -> float:
	return float(weapon.get("range", 0.0))


## The nearest live enemy within weapon range on the ground plane, or null.
## Terrain that stops shots hides enemies behind it. The enemy an aimed order named comes first.
func find_target() -> Node3D:
	var foe := focus()
	if foe != null and _can_hit(foe):
		return foe
	return Damage.nearest_enemy(get_tree(), side, global_position, weapon_range(), true)


func _update_target(delta: float) -> void:
	_retarget_left -= delta
	if not _target_valid():
		target = find_target()
		_retarget_left = Tuning.get_value("unit_ai.retarget_interval_s")
	elif _retarget_left <= 0.0:
		# Keep switching to whichever enemy is nearest now, a few times a second.
		target = find_target()
		_retarget_left = Tuning.get_value("unit_ai.retarget_interval_s")


func _target_valid() -> bool:
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		target = null
		return false
	return target.call("is_alive") and _can_hit(target)


func _can_hit(foe: Node3D) -> bool:
	var r: float = foe.get("radius") if foe.get("radius") != null else 0.0
	var at := LaneGraph.to_plane(foe.global_position)
	if plane_position().distance_to(at) > weapon_range() + r:
		return false
	return Damage.can_reach(side, plane_position(), at)


func _fire(at: Vector3) -> Projectile:
	_cooldown = float(weapon["fire_interval_s"])
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	shot.setup(global_position, at, weapon, side)
	var parent := projectile_parent if projectile_parent != null else get_parent()
	parent.add_child(shot)
	shot.global_position = Vector3(global_position.x, Projectile.HEIGHT, global_position.z)
	return shot


func is_alive() -> bool:
	return health > 0.0


func shows_health_bar() -> bool:
	return unit_class == &"armored"


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	if _bar != null:
		_bar.set_fraction(health / max_health)
	if health <= 0.0:
		died.emit()
		if is_inside_tree():
			Vfx.unit_death(get_parent(), global_position, kind == VEHICLE, Side.color_of(side))
			Sfx.play("explosion" if kind == VEHICLE else "death", global_position)
		queue_free()


## Points the unit's front (-Z) along `dir` on the ground plane.
func face(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.001:
		basis = Basis.looking_at(flat.normalized(), Vector3.UP)


## Visual only: infantry turn to face their target; armor keeps its hull heading and turns its
## turret instead.
func _face_target(point: Vector3) -> void:
	if kind == VEHICLE and _visual != null:
		_visual.aim_turret(point)
	else:
		face(point - global_position)


# Styled gray-box silhouettes from the art kit (D-033, D-034): infantry as a block figure with a
# glowing visor bar (Linekeepers in charcoal with a white helmet band, Task Force Danbury with
# amber chevrons); armor as a low wide hull with a turning turret box and a side-colored stripe.
func _build_visual() -> void:
	var c := Side.color_of(side)
	_visual = (ARMOR_VISUAL if kind == VEHICLE else INFANTRY_VISUAL).instantiate()
	_visual.name = "Visual"
	_visual.accent_side = ArtKitPiece.accent_name(side)
	# The first slot of each squad is its officer (a look only; the sect dresses them in white).
	if kind != VEHICLE and slot == 0 and "officer" in _visual:
		_visual.set("officer", true)
	_visual.scale = Vector3.ONE * (ARMOR_VISUAL_SCALE if kind == VEHICLE else INFANTRY_VISUAL_SCALE)
	add_child(_visual)
	var top := _visual.bounding_box.y * _visual.scale.y
	_marker = MeshInstance3D.new()
	_marker.name = "StateMarker"
	var m := BoxMesh.new()
	m.size = Vector3(0.26, 0.26, 0.26)
	_marker.mesh = m
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.position.y = top + 0.45
	_marker.rotation = Vector3(PI / 4.0, 0.0, PI / 4.0)
	add_child(_marker)
	_update_marker()
	if shows_health_bar():
		_bar = HealthBar3D.create(2.0, c)
		_bar.position.y = top + 1.0
		add_child(_bar)
		_bar.set_fraction(health / max_health)


func _update_marker() -> void:
	if _marker == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match state:
		State.FOLLOWING:
			mat.albedo_color = Side.color_of(side)
		State.CHARGING:
			mat.albedo_color = Color.WHITE
		_:
			mat.albedo_color = Color(0.35, 0.36, 0.38)
	_marker.material_override = mat
