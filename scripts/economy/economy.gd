class_name Economy
extends Node
## Both sides' money (D-020, D-025). Income each second is a small base trickle plus a fixed
## amount per owned pad; kills pay nothing. Money is only spent on deliberate actions (pad
## buildings and the Armory for now) through try_spend, which refuses what a side can't afford.
##
## Pure logic driven by tick(delta) so tests can step it; _process calls tick in the game.

signal money_changed(side: int, money: float)

## Pads whose owners earn income. Set by whoever builds the match (main.gd, tests).
var pads: Array[Pad] = []

var _money := {}


func _init() -> void:
	var start: float = Tuning.get_value("economy.start_money")
	_money = {Side.PLAYER: start, Side.ENEMY: start}


func _process(delta: float) -> void:
	tick(delta)


func money(side: int) -> float:
	return _money.get(side, 0.0)


## Money per second `side` earns right now: base trickle plus income from each pad it owns.
func income_per_s(side: int) -> float:
	if not _money.has(side):
		return 0.0
	var owned := pads.filter(func(p: Pad) -> bool: return p.side == side).size()
	return float(Tuning.get_value("economy.base_trickle_per_s")) \
		+ owned * float(Tuning.get_value("economy.pad_income_per_s"))


func tick(delta: float) -> void:
	for side in _money:
		var gain := income_per_s(side) * delta
		if gain > 0.0:
			_money[side] += gain
			money_changed.emit(side, _money[side])


func can_afford(side: int, amount: float) -> bool:
	return _money.has(side) and _money[side] >= amount


## Takes `amount` from `side` and returns true, or returns false and takes nothing.
func try_spend(side: int, amount: float) -> bool:
	if not can_afford(side, amount):
		return false
	_money[side] -= amount
	money_changed.emit(side, _money[side])
	return true
