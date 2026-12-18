class_name Turret
extends Node3D
## A light defensive turret at a base (design: Buildings). Shoots the nearest enemy in range with
## its own weapon stats from tuning ("turrets.*"), so trickles get harassed but a real push breaks
## through. It can be destroyed; it frees itself at zero health.

const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")

signal destroyed

var side: int = Side.PLAYER
var unit_class: StringName = &"armored"
var radius := 1.0
var max_health := 600.0
var health := 600.0
## Node that fired projectiles are added to. Empty: the turret's parent.
var projectile_parent: Node

var _cooldown := 0.0
var _bar: HealthBar3D


func _init() -> void:
	unit_class = StringName(Tuning.get_value("turrets.unit_class"))
	radius = Tuning.get_value("turrets.radius")
	max_health = Tuning.get_value("turrets.health")
	health = max_health


func _ready() -> void:
	add_to_group(Damage.GROUP)
	_build_visual()


func _physics_process(delta: float) -> void:
	tick(delta)


func is_alive() -> bool:
	return health > 0.0


static func weapon_stats() -> Dictionary:
	return Tuning.get_value("turrets")


## Counts down the fire interval and fires at the nearest enemy in range when ready. Returns the
## shot, or null.
func tick(delta: float) -> Projectile:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not is_alive() or _cooldown > 0.0 or not is_inside_tree():
		return null
	var stats := weapon_stats()
	var targets := Damage.enemies_near(get_tree(), side, global_position, float(stats["range"]))
	if targets.is_empty():
		return null
	_cooldown = float(stats["fire_interval_s"])
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	shot.setup(global_position, targets[0].global_position, stats, side)
	var parent := projectile_parent if projectile_parent != null else get_parent()
	parent.add_child(shot)
	# setup() writes a local position; place the shot in world space whatever the parent is.
	shot.global_position = Vector3(global_position.x, Projectile.HEIGHT, global_position.z)
	return shot


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	if _bar != null:
		_bar.set_fraction(health / max_health)
	if health <= 0.0:
		destroyed.emit()
		queue_free()


func _build_visual() -> void:
	var post := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.7
	mesh.bottom_radius = radius
	mesh.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.31, 0.33)
	mesh.material = mat
	post.mesh = mesh
	post.position.y = 1.0
	add_child(post)
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.5, 0.8)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Side.color_of(side)
	head_mat.emission_enabled = true
	head_mat.emission = Side.color_of(side)
	box.material = head_mat
	head.mesh = box
	head.position.y = 2.25
	add_child(head)
	_bar = HealthBar3D.create(2.4, Side.color_of(side))
	_bar.position.y = 3.1
	add_child(_bar)
