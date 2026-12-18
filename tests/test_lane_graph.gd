extends GutTest
## Lane graph queries (issue #8): loading, nearest node, paths and nearest lane in a direction.

const MAP := "res://data/maps/test_map.json"

var graph: LaneGraph


func before_each() -> void:
	graph = LaneGraph.load_file(MAP)


func test_test_map_has_five_pads_two_bases_two_lanes() -> void:
	assert_eq(graph.nodes_of_kind(&"pad").size(), 5)
	assert_eq(graph.nodes_of_kind(&"base").size(), 2)
	assert_eq(graph.lane_names().size(), 2)
	assert_eq(graph.side_of(&"player_base"), Side.PLAYER)
	assert_eq(graph.side_of(&"enemy_base"), Side.ENEMY)
	for id in graph.nodes_of_kind(&"pad"):
		assert_eq(graph.side_of(id), Side.NEUTRAL, "%s starts neutral" % id)


func test_lanes_run_base_to_base_and_cross_at_middle_pad() -> void:
	for lane in graph.lane_names():
		var ids := graph.lane_nodes(lane)
		assert_eq(ids[0], &"player_base", "%s starts at the player base" % lane)
		assert_eq(ids[-1], &"enemy_base", "%s ends at the enemy base" % lane)
		assert_has(ids, &"pad_mid", "%s passes the middle pad" % lane)
	assert_eq(graph.neighbors(&"pad_mid").size(), 4, "middle pad is a four-way crossing")
	assert_eq(graph.edges().size(), 8)


func test_nearest_node() -> void:
	assert_eq(graph.nearest_node(Vector2(1, 2)), &"pad_mid")
	assert_eq(graph.nearest_node(Vector2(-14, 20)), &"pad_sw")
	assert_eq(graph.nearest_node(Vector2(0, 40)), &"player_base")
	assert_eq(graph.nearest_node(Vector2(0, 40), &"pad"), &"pad_sw", "kind filter skips the base (ties go to the first pad listed)")
	assert_eq(LaneGraph.new().nearest_node(Vector2.ZERO), &"", "empty graph has no nearest node")


func test_path_base_to_base_takes_four_edges_through_middle() -> void:
	var path := graph.find_path(&"player_base", &"enemy_base")
	assert_eq(path.size(), 5)
	assert_eq(path[0], &"player_base")
	assert_eq(path[2], &"pad_mid")
	assert_eq(path[4], &"enemy_base")


func test_path_switches_lanes_at_the_crossing() -> void:
	assert_eq(graph.find_path(&"pad_sw", &"pad_nw"), [&"pad_sw", &"pad_mid", &"pad_nw"] as Array[StringName])
	assert_eq(graph.find_path(&"pad_ne", &"pad_se"), [&"pad_ne", &"pad_mid", &"pad_se"] as Array[StringName])


func test_path_edge_cases() -> void:
	assert_eq(graph.find_path(&"pad_mid", &"pad_mid"), [&"pad_mid"] as Array[StringName])
	assert_eq(graph.find_path(&"pad_mid", &"nowhere").size(), 0, "unknown node gives no path")
	graph.add_node(&"island", Vector2(100, 100))
	assert_eq(graph.find_path(&"pad_mid", &"island").size(), 0, "unconnected node gives no path")


func test_path_prefers_shorter_distance_over_fewer_hops() -> void:
	var g := LaneGraph.new()
	g.add_node(&"a", Vector2(0, 0))
	g.add_node(&"b", Vector2(100, 0))
	g.add_node(&"c", Vector2(10, 10))
	g.add_node(&"d", Vector2(90, 10))
	g.add_node(&"far", Vector2(50, 500))
	g.add_lane(&"short", [&"a", &"c", &"d", &"b"])
	g.add_lane(&"long", [&"a", &"far", &"b"])
	assert_eq(g.find_path(&"a", &"b"), [&"a", &"c", &"d", &"b"] as Array[StringName])
	assert_almost_eq(g.path_length(g.find_path(&"a", &"b")), 80.0 + 2.0 * sqrt(200.0), 0.001)


func test_nearest_edge_in_direction_follows_aim() -> void:
	# Hero at the player base aiming up-left takes the west lane's first edge, oriented away from base.
	var e := graph.nearest_edge_in_direction(Vector2(0, 45), Vector2(-1, -1.3))
	assert_eq([e.from, e.to], [&"player_base", &"pad_sw"])
	e = graph.nearest_edge_in_direction(Vector2(0, 45), Vector2(1, -1.3))
	assert_eq([e.from, e.to], [&"player_base", &"pad_se"])


func test_nearest_edge_in_direction_at_crossing_picks_lane_by_aim() -> void:
	var mid := graph.position_of(&"pad_mid")
	var e := graph.nearest_edge_in_direction(mid, Vector2(16, -24))
	assert_eq([e.from, e.to], [&"pad_mid", &"pad_ne"])
	e = graph.nearest_edge_in_direction(mid, Vector2(-16, -24))
	assert_eq([e.from, e.to], [&"pad_mid", &"pad_nw"])
	e = graph.nearest_edge_in_direction(mid, Vector2(-16, 24))
	assert_eq([e.from, e.to], [&"pad_mid", &"pad_sw"], "aiming back toward home retreats down that lane")


func test_nearest_edge_in_direction_from_off_lane() -> void:
	# Standing in open ground east of the middle, aiming north: the nearest northward edge is mid->ne.
	var e := graph.nearest_edge_in_direction(Vector2(14, 0), Vector2(0, -1))
	assert_eq([e.from, e.to], [&"pad_mid", &"pad_ne"])
	assert_almost_eq(e.point.distance_to(Vector2(14, 0)), Geometry2D.get_closest_point_to_segment(Vector2(14, 0), Vector2(0, 0), Vector2(16, -24)).distance_to(Vector2(14, 0)), 0.001)


func test_nearest_edge_in_direction_rejects_bad_aim() -> void:
	assert_eq(graph.nearest_edge_in_direction(Vector2.ZERO, Vector2.ZERO), {}, "no aim, no lane")
	# Every lane edge on this map is steeper than 30 degrees from the x axis, so a pure sideways
	# aim with a strict alignment threshold matches nothing.
	assert_eq(graph.nearest_edge_in_direction(Vector2.ZERO, Vector2(1, 0), 0.9), {})


func test_lane_onward_runs_to_the_lane_end_in_edge_direction() -> void:
	assert_eq(graph.lane_onward(&"pad_sw", &"pad_mid"), [&"pad_mid", &"pad_ne", &"enemy_base"] as Array[StringName],
		"west lane goes straight through the crossing")
	assert_eq(graph.lane_onward(&"pad_mid", &"pad_sw"), [&"pad_sw", &"player_base"] as Array[StringName], "walked backward")
	assert_eq(graph.lane_onward(&"pad_se", &"pad_mid"), [&"pad_mid", &"pad_nw", &"enemy_base"] as Array[StringName])
	assert_eq(graph.lane_onward(&"pad_ne", &"enemy_base"), [&"enemy_base"] as Array[StringName], "last edge")
	assert_eq(graph.lane_onward(&"pad_sw", &"nowhere"), [] as Array[StringName], "unknown node")
