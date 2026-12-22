class_name HeroInteraction
extends Node
## What the hero's Interact button does where the hero stands (D-028, D-029):
## - On a neutral pad: press to start claiming; the claim runs while the hero stays on the pad.
## - On an owned empty pad: tap to cycle the build list, hold to build the highlighted building.
## - On a pad with an own building: hold to upgrade it.
## - Near the hero's own base: press to buy the Armory, which unlocks the Launcher.
##
## Gameplay is in press/release/tick so tests can drive it; when `player_controlled`, the input
## map drives them.

signal built(pad: Pad, building: PadBuilding)
signal claimed(pad: Pad)
signal upgraded(pad: Pad)
## The player asked for something they can't pay for; `why` is a short line to show.
signal denied(why: String)

@export var player_controlled := true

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
	var pad := pad_here()
	if pad != null:
		if pad.side == Side.NEUTRAL:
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
	if _claiming != null:
		if not is_instance_valid(_claiming) or pad != _claiming or _claiming.side != Side.NEUTRAL:
			if is_instance_valid(_claiming):
				_claiming.cancel_claim()
			_claiming = null
		elif _claiming.advance_claim(hero.side, delta):
			claimed.emit(_claiming)
			_claiming = null
	if _held and not _press_used:
		_held_time += delta
		if _held_time < float(Tuning.get_value("pads.build_hold_s")) or pad == null:
			return
		if pad.can_upgrade(hero.side):
			_press_used = true
			if pad.upgrade(hero.side, economy):
				upgraded.emit(pad)
			else:
				denied.emit("That upgrade costs $%d" % roundi(PadBuilding.upgrade_cost_of(pad.building.kind)))
		elif pad.can_build(hero.side):
			_press_used = true
			var b := pad.build(selected_kind(), hero.side, economy)
			if b != null:
				built.emit(pad, b)
			else:
				denied.emit("A %s costs $%d" % [PadBuilding.display_name(selected_kind()), roundi(PadBuilding.cost_of(selected_kind()))])


## One line telling the player what Interact does here, or empty.
func prompt() -> String:
	if hero == null or not hero.is_alive():
		return ""
	var pad := pad_here()
	if pad != null:
		if pad.side == Side.NEUTRAL:
			if _claiming == pad:
				return "Claiming... %d%%" % roundi(100.0 * pad.claim_progress / Pad.claim_time())
			return "F: claim pad"
		if pad.can_build(hero.side):
			var parts: Array[String] = []
			var opts := build_options()
			for i in opts.size():
				var entry := "%s $%d" % [PadBuilding.display_name(opts[i]), roundi(PadBuilding.cost_of(opts[i]))]
				parts.append("[%s]" % entry if i == selected % opts.size() else entry)
			return "Tap F: next   Hold F: build   " + "   ".join(parts)
		if pad.can_upgrade(hero.side):
			return "Hold F: upgrade to %s II $%d (more units, faster, guard turret)" % [
				PadBuilding.display_name(pad.building.kind), roundi(PadBuilding.upgrade_cost_of(pad.building.kind))]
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
