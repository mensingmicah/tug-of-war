class_name WeaponDrops
extends Node
## Drops special weapons (WeaponCrate) on contested ground through the match: about as far from one
## base as from the other, off the pads and clear of terrain, and never twice running in one place.
## Every weapon comes up once before any repeats. It also announces them. To cut the feature, remove
## this node from main.gd. Numbers in tuning ("weapon_drops.*").

signal dropped(crate: WeaponCrate)

const TRIES := 400

var map: GameMap
var takers: Array[Hero] = []
## Where announcements go. Optional.
var alerts: AlertFeed
var rng := RandomNumberGenerator.new()

var _next := 0.0
var _bag: Array[StringName] = []
var _last_spot := Vector2.INF


func _ready() -> void:
	_next = WeaponCrate.cfg("first_s")


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = WeaponCrate.cfg("interval_s")
	if crates().size() < int(WeaponCrate.cfg("max_on_map")):
		drop()


func crates() -> Array[Node]:
	return get_children().filter(func(c: Node) -> bool: return c is WeaponCrate and not c.is_queued_for_deletion())


## Sends one down now. Returns it, or null when no spot fits.
func drop() -> WeaponCrate:
	var spot: Variant = pick_spot()
	if spot == null:
		return null
	_last_spot = spot
	var crate := WeaponCrate.new()
	crate.weapon = _draw_weapon()
	crate.takers = takers
	crate.position = Vector3(spot.x, 0.0, spot.y)
	crate.taken.connect(_on_taken.bind(crate.weapon))
	add_child(crate)
	Sfx.play("weapon_drop")
	if alerts != null:
		alerts.say("%s dropping %s" % [WeaponLoadout.display_name(crate.weapon), where(spot)], Color.WHITE)
	dropped.emit(crate)
	return crate


## A random fair place on the ground plane (x, z), or null.
func pick_spot() -> Variant:
	var bases := map.bases()
	if bases.size() < 2:
		return null
	var a := _flat(bases[0])
	var b := _flat(bases[1])
	var half := map.size * 0.5 - Vector2.ONE * WeaponCrate.cfg("edge_margin")
	for i in TRIES:
		var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
		if absf(p.distance_to(a) - p.distance_to(b)) > WeaponCrate.cfg("fair_within"):
			continue
		if _last_spot != Vector2.INF and p.distance_to(_last_spot) < WeaponCrate.cfg("apart"):
			continue
		if map.pads().any(func(pad: Pad) -> bool: return _flat(pad).distance_to(p) < maxf(WeaponCrate.cfg("pad_clearance"), pad.reach() + 1.0)):
			continue
		if map.terrain != null and (map.terrain.distance(p) < WeaponCrate.cfg("terrain_clearance") \
				or map.terrain.find_route(a, p).is_empty()):
			continue
		return p
	return null


## "in the west", "in the middle" or "in the east".
func where(p: Vector2) -> String:
	if absf(p.x) < map.size.x / 6.0:
		return "in the middle"
	return "in the west" if p.x < 0.0 else "in the east"


func _draw_weapon() -> StringName:
	if _bag.is_empty():
		for w in Tuning.get_value("weapon_drops.weapons"):
			_bag.append(StringName(w))
	return _bag.pop_at(rng.randi_range(0, _bag.size() - 1))


func _on_taken(by: Hero, weapon: StringName) -> void:
	Sfx.play("weapon_pickup", by.global_position)
	if alerts == null:
		return
	if by.side != Side.PLAYER:
		Sfx.play("alert")
		alerts.say("The Proctor took the %s" % WeaponLoadout.display_name(weapon), AlertFeed.BAD)
	else:
		alerts.say("%s: %s" % [WeaponLoadout.display_name(weapon), WeaponLoadout.stats(weapon)["about"]], AlertFeed.GOOD)


static func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)
