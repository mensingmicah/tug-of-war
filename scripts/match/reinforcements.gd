class_name Reinforcements
extends Node
## Troops for money, on top of the free ones: this is what saving up is for. Every purchase adds a
## squad of riflemen or a vehicle, and they stream out of the buildings that train that kind, one
## from each at a time, so more buildings turn an army out faster. A side that spends little by
## little gets a trickle; one that saves gets an army. Numbers in tuning ("reinforcements.*").
##
## One per side. The player's listens for G (riflemen) and T (vehicles); holding the key or the button
## keeps buying. They join the squad of the building they come from, or all come from the selected squad.

signal bought(kind: StringName, count: int)
signal denied(why: String)
## A purchase, or several in a row, has grown into a real army (`army_count` troops).
signal army_raised(count: int)

const KEYS := {KEY_G: Unit.INFANTRY, KEY_T: Unit.VEHICLE}

var side: int = Side.PLAYER
var economy: Economy
var map: GameMap
## The player's squads. Null for a commander that gives its own orders.
var orders: SquadOrders

var _queue := {Unit.INFANTRY: 0, Unit.VEHICLE: 0}
var _wave_left := 0.0
## Troops in the present run of purchases, and whether it was announced. Resets once all are out.
var _run := 0
var _announced := false
## What is being held down, and the time to its next purchase.
var _held: StringName = &""
var _held_left := 0.0


static func cfg(key: String) -> Variant:
	return Tuning.get_value("reinforcements.%s" % key)


static func cost_of(kind: StringName) -> float:
	return float(cfg("%s.cost" % kind))


static func count_of(kind: StringName) -> int:
	return int(cfg("%s.count" % kind))


## Paid for and still to come.
func queued() -> int:
	return _queue[Unit.INFANTRY] + _queue[Unit.VEHICLE]


## Why `kind` can't be bought now, or empty when it can.
func problem(kind: StringName) -> String:
	if trainers(kind).is_empty():
		return "Build a Motor Pool to buy tanks" if kind == Unit.VEHICLE else "No building to train riflemen"
	if Unit.count_of(side) + queued() + count_of(kind) > int(cfg("army_max")):
		return "Your army is as big as it gets: send it"
	if not economy.can_afford(side, cost_of(kind)):
		return "Not enough money"
	return ""


func buy(kind: StringName) -> bool:
	var why := problem(kind)
	if why != "" or not economy.try_spend(side, cost_of(kind)):
		denied.emit(why)
		return false
	var n := count_of(kind)
	_queue[kind] += n
	_run += n
	bought.emit(kind, n)
	if not _announced and _run >= int(cfg("army_count")):
		_announced = true
		army_raised.emit(_run)
	return true


## Starts buying `kind` over and over until release().
func hold(kind: StringName) -> void:
	_held = kind if buy(kind) else &""
	_held_left = float(cfg("hold_first_s"))


func release() -> void:
	_held = &""


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _held != &"":
		_held_left -= delta
		if _held_left <= 0.0:
			_held_left = float(cfg("hold_repeat_s"))
			if problem(_held) != "" or not buy(_held):
				release()
	_wave_left = maxf(_wave_left - delta, 0.0)
	if queued() == 0:
		_run = 0
		_announced = false
		return
	if _wave_left > 0.0:
		return
	_wave_left = float(cfg("gap_s"))
	for kind in _queue:
		if _queue[kind] == 0:
			continue
		var from := trainers(kind)
		if from.is_empty():
			# Nowhere left for them to come from: the money goes back.
			economy.add(side, cost_of(kind) * _queue[kind] / count_of(kind))
			_queue[kind] = 0
		for b in from:
			if _queue[kind] > 0:
				_queue[kind] -= 1
				b.call_up()


## The buildings `kind` comes from: the selected squad's when it trains any, else all of them.
func trainers(kind: StringName) -> Array[PadBuilding]:
	var all: Array[PadBuilding] = []
	var picked: Array[PadBuilding] = []
	for site in map.sites.values():
		if site.side != side:
			continue
		for b in site.trainers():
			if b.unit_kind == kind and b.is_alive() and not b.is_queued_for_deletion():
				all.append(b)
				if orders != null and orders.selected == site:
					picked.append(b)
	return all if picked.is_empty() else picked


## The button's text.
static func label(kind: StringName) -> String:
	if kind == Unit.VEHICLE:
		return "T  +%d TANK\n$%d" % [count_of(kind), roundi(cost_of(kind))]
	return "G  +%d RIFLES\n$%d" % [count_of(kind), roundi(cost_of(kind))]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if orders == null or key == null or key.echo or not KEYS.has(key.physical_keycode):
		return
	if key.pressed:
		hold(KEYS[key.physical_keycode])
	elif _held == KEYS[key.physical_keycode]:
		release()
	get_viewport().set_input_as_handled()
