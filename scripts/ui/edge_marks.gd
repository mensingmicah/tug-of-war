class_name EdgeMarks
extends Control
## Arrows round the screen edge toward what matters just out of view: red for enemies close enough to be
## a threat (bigger for more of them, and for their hero), white for the nearest pad free to claim. The low
## camera shows less of the field than enemy guns reach, so this is the warning.

## How far away enemies are marked.
const THREAT_RANGE := 34.0
const PAD_RANGE := 75.0
const SECTORS := 16
const CHECK_S := 0.1
const MARGIN := 34.0

var hero: Hero
var map: GameMap

## What is drawn: {"dir": Vector2 on screen, "weight": float, "kind": "enemy" or "pad"}.
var marks: Array[Dictionary] = []
var _left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = CHECK_S
	marks = find_marks()
	queue_redraw()


func find_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cam := get_viewport().get_camera_3d()
	if hero == null or map == null or cam == null or not hero.is_alive():
		return out
	var threat := {}
	for foe in Damage.enemies_near(get_tree(), hero.side, hero.global_position, THREAT_RANGE):
		if foe.get("side") == Side.NEUTRAL or cam.is_position_in_frustum(foe.global_position):
			continue
		if foe is Base or (foe is PadBuilding and not foe is Cannon):
			continue
		var weight := 4.0 if foe is Hero else (1.0 if foe is Unit and foe.kind == Unit.INFANTRY else 2.0)
		var sector := wrapi(roundi(_screen_dir(cam, foe.global_position).angle() / TAU * SECTORS), 0, SECTORS)
		threat[sector] = threat.get(sector, 0.0) + weight
	for sector in threat:
		out.append({"dir": Vector2.from_angle(sector * TAU / SECTORS), "weight": threat[sector], "kind": &"enemy"})
	var best: Pad = null
	var best_d := PAD_RANGE
	for pad in map.pads():
		var d := pad.global_position.distance_to(hero.global_position)
		if pad.is_open_to(hero.side) and d < best_d:
			best_d = d
			best = pad
	if best != null and not cam.is_position_in_frustum(best.global_position):
		out.append({"dir": _screen_dir(cam, best.global_position), "weight": 3.0, "kind": &"pad"})
	return out


# Screen direction from the hero to a ground point: depth looks shorter the lower the camera.
func _screen_dir(cam: Camera3D, at: Vector3) -> Vector2:
	var off := at - hero.global_position
	return Vector2(off.x, off.z * sin(-cam.rotation.x)).normalized()


func _draw() -> void:
	var mid := size * 0.5
	var reach := mid - Vector2(MARGIN, MARGIN)
	for mark in marks:
		var dir: Vector2 = mark["dir"]
		# Where the ray from the middle meets the screen edge.
		var t := minf(reach.x / maxf(absf(dir.x), 0.001), reach.y / maxf(absf(dir.y), 0.001))
		var tip := mid + dir * t
		var s := clampf(11.0 + float(mark["weight"]) * 1.5, 12.0, 26.0)
		var side := dir.orthogonal() * s * 0.8
		var shape := PackedVector2Array([tip, tip - dir * s * 1.3 + side, tip - dir * s * 0.8, tip - dir * s * 1.3 - side])
		var color := Color.WHITE if mark["kind"] == &"pad" else Side.color_of(Side.ENEMY).lightened(0.2)
		draw_colored_polygon(shape, color)
		draw_polyline(shape + PackedVector2Array([tip]), Color(0, 0, 0, 0.7), 2.0, true)
