class_name OwnedSite
extends Node3D
## A place on the lane graph that a side can own: a pad or a base. Gray-box placeholder.
## The OwnerMarker child is tinted with the owning side's color so ownership reads at a glance:
## glowing amber or crimson when owned, flat light gray when neutral (D-031).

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


func _update_marker() -> void:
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
		mat.emission_energy_multiplier = 1.5
	marker.material_override = mat
