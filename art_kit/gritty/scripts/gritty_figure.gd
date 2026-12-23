@tool
class_name GrittyFigure
extends ArtKitPiece
## Visual only: an imported, animated gritty model (soldier or carrier) dressed as an art kit
## piece. Re-skins by side, plays Walk or Idle from how fast it moves (Fire while shooting),
## and gives carriers a turret pivot so `aim_turret` works like the old gray-box armor.

@export var model: PackedScene
## Optional model shown instead while `accent_side` is "enemy" (the sect's own look).
@export var enemy_model: PackedScene
## Optional enemy model for a squad's officer (set `officer` before the piece enters the tree).
@export var enemy_officer_model: PackedScene
var officer := false
## Imported glTF models face +Z; art kit pieces face -Z.
@export var model_yaw := PI
@export var model_scale := 1.0
## Name of the model node that turns toward targets (carriers only).
@export var turret_node := ""
## Metres per walk cycle at speed_scale 1, so feet roughly match ground speed.
@export var stride_m := 1.5

var _model: Node3D
var _anim: AnimationPlayer
var _last := Vector3.ZERO
var _speed := 0.0
var _fire_left := 0.0


func _ready() -> void:
	if _model == null:
		_build_model(_wanted_model())
	super._ready()
	if not Engine.is_editor_hint():
		_last = global_position if is_inside_tree() else Vector3.ZERO
		set_physics_process(true)


func _wanted_model() -> PackedScene:
	if accent_side == "enemy":
		if officer and enemy_officer_model != null:
			return enemy_officer_model
		if enemy_model != null:
			return enemy_model
	return model


func _build_model(scene: PackedScene) -> void:
	if scene != null:
		_model = scene.instantiate() as Node3D
		_model.set_meta(&"source", scene)
		_model.name = "Model"
		_model.rotation.y = model_yaw
		_model.scale = Vector3.ONE * model_scale
		add_child(_model)
		_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim != null:
			for n in ["Walk", "Idle"]:
				if _anim.has_animation(n):
					_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			if _anim.has_animation("Idle"):
				_anim.play("Idle")
				_anim.seek(randf() * _anim.current_animation_length, true)
		if turret_node != "":
			_make_turret_pivot()


func apply_visuals() -> void:
	if enemy_model != null and _model != null and _model.get_meta(&"source") != _wanted_model():
		remove_child(_model)
		_model.free()
		_model = null
		_anim = null
		_build_model(_wanted_model())
	super.apply_visuals()
	if _model != null:
		GrittySkin.apply(self, accent_side)


## Shows the fire animation briefly (call on each shot; harmless if the model has none).
func play_fire() -> void:
	_fire_left = 0.35


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _anim == null or delta <= 0.0:
		return
	var p := global_position
	var step := Vector2(p.x - _last.x, p.z - _last.z).length() / delta
	_last = p
	if step > 25.0:
		step = 0.0
	_speed = lerpf(_speed, step, 1.0 - exp(-8.0 * delta))
	_fire_left -= delta
	var want := "Idle"
	if _speed > 0.4 and _anim.has_animation("Walk"):
		want = "Walk"
	elif _fire_left > 0.0 and _anim.has_animation("Fire"):
		want = "Fire"
	if _anim.current_animation != want and _anim.has_animation(want):
		_anim.play(want, 0.15)
	if want == "Walk":
		var cycle := _anim.current_animation_length
		_anim.speed_scale = clampf(_speed * cycle / (stride_m * model_scale), 0.5, 2.5)
	else:
		_anim.speed_scale = 1.0


# Wraps the model's turret in a pivot facing -Z, so the base class can aim it with looking_at.
func _make_turret_pivot() -> void:
	var t := _model.find_child(turret_node, true, false) as Node3D
	if t == null:
		return
	var pivot := Node3D.new()
	pivot.name = "TurretPivot"
	var parent := t.get_parent()
	parent.add_child(pivot)
	pivot.transform = Transform3D(Basis(Vector3.UP, PI), t.position)
	var gt := t.global_transform
	parent.remove_child(t)
	pivot.add_child(t)
	t.global_transform = gt
	turret_path = get_path_to(pivot)
