@tool
class_name ArtKitPiece
extends Node3D
## Visual-only helper for art kit scenes (no gameplay logic or colliders).
## Exposes the piece's fixed bounding box (facing -Z, resting on Y = 0) and swaps
## shared team-accent materials on accent meshes and optional building cap pillars.

const MAT_PLAYER := preload("res://art_kit/materials/mat_accent_player.tres")
const MAT_ENEMY := preload("res://art_kit/materials/mat_accent_enemy.tres")
const MAT_NEUTRAL := preload("res://art_kit/materials/mat_accent_neutral.tres")

## Fixed visual bounding box (width, height, depth) centered in X/Z and resting on Y = 0.
@export var bounding_box: Vector3 = Vector3.ONE

## Which side's emissive accent material is shown on accent meshes and active cap pillars.
@export_enum("neutral", "player", "enemy") var accent_side: String = "player":
	set(value):
		accent_side = value
		if is_node_ready():
			apply_visuals()

## MeshInstance3D nodes that carry the team emissive accent (e.g. visor bar, hull stripe).
@export var accent_paths: Array[NodePath] = []

## Optional parent node whose MeshInstance3D children are vertical cap pillars.
@export var cap_pillars_path: NodePath = NodePath("")

## How many cap pillars are lit (-1 lights all pillars; 0 lights none).
@export var active_cap_pillars: int = -1:
	set(value):
		active_cap_pillars = value
		if is_node_ready():
			apply_visuals()


func _ready() -> void:
	apply_visuals()


## Applies the selected side's shared accent material to accent meshes and cap pillars.
func apply_visuals() -> void:
	var side_mat := _material_for_side(accent_side)
	for path in accent_paths:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = side_mat

	if cap_pillars_path.is_empty():
		return
	var pillars_root := get_node_or_null(cap_pillars_path)
	if pillars_root == null:
		return
	var children := pillars_root.get_children()
	var lit_count := children.size() if active_cap_pillars < 0 else clampi(active_cap_pillars, 0, children.size())
	for i in children.size():
		var pillar := children[i] as MeshInstance3D
		if pillar != null:
			pillar.material_override = side_mat if i < lit_count else MAT_NEUTRAL


static func _material_for_side(side_name: String) -> Material:
	match side_name:
		"player":
			return MAT_PLAYER
		"enemy":
			return MAT_ENEMY
		_:
			return MAT_NEUTRAL
