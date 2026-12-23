class_name Tank
extends Node3D
## A tank a hero drives in person, bought at the main base (Base.TANK), one per side. The driver
## sits inside: the hero moves, claims, builds and aims as usual, but the tank takes the hits, fires its
## own gun and runs enemy infantry over. It turns before it goes, so it is strong but easy to outmaneuver.
##
## Destroyed, it throws its driver out hurt. Left empty it can't be shot, and either hero can climb in.
## It is repaired near its driver's own base. Numbers in tuning ("tank.*").

signal destroyed
signal damaged
signal boarded(hero: Hero)

const GROUP := &"tanks"
const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")
const VISUAL := preload("res://art_kit/gritty/machines/tank_visual.tscn")

## The side that drove it last.
var side: int = Side.PLAYER
var driver: Hero
var max_health := 700.0
var health := 700.0
var radius := 1.6

var _speed := 0.0
var _boost_left := 0.0
var _cooldown := 0.0
var _visual: MachineVisual
var _bar: HealthBar3D


static func cfg(key: String) -> Variant:
	return Tuning.get_value("tank.%s" % key)


## The tank of `for_side` still running, or null.
static func of(tree: SceneTree, for_side: int) -> Tank:
	for t in tree.get_nodes_in_group(GROUP):
		if t.side == for_side and t.is_alive() and not t.is_queued_for_deletion():
			return t
	return null


func _init() -> void:
	max_health = cfg("health")
	health = max_health
	radius = cfg("radius")


func _ready() -> void:
	add_to_group(GROUP)
	_visual = VISUAL.instantiate()
	_visual.name = "Visual"
	_visual.maker = ArtKitPiece.accent_name(side)
	add_child(_visual)
	_show_side()


func is_alive() -> bool:
	return health > 0.0


func is_free() -> bool:
	return is_alive() and driver == null and not is_queued_for_deletion()


## Called by Hero.board() and Hero.leave_tank().
func set_driver(hero: Hero) -> void:
	driver = hero
	_speed = 0.0
	if hero != null:
		side = hero.side
	_show_side()
	if hero != null:
		boarded.emit(hero)


## One step of driving toward `input` (x right, y toward the camera): the hull swings round first and
## only picks up speed as it lines up.
func drive(input: Vector2, delta: float) -> void:
	var wanted := 0.0
	if input.length() > 0.1:
		var forward := Vector2(-global_basis.z.x, -global_basis.z.z).normalized()
		var off := forward.angle_to(input)
		var turn := deg_to_rad(float(cfg("turn_deg_per_s"))) * delta
		rotate_y(-clampf(off, -turn, turn))
		wanted = float(cfg("move_speed")) * minf(input.length(), 1.0) * maxf(0.0, cos(off))
	if _boost_left > 0.0:
		_boost_left -= delta
		_speed = float(cfg("boost_speed"))
	else:
		_speed = move_toward(_speed, wanted, float(cfg("acceleration")) * delta)
	global_position += -global_basis.z.normalized() * _speed * delta
	if Terrain.active != null:
		global_position = LaneGraph.to_world(
			Terrain.active.resolve(LaneGraph.to_plane(global_position), float(cfg("terrain_radius"))), global_position.y)
	if _speed >= float(cfg("crush_min_speed")):
		_crush()


## A short burst of speed along the hull, for ramming and getting out of trouble.
func boost() -> void:
	_boost_left = cfg("boost_s")


# Infantry under the hull dies; everything else is only pushed through.
func _crush() -> void:
	for foe in Damage.enemies_near(get_tree(), side, global_position, radius):
		if foe is Unit and foe.unit_class == &"soft":
			foe.take_damage(float(cfg("crush_damage")), &"bullets")
			if driver != null:
				driver.credit_hit(foe, not foe.is_alive())


## The driver's shot at `at`. Returns it, or null while reloading.
func fire_at(at: Vector3) -> Projectile:
	if driver == null or _cooldown > 0.0:
		return null
	var stats: Dictionary = cfg("weapon")
	_cooldown = float(stats["fire_interval_s"])
	aim(at)
	if _visual != null:
		_visual.fire()
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	shot.setup(global_position, at, stats, side)
	shot.shooter = driver
	var parent := driver.projectile_parent if driver.projectile_parent != null else get_parent()
	parent.add_child(shot)
	shot.global_position = Vector3(global_position.x, Projectile.HEIGHT, global_position.z)
	Sfx.play("explosion", global_position, 0.4)
	return shot


## Turns the turret toward `at`; the hull keeps its heading.
func aim(at: Vector3) -> void:
	if _visual != null:
		_visual.aim_turret(at)


## Seconds until it can fire again.
func reload_left() -> float:
	return _cooldown


func tick(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


func _physics_process(delta: float) -> void:
	tick(delta)


## Puts back `amount` of health.
func repair(amount: float) -> void:
	if is_alive() and health < max_health:
		health = minf(max_health, health + amount)
		_bar.set_fraction(health / max_health)


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive() or driver == null:
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, &"armored"))
	_bar.set_fraction(health / max_health)
	Vfx.flash_target(self)
	damaged.emit()
	if is_alive():
		return
	destroyed.emit()
	driver.leave_tank()
	if is_inside_tree():
		Vfx.unit_death(get_parent(), global_position, true, Side.color_of(side))
		Vfx.explosion(get_parent(), global_position, 4.0)
		Sfx.play("collapse", global_position)
	queue_free()


# Side colors while driven, gray while anyone may take it.
func _show_side() -> void:
	if _visual == null:
		return
	_visual.accent_side = ArtKitPiece.accent_name(side if driver != null else Side.NEUTRAL)
	if _bar != null:
		_bar.free()
	_bar = HealthBar3D.create(3.4, Side.color_of(side if driver != null else Side.NEUTRAL))
	_bar.position.y = _visual.bounding_box.y + 1.1
	add_child(_bar)
	_bar.set_fraction(health / max_health)
