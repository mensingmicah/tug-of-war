class_name Economy
extends Node
## Both sides' money (D-020, D-025). Income each second is a small base trickle plus a fixed
## amount per owned pad (a pad may pay more, Pad.income_mult); a hero also
## earns a bounty for what it kills itself (Hero.credit_hit). A side that owns
## fewer pads than the other gets a little extra per missing pad, so a lost clash isn't the match. Money is only spent on deliberate actions (pad
## buildings and the Armory for now) through try_spend, which refuses what a side can't afford.
##
## Pads past "full_pay_pads" pay only "extra_pad_pay" of their income, so running away with the map
## stops paying off.
##
## Pure logic driven by tick(delta) so tests can step it; _process calls tick in the game.

signal money_changed(side: int, money: float)

## Pads whose owners earn income. Set by whoever builds the match (main.gd, tests).
var pads: Array[Pad] = []

## Multiplies a side's whole income (difficulty). Missing: 1.
var income_mult := {}

## Extra money per second by side, from main base upgrades.
var bonus_per_s := {}

var _money := {}


func _init() -> void:
	var start: float = Tuning.get_value("economy.start_money")
	_money = {Side.PLAYER: start, Side.ENEMY: start}


func _process(delta: float) -> void:
	tick(delta)


func money(side: int) -> float:
	return _money.get(side, 0.0)


## Money per second `side` earns right now: base trickle, each pad it owns, its Supply Posts and its
## main base upgrade.
func income_per_s(side: int) -> float:
	if not _money.has(side):
		return 0.0
	var owned := 0.0
	var extra: float = bonus_per_s.get(side, 0.0)
	for p in pads:
		if p.side == side:
			owned += p.income_mult
			extra += p.building_income()
	var full := float(Tuning.get_value("economy.full_pay_pads"))
	owned = minf(owned, full) + maxf(owned - full, 0.0) * float(Tuning.get_value("economy.extra_pad_pay"))
	return float(income_mult.get(side, 1.0)) * (float(Tuning.get_value("economy.base_trickle_per_s")) + extra \
		+ owned * float(Tuning.get_value("economy.pad_income_per_s")) \
		+ pads_behind(side) * float(Tuning.get_value("economy.comeback_per_pad_s")))


func pads_owned(side: int) -> int:
	return pads.filter(func(p: Pad) -> bool: return p.side == side).size()


## How many fewer pads `side` owns than the other side; 0 when level or ahead.
func pads_behind(side: int) -> int:
	var gap := 0
	for p in pads:
		if p.side == Side.NEUTRAL:
			continue
		gap += -1 if p.side == side else 1
	return maxi(gap, 0)


func tick(delta: float) -> void:
	for side in _money:
		var gain := income_per_s(side) * delta
		if gain > 0.0:
			_money[side] += gain
			money_changed.emit(side, _money[side])


## Pays `amount` to `side`.
func add(side: int, amount: float) -> void:
	if _money.has(side):
		_money[side] += amount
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
