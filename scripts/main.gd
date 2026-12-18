extends Node3D
## Main scene: the test map under the tactical camera, with the hero spawned just in front of the
## player base and the camera following the hero.


func _ready() -> void:
	var map: GameMap = $TestMap
	var hero: Hero = $Hero
	hero.spawn_point = spawn_point_for(map)
	hero.position = hero.spawn_point
	hero.bounds = Rect2(-map.size * 0.5, map.size)
	hero.projectile_parent = $Projectiles
	hero.aim_point = map.center()
	$HeroHud.hero = hero
	$Camera.snap_to(hero.position)


## The hero's spawn point: the player base, stepped toward the map center so the hero stands in
## front of the base block rather than inside it.
static func spawn_point_for(map: GameMap) -> Vector3:
	var base := map.graph.nodes_of_kind(&"base").filter(func(id): return map.graph.side_of(id) == Side.PLAYER)
	var base_pos := LaneGraph.to_world(map.graph.position_of(base[0]))
	var offset: float = Tuning.get_value("hero.spawn_offset")
	return base_pos + (map.center() - base_pos).normalized() * offset
