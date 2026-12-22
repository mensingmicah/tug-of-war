class_name Base
extends OwnedSite
## A side's main base (CONTEXT.md). Holds the side's Armory unlock (D-029) and its light defensive
## turrets, placed toward the map center. An owned base has health ("bases.*") and a health bar
## (D-031) and can be shot by the other side; at zero it emits `destroyed` and stays standing
## (MatchFlow ends the match). Its Home Guard trains a few free infantry in front of it.

signal armory_unlocked
signal destroyed
signal health_changed(health: float)

const TURRET_SCRIPT := preload("res://scripts/map/turret.gd")
## Art kit main base per side (D-034): Task Force Danbury's command post, or the Called's stepped
## sanctuary under the Plumb Needle. Neutral bases use the command post in gray.
const VISUALS := {
	Side.PLAYER: preload("res://art_kit/buildings/base_player_visual.tscn"),
	Side.ENEMY: preload("res://art_kit/buildings/base_enemy_visual.tscn"),
}

## True once this side has bought the Armory.
var has_armory := false

var unit_class: StringName = &"armored"
var radius := 4.5
var max_health := 3000.0
var health := 3000.0

## Free infantry trained at the base itself; null for a neutral base.
var guard: HomeGuard

var _bar: HealthBar3D


func _ready() -> void:
	super()
	_build_visual()
	_place_turrets()
	if side == Side.NEUTRAL:
		return
	unit_class = StringName(Tuning.get_value("bases.unit_class"))
	radius = Tuning.get_value("bases.radius")
	max_health = Tuning.get_value("bases.health")
	health = max_health
	add_to_group(Damage.GROUP)
	_bar = HealthBar3D.create(9.0, Side.color_of(side))
	_bar.name = "HealthBar"
	_bar.position.y = 7.2
	add_child(_bar)
	guard = HomeGuard.new()
	guard.name = "HomeGuard"
	guard.setup(HomeGuard.KIND, side)
	# The guard forms up in front, toward the map center, past the turrets' line of fire.
	guard.back_dir = Vector3(-position.x, 0.0, -position.z).normalized()
	add_child(guard)


func is_alive() -> bool:
	return health > 0.0


func take_damage(amount: float, damage_type: StringName) -> void:
	if not is_alive():
		return
	health = maxf(0.0, health - amount * Damage.multiplier(damage_type, unit_class))
	health_changed.emit(health)
	_bar.set_fraction(health / max_health)
	if health <= 0.0:
		Vfx.building_collapse(self, global_position)
		Sfx.play("collapse", global_position)
		destroyed.emit()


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


func _build_visual() -> void:
	var visual: ArtKitPiece = VISUALS.get(side, VISUALS[Side.PLAYER]).instantiate()
	visual.name = "Visual"
	visual.accent_side = ArtKitPiece.accent_name(side)
	add_child(visual)
	# Front (-Z) toward the map center (the origin).
	var flat := Vector3(-position.x, 0.0, -position.z)
	if flat.length() > 0.001:
		visual.basis = Basis.looking_at(flat.normalized(), Vector3.UP)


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
