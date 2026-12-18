class_name Projectile
extends Node3D
## A shot on the ground plane (D-026). Bullets fly straight up to the weapon's range and hit the
## first enemy they touch. Explosives fly to the aim point (clamped to range) and burst there,
## or burst early on a direct hit, damaging every enemy within the splash radius.

const HEIGHT := 1.0

var side: int = Side.PLAYER
var damage_type: StringName = &"bullets"
var damage := 0.0
var speed := 0.0
var hit_radius := 0.5
var splash_radius := 0.0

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
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z)
	var max_range: float = weapon_stats["range"]
	_dir = flat.normalized() if flat.length() > 0.001 else Vector3.FORWARD
	# Explosives land on the aim point; bullets always fly their full range.
	_distance_left = minf(flat.length(), max_range) if is_explosive() else max_range
	position = Vector3(from.x, HEIGHT, from.z)


func is_explosive() -> bool:
	return splash_radius > 0.0


func _ready() -> void:
	var mesh := SphereMesh.new()
	var r := 0.35 if is_explosive() else 0.15
	mesh.radius = r
	mesh.height = r * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Side.color_of(side)
	mat.emission_enabled = true
	mat.emission = Side.color_of(side)
	mat.emission_energy_multiplier = 3.0
	mesh.material = mat
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	add_child(visual)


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
		position += _dir * (move / hops)
		var hits := Damage.enemies_near(get_tree(), side, position, hit_radius)
		if not hits.is_empty():
			_impact(hits[0])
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
			target.call("take_damage", damage, damage_type)
		_spawn_blast()
	elif direct_hit != null:
		direct_hit.call("take_damage", damage, damage_type)
	queue_free()


func _spawn_blast() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var blast := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = splash_radius
	mesh.height = splash_radius
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.15, 0.55)
	mesh.material = mat
	blast.mesh = mesh
	blast.position = Vector3(position.x, 0.2, position.z)
	parent.add_child(blast)
	var timer := blast.get_tree().create_timer(0.25)
	timer.timeout.connect(blast.queue_free)
