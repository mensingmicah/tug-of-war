extends GutTest
## Map scene and tactical camera (issue #8).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var map: GameMap


func before_each() -> void:
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)


func test_map_places_a_site_on_every_pad_and_base_node() -> void:
	assert_eq(map.pads().size(), 7)
	assert_eq(map.bases().size(), 2)
	for id in map.sites:
		var site: OwnedSite = map.sites[id]
		assert_eq(site.node_id, id)
		assert_eq(site.side, map.graph.side_of(id), "%s starts with the side in map data" % id)
		assert_eq(LaneGraph.to_plane(site.position), map.graph.position_of(id), "%s sits on its graph node" % id)


func test_site_side_change_recolors_marker_and_signals() -> void:
	var pad: Pad = map.sites[&"pad_mid"]
	watch_signals(pad)
	pad.side = Side.PLAYER
	assert_signal_emitted_with_parameters(pad, "side_changed", [Side.PLAYER])
	var marker := pad.get_node("OwnerMarker") as MeshInstance3D
	assert_eq((marker.material_override as StandardMaterial3D).albedo_color, Side.color_of(Side.PLAYER))


func test_camera_is_fixed_high_angle_and_follows_target() -> void:
	var cam := TacticalCamera.new()
	var target := Node3D.new()
	add_child_autofree(target)
	add_child_autofree(cam)
	cam.target_path = cam.get_path_to(target)
	var pitch: float = Tuning.get_value("camera.pitch_deg")
	assert_almost_eq(rad_to_deg(-cam.rotation.x), pitch, 0.01)
	assert_eq(cam.rotation.y, 0.0, "no yaw")
	target.position = Vector3(10, 0, -20)
	for i in 60:
		cam._process(1.0 / 30.0)
	var rot_before := cam.rotation
	assert_almost_eq(cam.global_position.x, 10.0, 0.05, "camera slid to the target")
	assert_eq(cam.rotation, rot_before, "following never rotates")


func test_camera_near_a_pad_shows_the_way_to_the_middle() -> void:
	var cam := _camera_in_16_by_9_view()
	_zoom_out(cam)
	cam.snap_to(LaneGraph.to_world(map.graph.position_of(&"pad_sw")))
	for id in [&"pad_sw", &"pad_mid"]:
		assert_true(cam.is_position_in_frustum(LaneGraph.to_world(map.graph.position_of(id))), "%s in view" % id)


func test_camera_at_map_center_shows_the_far_pads_and_the_way_home() -> void:
	var cam := _camera_in_16_by_9_view()
	_zoom_out(cam)
	cam.snap_to(map.center())
	for id in [&"pad_mid", &"pad_nw", &"pad_ne"]:
		assert_true(cam.is_position_in_frustum(LaneGraph.to_world(map.graph.position_of(id))), "%s in view" % id)
	for id in [&"pad_sw", &"pad_se"]:
		var halfway := LaneGraph.to_world(map.graph.position_of(id) * 0.5)
		assert_true(cam.is_position_in_frustum(halfway), "way to %s in view" % id)


func after_each() -> void:
	TacticalCamera.zoom = 0.0


func _zoom_out(cam: TacticalCamera) -> void:
	TacticalCamera.zoom = Tuning.get_value("camera.command_distance")
	for i in 60:
		cam._process(0.05)


func test_the_wide_view_key_jumps_between_a_low_close_view_and_a_steep_far_one() -> void:
	var cam := _camera_in_16_by_9_view()
	var low := cam.rotation.x
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.pressed = true
	cam._unhandled_input(key)
	assert_eq(TacticalCamera.distance(), float(Tuning.get_value("camera.command_distance")))
	for i in 60:
		cam._process(0.05)
	assert_almost_eq(rad_to_deg(-cam.rotation.x), float(Tuning.get_value("camera.command_pitch_deg")), 0.1)
	assert_lt(cam.rotation.x, low, "steeper from far away")
	cam._unhandled_input(key)
	assert_eq(TacticalCamera.distance(), float(Tuning.get_value("camera.distance")))


## A camera in a 1920x1080 viewport. The headless root viewport is a 64x64 square, which would
## understate what a real 16:9 screen shows.
func _camera_in_16_by_9_view() -> TacticalCamera:
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	add_child_autofree(view)
	var cam := TacticalCamera.new()
	view.add_child(cam)
	cam.current = true
	return cam


func test_main_scene_frames_the_hero() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	var cam: TacticalCamera = main.get_node("Camera")
	assert_true(cam.is_position_in_frustum(main.get_node("Hero").global_position), "the hero in view")
	assert_almost_eq(cam.global_position.x, 0.0, 0.001)
	assert_true(cam.current, "main scene uses the tactical camera")


func test_wheel_zooms_within_limits_and_keeps_the_target_framed() -> void:
	TacticalCamera.zoom = 0.0
	var cam := TacticalCamera.new()
	add_child_autofree(cam)
	cam.focus = Vector3(5, 0, 5)
	cam.snap_to(cam.focus)
	var start := TacticalCamera.distance()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	cam._unhandled_input(wheel)
	assert_lt(TacticalCamera.distance(), start, "wheel up moves closer")
	TacticalCamera.zoom_by(-100.0)
	assert_eq(TacticalCamera.distance(), float(Tuning.get_value("camera.zoom_max")))
	for i in 90:
		cam._process(0.05)
	assert_almost_eq(cam.global_position.distance_to(cam.focus), TacticalCamera.distance(), 0.1)
	assert_almost_eq(cam.ground_focus().x, 5.0, 0.05)
	TacticalCamera.zoom_by(100.0)
	assert_eq(TacticalCamera.distance(), float(Tuning.get_value("camera.zoom_min")))
	TacticalCamera.zoom = 0.0
