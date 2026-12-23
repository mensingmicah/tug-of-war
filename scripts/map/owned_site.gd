class_name OwnedSite
extends Node3D
## A place on the lane graph that a side can own: a pad or a base. Gray-box placeholder.
## The OwnerMarker child is tinted with the owning side's color so ownership reads at a glance:
## glowing amber or crimson when owned, flat light gray when neutral (D-031). Optional
## PlayerEmblem and EnemyEmblem children (the Task Force Danbury chevron and the Called's Split
## Square, D-034) show only while that side owns the site.

signal side_changed(new_side: int)

## Owning side (Side.NEUTRAL, Side.PLAYER or Side.ENEMY).
@export_enum("Neutral", "Player", "Enemy") var side: int = Side.NEUTRAL:
	set(value):
		if value == side:
			return
		side = value
		_update_marker()
		side_changed.emit(side)

## The lane graph node this site sits on.
@export var node_id: StringName = &""


func _ready() -> void:
	_update_marker()


# --- The site's squad: every living unit its buildings trained ----------------------------------

var _order := Vector2.INF
var _ordered := false


## Buildings here that train units for the site's owner.
func trainers() -> Array[PadBuilding]:
	return []


func squad() -> Array[Unit]:
	var out: Array[Unit] = []
	for b in trainers():
		out.append_array(b.squad())
	return out


## Sends the squad to hold `point`, recruits after it. Returns how many set off.
func deploy_to(point: Vector2) -> int:
	_order = point
	_ordered = true
	var n := 0
	for b in trainers():
		n += b.deploy_to(point)
	return n


## Drops the order: recruits wait at their building again, or gather at the front.
func recall() -> void:
	_order = Vector2.INF
	_ordered = false
	for b in trainers():
		b.recall()


func gather_at(point: Vector2, advance: bool) -> void:
	if _ordered:
		return
	_order = point
	for b in trainers():
		b.gather_at(point, advance)


func is_ordered() -> bool:
	return _ordered


func is_deployed() -> bool:
	return _order != Vector2.INF


func deploy_point() -> Vector2:
	return _order


# A new building's recruits do what the rest of the squad was told.
func _join_squad(b: PadBuilding) -> void:
	if b.cap == 0 or not is_deployed():
		return
	if _ordered:
		b.deploy_to(_order)
	else:
		b.gather_at(_order, true)


func _update_marker() -> void:
	var player_emblem := get_node_or_null("PlayerEmblem") as Node3D
	if player_emblem != null:
		player_emblem.visible = side == Side.PLAYER
	var enemy_emblem := get_node_or_null("EnemyEmblem") as Node3D
	if enemy_emblem != null:
		enemy_emblem.visible = side == Side.ENEMY
	var marker := get_node_or_null("OwnerMarker") as MeshInstance3D
	if marker == null:
		return
	var mat := StandardMaterial3D.new()
	var c := Side.color_of(side)
	# Neutral gray is lightened so an empty pad's ring still stands out from gray concrete.
	mat.albedo_color = c.lightened(0.45) if side == Side.NEUTRAL else c
	if side != Side.NEUTRAL:
		mat.emission_enabled = true
		mat.emission = c
		# Crimson blooms toward pink under the vibe-pass glow, so it glows less than amber.
		mat.emission_energy_multiplier = 0.7 if side == Side.ENEMY else 1.5
	marker.material_override = mat
	# Visual only: bollard caps and a colored light spill share the marker's color.
	var caps := get_node_or_null("BollardCaps")
	if caps != null:
		for cap in caps.get_children():
			(cap as MeshInstance3D).material_override = mat
	var light := get_node_or_null("OwnerLight") as OmniLight3D
	if light != null:
		light.light_color = c if side != Side.NEUTRAL else Color(0.75, 0.82, 0.95)
		light.light_energy = 0.0 if side == Side.NEUTRAL else (2.2 if side == Side.ENEMY else 1.6)
