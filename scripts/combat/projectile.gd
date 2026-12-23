class_name Projectile
extends Node3D
## A shot on the ground plane (D-026). Bullets fly straight up to the weapon's range and hit the
## first enemy they touch. Explosives fly to the aim point (clamped to range) and burst there,
## or burst early on a direct hit, damaging every enemy within the splash radius. Terrain
## that stops shots ends either kind, and so does the other side's shield dome.

const HEIGHT := 1.0

var side: int = Side.PLAYER
var damage_type: StringName = &"bullets"
var damage := 0.0
var speed := 0.0
var hit_radius := 0.5
var splash_radius := 0.0

## The hero that fired it, told about hits; null for units and turrets.
var shooter: Hero
## Sound and camera kick when fired, from the weapon's stats. Empty: the usual rifle or launcher sound.
var sound := ""
var kick := 0.0
## No muzzle flash or sound of its own: every pellet of a shot but the first.
var quiet := false

var _dir := Vector3.ZERO
var _distance_left := 0.0


## Aims the shot from `from` toward `target` with a weapon's tuning stats. Call before adding it
## to the tree.
func setup(from: Vector3, target: Vector3, weapon_stats: Dictionary, shooter_side: int) -> void:
	side = shooter_side
	damage_type = StringName(weapon_stats["damage_type"])
	damage = weapon_stats["damage"]
	speed = weapon_stats["projectile_speed"]
	hit_radius = weapon_stats["hit_radius"]
	splash_radius = weapon_stats["splash_radius"]
	sound = weapon_stats.get("sound", "")
	kick = weapon_stats.get("kick", 0.0)
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z)
	var max_range: float = weapon_stats["range"]
	_dir = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	# Explosives land on the aim point; bullets always fly their full range.
	_distance_left = minf(flat.length(), max_range) if is_explosive() else max_range
	position = Vector3(from.x, HEIGHT, from.z)


func is_explosive() -> bool:
	return splash_radius > 0.0


func _ready() -> void:
	# Visual only (vibe pass): a tracer or rocket facing the flight direction, plus a muzzle flash.
	add_child(Vfx.shot_visual(Side.color_of(side), is_explosive()))
	basis = Basis.looking_at(_dir, Vector3.UP)
	if not quiet:
		_muzzle_flash.call_deferred()


func _physics_process(delta: float) -> void:
	step(delta)


## Moves the shot one step and resolves hits. Frees the projectile when it is spent.
func step(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var move := minf(speed * delta, _distance_left)
	# Check along the segment in short hops so fast bullets cannot skip past a target.
	var hops := maxi(1, ceili(move / maxf(hit_radius, 0.1)))
	for i in hops:
		var from := position
		position += _dir * (move / hops)
		var dome := ShieldDome.blocks(LaneGraph.to_plane(from), LaneGraph.to_plane(position), side)
		if dome != null:
			position = from
			dome.absorb(position)
			_hit_terrain()
			return
		var hit := Damage.nearest_enemy(get_tree(), side, position, hit_radius)
		if hit != null:
			_impact(hit)
			return
		if Terrain.active != null and Terrain.active.blocks_shot(LaneGraph.to_plane(position)):
			_hit_terrain()
			return
	_distance_left -= move
	if _distance_left <= 0.0:
		if is_explosive():
			_impact(null)
		else:
			queue_free()


func _impact(direct_hit: Node3D) -> void:
	if is_explosive():
		for target in Damage.enemies_near(get_tree(), side, position, splash_radius):
			if ShieldDome.blocks(LaneGraph.to_plane(position), LaneGraph.to_plane(target.global_position), side) == null:
				_hurt(target)
		_spawn_blast()
	elif direct_hit != null:
		_hurt(direct_hit)
		Vfx.hit_spark(get_parent(), global_position)
	queue_free()


func _hurt(target: Node3D) -> void:
	target.call("take_damage", damage, damage_type)
	Vfx.flash_target(target)
	if shooter != null and is_instance_valid(shooter):
		shooter.credit_hit(target, not target.call("is_alive"))


func _hit_terrain() -> void:
	if is_explosive():
		_impact(null)
		return
	Vfx.hit_spark(get_parent(), global_position)
	queue_free()


func _spawn_blast() -> void:
	Vfx.release_trail(self)
	Vfx.explosion(get_parent(), global_position, splash_radius)
	Sfx.play("explosion", global_position)
	TacticalCamera.shake_active(0.18, global_position)


func _muzzle_flash() -> void:
	if is_inside_tree():
		Vfx.muzzle_flash(get_parent(), global_position, _dir, Side.color_of(side), is_explosive())
		if not sound.is_empty():
			Sfx.play(sound, global_position)
		else:
			Sfx.play("launcher" if is_explosive() else ("rifle" if shooter != null else "unit_rifle"), global_position,
				1.0 if shooter != null else 0.6)
		if kick > 0.0:
			TacticalCamera.shake_active(kick, global_position)
