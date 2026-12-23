class_name MatchFeel
extends Node
## Turns what happens in a match into sound, camera shake, a short freeze on the biggest moments and
## alert lines. It only listens to signals and never changes the match. Gameplay scripts play their
## own weapon sounds; everything about "you should notice this" is here.

const FREEZE_S := 0.07

var hero: Hero
var enemy: EnemyCommander
var map: GameMap
var interaction: HeroInteraction
var command: SquadCommand
var flow: MatchFlow
var alerts: AlertFeed
var orders: SquadOrders

var _last_attack_alert := {}
var _time := 0.0
var _last_health := 0.0


## "pad_mid" -> "Middle pad", "depot_east" -> "East depot", "player_base" -> "Your base".
static func site_name(id: StringName) -> String:
	const WORDS := {"mid": "Middle", "nw": "Northwest", "ne": "Northeast", "sw": "Southwest", "se": "Southeast",
		"north": "North", "south": "South", "east": "East", "west": "West"}
	if id == &"player_base":
		return "Your base"
	if id == &"enemy_base":
		return "Enemy base"
	var parts := String(id).split("_")
	return "%s %s" % [WORDS.get(parts[-1], parts[-1].capitalize()), parts[0]]


func _ready() -> void:
	_last_health = hero.health
	hero.health_changed.connect(_on_hero_health)
	hero.died.connect(func(_d: float) -> void: _hit_moment(0.9, hero.global_position))
	hero.dashed.connect(func() -> void: Sfx.play("dash", hero.global_position))
	hero.strike_called.connect(_on_strike.bind(true))
	hero.landed_hit.connect(func(_target: Node3D, killed: bool) -> void: Sfx.play("kill" if killed else "hit", null, 0.8))
	hero.tank_changed.connect(_on_own_tank)
	if enemy.hero != null:
		enemy.hero.tank_changed.connect(_on_enemy_tank)
		enemy.hero.strike_called.connect(_on_strike.bind(false))
		enemy.hero.died.connect(_on_proctor_died)
	hero.bounty_paid.connect(func(amount: float, at: Vector3) -> void:
		Vfx.float_text(map, at, "+$%d" % roundi(amount), AlertFeed.GOOD))
	enemy.hunting.connect(func(count: int) -> void: _warn("%d enemies are hunting you" % count))
	enemy.pushed.connect(_on_push)
	enemy.raided.connect(func(target: StringName, _n: int) -> void: _warn("Raid heading for %s" % _the(target)))
	interaction.built.connect(func(pad: Pad, _b: PadBuilding) -> void: Sfx.play("build", pad.global_position))
	interaction.upgraded.connect(func(pad: Pad) -> void: Sfx.play("upgrade", pad.global_position))
	interaction.base_upgraded.connect(func(kind: StringName) -> void:
		Sfx.play("upgrade")
		alerts.say("%s bought" % Base.offer_stats(kind)["display_name"], AlertFeed.GOOD))
	interaction.cannon_seized.connect(func(cannon: Cannon) -> void:
		_hit_moment(0.3, cannon.global_position)
		alerts.say("The cannon is yours: fire it at them", AlertFeed.GOOD))
	interaction.denied.connect(func(why: String) -> void:
		Sfx.play("denied")
		alerts.say(why, AlertFeed.DIM))
	if orders != null:
		orders.selected_changed.connect(func(_b: OwnedSite) -> void: Sfx.play("click"))
		orders.ordered.connect(func(_b: OwnedSite, at: Vector2, _n: int) -> void:
			Sfx.play("claim", null, 0.6)
			Vfx.order_ping(map, LaneGraph.to_world(at)))
		orders.focused.connect(func(_f: Node3D, _n: int) -> void: Sfx.play("charge", null, 0.7))
	command.focused.connect(func(_f: Node3D, _n: int) -> void: Sfx.play("charge", null, 0.7))
	command.horn_sounded.connect(func(_n: int) -> void: Sfx.play("horn"))
	command.rallied.connect(func(n: int) -> void:
		if n > 0:
			Sfx.play("claim", null, 0.5))
	command.charged.connect(func(_n: int) -> void: Sfx.play("charge"))
	for pad in map.pads():
		pad.side_changed.connect(_on_pad_side.bind(pad, [pad.side]))
		pad.building_changed.connect(_watch_building.bind(pad))
		pad.cannon_taken.connect(func(cannon: Cannon) -> void:
			if cannon.side != hero.side and pad.side == hero.side:
				_warn("They took your cannon at %s" % _the(pad.node_id)))
	for base in map.bases():
		if base.side == hero.side:
			base.health_changed.connect(func(_h: float) -> void: _under_attack(base))
		base.destroyed.connect(func() -> void: TacticalCamera.shake_active(1.0, hero.global_position))
	flow.ended.connect(func(result: int, _length: float) -> void:
		Sfx.play("victory" if result == MatchFlow.Result.WIN else "defeat"))
	Sfx.start_ambience()


## Announces the mid-match boss and what happens to it.
## All-out attacks: horns and a warning when one is called, a jolt when it starts.
func watch_assaults(own: Assault, theirs: Assault) -> void:
	own.called.connect(func(at: OwnedSite) -> void:
		Sfx.play("horn")
		alerts.say("All-out attack on %s: get ready" % _the(at.node_id), AlertFeed.GOOD))
	theirs.called.connect(func(at: OwnedSite) -> void:
		Sfx.play("horn")
		Sfx.play("alert")
		alerts.say("TOTAL WAR: the enemy is throwing everything at %s" % _the(at.node_id), AlertFeed.BAD))
	for assault in [own, theirs]:
		assault.began.connect(func() -> void:
			Sfx.play("charge")
			TacticalCamera.shake_active(0.5, hero.global_position))
	theirs.ended.connect(func() -> void: alerts.say("Their attack is spent. Hit back while they regroup", AlertFeed.GOOD))
	own.ended.connect(func() -> void: alerts.say("Your attack is spent. Build up for the next one", AlertFeed.DIM))


func watch_boss(director: BossDirector) -> void:
	director.warned.connect(func(from: Vector3) -> void:
		Sfx.play("boss_horn")
		TacticalCamera.shake_active(0.5, hero.global_position)
		alerts.say("Something huge is coming from the %s" % ("east" if from.x > 0.0 else "west"), AlertFeed.BAD))
	director.arrived.connect(func(boss: Juggernaut) -> void:
		Sfx.play("boss_horn")
		TacticalCamera.shake_active(0.7, hero.global_position)
		alerts.say("A Juggernaut is here. It attacks both sides", AlertFeed.BAD)
		boss.salvo_fired.connect(func(points: Array[Vector3]) -> void:
			Sfx.play("launcher", boss.global_position)
			Sfx.play("incoming", points[0]))
		boss.vents_opened.connect(func() -> void: Sfx.play("boss_vent", boss.global_position))
		boss.went_down.connect(func(at: Vector3) -> void:
			Sfx.play("boss_down")
			_hit_moment(1.0, at)
			alerts.say("Juggernaut down: hold the wreck and it fights for you", AlertFeed.GOOD))
		boss.restarted.connect(func(by: int) -> void:
			Sfx.play("boss_horn")
			TacticalCamera.shake_active(0.8, hero.global_position)
			if by == hero.side:
				alerts.say("The Juggernaut is yours. It's walking at the enemy base", AlertFeed.GOOD)
			else:
				_warn("The enemy has the Juggernaut. It's coming for your base"))
		boss.finished.connect(func(_was: int) -> void: alerts.say("The Juggernaut is gone", AlertFeed.DIM)))


func _process(delta: float) -> void:
	_time += delta
	var near := get_tree().get_nodes_in_group(Juggernaut.GROUP).any(func(boss: Node3D) -> bool:
		return boss.global_position.distance_to(hero.global_position) < float(Tuning.get_value("camera.boss_near")))
	TacticalCamera.boss_back = float(Tuning.get_value("camera.boss_distance")) if near else 0.0


func _the(id: StringName) -> String:
	var n := site_name(id)
	return n.to_lower() if n.begins_with("Your") else "the %s" % n.to_lower()


func _warn(text: String) -> void:
	Sfx.play("alert")
	alerts.say(text, AlertFeed.BAD)


func _on_hero_health(health: float) -> void:
	if health < _last_health:
		Sfx.play("hurt", hero.global_position)
		TacticalCamera.shake_active(clampf((_last_health - health) / 60.0, 0.12, 0.5), hero.global_position)
	_last_health = health


func _on_strike(strike: Strike, own: bool) -> void:
	Sfx.play("incoming", strike.global_position)
	if not own and strike.global_position.distance_to(hero.global_position) < 14.0:
		alerts.say("Incoming strike: move!", AlertFeed.BAD)


func _on_own_tank(tank: Tank) -> void:
	if tank == null:
		return
	Sfx.play("upgrade")
	if not tank.has_meta(&"felt"):
		tank.set_meta(&"felt", true)
		tank.damaged.connect(func() -> void:
			if tank.driver == hero:
				Sfx.play("hit", hero.global_position)
				TacticalCamera.shake_active(0.2, hero.global_position))
		tank.destroyed.connect(func() -> void:
			_hit_moment(0.9, tank.global_position)
			if tank.side == hero.side:
				_warn("Your tank is gone: get clear")
			else:
				alerts.say("Enemy tank destroyed", AlertFeed.GOOD))


func _on_enemy_tank(tank: Tank) -> void:
	if tank == null:
		return
	_warn("The Proctor is in a tank: use rockets, cannons, strikes or your own tank")
	if not tank.has_meta(&"felt"):
		_on_own_tank(tank)


func _on_proctor_died(_delay: float) -> void:
	Sfx.play("kill")
	_hit_moment(0.7, enemy.hero.global_position)
	alerts.say("Proctor down: the enemy can't claim or build until it returns", AlertFeed.GOOD)


func _on_push(target: StringName, count: int) -> void:
	if count >= 4:
		_warn("%d enemies pushing %s" % [count, _the(target)])


func _on_pad_side(new_side: int, pad: Pad, was: Array) -> void:
	var before: int = was[0]
	was[0] = new_side
	if new_side == hero.side:
		Sfx.play("claim")
		alerts.say("%s claimed" % site_name(pad.node_id), AlertFeed.GOOD)
	elif before == hero.side:
		_warn("%s lost" % site_name(pad.node_id))
	elif new_side != Side.NEUTRAL:
		alerts.say("Enemy took %s" % _the(pad.node_id), AlertFeed.BAD)
	else:
		alerts.say("%s is open: go claim it" % site_name(pad.node_id), AlertFeed.GOOD)


func _watch_building(building: PadBuilding, pad: Pad) -> void:
	if building is Cannon and not building.has_meta(&"watched"):
		building.set_meta(&"watched", true)
		building.silenced.connect(func() -> void:
			if building.global_position.distance_to(hero.global_position) < 40.0 and building.side != hero.side:
				alerts.say("Cannon crew down: hold F there to take it", AlertFeed.GOOD))
	elif building is ShieldDome and not building.has_meta(&"watched"):
		building.set_meta(&"watched", true)
		var own := building.side == hero.side
		if own:
			building.health_changed.connect(func(_h: float) -> void: _under_attack(pad))
		else:
			alerts.say("The enemy raised a shield dome at %s" % _the(pad.node_id), AlertFeed.BAD)
		building.destroyed.connect(func() -> void:
			if own:
				_warn("Your shield dome at %s is down" % _the(pad.node_id))
			else:
				Sfx.play("upgrade")
				alerts.say("Shield down at %s: open fire" % _the(pad.node_id), AlertFeed.GOOD))
	elif building != null and building.side == hero.side:
		building.health_changed.connect(func(_h: float) -> void: _under_attack(pad))


# One warning per place every so often, and none for a fight the player is standing in.
func _under_attack(site: OwnedSite) -> void:
	if _time - float(_last_attack_alert.get(site, -100.0)) < 15.0:
		return
	if hero.is_alive() and site.global_position.distance_to(hero.global_position) < 22.0:
		return
	_last_attack_alert[site] = _time
	_warn("%s is under attack" % site_name(site.node_id))


# Shake plus a very short freeze, for the few moments that deserve it.
func _hit_moment(strength: float, at: Vector3) -> void:
	TacticalCamera.shake_active(strength, at)
	if at.distance_to(hero.global_position) > 40.0 or Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.08
	await get_tree().create_timer(FREEZE_S, true, false, true).timeout
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0
