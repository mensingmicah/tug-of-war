class_name WeaponLoadout
extends RefCounted
## The hero's weapons (D-029): which are unlocked, which is in hand, the equip delay after a swap,
## the time until the current weapon can fire again, and a carried special weapon's ammo. Pure logic, advanced with tick(delta),
## so tests can drive it without a scene. Weapon stats come from tuning ("weapons.<name>.*").

const RIFLE := &"rifle"
const LAUNCHER := &"launcher"

signal swap_started(to_weapon: StringName)
signal weapon_changed(weapon: StringName)

## Unlocked weapons in swap order. The hero starts with only the rifle; buying the main-base
## Armory unlocks the Launcher (D-029).
var unlocked: Array[StringName] = [RIFLE]

## The special weapon being carried, found on the map, and its rounds left. Empty when there is none.
## One at a time; it is lost on death or when the last round is fired.
var special: StringName = &""
var ammo := 0

var _current: StringName = RIFLE
# What goes back in hand when the special runs out.
var _before_special: StringName = RIFLE
var _swap_target: StringName = &""
var _swap_remaining := 0.0
var _fire_cooldown := 0.0


## The weapon in hand. During a swap this is still the old weapon, which cannot fire.
func current() -> StringName:
	return _current


func is_swapping() -> bool:
	return _swap_target != &""


## Seconds left on the equip delay; 0 when not swapping.
func swap_remaining() -> float:
	return _swap_remaining


## The weapon being equipped, or empty when not swapping.
func swap_target() -> StringName:
	return _swap_target


## Starts equipping the next unlocked weapon. Returns false (and does nothing) when there is no
## other weapon or a swap is already under way.
func request_swap() -> bool:
	if is_swapping() or unlocked.size() < 2:
		return false
	var i := unlocked.find(_current)
	_swap_target = unlocked[(i + 1) % unlocked.size()]
	_swap_remaining = float(Tuning.get_value("hero.weapon_swap_s"))
	swap_started.emit(_swap_target)
	return true


## Adds `weapon` to the swap order. Returns false if it was already unlocked.
func unlock(weapon: StringName) -> bool:
	if unlocked.has(weapon):
		return false
	unlocked.append(weapon)
	return true


func is_unlocked(weapon: StringName) -> bool:
	return unlocked.has(weapon)


## True when the weapon in hand is ready to fire now.
func can_fire() -> bool:
	return not is_swapping() and _fire_cooldown <= 0.0


## Fires if ready: starts the weapon's fire interval and returns true. Otherwise returns false.
func try_fire() -> bool:
	if not can_fire():
		return false
	_fire_cooldown = float(stats(_current)["fire_interval_s"])
	if _current == special:
		ammo -= 1
		if ammo <= 0:
			drop_special()
	return true


## Picks up a special weapon and puts it straight in hand. Another of the one being carried adds
## its rounds; a different one replaces it.
func take_special(weapon: StringName) -> void:
	if _current != special:
		_before_special = _current
	if special != weapon:
		unlocked.erase(special)
		unlocked.append(weapon)
		special = weapon
		ammo = 0
	ammo += int(stats(weapon)["ammo"])
	_equip(weapon)


## Loses the special weapon, if any.
func drop_special() -> void:
	if special == &"":
		return
	var gone := special
	special = &""
	ammo = 0
	unlocked.erase(gone)
	if _current == gone or _swap_target == gone:
		_equip(_before_special)


# In hand at once, with no equip delay; ends any swap.
func _equip(weapon: StringName) -> void:
	_current = weapon
	_swap_target = &""
	_swap_remaining = 0.0
	_fire_cooldown = 0.0
	weapon_changed.emit(_current)


## The weapon in hand for the HUD, with its rounds when they run out: "Scattergun 12".
func label() -> String:
	return "%s %d" % [display_name(_current), ammo] if _current == special else display_name(_current)


static func display_name(weapon: StringName) -> String:
	return stats(weapon).get("display_name", String(weapon).capitalize())


func tick(delta: float) -> void:
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	if is_swapping():
		_swap_remaining -= delta
		if _swap_remaining <= 0.0:
			_equip(_swap_target)


## Tuning stats for a weapon: damage_type, damage, fire_interval_s, projectile_speed, range,
## splash_radius, hit_radius. Optional: pellets, spread_deg, homing_deg_per_s with seek_radius,
## sound, kick; and for a special weapon: ammo, display_name, about.
static func stats(weapon: StringName) -> Dictionary:
	return Tuning.get_value("weapons.%s" % weapon)
