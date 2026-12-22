class_name Pad
extends OwnedSite
## A capturable pad (CONTEXT.md, D-025, D-028). The hero claims a neutral pad by staying on it
## for the claim time, then builds one building on it. Destroying the building resets the pad to
## neutral; setting the pad to neutral any other way destroys its building too.

signal claim_progress_changed(progress: float)
signal building_changed(building: PadBuilding)

## The building on this pad, or null.
var building: PadBuilding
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


## Hero standing radius, on the ground plane.
static func radius() -> float:
	return float(Tuning.get_value("pads.radius"))


static func claim_time() -> float:
	return float(Tuning.get_value("pads.claim_s"))


## True when `point` is on the pad (ground-plane distance within the pad radius).
func contains(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= radius()


## Advances a claim by `claimer_side` by `delta` seconds. Only a neutral pad can be claimed. When
## the claim time is reached, the pad flips to the claimer and true is returned.
func advance_claim(claimer_side: int, delta: float) -> bool:
	if side != Side.NEUTRAL:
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


## True when `builder_side` owns this pad and it has no building yet.
func can_build(builder_side: int) -> bool:
	return side == builder_side and side != Side.NEUTRAL and building == null


## Builds `kind` for `builder_side`, paying from `economy`. Returns the building, or null if the
## pad isn't theirs, already has a building, or they can't afford it (nothing is spent then).
func build(kind: StringName, builder_side: int, economy: Economy) -> PadBuilding:
	if not can_build(builder_side):
		return null
	if not economy.try_spend(builder_side, PadBuilding.cost_of(kind)):
		return null
	var b := PadBuilding.new()
	b.name = "Building"
	b.setup(kind, builder_side)
	b.back_dir = base_dir(builder_side)
	b.units_parent = units_parent
	b.destroyed.connect(_on_building_destroyed.bind(b))
	add_child(b)
	building = b
	_paid_from = economy
	building_changed.emit(building)
	return b


## True when `for_side` owns a building here that can still be upgraded.
func can_upgrade(for_side: int) -> bool:
	return side == for_side and building != null and building.can_upgrade()


## Upgrades the building here, paying from `economy`. Returns false (and spends nothing) if there
## is nothing to upgrade or they can't afford it.
func upgrade(for_side: int, economy: Economy) -> bool:
	if not can_upgrade(for_side) or not economy.try_spend(for_side, PadBuilding.upgrade_cost_of(building.kind)):
		return false
	building.upgrade()
	return true


func _on_building_destroyed(b: PadBuilding) -> void:
	if building != b:
		return
	building = null
	if _paid_from != null and is_instance_valid(_paid_from):
		# Part of the price back, so a lost pad can be rebuilt somewhere.
		_paid_from.add(b.side, PadBuilding.cost_of(b.kind) * float(Tuning.get_value("economy.loss_refund")))
	building_changed.emit(null)
	side = Side.NEUTRAL


func _on_side_changed(new_side: int) -> void:
	cancel_claim()
	# A pad that changes hands loses whatever stood on it (D-025).
	if building != null and building.side != new_side:
		var old := building
		building = null
		old.queue_free()
		building_changed.emit(null)
