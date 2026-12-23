extends Node3D
## Main scene: the picked map (MapPicker) under the tactical camera, with the hero spawned just in front of the
## player base and the camera following the hero. Wires the economy, the hero's Interact button
## and the player base's Armory to the hero's weapons, the sect's commander (enemy AI), and the
## win, lose and restart flow.

const HERO_SCENE := preload("res://scenes/hero/hero.tscn")



func _enter_tree() -> void:
	# Before the map node builds itself in its own _ready.
	$TestMap.map_path = MapPicker.selected
	var lighting := MapPicker.lighting()
	if lighting != null:
		var old := $TemplesLighting
		remove_child(old)
		old.free()
		var own := lighting.instantiate()
		own.name = "TemplesLighting"
		add_child(own)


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
	hero.economy = economy
	var interaction: HeroInteraction = $HeroInteraction
	interaction.hero = hero
	interaction.auto_claim = true
	interaction.economy = economy
	interaction.pads = map.pads()
	interaction.base = player_base(map)
	interaction.base.armory_unlocked.connect(hero.loadout.unlock.bind(WeaponLoadout.LAUNCHER))
	for base in map.bases():
		for turret in base.turrets():
			turret.projectile_parent = $Projectiles
		base.guard.economy = economy
		base.guard.muster()
	var command: SquadCommand = $SquadCommand
	command.hero = hero
	command.graph = map.graph
	command.pads = map.pads()
	command.base = interaction.base
	command.heading = (LaneGraph.to_plane(map.center()) - LaneGraph.to_plane(hero.spawn_point)).normalized()
	var preview := ChargePreview.new()
	preview.name = "ChargePreview"
	preview.command = command
	add_child(preview)
	var enemy: EnemyCommander = $EnemyCommander
	enemy.side = Side.ENEMY
	enemy.economy = economy
	enemy.graph = map.graph
	enemy.sites = map.sites
	enemy.units_root = map.units_root()
	_add_proctor(map, enemy, economy)
	var flow: MatchFlow = $MatchFlow
	flow.pads = map.pads()
	flow.hero = hero
	flow.map_name = map.map_path.get_file().get_basename()
	flow.watch(map.bases())
	$HeroHud.hero = hero
	$HeroHud.economy = economy
	$HeroHud.interaction = interaction
	$HeroHud.command = command
	var orders := SquadOrders.new()
	orders.name = "SquadOrders"
	orders.pads = map.pads()
	orders.base = interaction.base
	orders.enemy_base = map.bases().filter(func(b: Base) -> bool: return b.side == Side.ENEMY)[0]
	orders.auto_front = true
	add_child(orders)
	command.orders = orders
	var marks := FocusMarks.new()
	marks.name = "FocusMarks"
	marks.command = command
	add_child(marks)
	# Added after the orders, so on an empty pad a number key builds and never reaches them.
	move_child(interaction, -1)
	var own_assault := _add_assault("PlayerAssault", Side.PLAYER, map, economy)
	own_assault.hero = hero
	own_assault.orders = orders
	enemy.assault = _add_assault("EnemyAssault", Side.ENEMY, map, economy)
	enemy.other_assault = own_assault
	$HeroHud.add_command_ui(orders, own_assault)
	$HeroHud.add_minimap(map, enemy.hero)
	$HeroHud.add_edge_marks(map)
	var fade := SightFade.new()
	fade.name = "SightFade"
	fade.map = map
	fade.hero = hero
	add_child(fade)
	var feel := MatchFeel.new()
	feel.name = "MatchFeel"
	feel.hero = hero
	feel.enemy = enemy
	feel.map = map
	feel.interaction = interaction
	feel.command = command
	feel.orders = orders
	feel.flow = flow
	feel.alerts = $HeroHud.alerts
	add_child(feel)
	feel.watch_assaults(own_assault, enemy.assault)
	_add_boss(map, enemy, economy, feel)
	var drops := WeaponDrops.new()
	drops.name = "WeaponDrops"
	drops.map = map
	drops.takers = [hero, enemy.hero]
	drops.alerts = $HeroHud.alerts
	add_child(drops)
	var pause := PauseMenu.new()
	pause.name = "PauseMenu"
	pause.picker = $MapPicker
	pause.flow = flow
	add_child(pause)
	$HeroHud.add_pause_button(pause.open)
	$Camera.snap_to(hero.position)


func _add_assault(called: String, side: int, map: GameMap, economy: Economy) -> Assault:
	var assault := Assault.new()
	assault.name = called
	assault.side = side
	assault.map = map
	assault.economy = economy
	add_child(assault)
	return assault


func _add_boss(map: GameMap, enemy: EnemyCommander, economy: Economy, feel: MatchFeel) -> void:
	var director := BossDirector.new()
	director.name = "BossDirector"
	director.map = map
	director.economy = economy
	director.projectile_parent = $Projectiles
	director.commanders = [enemy]
	add_child(director)
	feel.watch_boss(director)
	$HeroHud.add_boss_bar(director)


# The sect's hero, walking the same map under the same rules (Proctor).
func _add_proctor(map: GameMap, enemy: EnemyCommander, economy: Economy) -> void:
	var hero: Hero = HERO_SCENE.instantiate()
	hero.name = "ProctorHero"
	hero.side = Side.ENEMY
	hero.player_controlled = false
	hero.spawn_point = spawn_point_for(map, Side.ENEMY)
	hero.position = hero.spawn_point
	hero.bounds = Rect2(-map.size * 0.5, map.size)
	hero.projectile_parent = $Projectiles
	hero.economy = economy
	add_child(hero)
	var proctor := Proctor.new()
	proctor.name = "Proctor"
	proctor.setup(hero, enemy)
	add_child(proctor)
	Difficulty.apply(enemy, proctor, economy)


## A hero's spawn point: its side's base, stepped toward the map center so the hero stands in
## front of the base block rather than inside it.
static func spawn_point_for(map: GameMap, side: int = Side.PLAYER) -> Vector3:
	var base := map.graph.nodes_of_kind(&"base").filter(func(id): return map.graph.side_of(id) == side)
	var base_pos := LaneGraph.to_world(map.graph.position_of(base[0]))
	var offset: float = Tuning.get_value("hero.spawn_offset")
	return base_pos + (map.center() - base_pos).normalized() * offset


static func player_base(map: GameMap) -> Base:
	for base in map.bases():
		if base.side == Side.PLAYER:
			return base
	return null
