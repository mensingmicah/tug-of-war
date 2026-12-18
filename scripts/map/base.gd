class_name Base
extends OwnedSite
## A side's main base (CONTEXT.md). Holds the side's Armory unlock (D-029) and its light defensive
## turrets, placed toward the map center. Base health arrives in a later issue.

signal armory_unlocked

const TURRET_SCRIPT := preload("res://scripts/map/turret.gd")

## True once this side has bought the Armory.
var has_armory := false


func _ready() -> void:
	super()
	_place_turrets()


static func armory_cost() -> float:
	return float(Tuning.get_value("armory.cost"))


## True when `point` is close enough to use the base (buy the Armory).
func in_reach(point: Vector3) -> bool:
	var r: float = Tuning.get_value("armory.interact_radius")
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= r


## Buys the Armory for this base's side from `economy`. Returns false if already bought or
## unaffordable (nothing is spent then).
func buy_armory(economy: Economy) -> bool:
	if has_armory or side == Side.NEUTRAL:
		return false
	if not economy.try_spend(side, armory_cost()):
		return false
	has_armory = true
	armory_unlocked.emit()
	return true


func turrets() -> Array[Turret]:
	var out: Array[Turret] = []
	for c in get_children():
		if c is Turret and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _place_turrets() -> void:
	if side == Side.NEUTRAL:
		return
	# Forward is toward the map center (the origin); a base at the center faces -Z.
	var flat := Vector2(-position.x, -position.z)
	var fwd := flat.normalized() if flat.length() > 0.001 else Vector2(0, -1)
	var right := Vector2(-fwd.y, fwd.x)
	var count := int(Tuning.get_value("turrets.per_base"))
	var forward: float = Tuning.get_value("turrets.forward_offset")
	var spread: float = Tuning.get_value("turrets.side_offset")
	for i in count:
		var lateral := 0.0 if count == 1 else lerpf(-spread, spread, float(i) / (count - 1))
		var p := fwd * forward + right * lateral
		var t: Turret = TURRET_SCRIPT.new()
		t.name = "Turret%d" % (i + 1)
		t.side = side
		t.position = Vector3(p.x, 0.0, p.y)
		add_child(t)
