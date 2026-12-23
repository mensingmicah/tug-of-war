class_name Difficulty
## How hard the sect plays. Each level is a set of numbers in tuning ("difficulty.<level>.*") that
## only touch the sect's side: its income, training speed, how soon and how hard it
## attacks, and its Proctor's aim. Static, so
## the choice survives the scene reload a restart does.

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]

static var selected: StringName = &"normal"


static func cfg(key: String) -> float:
	return float(Tuning.get_value("difficulty.%s.%s" % [selected, key]))


## Applies the selected level to the sect.
static func apply(commander: EnemyCommander, proctor: Proctor, economy: Economy) -> void:
	economy.income_mult[commander.side] = cfg("income_mult")
	commander.grace_left = cfg("grace_s")
	commander.hunt_left = cfg("hunt_first_s")
	commander.hunt_interval_s = cfg("hunt_interval_s")
	commander.hunt_size = int(cfg("hunt_size"))
	commander.train_rate = cfg("train_rate")
	commander.save_from_s = cfg("save_from_s")
	commander.save_goal = cfg("save_goal")
	proctor.aim_error_deg = cfg("aim_error_deg")
	proctor.pause_s = cfg("pause_s")
	proctor.tank_from_s = cfg("tank_from_s")
