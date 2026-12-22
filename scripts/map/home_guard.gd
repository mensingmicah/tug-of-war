class_name HomeGuard
extends PadBuilding
## A main base's own free infantry: a small production building with no body, so it can't be shot
## while the base stands. Its units form up in front of the base and answer Rally and Charge like
## any others. It trains faster for each pad its side is behind ("buildings.home_guard.*"), so a
## side that lost a clash still has something to come back with.

const KIND := &"home_guard"

var economy: Economy


func _ready() -> void:
	pass  # nothing to see and nothing to shoot


func tick(delta: float) -> Unit:
	if economy != null:
		train_rate = 1.0 + economy.pads_behind(side) * float(stats(KIND)["behind_rate_per_pad"])
	return super(delta)


func can_upgrade() -> bool:
	return false
