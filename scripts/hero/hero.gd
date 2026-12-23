class_name Hero
extends Node3D
## A side's hero: the player's, or the sect's field commander when a Proctor drives it. The hero (CONTEXT.md, D-026, D-029, D-032). Moves on the ground plane, dashes on a
## cooldown, aims manually (mouse raycast onto the ground, or the right stick) and fires the
## weapon in hand. Dies at zero health and respawns at its base after a delay that grows per death.
##
## Gameplay is in plain methods (move_step, dash, fire, take_damage, tick) so tests can drive it.
## When `player_controlled` is true, _physics_process reads the input map and calls them.

const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")
## The mouse points at things this high, about chest height: from the low camera, the ground under the
## cursor is well behind the soldier under it.
const AIM_HEIGHT := 0.9

signal died(respawn_delay: float)
signal respawned
signal health_changed(health: float)
signal strike_called(strike: Strike)
signal dashed
## A shot of this hero's hit something; `killed` when that finished it.
signal landed_hit(target: Node3D, killed: bool)
signal mounted_changed(cannon: Cannon)
signal tank_changed(tank: Tank)
signal bounty_paid(amount: float, at: Vector3)

@export var player_controlled := true

var side: int = Side.PLAYER
var unit_class: StringName = &"soft"
var radius := 0.6
var max_health := 100.0
var health := 100.0
var deaths := 0
var loadout := WeaponLoadout.new()

## Pays for the hero's call-ins. Empty: none can be bought.
var economy: Economy

## Ground-plane rectangle (x, z) the hero is kept inside. Zero size: no limit.
var bounds := Rect2()
## Where the hero respawns.
var spawn_point := Vector3.ZERO
## The enemy an AI driver is shooting at, or null. Unused for the player.
var target_in_hand: Node3D
## Ground point the hero is aiming at.
var aim_point := Vector3.FORWARD * 10.0
## Node that fired projectiles are added to. Empty: the hero's parent.
var projectile_parent: Node

## The cannon this hero is firing, or null. While at it the hero stands still behind its shield.
var mounted: Cannon
## The tank this hero is driving, or null. It takes the hits, moves and fires in the hero's place.
var driving: Tank

var _move_speed := 6.0
var _dash_speed := 20.0
var _dash_duration := 0.2
var _dash_cooldown_total := 3.0
var _dash_cooldown := 0.0
var _dash_time_left := 0.0
var _dash_dir := Vector3.ZERO
var _respawn_left := 0.0
var _aim_with_stick := false
## Ground speed right now, smoothed, for enemies leading their shots.
var velocity := Vector3.ZERO
var _last_position := Vector3.INF
var _strike_cooldown := 0.0
var _bar: HealthBar3D
var _since_hit := 0.0
# Set when a hit just cost this hero its tank, so whoever fired it is paid for that.
var _tank_lost := false


## Respawn delay after the hero's `death_count`-th death (1 = first): base, plus the per-death
## step for each earlier death, capped (D-032). With current tuning: 4, 6, 8, 10, 10 ... s.
static func respawn_delay(death_count: int) -> float:
	var base: float = Tuning.get_value("hero.respawn_base_s")
	var step: float = Tuning.get_value("hero.respawn_per_death_s")
	var cap: float = Tuning.get_value("hero.respawn_cap_s")
	return minf(base + step * maxi(death_count - 1, 0), cap)


## Where a ray meets the ground plane (y = 0), or null if it points level or away from it.
static func ground_point_from_ray(origin: Vector3, dir: Vector3) -> Variant:
	if dir.y >= -0.0001:
		return null
	var t := -origin.y / dir.y
	if t < 0.0:
		return null
	return origin + dir * t


func _init() -> void:
	_move_speed = Tuning.get_value("hero.move_speed")
	_dash_speed = Tuning.get_value("hero.dash_speed")
	_dash_duration = Tuning.get_value("hero.dash_duration_s")
	_dash_cooldown_total = Tuning.get_value("hero.dash_cooldown_s")
	radius = Tuning.get_value("hero.radius")
	max_health = Tuning.get_value("hero.max_health")
	health = max_health


func _ready() -> void:
	add_to_group(Damage.GROUP)
	var visual := get_node_or_null("Visual") as ArtKitPiece
	if visual != null:
		visual.accent_side = ArtKitPiece.accent_name(side)
	_bar = HealthBar3D.create(2.6, Side.color_of(side))
	_bar.position.y = 3.4
	add_child(_bar)
	health_changed.connect(func(h: float) -> void: _bar.set_fraction(h / max_health))


## Replaces the starting health and walking speed from tuning.
func set_stats(new_max_health: float, new_move_speed: float) -> void:
	max_health = new_max_health
	health = max_health
	_move_speed = new_move_speed


func is_alive() -> bool:
	return health > 0.0


func is_dashing() -> bool:
	return _dash_time_left > 0.0


## Seconds until dash is ready again; 0 when ready.
func dash_cooldown_left() -> float:
	return _dash_cooldown


## Seconds until respawn; 0 when alive.
func respawn_left() -> float:
	return _respawn_left


## Moves the hero for one step. `input` is the move vector on the plane (x right, y toward the
## camera), length up to 1. While dashing, the dash overrides it.
func move_step(input: Vector2, delta: float) -> void:
	if not is_alive() or mounted != null:
		return
	if driving != null:
		driving.drive(input, delta)
		position = Vector3(driving.global_position.x, position.y, driving.global_position.z)
		_clamp_to_bounds()
		driving.global_position = Vector3(position.x, driving.global_position.y, position.z)
		return
	# A dash ends mid-step exactly on time; the rest of the step is ordinary movement.
	var dash_t := minf(delta, _dash_time_left)
	_dash_time_left -= dash_t
	position += _dash_dir * _dash_speed * dash_t
	position += Vector3(input.x, 0.0, input.y).limit_length(1.0) * _move_speed * (delta - dash_t)
	_clamp_to_bounds()


## Starts a dash along `direction` on the plane (x, z). With no direction, dashes toward the aim
## point. Returns false when on cooldown, dead or already dashing.
func dash(direction: Vector2 = Vector2.ZERO) -> bool:
	dismount()
	if not is_alive() or is_dashing() or _dash_cooldown > 0.0:
		return false
	if driving != null:
		driving.boost()
		_dash_cooldown = float(Tank.cfg("boost_cooldown_s"))
		dashed.emit()
		return true
	var dir := Vector3(direction.x, 0.0, direction.y)
	if dir.length() < 0.1:
		dir = Vector3(aim_point.x - position.x, 0.0, aim_point.z - position.z)
	if dir.length() < 0.001:
		dir = Vector3.FORWARD
	_dash_dir = dir.normalized()
	_dash_time_left = _dash_duration
	_dash_cooldown = _dash_cooldown_total
	dashed.emit()
	return true


## Fires the weapon in hand at the aim point if it is ready. Returns the projectile (the first one,
## for a weapon that fires several), or null.
func fire() -> Projectile:
	if mounted != null:
		return mounted.fire_at(aim_point)
	if driving != null:
		return driving.fire_at(aim_point)
	# Read before firing: the last special round puts another weapon in hand.
	var gun := WeaponLoadout.stats(loadout.current())
	if not is_alive() or not loadout.try_fire():
		return null
	var parent := projectile_parent if projectile_parent != null else get_parent()
	var first: Projectile = null
	var pellets := int(gun.get("pellets", 1))
	var spread := deg_to_rad(float(gun.get("spread_deg", 0.0)))
	for i in pellets:
		var shot: Projectile = HomingShot.new() if gun.has("homing_deg_per_s") else PROJECTILE_SCRIPT.new()
		# Several fan out evenly; a single one strays at random.
		var off := spread * (float(i) / (pellets - 1) - 0.5) if pellets > 1 else randf_range(-0.5, 0.5) * spread
		shot.setup(global_position, global_position + (aim_point - global_position).rotated(Vector3.UP, off), gun, side)
		if shot is HomingShot:
			shot.seek_point = aim_point
			shot.seek_rank = i
		shot.shooter = self
		shot.quiet = i > 0
		parent.add_child(shot)
		if first == null:
			first = shot
	return first


## Takes over `cannon`, one of its own side's with a crew. Returns false when it can't.
func mount(cannon: Cannon) -> bool:
	if not is_alive() or mounted != null or driving != null or cannon.side != side or cannon.is_silent() or cannon.gunner != null:
		return false
	mounted = cannon
	cannon.gunner = self
	global_position = Vector3(cannon.global_position.x, global_position.y, cannon.global_position.z) + cannon.back_dir.normalized() * 1.6
	_dash_time_left = 0.0
	if player_controlled:
		TacticalCamera.pull_back = float(Cannon.cfg("camera_distance"))
	mounted_changed.emit(cannon)
	return true


func dismount() -> void:
	if mounted == null:
		return
	if is_instance_valid(mounted):
		mounted.gunner = null
	mounted = null
	if player_controlled:
		TacticalCamera.pull_back = 0.0
	mounted_changed.emit(null)


## Climbs into `tank`, whoever's it was. Returns false when it can't.
func board(tank: Tank) -> bool:
	if not is_alive() or mounted != null or driving != null or not tank.is_free():
		return false
	driving = tank
	_dash_time_left = 0.0
	position = Vector3(tank.global_position.x, position.y, tank.global_position.z)
	unit_class = &"armored"
	radius = tank.radius
	visible = false
	tank.set_driver(self)
	if player_controlled:
		TacticalCamera.pull_back = float(Tank.cfg("camera_distance"))
	tank_changed.emit(tank)
	return true


## Climbs out next to the tank. Out of a wreck, the hero comes out hurt.
func leave_tank() -> void:
	if driving == null:
		return
	var tank := driving
	driving = null
	unit_class = &"soft"
	radius = Tuning.get_value("hero.radius")
	visible = is_alive()
	tank.set_driver(null)
	position += tank.global_basis.x.normalized() * (tank.radius + 1.0)
	_clamp_to_bounds()
	_last_position = Vector3.INF
	if player_controlled:
		TacticalCamera.pull_back = 0.0
	if not tank.is_alive():
		_tank_lost = true
		_since_hit = 0.0
		health = minf(health, max_health * float(Tank.cfg("wreck_health")))
		health_changed.emit(health)
	tank_changed.emit(null)


## Seconds until a strike can be called again; 0 when ready.
func strike_cooldown_left() -> float:
	return _strike_cooldown


## Called by this hero's shots and strikes for each thing they hit. A kill pays a bounty
## (tuning "bounties.*").
func credit_hit(target: Node3D, killed: bool) -> void:
	landed_hit.emit(target, killed)
	var wrecked := target is Hero and (target as Hero)._tank_lost
	if wrecked:
		(target as Hero)._tank_lost = false
	if economy == null or not (killed or wrecked):
		return
	var amount := float(Tuning.get_value("bounties.tank")) if wrecked else bounty_for(target)
	if amount > 0.0:
		economy.add(side, amount)
		bounty_paid.emit(amount, target.global_position)


static func bounty_for(target: Node3D) -> float:
	var key := ""
	if target is Unit:
		key = String((target as Unit).kind)
	elif target is Hero:
		key = "hero"
	elif target is Turret:
		key = "turret"
	elif target is PadBuilding:
		key = "building"
	return float(Tuning.get_value("bounties.%s" % key)) if key != "" else 0.0


## Buys a strike on `point`, clamped to range (tuning "strike.*"). Returns it, or null when dead,
## cooling down or unable to pay.
func call_strike(point: Vector3) -> Strike:
	if not is_alive() or _strike_cooldown > 0.0 or economy == null:
		return null
	if not economy.try_spend(side, float(Tuning.get_value("strike.cost"))):
		return null
	_strike_cooldown = Tuning.get_value("strike.cooldown_s")
	var strike := Strike.new()
	strike.side = side
	strike.caller = self
	var flat := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	strike.position = Vector3(global_position.x, 0.0, global_position.z) + flat.limit_length(float(Tuning.get_value("strike.range")))
	var parent := projectile_parent if projectile_parent != null else get_parent()
	parent.add_child(strike)
	strike_called.emit(strike)
	return strike


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	_tank_lost = false
	if driving != null:
		driving.take_damage(amount, damage_type)
		return
	_since_hit = 0.0
	if mounted != null:
		amount *= float(Cannon.cfg("cover_mult"))
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	health_changed.emit(health)
	if health <= 0.0:
		_die()


## Advances timers: strike cooldown, healing once out of a fight for a while, dash cooldown, weapon swap and fire interval, and the respawn countdown.
func tick(delta: float) -> void:
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if _last_position != Vector3.INF and delta > 0.0:
		var moved := (position - _last_position) / delta
		velocity = velocity.lerp(moved.limit_length(_move_speed * 1.5), 0.35)
	_last_position = position
	_strike_cooldown = maxf(0.0, _strike_cooldown - delta)
	loadout.tick(delta)
	_since_hit += delta
	if is_alive() and health < max_health and _since_hit >= float(Tuning.get_value("hero.regen_delay_s")):
		health = minf(max_health, health + float(Tuning.get_value("hero.regen_per_s")) * delta)
		health_changed.emit(health)
	if driving != null and position.distance_to(spawn_point) <= float(Tank.cfg("repair_radius")):
		driving.repair(float(Tank.cfg("repair_per_s")) * delta)
	if not is_alive():
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn()


func _die() -> void:
	deaths += 1
	_respawn_left = respawn_delay(deaths)
	_dash_time_left = 0.0
	target_in_hand = null
	loadout.drop_special()
	dismount()
	if is_inside_tree():
		Vfx.unit_death(get_parent(), global_position, false, Side.color_of(side))
	visible = false
	died.emit(_respawn_left)


func _respawn() -> void:
	_respawn_left = 0.0
	health = max_health
	position = spawn_point
	velocity = Vector3.ZERO
	_last_position = Vector3.INF
	visible = true
	health_changed.emit(health)
	respawned.emit()


func _clamp_to_bounds() -> void:
	if driving != null:
		# On foot the hero walks into the other side's shield dome; its tank can't.
		position = LaneGraph.to_world(ShieldDome.keep_out(LaneGraph.to_plane(position), side, radius), position.y)
	if Terrain.active != null:
		var clear := radius if driving == null else float(Tank.cfg("terrain_radius"))
		position = LaneGraph.to_world(Terrain.active.resolve(LaneGraph.to_plane(position), clear), position.y)
	if bounds.size == Vector2.ZERO:
		return
	position.x = clampf(position.x, bounds.position.x + radius, bounds.end.x - radius)
	position.z = clampf(position.z, bounds.position.y + radius, bounds.end.y - radius)


# --- Player input -------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not player_controlled:
		return
	if event is InputEventMouseMotion:
		_aim_with_stick = false
	elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y) \
			and absf(event.axis_value) > 0.3:
		_aim_with_stick = true


func _physics_process(delta: float) -> void:
	tick(delta)
	if not player_controlled:
		return
	var move := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_update_aim()
	if Input.is_action_just_pressed(&"dash"):
		dash(move)
	move_step(move, delta)
	if Input.is_action_just_pressed(&"swap_weapon"):
		loadout.request_swap()
	if Input.is_action_just_pressed(&"ability"):
		call_strike(aim_point)
	if Input.is_action_pressed(&"fire") and not _pointing_at_ui():
		fire()
	face_aim()


# A click on a card, button or the minimap shouldn't also shoot.
func _pointing_at_ui() -> bool:
	var over := get_viewport().gui_get_hovered_control()
	return over is Button or over is Minimap


func _update_aim() -> void:
	if _aim_with_stick:
		var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
		if stick.length() > 0.0:
			aim_point = aim_from_stick(stick)
			return
		# Stick released: keep the last aim direction, following the hero.
		var keep := Vector2(aim_point.x - position.x, aim_point.z - position.z)
		if keep.length() > 0.001:
			aim_point = aim_from_stick(keep.normalized())
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = ground_point_from_ray(
		cam.project_ray_origin(mouse) - Vector3.UP * AIM_HEIGHT, cam.project_ray_normal(mouse))
	if hit != null:
		aim_point = hit


## Aim point for a right-stick direction: a fixed distance from the hero along the stick.
func aim_from_stick(stick: Vector2) -> Vector3:
	var d: float = Tuning.get_value("hero.aim_stick_distance")
	var dir := stick.normalized()
	return Vector3(position.x + dir.x * d, 0.0, position.z + dir.y * d)


## Turns the hero toward its aim point.
func face_aim() -> void:
	if mounted != null:
		mounted.aim(aim_point)
	if driving != null:
		driving.aim(aim_point)
	var flat := Vector3(aim_point.x, position.y, aim_point.z)
	if flat.distance_to(position) > 0.1:
		look_at(flat, Vector3.UP)
