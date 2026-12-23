class_name PadBuilding
extends Node3D
## A building on a pad (D-025, D-028): Barracks or Motor Pool for now, stats from tuning
## ("buildings.<kind>.*"). It can be shot by the other side; at zero health it emits `destroyed`
## and frees itself, and its pad resets to neutral.
##
## Production (D-010, D-025): it trains its unit for free, one every `train_time` seconds, while
## it has fewer ready units than its cap. Ready units wait in formation slots behind the building,
## toward their own base. A capped building stops and its timer stays at zero, so holding wastes
## production. A unit frees its slot when it dies or leaves idle (Rally, Charge). Units outlive a
## destroyed building; they just lose their home.
##
## Everything it trained and still lives is its squad. deploy_to() sends the squad to hold a spot, and
## later recruits follow. A squad stops growing at "squads.living_mult" times the cap, and a whole side
## at "squads.army_max", so the side that is ahead can't bury the other in numbers.
##
## A Supply Post trains nobody (cap 0) and earns money instead (Economy). Cannon and ShieldDome are
## their own classes.
##
## One upgrade (level 2): a bigger cap, faster training, more health and a guard turret facing the
## enemy, which falls with the building.
##
## Readouts over the building: cap pips (D-031) and a health bar, both in the owner's color.

signal destroyed
signal health_changed(health: float)
signal unit_produced(unit: Unit)
signal ready_count_changed(count: int)
signal upgraded

const BARRACKS := &"barracks"
const MOTOR_POOL := &"motor_pool"
const SUPPLY := &"supply"
const CANNON := &"cannon"
const SHIELD := &"shield"
const MAX_LEVEL := 2
const LABEL_FONT := preload("res://art_kit/fonts/BarlowCondensed-SemiBold.ttf")
const VISUALS := {
	BARRACKS: preload("res://art_kit/buildings/barracks_visual.tscn"),
	MOTOR_POOL: preload("res://art_kit/buildings/motor_pool_visual.tscn"),
	SUPPLY: preload("res://art_kit/buildings/supply_visual.tscn"),
	CANNON: preload("res://art_kit/buildings/cannon_visual.tscn"),
	SHIELD: preload("res://art_kit/buildings/shield_visual.tscn"),
}

var kind: StringName = BARRACKS
var side: int = Side.PLAYER
var unit_class: StringName = &"armored"
var radius := 2.0
var max_health := 400.0
var health := 400.0

## Unit kind this building trains, its cap and seconds per unit, from tuning.
var unit_kind: StringName = Unit.INFANTRY
var cap := 0
var level := 1
## Training speed, 1 is normal.
var train_rate := 1.0
var _muster_left := 0
var train_time := 1.0
## Seconds of training done toward the next unit; 0 while capped.
var train_progress := 0.0
## Direction from the building toward its own side's base on the ground plane: the formation
## stands this way. Set before adding to the tree.
var back_dir := Vector3(0, 0, 1)
## Node trained units are added to. Empty: the building's parent (the pad).
var units_parent: Node

var _slots: Array[Unit] = []
var _squad: Array[Unit] = []
var _deploy := Vector2.INF
var _ordered := false
var _label: Label3D
var _bar: HealthBar3D
var _pips: CapPips
var _visual: ArtKitPiece
var _pillar_count := 0


## Sets the building's kind and side and loads its stats. Call before adding it to the tree.
func setup(building_kind: StringName, owner_side: int) -> void:
	kind = building_kind
	side = owner_side
	var s: Dictionary = stats(kind)
	unit_class = StringName(s["unit_class"])
	radius = s["radius"]
	max_health = s["health"]
	health = max_health
	unit_kind = StringName(s["unit"])
	cap = int(s["cap"])
	train_time = float(s["train_s"])
	_slots.resize(cap)


static func stats(building_kind: StringName) -> Dictionary:
	return Tuning.get_value("buildings.%s" % building_kind)


static func cost_of(building_kind: StringName) -> float:
	return float(stats(building_kind)["cost"])


static func display_name(building_kind: StringName) -> String:
	return String(stats(building_kind)["display_name"])


## Money per second this building earns.
func income_per_s() -> float:
	return float(stats(kind).get("income_per_s", 0.0)) * level


static func upgrade_cost_of(building_kind: StringName) -> float:
	return float(stats(building_kind)["upgrade_cost"])


func can_upgrade() -> bool:
	return is_alive() and level < MAX_LEVEL


## Raises the building to level 2. The pad takes the payment (Pad.upgrade).
func upgrade() -> void:
	if not can_upgrade():
		return
	level += 1
	cap += int(stats(kind)["upgrade_cap"])
	_slots.resize(cap)
	train_time *= float(Tuning.get_value("upgrades.train_time_mult"))
	var gain := max_health * (float(Tuning.get_value("upgrades.health_mult")) - 1.0)
	max_health += gain
	health += gain
	_add_guard_turret()
	if _label != null:
		_label.text = "%s II" % display_name(kind)
		_bar.set_fraction(health / max_health)
		if _pips != null:
			var at := _pips.position
			_pips.queue_free()
			_pips = CapPips.create(cap, Side.color_of(side))
			_pips.position = at
			add_child(_pips)
			_update_pips()
	upgraded.emit()


func _add_guard_turret() -> void:
	var t := Turret.new()
	t.name = "GuardTurret"
	t.side = side
	t.max_health = Tuning.get_value("upgrades.turret_health")
	t.health = t.max_health
	t.projectile_parent = units_parent if units_parent != null else get_parent()
	var front := -Vector3(back_dir.x, 0.0, back_dir.z).normalized()
	t.position = front * float(Tuning.get_value("upgrades.turret_offset"))
	add_child(t)


func _ready() -> void:
	add_to_group(Damage.GROUP)
	_build_visual()


func _physics_process(delta: float) -> void:
	tick(delta)


func _exit_tree() -> void:
	for u in _slots:
		if is_instance_valid(u) and u.home == self:
			u.home = null
			u.slot = -1


func is_alive() -> bool:
	return health > 0.0


## Ready units waiting in this building's formation slots.
func ready_units() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in _slots:
		if u != null:
			out.append(u)
	return out


func ready_count() -> int:
	return ready_units().size()


func is_capped() -> bool:
	return ready_count() >= cap


## Living units this building trained, wherever they are.
func squad() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in _squad:
		if is_instance_valid(u) and not u.is_queued_for_deletion() and u.is_alive():
			out.append(u)
	_squad = out
	return out


## True when this squad, or its whole side, may not grow any further.
func is_army_full() -> bool:
	return squad().size() >= roundi(cap * float(Tuning.get_value("squads.living_mult"))) \
		or Unit.count_of(side) >= int(Tuning.get_value("squads.army_max"))


func is_deployed() -> bool:
	return _deploy != Vector2.INF


## True when the player sent this squad somewhere, false when it is home or following the front.
func is_ordered() -> bool:
	return _ordered


## Where the squad is stationed; Vector2.INF when it waits at home.
func deploy_point() -> Vector2:
	return _deploy


## Sends the squad to hold `point`, and every later recruit after it. Units following the hero stay
## with the hero. Returns how many set off.
func deploy_to(point: Vector2) -> int:
	_deploy = point
	_ordered = true
	var n := 0
	for u in squad():
		if u.state != Unit.State.FOLLOWING:
			_station(u)
			n += 1
	return n


## Later recruits wait at the building again. Stationed units stay where they are.
func recall() -> void:
	_deploy = Vector2.INF
	_ordered = false


## Makes `point` the gathering place while the squad has no order: recruits walk there, and units
## waiting at home or at the old place move up when `advance` is set. Units out fighting are left alone.
func gather_at(point: Vector2, advance: bool) -> void:
	if _ordered or point == _deploy:
		return
	var old := _deploy
	_deploy = point
	for u in squad():
		var waiting := u.state == Unit.State.IDLE or (u.state == Unit.State.CHARGING and u.has_arrived() \
			and (old == Vector2.INF or u.plane_position().distance_to(old) < 14.0))
		if waiting and u.target == null and u.focus() == null and (advance or u.state == Unit.State.IDLE):
			_station(u)


func _station(u: Unit) -> void:
	u.state = Unit.State.CHARGING
	u.march_route([_deploy] as Array[Vector2])


## A new building's first squad ("first_squad") turns up at once, one unit every "muster_gap_s",
## so building pays off right away. Whoever builds in play calls this.
func muster() -> void:
	_muster_left = int(stats(kind).get("first_squad", 0))


## Advances production by `delta` seconds. Returns the unit trained this step, or null.
func tick(delta: float) -> Unit:
	if not is_alive() or cap == 0:
		return null
	if not is_capped() and is_army_full():
		_update_pips()
		return null
	if is_capped():
		train_progress = 0.0
		_muster_left = 0
		_update_pips()
		return null
	if _muster_left > 0:
		train_progress += delta / float(Tuning.get_value("muster_gap_s")) * train_time
	else:
		train_progress += delta * train_rate
	var trained: Unit = null
	if train_progress >= train_time:
		train_progress -= train_time
		trained = _train()
		_muster_left = maxi(_muster_left - 1, 0)
		if is_capped():
			train_progress = 0.0
	_update_pips()
	return trained


## World position of formation slot `i` on the ground: rows of `formation.columns` behind the
## building, toward its own base.
func slot_position(i: int) -> Vector3:
	var cols := int(Tuning.get_value("formation.columns"))
	var spacing := float(Unit.stats(unit_kind)["slot_spacing"])
	var back := Vector3(back_dir.x, 0.0, back_dir.z).normalized()
	var right := Vector3(-back.z, 0.0, back.x)
	var row := floori(i / float(cols))
	var col := i % cols
	var in_row := mini(cols, cap - row * cols)
	var lateral := (col - (in_row - 1) * 0.5) * spacing
	var depth := radius + spacing + row * spacing
	var origin := Vector3(global_position.x, 0.0, global_position.z)
	return origin + back * depth + right * lateral


func _train() -> Unit:
	var i := _slots.find(null)
	if i < 0:
		return null
	var u := Unit.new()
	u.name = "%s%s" % [String(unit_kind).capitalize(), str(get_instance_id())]
	u.setup(unit_kind, side)
	u.home = self
	u.slot = i
	_slots[i] = u
	u.state_changed.connect(_on_unit_state_changed.bind(u))
	u.tree_exiting.connect(_release.bind(u))
	var parent := units_parent if units_parent != null else get_parent()
	parent.add_child(u, true)
	u.global_position = slot_position(i)
	u.face(-back_dir)
	_squad.append(u)
	unit_produced.emit(u)
	ready_count_changed.emit(ready_count())
	if is_deployed():
		_station(u)
	return u


## A bought soldier or vehicle (Reinforcements), past the cap. It has no slot here and goes where the squad is.
func call_up() -> Unit:
	var u := Unit.new()
	u.setup(unit_kind, side)
	u.home = self
	(units_parent if units_parent != null else get_parent()).add_child(u, true)
	var back := Vector3(back_dir.x, 0.0, back_dir.z).normalized()
	var spot := global_position + back * (radius + 1.5) + back.cross(Vector3.UP) * randf_range(-2.5, 2.5)
	var clear := LaneGraph.to_plane(spot)
	if Terrain.active != null:
		clear = Terrain.active.resolve(clear, u.radius)
	u.global_position = LaneGraph.to_world(clear)
	_squad.append(u)
	unit_produced.emit(u)
	if is_deployed():
		_station(u)
	return u


func _on_unit_state_changed(new_state: int, u: Unit) -> void:
	if new_state != Unit.State.IDLE:
		_release(u)


func _release(u: Unit) -> void:
	var i := _slots.find(u)
	if i < 0:
		return
	_slots[i] = null
	if u.home == self:
		u.slot = -1
	ready_count_changed.emit(ready_count())
	_update_pips()


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	health_changed.emit(health)
	if _bar != null:
		_bar.set_fraction(health / max_health)
	if health <= 0.0:
		if is_inside_tree():
			Vfx.building_collapse(get_parent(), global_position)
			Sfx.play("collapse", global_position)
			TacticalCamera.shake_active(0.7, global_position)
		destroyed.emit()
		queue_free()


# Art kit bunker (D-033): concrete with glowing cap pillars in the owner's color, its open front
# toward the formation. Over it: a small name tag, a health bar and cap pips.
func _build_visual() -> void:
	_visual = VISUALS.get(kind, VISUALS[BARRACKS]).instantiate()
	_visual.name = "Visual"
	_visual.accent_side = ArtKitPiece.accent_name(side)
	add_child(_visual)
	_visual.position.y = 0.3
	if back_dir.length() > 0.001:
		_visual.basis = Basis.looking_at(Vector3(back_dir.x, 0.0, back_dir.z).normalized(), Vector3.UP)
	if not _visual.cap_pillars_path.is_empty():
		_pillar_count = _visual.get_node(_visual.cap_pillars_path).get_child_count()
	var h := _visual.bounding_box.y + 0.3
	_bar = HealthBar3D.create(3.6, Side.color_of(side))
	_bar.position.y = h + 1.0
	add_child(_bar)
	_bar.set_fraction(health / max_health)
	if cap > 0:
		_pips = CapPips.create(cap, Side.color_of(side))
		_pips.position.y = h + 2.0
		add_child(_pips)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font = LABEL_FONT
	_label.font_size = 44
	_label.pixel_size = 0.018
	_label.outline_size = 12
	_label.outline_modulate = Color(0, 0, 0, 0.7)
	_label.position.y = h + 3.9
	_label.text = display_name(kind)
	add_child(_label)
	_update_pips()


func _update_pips() -> void:
	if _pips != null:
		_pips.show_state(ready_count(), train_progress / train_time)
	if _visual != null and cap > 0:
		# Lit cap pillars track how full the building is (visual echo of the cap pips).
		var lit := roundi(float(ready_count()) / cap * _pillar_count)
		if lit != _visual.active_cap_pillars:
			_visual.active_cap_pillars = lit
