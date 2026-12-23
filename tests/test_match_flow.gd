extends GutTest
## Win, lose, match timing and the match log (issue #14, D-032).

const MAP_SCENE := preload("res://scenes/map/test_map.tscn")
const LOG := "user://test_match_log.csv"

var map: GameMap
var flow: MatchFlow


func before_each() -> void:
	map = MAP_SCENE.instantiate()
	add_child_autofree(map)
	for base in map.bases():
		for t in base.turrets():
			t.set_physics_process(false)
	flow = MatchFlow.new()
	flow.pause_on_end = false
	flow.log_path = ""
	flow.pads = map.pads()
	add_child_autofree(flow)
	flow.set_physics_process(false)
	flow.watch(map.bases())


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG))


func _base(side: int) -> Base:
	for b in map.bases():
		if b.side == side:
			return b
	return null


func _destroy(side: int) -> void:
	var b := _base(side)
	b.take_damage(b.max_health * 100.0, &"explosives")


func test_destroying_the_enemy_base_wins() -> void:
	watch_signals(flow)
	flow.tick(372.4)
	_destroy(Side.ENEMY)
	assert_eq(flow.result, MatchFlow.Result.WIN)
	assert_signal_emitted_with_parameters(flow, "ended", [MatchFlow.Result.WIN, 372.4])
	assert_string_contains(flow.screen_text(), "VICTORY")
	assert_string_contains(flow.screen_text(), "6:12")


func test_losing_your_base_loses() -> void:
	_destroy(Side.PLAYER)
	assert_eq(flow.result, MatchFlow.Result.LOSE)
	assert_string_contains(flow.screen_text(), "DEFEAT")


func test_first_base_to_fall_decides_and_the_clock_stops() -> void:
	flow.tick(10.0)
	_destroy(Side.PLAYER)
	flow.tick(10.0)
	_destroy(Side.ENEMY)
	assert_eq(flow.result, MatchFlow.Result.LOSE)
	assert_eq(flow.elapsed, 10.0)


func test_format_time() -> void:
	assert_eq(MatchFlow.format_time(0.0), "0:00")
	assert_eq(MatchFlow.format_time(59.9), "0:59")
	assert_eq(MatchFlow.format_time(372.4), "6:12")


func test_log_line_has_result_length_and_pads() -> void:
	map.sites[&"pad_sw"].side = Side.PLAYER
	map.sites[&"pad_nw"].side = Side.ENEMY
	map.sites[&"pad_ne"].side = Side.ENEMY
	flow.map_name = "open_field"
	flow.tick(300.0)
	_destroy(Side.ENEMY)
	var fields := flow.log_line().split(",")
	assert_eq(fields.size(), MatchFlow.LOG_HEADER.split(",").size())
	assert_eq(Array(fields.slice(1)), ["win", "300.0", "1", "2", "0", "open_field"])


func test_log_file_gets_a_header_once_then_one_line_per_match() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LOG))
	MatchFlow.append_log(LOG, "a")
	MatchFlow.append_log(LOG, "b")
	var lines := FileAccess.get_file_as_string(LOG).strip_edges().split("\n")
	assert_eq(Array(lines), [MatchFlow.LOG_HEADER, "a", "b"])


func test_a_log_from_before_the_map_column_keeps_its_lines() -> void:
	var f := FileAccess.open(LOG, FileAccess.WRITE)
	f.store_string("finished_at,result,length_s,player_pads,enemy_pads,hero_deaths\nold\n")
	f.close()
	MatchFlow.append_log(LOG, "new")
	var lines := FileAccess.get_file_as_string(LOG).strip_edges().split("\n")
	assert_eq(Array(lines), [MatchFlow.LOG_HEADER, "old", "new"])
