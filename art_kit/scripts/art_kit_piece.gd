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

## Meshes or groups shown only on one side (faction details such as chevrons, helmet bands
## and Twin Bars, D-034). Hidden for every other side.
@export var player_only_paths: Array[NodePath] = []
@export var enemy_only_paths: Array[NodePath] = []

## Meshes re-skinned with `enemy_body_material` on the enemy side (Linekeeper charcoal).
@export var enemy_body_paths: Array[NodePath] = []
@export var enemy_body_material: Material

## Lights tinted with the side's accent color (floodlights, beacons). Neutral turns them off.
@export var accent_light_paths: Array[NodePath] = []

## Optional pivot that turns on its own toward an aim point (armor and turret heads).
@export var turret_path: NodePath = NodePath("")

## How many cap pillars are lit (-1 lights all pillars; 0 lights none).
@export var active_cap_pillars: int = -1:
	set(value):
		active_cap_pillars = value
		if is_node_ready():
			apply_visuals()


const FLASH_S := 0.07
## Minimum seconds between flashes, so steady fire reads as blinks instead of a solid white box.
const FLASH_GAP_S := 0.25
static var _flash_mat: StandardMaterial3D

var _flash_left := 0.0
var _flash_ready_at := 0.0


func _ready() -> void:
	apply_visuals()


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		set_process(false)
		return
	_flash_left -= delta
	if _flash_left <= 0.0:
		_set_overlay(null)


## The accent name ("neutral", "player", "enemy") for a side number in Side's order.
static func accent_name(side: int) -> String:
	return ["neutral", "player", "enemy"][clampi(side, 0, 2)]


## Brief white hit flash over every mesh of the piece.
func flash() -> void:
	if not is_inside_tree():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _flash_ready_at:
		return
	_flash_ready_at = now + FLASH_GAP_S
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 1, 1, 0.55)
	_flash_left = FLASH_S
	_set_overlay(_flash_mat)
	set_process(true)


## The piece's gun just fired. Pieces whose gun recoils override this.
func fire() -> void:
	pass


## Turns the turret pivot to face `world_point` on the ground plane; null re-centers it.
func aim_turret(world_point: Variant) -> void:
	var pivot := get_node_or_null(turret_path) as Node3D
	if pivot == null:
		return
	if world_point == null:
		pivot.rotation.y = 0.0
		return
	var p: Vector3 = world_point
	var flat := Vector3(p.x, pivot.global_position.y, p.z) - pivot.global_position
	if flat.length() > 0.05:
		pivot.global_basis = Basis.looking_at(flat.normalized(), Vector3.UP).scaled(pivot.global_basis.get_scale())


func _set_overlay(mat: Material) -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = mat


## Applies the selected side's shared accent material to accent meshes and cap pillars.
func apply_visuals() -> void:
	var side_mat := _material_for_side(accent_side)
	for path in player_only_paths:
		var n := get_node_or_null(path) as Node3D
		if n != null:
			n.visible = accent_side == "player"
	for path in enemy_only_paths:
		var n := get_node_or_null(path) as Node3D
		if n != null:
			n.visible = accent_side == "enemy"
	for path in enemy_body_paths:
		var body := get_node_or_null(path) as MeshInstance3D
		if body != null and enemy_body_material != null:
			body.material_override = enemy_body_material if accent_side == "enemy" else null
	for path in accent_paths:
		var mesh := get_node_or_null(path) as MeshInstance3D
		if mesh != null:
			mesh.material_override = side_mat
	for path in accent_light_paths:
		var light := get_node_or_null(path) as Light3D
		if light != null:
			light.visible = accent_side != "neutral"
			var base_mat := side_mat as StandardMaterial3D
			if base_mat != null:
				light.light_color = base_mat.emission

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
