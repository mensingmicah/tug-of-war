class_name Turret
extends Node3D
## A light defensive turret at a base (design: Buildings). Shoots the nearest enemy in range with
## its own weapon stats from tuning ("turrets.*"), so trickles get harassed but a real push breaks
## through. It can be destroyed; it frees itself at zero health.

const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")
const VISUAL := preload("res://art_kit/buildings/turret_visual.tscn")

signal destroyed

var side: int = Side.PLAYER
var unit_class: StringName = &"armored"
var radius := 1.0
var max_health := 600.0
var health := 600.0
## Node that fired projectiles are added to. Empty: the turret's parent.
var projectile_parent: Node

## Main base upgrade (Base.buy).
var damage_mult := 1.0

var _cooldown := 0.0
var _bar: HealthBar3D
var _visual: ArtKitPiece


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
	var target := Damage.nearest_enemy(get_tree(), side, global_position, float(stats["range"]), true)
	if target == null:
		return null
	_cooldown = float(stats["fire_interval_s"])
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	shot.setup(global_position, Damage.aim_at(target, global_position, float(stats["projectile_speed"])), stats, side)
	shot.damage *= damage_mult
	if target is Hero and (target as Hero).driving != null:
		# Armor-piercing rounds, or a tank could sit in front of a base and ignore it.
		shot.damage_type = &"explosives"
	if _visual != null:
		_visual.aim_turret(target.global_position)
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


# Art kit turret (D-033): concrete plinth and post with a turning head and an accent bar.
func _build_visual() -> void:
	_visual = VISUAL.instantiate()
	_visual.name = "Visual"
	_visual.accent_side = ArtKitPiece.accent_name(side)
	add_child(_visual)
	# Face the map center (the origin) until the first shot turns the head.
	_visual.aim_turret(Vector3.ZERO)
	_bar = HealthBar3D.create(2.4, Side.color_of(side))
	_bar.position.y = _visual.bounding_box.y + 0.6
	add_child(_bar)
