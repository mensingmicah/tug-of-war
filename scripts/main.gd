extends Node3D
## Main scene: the test map under the tactical camera, with the hero spawned just in front of the
## player base and the camera following the hero. Wires the economy, the hero's Interact button
## and the player base's Armory to the hero's weapons, the sect's commander (enemy AI), and the
## win, lose and restart flow.


func _ready() -> void:
	var map: GameMap = $TestMap
	var hero: Hero = $Hero
	hero.spawn_point = spawn_point_for(map)
	hero.position = hero.spawn_point
	hero.bounds = Rect2(-map.size * 0.5, map.size)
	hero.projectile_parent = $Projectiles
	hero.aim_point = map.center()
	var economy: Economy = $Economy
	economy.pads = map.pads()
	var interaction: HeroInteraction = $HeroInteraction
	interaction.hero = hero
	interaction.economy = economy
	interaction.pads = map.pads()
	interaction.base = player_base(map)
	interaction.base.armory_unlocked.connect(hero.loadout.unlock.bind(WeaponLoadout.LAUNCHER))
	for base in map.bases():
		for turret in base.turrets():
			turret.projectile_parent = $Projectiles
	var command: SquadCommand = $SquadCommand
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	command.heading = (LaneGraph.to_plane(map.center()) - LaneGraph.to_plane(hero.spawn_point)).normalized()
	var enemy: EnemyCommander = $EnemyCommander
	enemy.side = Side.ENEMY
	enemy.economy = economy
	enemy.graph = map.graph
	enemy.sites = map.sites
	enemy.units_root = map.units_root()
	var flow: MatchFlow = $MatchFlow
	flow.pads = map.pads()
	flow.hero = hero
	flow.watch(map.bases())
	$HeroHud.hero = hero
	$HeroHud.economy = economy
	$HeroHud.interaction = interaction
	$HeroHud.command = command
	$Camera.snap_to(hero.position)


## The hero's spawn point: the player base, stepped toward the map center so the hero stands in
## front of the base block rather than inside it.
static func spawn_point_for(map: GameMap) -> Vector3:
	var base := map.graph.nodes_of_kind(&"base").filter(func(id): return map.graph.side_of(id) == Side.PLAYER)
	var base_pos := LaneGraph.to_world(map.graph.position_of(base[0]))
	var offset: float = Tuning.get_value("hero.spawn_offset")
	return base_pos + (map.center() - base_pos).normalized() * offset


static func player_base(map: GameMap) -> Base:
	for base in map.bases():
		if base.side == Side.PLAYER:
			return base
	return null
