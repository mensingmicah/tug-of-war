class_name Side
## Which side owns a pad, base or unit. Colors follow the design's palette (D-033):
## amber for the player, crimson for the sect, gray for neutral.

enum { NEUTRAL, PLAYER, ENEMY }

const COLORS := {
	NEUTRAL: Color(0.45, 0.47, 0.5),
	PLAYER: Color(1.0, 0.65, 0.1),
	ENEMY: Color(0.8, 0.08, 0.12),
}


## Parses "neutral", "player" or "enemy" (as written in map data). Unknown text is an error.
static func from_name(text: String) -> int:
	match text:
		"neutral":
			return NEUTRAL
		"player":
			return PLAYER
		"enemy":
			return ENEMY
	push_error("Side: unknown side '%s'" % text)
	return NEUTRAL


static func color_of(side: int) -> Color:
	return COLORS.get(side, COLORS[NEUTRAL])
