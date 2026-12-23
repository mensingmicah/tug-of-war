class_name FocusMarks
extends Node3D
## Shows aimed orders on the ground. A thin ring lies round the enemy the send button would name right
## now, with "right click: attack" in front of it until the player has done it once. Enemies the troops are
## ordered to kill wear a thick red ring and a bouncing arrow until they are dead.

const REFRESH_S := 0.1
const RED := Color(1.0, 0.2, 0.12)

var command: SquadCommand

var _aim_ring: MeshInstance3D
var _aim_text: Label3D
var _aimed: Node3D
var _marks: Array[Node3D] = []
var _marked: Array[Node3D] = []
var _left := 0.0
var _time := 0.0


func _ready() -> void:
	_aim_ring = _ring(0.9, Color(1.0, 0.95, 0.85))
	add_child(_aim_ring)
	_aim_text = Label3D.new()
	_aim_text.text = "RIGHT CLICK: ATTACK"
	_aim_text.font = preload("res://art_kit/fonts/BarlowCondensed-Bold.ttf")
	_aim_text.font_size = 64
	_aim_text.pixel_size = 0.02
	_aim_text.outline_size = 16
	_aim_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_aim_text.no_depth_test = true
	_aim_text.render_priority = 2
	_aim_text.outline_render_priority = 1
	add_child(_aim_text)
	_aim_ring.visible = false
	_aim_text.visible = false


func _process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		_left = REFRESH_S
		refresh()
	_place()


## Looks up what is aimed at and what is under orders.
func refresh() -> void:
	_marked = command.focused_enemies()
	_aimed = command.aimed_enemy()
	if _aimed in _marked:
		_aimed = null
	while _marks.size() < _marked.size():
		_marks.append(_mark())


func _place() -> void:
	var aimed := is_instance_valid(_aimed)
	_aim_ring.visible = aimed
	_aim_text.visible = aimed and not Coach.done.has(&"focus")
	if aimed:
		_fit(_aim_ring, _aimed)
		_aim_text.global_position = _aimed.global_position + Vector3(0, 0.6, _ring_radius(_aimed) + 1.2)
	for i in _marks.size():
		var on := i < _marked.size() and is_instance_valid(_marked[i])
		_marks[i].visible = on
		if on:
			_fit(_marks[i].get_child(0), _marked[i])
			var arrow: Node3D = _marks[i].get_child(1)
			var top := 3.0 if _marked[i] is Unit or _marked[i] is Hero else 6.5
			arrow.global_position = _marked[i].global_position + Vector3(0, top + 0.5 * absf(sin(_time * 5.0)), 0)


func _fit(ring: Node3D, foe: Node3D) -> void:
	var r := _ring_radius(foe)
	ring.global_position = Vector3(foe.global_position.x, 0.35, foe.global_position.z)
	ring.scale = Vector3(r, 0.3, r)


# Wide enough to show round a building's footing.
static func _ring_radius(foe: Node3D) -> float:
	var r: float = foe.get("radius") if foe.get("radius") != null else 0.5
	return r + (1.5 if foe is PadBuilding else 0.7)


func _mark() -> Node3D:
	var mark := Node3D.new()
	mark.add_child(_ring(0.78, RED))
	var arrow := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.55
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 4
	arrow.mesh = cone
	arrow.material_override = _flat(RED)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.add_child(arrow)
	add_child(mark)
	return mark


static func _ring(inner: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _flat(color)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
