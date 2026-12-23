extends GutTest
## Site graph queries (issue #8): loading, nearest node and paths.

const MAP := "res://data/maps/open_field.json"

var graph: LaneGraph


func before_each() -> void:
	graph = LaneGraph.load_file(MAP)


func test_map_has_seven_neutral_pads_and_a_base_per_side() -> void:
	assert_eq(graph.nodes_of_kind(&"pad").size(), 7)
	assert_eq(graph.nodes_of_kind(&"base").size(), 2)
	assert_eq(graph.edges().size(), 14)
	assert_eq(graph.neighbors(&"pad_mid").size(), 4, "the middle pad touches all four inner pads")
	assert_eq(graph.side_of(&"player_base"), Side.PLAYER)
	assert_eq(graph.side_of(&"enemy_base"), Side.ENEMY)
	for id in graph.nodes_of_kind(&"pad"):
		assert_eq(graph.side_of(id), Side.NEUTRAL, "%s starts neutral" % id)


func test_nearest_node() -> void:
	assert_eq(graph.nearest_node(Vector2(1, 2)), &"pad_mid")
	assert_eq(graph.nearest_node(Vector2(-14, 20)), &"pad_sw")
	assert_eq(graph.nearest_node(Vector2(0, 40)), &"player_base")
	assert_eq(graph.nearest_node(Vector2(0, 40), &"pad"), &"pad_sw", "kind filter skips the base")
	assert_eq(LaneGraph.new().nearest_node(Vector2.ZERO), &"", "empty graph has no nearest node")


func test_path_base_to_base_runs_up_one_side() -> void:
	var path := graph.find_path(&"player_base", &"enemy_base")
	assert_eq(path.size(), 4)
	assert_eq(path[0], &"player_base")
	assert_eq(path[3], &"enemy_base")


func test_path_crosses_the_map_through_the_middle_pad() -> void:
	assert_eq(graph.find_path(&"pad_sw", &"pad_ne"), [&"pad_sw", &"pad_mid", &"pad_ne"] as Array[StringName])
	assert_eq(graph.find_path(&"pad_nw", &"pad_se"), [&"pad_nw", &"pad_mid", &"pad_se"] as Array[StringName])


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
	for link in [[&"a", &"c"], [&"c", &"d"], [&"d", &"b"], [&"a", &"far"], [&"far", &"b"]]:
		g.add_edge(link[0], link[1])
	assert_eq(g.find_path(&"a", &"b"), [&"a", &"c", &"d", &"b"] as Array[StringName])
	assert_almost_eq(g.path_length(g.find_path(&"a", &"b")), 80.0 + 2.0 * sqrt(200.0), 0.001)
