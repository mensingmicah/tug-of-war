class_name Pad
extends OwnedSite
## A capturable pad (CONTEXT.md, D-025, D-028). The hero claims a neutral pad by staying on it
## for the claim time, then builds on it. A base is a pad with several building `slots`; a small pad has
## one, in the middle. When the owner's last building falls (or its last cannon goes silent) the pad
## resets to neutral. Changing hands any other way destroys what the old owner built. Cannons are never
## destroyed: whoever claims the pad gets them.

signal claim_progress_changed(progress: float)
signal building_changed(building: PadBuilding)

## A cannon here changed sides without the pad doing so.
signal cannon_taken(cannon: Cannon)

## Where buildings go, relative to the center, set before play.
var slots: Array[Vector2] = [Vector2.ZERO]
## What stands on each slot, or null.
var buildings: Array[PadBuilding] = []
## The owner's first standing building, or null.
var building: PadBuilding:
	get:
		var own := standing(side)
		return own[0] if not own.is_empty() else null
var _plates: Array[MeshInstance3D] = []
static var _glow: StandardMaterial3D
var _paid_from: Economy

## Seconds of claiming done so far; 0 when nobody is claiming.
var claim_progress := 0.0

## Income of this pad, as a multiple of a normal pad's (map data, "income").
var income_mult := 1.0

## Node that units trained here are added to (the map's Units node). Empty: this pad.
var units_parent: Node
## Ground-plane direction from this pad toward each side's base, by side. Set by GameMap; a
## building's formation stands toward its own base. Missing: the map convention (player base
## at +Z, enemy base at -Z).
var base_dirs: Dictionary = {}


func _ready() -> void:
	super()
	side_changed.connect(_on_side_changed)
	buildings.resize(slots.size())
	if slots.size() > 1:
		_build_plates()


## How close to the center a hero has to be to claim or build here.
func reach() -> float:
	return float(Tuning.get_value("pads.base_radius")) if slots.size() > 1 else radius()


## Hero standing radius of a small pad, on the ground plane.
static func radius() -> float:
	return float(Tuning.get_value("pads.radius"))


static func claim_time() -> float:
	return float(Tuning.get_value("pads.claim_s"))


## True when `point` is on the pad (ground-plane distance within its reach).
func contains(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= reach()


## True when `for_side` could claim this pad now: nobody's, or the other side's with nothing on it.
func is_open_to(for_side: int) -> bool:
	return side == Side.NEUTRAL or (side != for_side and building == null)


## Advances a claim by `claimer_side` by `delta` seconds. A neutral pad can be claimed, and one
## the other side has nothing standing on. When
## the claim time is reached, the pad flips to the claimer and true is returned.
func advance_claim(claimer_side: int, delta: float) -> bool:
	if not is_open_to(claimer_side):
		return false
	claim_progress += delta
	claim_progress_changed.emit(claim_progress)
	if claim_progress >= claim_time():
		claim_progress = 0.0
		side = claimer_side
		return true
	return false


func cancel_claim() -> void:
	if claim_progress != 0.0:
		claim_progress = 0.0
		claim_progress_changed.emit(claim_progress)


## Ground-plane direction from this pad toward `toward_side`'s base.
func base_dir(toward_side: int) -> Vector3:
	if base_dirs.has(toward_side):
		return base_dirs[toward_side]
	return Vector3(0, 0, 1) if toward_side == Side.PLAYER else Vector3(0, 0, -1)


## The buildings of `for_side` that still stand here. A silent cannon doesn't count.
func standing(for_side: int) -> Array[PadBuilding]:
	var out: Array[PadBuilding] = []
	for b in buildings:
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b.side == for_side and b.is_alive():
			out.append(b)
	return out


func trainers() -> Array[PadBuilding]:
	return standing(side).filter(func(b: PadBuilding) -> bool: return b.cap > 0)


func cannons() -> Array[Cannon]:
	var out: Array[Cannon] = []
	for b in buildings:
		if b is Cannon:
			out.append(b)
	return out


func slot_position(i: int) -> Vector3:
	return global_position + Vector3(slots[i].x, 0.0, slots[i].y)


## The empty slot nearest `point`, or -1.
func free_slot_near(point: Vector3) -> int:
	var best := -1
	for i in slots.size():
		if buildings[i] == null and (best < 0 \
				or slot_position(i).distance_squared_to(point) < slot_position(best).distance_squared_to(point)):
			best = i
	return best


## True when `builder_side` owns this pad and it has an empty slot.
func can_build(builder_side: int) -> bool:
	return side == builder_side and side != Side.NEUTRAL and null in buildings


## Builds `kind` for `builder_side` on the free slot nearest `near` (default: the first one), paying
## from `economy`. Returns the building, or null if the pad isn't theirs, is full, or they can't afford
## it (nothing is spent then).
func build(kind: StringName, builder_side: int, economy: Economy, near := Vector3.INF) -> PadBuilding:
	if not can_build(builder_side):
		return null
	if not economy.try_spend(builder_side, PadBuilding.cost_of(kind)):
		return null
	var slot := buildings.find(null) if near == Vector3.INF else free_slot_near(near)
	var b: PadBuilding
	match kind:
		PadBuilding.CANNON:
			b = Cannon.new()
		PadBuilding.SHIELD:
			b = ShieldDome.new()
		_:
			b = PadBuilding.new()
	b.name = "Building" if slots.size() == 1 else "Building%d" % slot
	b.setup(kind, builder_side)
	b.back_dir = base_dir(builder_side)
	b.units_parent = units_parent
	b.position = Vector3(slots[slot].x, 0.0, slots[slot].y)
	b.destroyed.connect(_on_building_destroyed.bind(b))
	if b is Cannon:
		b.silenced.connect(func() -> void: _check_lost(b.side))
		b.taken.connect(func(by: int) -> void: _on_cannon_taken(b, by))
	add_child(b)
	buildings[slot] = b
	_join_squad(b)
	_paid_from = economy
	building_changed.emit(b)
	return b


## The building here that `for_side` can upgrade, nearest `near`, or null.
func upgradeable(for_side: int, near := Vector3.INF) -> PadBuilding:
	var best: PadBuilding = null
	if side != for_side:
		return null
	for b in standing(for_side):
		if b.can_upgrade() and (best == null or (near != Vector3.INF \
				and b.global_position.distance_squared_to(near) < best.global_position.distance_squared_to(near))):
			best = b
	return best


## True when `for_side` owns a building here that can still be upgraded.
func can_upgrade(for_side: int) -> bool:
	return upgradeable(for_side) != null


## Upgrades the building nearest `near`, paying from `economy`. Returns false (and spends nothing) if
## there is nothing to upgrade or they can't afford it.
func upgrade(for_side: int, economy: Economy, near := Vector3.INF) -> bool:
	var b := upgradeable(for_side, near)
	if b == null or not economy.try_spend(for_side, PadBuilding.upgrade_cost_of(b.kind)):
		return false
	b.upgrade()
	return true


## Money per second the owner's buildings here earn, on top of the pad's own income.
func building_income() -> float:
	var total := 0.0
	for b in standing(side):
		total += b.income_per_s()
	return total


func _on_building_destroyed(b: PadBuilding) -> void:
	var i := buildings.find(b)
	if i < 0:
		return
	buildings[i] = null
	if _paid_from != null and is_instance_valid(_paid_from):
		# Part of the price back, so a lost pad can be rebuilt somewhere.
		_paid_from.add(b.side, PadBuilding.cost_of(b.kind) * float(Tuning.get_value("economy.loss_refund")))
	building_changed.emit(null)
	_check_lost(b.side)


# The pad is lost once nothing of its owner's stands on it.
func _check_lost(old_side: int) -> void:
	if side == old_side and side != Side.NEUTRAL and standing(side).is_empty():
		side = Side.NEUTRAL


func _on_cannon_taken(cannon: Cannon, _by: int) -> void:
	building_changed.emit(cannon)
	cannon_taken.emit(cannon)


func _on_side_changed(new_side: int) -> void:
	cancel_claim()
	_order = Vector2.INF
	_ordered = false
	# A pad that changes hands loses what the old owner built (D-025), but not its cannons.
	for i in buildings.size():
		var b := buildings[i]
		if b == null or b.side == new_side:
			continue
		if b is Cannon:
			if new_side != Side.NEUTRAL:
				b.take(new_side)
			continue
		buildings[i] = null
		b.queue_free()
		building_changed.emit(null)


# A concrete footing per slot, so a base's room for buildings shows on the ground.
func _build_plates() -> void:
	for spot in slots:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 2.9
		mesh.bottom_radius = 3.0
		mesh.height = 0.16
		mesh.radial_segments = 8
		var plate := MeshInstance3D.new()
		plate.mesh = mesh
		plate.material_override = preload("res://art_kit/materials/mat_concrete_dark.tres")
		plate.position = Vector3(spot.x, 0.08, spot.y)
		add_child(plate)
		_plates.append(plate)


## Lights the footing of slot `i` (-1: none), where the next building would go.
func show_slot(i: int) -> void:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow.albedo_color = Color(1.0, 0.7, 0.25, 0.4)
	for n in _plates.size():
		_plates[n].material_overlay = _glow if n == i else null
