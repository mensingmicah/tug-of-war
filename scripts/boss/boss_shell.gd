class_name BossShell
extends Node3D
## One shell of a Juggernaut's salvo: a warning ring on the ground that fills up, then the hit.
## The ring is the counterplay, for the hero and for anyone moving troops. Hurts everything that
## isn't on `side`, unless a shield dome is in the way; a `side` of EVERYONE spares nobody (the Juggernaut's own reactor going up).

const EVERYONE := -1
const DROP_S := 0.3

signal landed(at: Vector3)

var side: int = Side.NEUTRAL
var warning_s := 1.5
var radius := 4.0
var damage := 80.0
var color := Color.WHITE
## Where the machine stood when it fired: from inside a dome, that dome doesn't stop its shells.
var fired_from := Vector2.INF
## False for a blast with nothing falling from the sky.
var falls := true
## Size of the explosion drawn, when it shouldn't fill the whole ring (a stamping foot).
var look_radius := 4.0

var _left := 0.0
var _fill: MeshInstance3D
var _drop: Node3D


func _ready() -> void:
	_left = warning_s
	_fill = Vfx.strike_marker(self, radius, color)
	if falls:
		_drop = Vfx.shot_visual(color, true)
		_drop.rotation.x = -PI / 2.0
		_drop.scale = Vector3.ONE * 2.2
		_drop.visible = false
		add_child(_drop)


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_left -= delta
	var done := clampf(1.0 - _left / warning_s, 0.02, 1.0)
	_fill.scale = Vector3(done, 1.0, done)
	if _drop != null and _left < DROP_S:
		_drop.visible = true
		_drop.position.y = maxf(_left, 0.0) / DROP_S * 26.0
	if _left <= 0.0:
		_land()


func _land() -> void:
	var here := LaneGraph.to_plane(global_position)
	var dome := ShieldDome.over(here, side) if falls else null
	if dome != null and fired_from.distance_to(dome.center) >= dome.reach():
		var top := global_position + Vector3.UP * ShieldDome.cfg("height") * 0.8
		dome.absorb(top)
		Vfx.explosion(get_parent(), top, look_radius)
		Sfx.play("explosion", global_position)
		queue_free()
		return
	for target in Damage.enemies_near(get_tree(), side, global_position, radius):
		if ShieldDome.blocks(here, LaneGraph.to_plane(target.global_position), side) != null:
			continue
		target.call("take_damage", damage, &"explosives")
		Vfx.flash_target(target)
	Vfx.explosion(get_parent(), global_position, look_radius)
	Sfx.play("explosion", global_position)
	TacticalCamera.shake_active(0.4, global_position)
	landed.emit(global_position)
	queue_free()
