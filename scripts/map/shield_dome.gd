class_name ShieldDome
extends PadBuilding
## A generator in a building slot that keeps a dome over its whole pad (issue #47). Enemy shots, strikes
## and vehicles can't get in from outside; its own side's shots pass out freely. Infantry and heroes can
## walk in, and from inside nothing stops their shots, so the answer to a dome is to lead a squad in and
## destroy the generator. The generator is soft, so rifles are enough. The dome never wears down.
##
## The rules other scripts ask about are static: blocks(), over() and keep_out(). `side` there is
## always the side doing the shooting or moving. Numbers in tuning ("shield.*").

## A shot of the other side's stopped on the dome.
signal absorbed(at: Vector3)

const SHADER := preload("res://art_kit/shaders/shield.gdshader")

## Every dome on the map.
static var _all: Array[ShieldDome] = []

## Middle of the dome on the ground plane: the pad's, not the generator's.
var center := Vector2.ZERO

var _up_s := 0.0
var _dome: MeshInstance3D
var _mat: ShaderMaterial
var _hit_age := 10.0


static func cfg(key: String) -> float:
	return float(Tuning.get_value("shield.%s" % key))


## How far the dome reaches now. It grows to full size over "shield.rise_s".
func reach() -> float:
	return cfg("radius") * smoothstep(0.0, 1.0, _up_s / cfg("rise_s"))


## The dome against `side` that `point` is under, or null.
static func over(point: Vector2, side: int) -> ShieldDome:
	for d in _all:
		if d.side != side and d.is_alive() and point.distance_to(d.center) < d.reach():
			return d
	return null


## The dome that stops a shot of `side` on its way from `from` to `to`, or null. Shots that start inside
## a dome are not stopped by it.
static func blocks(from: Vector2, to: Vector2, side: int) -> ShieldDome:
	for d in _all:
		if d.side == side or not d.is_alive():
			continue
		var r := d.reach()
		if from.distance_to(d.center) >= r \
				and Geometry2D.get_closest_point_to_segment(d.center, from, to).distance_to(d.center) < r:
			return d
	return null


## The nearest dome against `hero` whose edge is within `distance` of it, or null.
static func nearest_against(hero: Hero, distance: float) -> ShieldDome:
	var best: ShieldDome = null
	if hero == null or not hero.is_alive():
		return best
	for d in _all:
		var far := LaneGraph.to_plane(hero.global_position).distance_to(d.center) - d.reach()
		if d.side != hero.side and d.is_alive() and far < distance:
			distance = far
			best = d
	return best


## Every dome a vehicle of `side` and `radius` has to go round, as circles for Terrain.find_route.
static func circles_against(side: int, radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for d in _all:
		if d.side != side and d.is_alive():
			out.append(Vector3(d.center.x, d.center.y, cfg("radius") + radius))
	return out


## `point` moved to the edge of any dome a vehicle of `side` may not enter.
static func keep_out(point: Vector2, side: int, radius: float) -> Vector2:
	for d in _all:
		if d.side == side or not d.is_alive():
			continue
		var out := point - d.center
		var r := d.reach() + radius
		if d.reach() > 0.0 and out.length() < r:
			point = d.center + (out.normalized() if out.length() > 0.01 else Vector2.DOWN) * r
	return point


func _enter_tree() -> void:
	_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)
	super()


func _ready() -> void:
	var pad := get_parent() as Node3D
	center = LaneGraph.to_plane(pad.global_position if pad is Pad else global_position)
	super()
	_build_dome()


func can_upgrade() -> bool:
	return false


func tick(delta: float) -> Unit:
	if is_alive():
		_up_s = minf(_up_s + delta, cfg("rise_s"))
	return null


## Shows a hit on the dome at `at`.
func absorb(at: Vector3) -> void:
	_hit_age = 0.0
	if _mat != null:
		_mat.set_shader_parameter(&"hit_at", at)
	absorbed.emit(at)


func _process(delta: float) -> void:
	_hit_age += delta
	_dome.scale = Vector3(1.0, cfg("height") / cfg("radius"), 1.0) * maxf(reach(), 0.01)
	_mat.set_shader_parameter(&"hit_age", _hit_age)


func _build_dome() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 1.0
	mesh.is_hemisphere = true
	mesh.radial_segments = 48
	mesh.rings = 16
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"color", Side.color_of(side))
	_dome = MeshInstance3D.new()
	_dome.name = "Dome"
	_dome.mesh = mesh
	_dome.material_override = _mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.scale = Vector3.ONE * 0.01
	add_child(_dome)
	_dome.global_position = Vector3(center.x, 0.0, center.y)
