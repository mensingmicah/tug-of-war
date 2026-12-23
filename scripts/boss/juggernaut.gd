class_name Juggernaut
extends Node3D
## The mid-match boss: a giant walking war machine from before the sect, still running, that fights
## both sides. Numbers in tuning ("boss.*"). BossDirector decides when it comes and where it goes;
## this is the machine itself.
##
## A fight with it is a cycle: it walks, stops to fire a salvo at marked spots, then opens its vents
## to cool. Its armor shrugs off bullets until the vents open; then everything hurts it, and more.
## It also has guns that never stop for long, and stamps on anything that crowds its feet.
##
## At zero health it goes down but isn't gone. The side that holds the ground at the wreck, with no
## enemy there, restarts it: it gets up on that side and walks at the other base. The reactor is
## failing by then, so it burns out in time, and when it dies again it blows up and hurts everyone.
##
## Its legs step over anything, so terrain never blocks it. The director still routes it round, so
## a ridge never hides it from the troops shooting at it. A shield dome stops its shots from outside, but
## unlike a tank it can walk in, and it does when what it wants is under one.

const GROUP := &"boss"
const PROJECTILE_SCRIPT := preload("res://scripts/combat/projectile.gd")
## Gun muzzles and the salvo racks, in the machine's own space.
const GUNS: Array[Vector3] = [Vector3(-1.7, 0.0, -3.0), Vector3(1.7, 0.0, -3.0)]

signal salvo_fired(points: Array[Vector3])
signal vents_opened
signal stomped(at: Vector3)
signal went_down(at: Vector3)
## A side is now restarting the wreck (Side.NEUTRAL: nobody is any more).
signal claimer_changed(by: int)
signal restarted(by: int)
## Gone for good: burnt out, shot down on somebody's side, or a wreck nobody took.
signal finished(was_side: int)

enum Phase { WALK, SALVO, VENT, WRECK, BLOWING }

var side: int = Side.NEUTRAL
var unit_class: StringName = &"armored"
var radius := 3.4
var max_health := 1.0
var health := 1.0
var phase: int = Phase.WALK
## Walks these ground points in order.
var route: Array[Vector2] = []
## What it is walking to attack, or null. It stops short of it to shoot.
var quarry: Node3D
## Restarting the wreck: 0 to 1, and by whom.
var claim := 0.0
var claimer: int = Side.NEUTRAL
## Node its shots and shells are added to. Empty: its parent.
var projectile_parent: Node

var _phase_left := 0.0
var _until_salvo := 0.0
var _gun_cooldown := 0.0
var _gun := 0
var _stomp_left := 0.0
var _wreck_left := 0.0
var _visual: JuggernautVisual


static func cfg(key: String) -> float:
	return float(Tuning.get_value("boss.%s" % key))


func _init() -> void:
	radius = cfg("radius")
	max_health = cfg("health")
	health = max_health
	_until_salvo = cfg("salvo_every_s")


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Damage.GROUP)
	# Troops give its feet room.
	add_to_group(UnitSpacing.GROUP)
	_visual = JuggernautVisual.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.footfall.connect(func(at: Vector3) -> void:
		Sfx.play("boss_step", at)
		TacticalCamera.shake_active(0.28, at))


func _physics_process(delta: float) -> void:
	tick(delta)


## Pale for nobody's, else the color of the side that restarted it.
func body_color() -> Color:
	return Color(0.95, 0.97, 1.0) if side == Side.NEUTRAL else Side.color_of(side)


func is_alive() -> bool:
	return health > 0.0


func is_wreck() -> bool:
	return phase == Phase.WRECK


func is_venting() -> bool:
	return phase == Phase.VENT


func plane_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func tick(delta: float) -> void:
	match phase:
		Phase.WRECK:
			_tick_wreck(delta)
			return
		Phase.BLOWING:
			_phase_left -= delta
			if _phase_left <= 0.0:
				_vanish()
			return
	if side != Side.NEUTRAL:
		_lose(max_health * cfg("restart_health") / cfg("burnout_s") * delta)
		if not is_alive():
			return
	_stomp(delta)
	_phase_left -= delta
	match phase:
		Phase.WALK:
			_walk(delta)
			_shoot(delta)
			_until_salvo -= delta
			if _until_salvo <= 0.0:
				_salvo()
		Phase.SALVO:
			_shoot(delta)
			if _phase_left <= 0.0:
				phase = Phase.VENT
				_phase_left = cfg("vent_s" if side == Side.NEUTRAL else "restarted_vent_s")
				_visual.set_vents(true)
				vents_opened.emit()
		Phase.VENT:
			if _phase_left <= 0.0:
				phase = Phase.WALK
				_until_salvo = cfg("salvo_every_s")
				_visual.set_vents(false)


# --- Moving -------------------------------------------------------------------------------------

func has_arrived() -> bool:
	return route.is_empty() or _in_reach()


func _in_reach() -> bool:
	if quarry == null or not is_instance_valid(quarry) or not quarry.call("is_alive"):
		return false
	var at := LaneGraph.to_plane(quarry.global_position)
	return plane_position().distance_to(at) <= cfg("siege_range") \
		and Damage.can_reach(side, plane_position(), at)


func _walk(delta: float) -> void:
	if has_arrived():
		return
	var p := plane_position()
	var to := route[0] - p
	var step := cfg("move_speed" if side == Side.NEUTRAL else "restarted_speed") * delta
	if to.length() <= step:
		p = route.pop_front()
	else:
		p += to.normalized() * step
		var want := atan2(-to.x, -to.y)
		rotation.y = rotate_toward(rotation.y, want, deg_to_rad(cfg("turn_deg_per_s")) * delta)
	global_position = Vector3(p.x, global_position.y, p.y)


# --- Fighting -----------------------------------------------------------------------------------

func _enemies(within: float) -> Array[Node3D]:
	return Damage.enemies_near(get_tree(), side, global_position, within)


func _shoot(delta: float) -> void:
	_gun_cooldown -= delta
	if _gun_cooldown > 0.0:
		return
	var stats: Dictionary = Tuning.get_value("boss.guns")
	var target := Damage.nearest_enemy(get_tree(), side, global_position, float(stats["range"]), true)
	if target == null:
		return
	_gun_cooldown = float(stats["fire_interval_s"])
	_visual.aim_turret(target.global_position)
	var from := global_position + GUNS[_gun].rotated(Vector3.UP, _visual.turret_yaw() + rotation.y)
	_gun = (_gun + 1) % GUNS.size()
	var shot: Projectile = PROJECTILE_SCRIPT.new()
	var speed := float(stats["projectile_speed"])
	var aim := Damage.aim_at(target, from, speed)
	var spread := deg_to_rad(cfg("gun_spread_deg"))
	aim = from + (aim - from).rotated(Vector3.UP, randf_range(-spread, spread))
	shot.setup(from, aim, stats, side)
	_shots_root().add_child(shot)
	shot.global_position = Vector3(from.x, Projectile.HEIGHT, from.z)


## Marks up to "salvo_shells" spots, on different targets while there are enough of them. Holds
## fire when there is nothing to hit.
func _salvo() -> void:
	var points := salvo_points()
	if points.is_empty():
		_until_salvo = 1.0
		return
	phase = Phase.SALVO
	_phase_left = cfg("shell_warning_s") + cfg("shell_gap_s") * points.size()
	var hurt := cfg("shell_damage") * (1.0 if side == Side.NEUTRAL else cfg("restarted_shell_mult"))
	for i in points.size():
		_drop_shell(points[i], cfg("shell_warning_s") + cfg("shell_gap_s") * i, cfg("shell_radius"), hurt, side, true)
	_visual.launch(points.size())
	salvo_fired.emit(points)


## What it wants most first: its quarry, then a hero, then whatever is around. A base gets the lot.
func salvo_points() -> Array[Vector3]:
	if not is_instance_valid(quarry):
		quarry = null  # it was destroyed since the last look round
	var targets := _enemies(cfg("salvo_range"))
	targets.shuffle()
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _worth(a) > _worth(b))
	var out: Array[Vector3] = []
	var apart := cfg("shell_radius")
	for t in targets:
		if out.size() >= int(cfg("salvo_shells")) or (quarry is Base and out.size() == 1 and targets[0] == quarry):
			break
		var at := Vector3(t.global_position.x, 0.0, t.global_position.z)
		if out.all(func(o: Vector3) -> bool: return o.distance_to(at) > apart):
			out.append(at)
	# Too few to spread over: the rest bracket the first one.
	while not out.is_empty() and out.size() < int(cfg("salvo_shells")):
		out.append(out[0] + Vector3(apart, 0.0, 0.0).rotated(Vector3.UP, randf() * TAU))
	return out


func _worth(t: Node3D) -> int:
	return 2 if t == quarry else (1 if t is Hero else 0)


func _drop_shell(at: Vector3, warning: float, r: float, hurt: float, spares: int, falls: bool, look := 0.0) -> void:
	var shell := BossShell.new()
	shell.side = spares
	shell.warning_s = warning
	shell.fired_from = plane_position()
	shell.radius = r
	shell.damage = hurt
	shell.color = Color(1.0, 0.35, 0.12) if side == Side.NEUTRAL else body_color()
	shell.falls = falls
	shell.look_radius = look if look > 0.0 else r
	_shots_root().add_child(shell)
	shell.global_position = Vector3(at.x, 0.0, at.z)


func _shots_root() -> Node:
	return projectile_parent if projectile_parent != null else get_parent()


# A crowd at its feet gets a warning ring, then the foot.
func _stomp(delta: float) -> void:
	_stomp_left -= delta
	if _stomp_left > 0.0:
		return
	var near := _enemies(cfg("stomp_radius") - 1.0).filter(func(t: Node3D) -> bool: return t is Unit or t is Hero)
	if near.is_empty():
		return
	_stomp_left = cfg("stomp_every_s")
	_drop_shell(global_position, cfg("stomp_warning_s"), cfg("stomp_radius"), cfg("stomp_damage"), side, false, 2.0)
	_visual.rear_up(cfg("stomp_warning_s"))
	stomped.emit(global_position)


# --- Damage, wreck and restart ------------------------------------------------------------------

## With the vents open its armor counts for nothing and every hit lands harder.
func damage_mult(damage_type: StringName) -> float:
	var m := Damage.multiplier(damage_type, unit_class)
	return maxf(m, 1.0) * cfg("vent_damage_mult") if is_venting() else m


func take_damage(amount: float, damage_type: StringName) -> void:
	_lose(amount * damage_mult(damage_type))


func _lose(amount: float) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount)
	if health > 0.0:
		return
	quarry = null
	route.clear()
	_visual.set_vents(false)
	_visual.collapse()
	if side == Side.NEUTRAL:
		phase = Phase.WRECK
		_wreck_left = cfg("wreck_s")
		went_down.emit(global_position)
	else:
		_blow_up()


func _tick_wreck(delta: float) -> void:
	var by := side_holding()
	if by != claimer and by != Side.NEUTRAL:
		claim = 0.0
	if by != claimer:
		claimer = by
		claimer_changed.emit(by)
	if by != Side.NEUTRAL:
		claim += delta / cfg("claim_s")
		if claim >= 1.0:
			restart(by)
		return
	_wreck_left -= delta
	if _wreck_left <= 0.0:
		_blow_up()


## The only side with troops or a hero at the wreck, or NEUTRAL when nobody or both are there.
func side_holding() -> int:
	var here := {}
	# Asking for everyone not on EVERYONE's side returns both sides.
	for t in Damage.enemies_near(get_tree(), BossShell.EVERYONE, global_position, cfg("claim_radius")):
		if t is Unit or t is Hero:
			here[t.get("side")] = true
	return here.keys()[0] if here.size() == 1 else Side.NEUTRAL


## Gets up again, fighting for `by`.
func restart(by: int) -> void:
	side = by
	claim = 0.0
	health = max_health * cfg("restart_health")
	phase = Phase.WALK
	_until_salvo = cfg("salvo_every_s") * 0.5
	_visual.stand_up(by)
	restarted.emit(by)


# The reactor goes: a ring everyone can see, then a blast that spares nobody.
func _blow_up() -> void:
	phase = Phase.BLOWING
	_phase_left = cfg("blast_warning_s")
	_drop_shell(global_position, _phase_left, cfg("blast_radius"), cfg("blast_damage"), BossShell.EVERYONE, false)


func _vanish() -> void:
	Vfx.building_collapse(_shots_root(), global_position)
	Sfx.play("collapse", global_position)
	TacticalCamera.shake_active(1.0, global_position)
	finished.emit(side)
	queue_free()
