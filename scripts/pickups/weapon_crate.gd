class_name WeaponCrate
extends Node3D
## A special weapon coming down by parachute. Its ring and light show where it will land, so there
## is time to go for it. Once down, the first of `takers` to touch it gets the weapon; nobody does
## for long enough and it is gone. Numbers in tuning ("weapon_drops.*").

const GROUP := &"weapon_crates"
const VISUAL := preload("res://art_kit/props/weapon_crate_visual.tscn")

signal landed
signal taken(by: Hero)
signal expired

var weapon: StringName
## Heroes that can pick it up.
var takers: Array[Hero] = []

var _fall_left := 0.0
var _life_left := 0.0
var _visual: Node3D


static func cfg(key: String) -> float:
	return float(Tuning.get_value("weapon_drops.%s" % key))


func _ready() -> void:
	add_to_group(GROUP)
	_fall_left = cfg("fall_s")
	_life_left = cfg("stay_s")
	_visual = VISUAL.instantiate()
	_visual.name = "Visual"
	add_child(_visual)
	(_visual.get_node("Name") as Label3D).text = WeaponLoadout.display_name(weapon).to_upper()
	_place_box()


func has_landed() -> bool:
	return _fall_left <= 0.0


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if not has_landed():
		_fall_left -= delta
		_place_box()
		if has_landed():
			(_visual.get_node("Box/Chute") as Node3D).visible = false
			landed.emit()
		return
	for hero in takers:
		if is_instance_valid(hero) and hero.is_alive() and _reaches(hero):
			hero.loadout.take_special(weapon)
			taken.emit(hero)
			queue_free()
			return
	_life_left -= delta
	# Blinks before it goes.
	_visual.visible = _life_left > cfg("blink_s") or fmod(_life_left, 0.4) > 0.15
	if _life_left <= 0.0:
		expired.emit()
		queue_free()


func _reaches(hero: Hero) -> bool:
	return Vector2(hero.global_position.x - global_position.x, hero.global_position.z - global_position.z).length() \
		<= cfg("grab_radius") + hero.radius


func _place_box() -> void:
	var up := clampf(_fall_left / cfg("fall_s"), 0.0, 1.0)
	(_visual.get_node("Box") as Node3D).position.y = up * cfg("fall_height")
