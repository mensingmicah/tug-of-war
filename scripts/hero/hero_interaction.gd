class_name HeroInteraction
extends Node
## What the hero's Interact button does where the hero stands (D-028, D-029):
## - On a neutral pad: the player starts claiming just by standing there (`auto_claim`), others press.
##   The claim runs while the hero stays on the pad.
## - On an owned pad with a free slot: tap to cycle the build list, hold to build the highlighted
##   building. Number keys build that entry of the list at once, on the nearest free slot.
## - At a cannon: press to fire your own in person, or to leave it; hold to take one with no crew.
## - At an empty tank: press to climb in, and press again anywhere to climb out.
## - On a pad with an own building: hold to upgrade it.
## - Near the hero's own base: press to buy the Armory, which unlocks the Launcher; number keys buy that
##   entry of the base's list (Base.offers).
##
## Gameplay is in press/release/tick so tests can drive it; when `player_controlled`, the input
## map drives them.

signal built(pad: Pad, building: PadBuilding)
signal claimed(pad: Pad)
signal upgraded(pad: Pad)
signal cannon_seized(cannon: Cannon)
signal base_upgraded(kind: StringName)
## The player asked for something they can't pay for; `why` is a short line to show.
signal denied(why: String)

@export var player_controlled := true

## Standing on a neutral pad is enough to claim it.
var auto_claim := false
var hero: Hero
var economy: Economy
var pads: Array[Pad] = []
var base: Base

## Index into build_options() of the highlighted building.
var selected := 0

var _claiming: Pad
var _held := false
var _held_time := 0.0
var _press_used := false


static func build_options() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in Tuning.get_value("pads.build_options"):
		out.append(StringName(k))
	return out


func selected_kind() -> StringName:
	var opts := build_options()
	return opts[selected % opts.size()]


## The pad the hero stands on, or null.
func pad_here() -> Pad:
	if hero == null:
		return null
	for p in pads:
		if is_instance_valid(p) and p.contains(hero.global_position):
			return p
	return null


## The cannon within reach, own or without a crew, or null.
func cannon_here() -> Cannon:
	if hero == null:
		return null
	for p in pads:
		if not is_instance_valid(p):
			continue
		for c in p.cannons():
			if (c.is_silent() or c.side == hero.side) \
					and LaneGraph.to_plane(c.global_position).distance_to(LaneGraph.to_plane(hero.global_position)) <= float(Cannon.cfg("reach")):
				return c
	return null


## The empty tank within reach, or null.
func tank_here() -> Tank:
	if hero == null or not hero.is_inside_tree():
		return null
	for t in hero.get_tree().get_nodes_in_group(Tank.GROUP):
		if t.is_free() and LaneGraph.to_plane(t.global_position).distance_to(LaneGraph.to_plane(hero.global_position)) <= float(Tank.cfg("reach")):
			return t
	return null


func at_base() -> bool:
	return base != null and hero != null and hero.is_alive() and base.in_reach(hero.global_position)


## The pad being claimed, or null.
func claiming() -> Pad:
	return _claiming


func press() -> void:
	_held = true
	_held_time = 0.0
	_press_used = false
	if hero == null or not hero.is_alive():
		_press_used = true
		return
	if hero.mounted != null:
		hero.dismount()
		_press_used = true
		return
	if hero.driving != null:
		hero.leave_tank()
		_press_used = true
		return
	var tank := tank_here()
	if tank != null:
		hero.board(tank)
		_press_used = true
		return
	var cannon := cannon_here()
	if cannon != null:
		if not cannon.is_silent():
			hero.mount(cannon)
			_press_used = true
		return
	var pad := pad_here()
	if pad != null:
		if pad.is_open_to(hero.side):
			_claiming = pad
			_press_used = true
		return
	if base != null and base.in_reach(hero.global_position) and not base.has_armory:
		_press_used = true
		if not base.buy_armory(economy):
			denied.emit("The Armory costs $%d" % roundi(Base.armory_cost()))


func release() -> void:
	if _held and not _press_used:
		var pad := pad_here()
		if pad != null and pad.can_build(hero.side):
			selected = (selected + 1) % build_options().size()
	_held = false


func tick(delta: float) -> void:
	if hero == null:
		return
	var pad := pad_here() if hero.is_alive() else null
	if auto_claim and _claiming == null and pad != null and pad.is_open_to(hero.side):
		_claiming = pad
	if _claiming != null:
		if not is_instance_valid(_claiming) or pad != _claiming or not _claiming.is_open_to(hero.side):
			if is_instance_valid(_claiming):
				_claiming.cancel_claim()
			_claiming = null
		elif _claiming.advance_claim(hero.side, delta):
			claimed.emit(_claiming)
			_claiming = null
	if _held and not _press_used:
		_held_time += delta
		var cannon := cannon_here()
		if cannon != null and hero.is_alive():
			if cannon.is_silent() and _held_time >= float(Cannon.cfg("take_s")):
				_press_used = true
				cannon.take(hero.side)
				cannon_seized.emit(cannon)
				hero.mount(cannon)
			return
		if _held_time < float(Tuning.get_value("pads.build_hold_s")) or pad == null:
			return
		var up := pad.upgradeable(hero.side, hero.global_position)
		if up != null:
			_press_used = true
			if pad.upgrade(hero.side, economy, hero.global_position):
				upgraded.emit(pad)
			else:
				denied.emit("That upgrade costs $%d" % roundi(PadBuilding.upgrade_cost_of(up.kind)))
		elif pad.can_build(hero.side):
			_press_used = true
			build_here(selected_kind())


## Builds `kind` on the pad under the hero. Returns the building, or null when it can't.
func build_here(kind: StringName) -> PadBuilding:
	var pad := pad_here() if hero != null and hero.is_alive() else null
	if pad == null or not pad.can_build(hero.side):
		return null
	var b := pad.build(kind, hero.side, economy, hero.global_position)
	if b == null:
		denied.emit("A %s costs $%d" % [PadBuilding.display_name(kind), roundi(PadBuilding.cost_of(kind))])
		return null
	b.muster()
	built.emit(pad, b)
	return b


## Buys `kind` from Base.offers() when standing at the base.
func buy_here(kind: StringName) -> bool:
	if not at_base():
		return false
	if not base.buy(kind, economy):
		denied.emit("%s costs $%d" % [Base.offer_stats(kind)["display_name"], roundi(Base.offer_stats(kind)["cost"])])
		return false
	if kind == Base.TANK:
		hero.board(Tank.of(hero.get_tree(), hero.side))
	base_upgraded.emit(kind)
	return true


## Entries of the menu that applies where the hero stands: buildings on an own pad with room, upgrades
## at the base, or nothing.
func menu() -> Array[StringName]:
	var none: Array[StringName] = []
	if hero == null or hero.mounted != null:
		return none
	if can_build_here():
		return build_options()
	return base.offers() if at_base() else none


## Picks a menu entry.
func pick(kind: StringName) -> void:
	if can_build_here():
		build_here(kind)
	else:
		buy_here(kind)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not player_controlled or key == null or not key.pressed or key.echo:
		return
	var i := key.physical_keycode - KEY_1
	var list := menu()
	if i >= 0 and i < list.size():
		pick(list[i])
		get_viewport().set_input_as_handled()


## True while the hero stands on an own pad with room for a building.
func can_build_here() -> bool:
	var pad := pad_here() if hero != null and hero.is_alive() else null
	return pad != null and pad.can_build(hero.side)


## One line telling the player what Interact does here, or empty.
func prompt() -> String:
	if hero == null or not hero.is_alive():
		return ""
	if hero.mounted != null:
		return "Click: fire the cannon   F: leave it"
	if hero.driving != null:
		return "Click: fire   Space: ram   F: get out"
	if tank_here() != null:
		return "F: get in the tank"
	var cannon := cannon_here()
	if cannon != null:
		return "Hold F: take this cannon" if cannon.is_silent() else "F: fire this cannon yourself"
	var pad := pad_here()
	if pad != null:
		if pad.is_open_to(hero.side):
			if _claiming == pad:
				return "Claiming... %d%%" % roundi(100.0 * pad.claim_progress / Pad.claim_time())
			return "F: claim pad"
		if pad.can_build(hero.side):
			var parts: Array[String] = []
			var opts := build_options()
			for i in opts.size():
				var entry := "%s $%d" % [PadBuilding.display_name(opts[i]), roundi(PadBuilding.cost_of(opts[i]))]
				parts.append("%d: %s" % [i + 1, entry])
			if pad.can_upgrade(hero.side):
				parts.append("Hold F: upgrade the nearest")
			return "BUILD   " + "   ".join(parts)
		var up := pad.upgradeable(hero.side, hero.global_position)
		if up != null:
			return "Hold F: upgrade to %s II $%d (stronger, with a guard turret)" % [
				PadBuilding.display_name(up.kind), roundi(PadBuilding.upgrade_cost_of(up.kind))]
		return ""
	if base != null and base.in_reach(hero.global_position) and not base.has_armory:
		return "F: buy Armory (Launcher) $%d" % roundi(Base.armory_cost())
	return ""


func _physics_process(delta: float) -> void:
	if player_controlled:
		if Input.is_action_just_pressed(&"interact"):
			press()
		if Input.is_action_just_released(&"interact"):
			release()
	tick(delta)
