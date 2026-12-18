# Decision log

What the project does and why. Only design sessions edit this file.

## Conventions

- One entry per decision, numbered `D-001`, `D-002`, and so on. Numbers are never reused.
- Each entry has: the date, the decision in one or two sentences, why, and a **Revisit if** line naming what would reopen it.
- To change a decision, add a new entry that says which one it supersedes, and mark the old one `Superseded by D-0NN`. Do not rewrite history.
- Hard-to-reverse technical choices go in `docs/adr/`, with a one-line pointer entry here.

## Entries

### D-001: Solo scope, design before tech (2026-12-18)
One person builds this by vibe coding with AI agents; it is the first of two small games. No engine, framework, language, platform or hosting choice until the design doc is approved. Input device is a design question and is decided in the design.
**Why:** scope must stay finishable by one person; the game should decide the tech, not the reverse.
**Revisit if:** Micah decides to bring in collaborators or drop the second game.

### D-002: Core fantasy (2026-12-18)
The player is a hero fighting on foot who captures pads, builds on them, and rallies simple squads to push toward the enemy base. Easy to learn, deep over time. Inspired by Flash tug-of-war games, LEGO Star Wars III Ground Assault, Tooth and Tail and Thronefall, without cloning any of them.
**Why:** Micah's starting brief.
**Revisit if:** the minimum playable version shows the hero or the squads aren't fun on their own.

### D-003: Unit AI is the main scope risk (2026-12-18)
Every mechanic is judged partly by what it costs in unit AI: movement, pathing, targeting, following commands, and units on screen.
**Why:** Micah's call; it is the most common place a solo strategy-action game blows up in scope.
**Revisit if:** a prototype shows unit AI is cheap in the chosen design.

### D-004: Direction shortlist (2026-12-18) — Superseded by D-005
Two directions remain: **Front Line** (2D side view, one lane with pads) and a **3D pad battlefield** in the style of LEGO Star Wars III Ground Assault. Crossroads (top-down road graph with live rallying) and Tide (top-down with separate build and battle phases) are not shortlisted as whole directions; Tide's build/battle split stays open as a pacing option.
**Why:** Micah is split between the two and wants unit and wave decisions to settle it.
**Revisit if:** the unit-movement answer points to neither.

### D-005: 2D side view, one lane (2026-12-18) — Superseded by D-012
Supersedes D-004. The game is a 2D side-scroller on a single lane with pads along it (the Front Line direction). No 3D.
**Why:** cheapest in unit AI, art, animation and camera, which leaves the budget for depth (pads, counters, objectives). Switching camera later would be closer to a rebuild than a conversion, so the camera is chosen now; a 3D battlefield is a candidate for the second game.
**Rejected:** 3D Ground Assault-style battlefield; starting 2D and converting to 3D later.
**Revisit if:** the minimum playable version shows a single lane can't avoid stalemates.

### D-006: Lane movement, with rallying for some units (2026-12-18)
Units move along the lane by default. Some unit types can be rallied to follow the hero; others (for example, a bombing run) act on their own and never follow. Which units fall in which group is not decided yet.
**Why:** in side view, following the hero is just moving toward the hero's position on one axis, so rallying is cheap; it keeps the Tooth and Tail feel without free movement.
**Rejected:** free movement anywhere (option c): a pathfinding and crowd system, the biggest unit-AI risk.
**Revisit if:** a unit idea needs to leave the lane.

### D-007: PC first (2026-12-18)
The first version targets PC. Phone is not a target for now. The exact input device (keyboard and mouse or gamepad) is decided separately.
**Why:** Micah's preference.
**Revisit if:** most of Micah's playtesting ends up happening away from his PC.

### D-008: Facing-direction aim, small control set (2026-12-18) — provisional, test in prototype (D-013)
The hero attacks in the direction it faces, with automatic aim up or down at the nearest target. No mouse aim. Plays on keyboard or gamepad with about six inputs: move, jump, attack, ability, interact (capture or build), rally.
**Why:** keeps the player's attention free for commanding; hero skill comes from positioning, timing and abilities rather than precise aiming.
**Rejected:** free mouse aim (splits attention away from commanding); twin-stick (gamepad-only, same problem).
**Revisit if:** the hero feels flat in the minimum playable version even with abilities.

### D-009: Continuous play; the player times their own pushes (2026-12-18)
The match runs continuously. The enemy sends a big **surge** on a clock (about every 60 to 90 seconds), and surges grow over the match. The player's units gather at their forward-most pad instead of marching out on their own, and the player chooses when to send them: trickle weak units out early, or hold and save up for one big push, often led by the hero.
**Why:** Micah wants the send-now-or-save-up choice to be a core decision. The enemy's growing surges keep the clock and break stalemates, so the player's side doesn't need a fixed rhythm.
**Rejected:** fully continuous with no surges (stalls in the middle); separate build and battle phases (stops the action, and walking the lane between pads during a calm phase is dead time).
**Revisit if:** holding is always the right answer, or the enemy clock feels unfair.

### D-010: Holding has a cost (2026-12-18)
Each barracks holds a capped number of ready units; when it is full, its production is wasted until the player sends units out. Holding also gives up ground: while the player saves up, enemy surges push the front line back and can take pads.
**Why:** if holding were free, always saving up would be the right answer and the send-or-save choice would disappear. A visible cap is easy to read; a bigger push needs more barracks, which ties saving up to capturing pads.
**Rejected:** upkeep on held units (a background number that's hard to feel and tune).
**Revisit if:** caps make pushes feel small or the right push size is always obvious.

### D-011: Each barracks trains its own unit type (2026-12-18)
A barracks trains one unit type automatically while the player has money, in its own line and at its own pace: heavy units cost more money and take longer, light units are cheap and fast. Production runs in parallel across barracks. Direct "call for it" moments (for example, a bombing run) are **call-ins**: hero abilities bought and triggered directly, separate from barracks.
**Why:** keeps the money-versus-time tradeoff at the level of which barracks go on which pad, makes territory matter (more pads, more output), and adds no inputs.
**Rejected:** one shared buy line where a heavy unit blocks cheap ones (small decision, mostly frustration, needs a buy menu); walk-up ordering at each barracks.
**Revisit if:** players want finer control over army makeup than barracks choice gives.

### D-012: 3D, units still on lanes (2026-12-18) — a lean, confirmed in D-013
Supersedes D-005. The game is 3D instead of a 2D side-scroller. Lane movement (D-006), facing-direction aim (D-008, now aiming at the nearest target in front of the hero), player-timed pushes (D-009, D-010) and barracks production (D-011) all carry over. Map shape and camera are decided separately.
**Why:** Micah judges that 3D keeps the best parts of the side-scroller and adds depth.
**Cost accepted:** more art, animation and camera work than 2D; hero movement on two axes; rallied units following the hero off a straight line need steering and spacing.
**Rejected:** 2D side-scroller (D-005).
**Revisit if:** the minimum playable version shows the 3D cost is eating the schedule before the core loop is fun.

### D-013: Lane networks vary by map; 3D and auto-aim are leans to test (2026-12-18)
Each map has its own network of lanes: the number of lanes is not fixed, and maps mix wide open areas with narrow choke points. Open areas give the **hero** freedom to roam; units still travel on lanes, and a wide lane lets them spread across its width rather than walk single file. 3D (D-012) is the working lean. Facing-direction auto-aim (D-008) is provisional: the prototype should let Micah feel it in play before it is locked.
**Why:** Micah doesn't want to be tied to a fixed lane count, and varied map shapes are a cheap source of replay variety. Keeping units on lanes, even wide ones, keeps unit AI cheap.
**Rejected:** units moving freely through open areas (brings back pathfinding, D-006).
**Revisit if:** a map idea needs units to leave the lanes.

### D-014: Vietnam-era setting; art style deferred (2026-12-18) — Superseded by D-023
The setting is a Vietnam-era jungle war, in the spirit of Commando. The setting shapes mechanics now; the art style (how it looks) is decided after the mechanics work, and the prototype uses placeholder shapes. Early ideas from the setting, all provisional: shields become **air defense** that counters enemy air units and call-ins; **tunnels** let the hero fast-travel between owned pads.
**Why:** Micah's choice. Setting drives the unit roster, counters and call-ins (helicopters, air strikes, tunnels), so it can't wait; art style can.
**Rejected:** stylized sci-fi, toy soldiers, low fantasy.
**Open:** real or fictional factions; art style. Art candidate raised 2026-12-18: the look of TUPACABRA's AI trailer "NUREMBERG" (gritty period war footage mixed with alt-history sci-fi). Not locked.
**Revisit if:** the setting makes the counter system hard to read.

### D-015: Units stay on lanes in the minimum playable version (2026-12-18)
Micah is open to units moving freely in open areas. The minimum playable version keeps units on lanes (D-013); free movement in open areas is a candidate upgrade once the core loop is fun, built so it can be added without reworking lanes.
**Why:** AI agents write movement code quickly, but free movement's real cost is debugging and tuning behavior that has to be seen in play (units stuck, clumping, jittering), which uses Micah's playtest time, the scarcest resource.
**Revisit if:** the core loop is fun and open areas feel empty without free unit movement.

### D-016: Map objectives; 12 to 15 minute matches (2026-12-18)
Each map has its own win condition: destroy the enemy base, hold most pads for a set time, destroy a key target (for example a bridge or fuel depot), or rescue and extract someone. The minimum playable version uses base destruction only. Target match length is 12 to 15 minutes (an estimate, to be tuned in play).
**Why:** varied objectives are cheap replay variety (same units and lanes, new reason to move). Growing enemy surges (D-009) already break stalemates.
**Rejected:** base destruction as the only objective forever; a territory drain counter alongside surges (two clocks at once are hard to read).
**Revisit if:** matches regularly run well outside 12 to 15 minutes.

### D-017: Three classes, three damage types, hero weapon swap (2026-12-18)
Units are one of three classes: **soft** (infantry), **armored** (tanks, APCs) and **air** (helicopters). Damage is one of three types: **bullets**, **explosives** and **flak**. Each type is strong against one class, fair against another and weak against the third, as a damage multiplier, not immunity; explosives hurt soft targets too, but fire slowly and cost more. The hero carries one weapon at a time and swaps it at an owned pad (for example, an armory). Starting multipliers are placeholders, tuned in play.
**Why:** a 3-by-3 table is learnable at a glance and deepens once surges mix classes; it costs nothing in unit AI. The weapon swap makes countering a hero decision as well as a barracks one.
**Rejected:** no damage types (strategy flattens to "build more"); five or more types (hard to read).
**Revisit if:** one damage type is always the right answer.

### D-018: Short campaign with modifiers (2026-12-18)
Progression is a campaign of 6 to 10 maps. Each map introduces one new thing (a unit, building, objective or hero weapon) and unlocks it for later maps. Any cleared map can be replayed with optional difficulty modifiers (for example, faster surges or no tunnels) for a better score.
**Why:** one new thing per map delivers "easy to learn, deep over time"; modifiers multiply replay for almost no build cost.
**Rejected:** roguelite runs (needs a large, balanced upgrade pool; a candidate for a later version or the second game); no progression.
**Revisit if:** players finish the campaign and stop, with modifiers unused.

### D-019: The enemy has a commander brain (2026-12-18)
The enemy is run by a rule-based commander that makes decisions, not only a fixed script: which lane to surge, which pads to retake, what to build on its pads, and how to answer the player's army (for example, more rockets when the player builds tanks). Maps still set its starting pads, budget and personality. The minimum playable version uses a scripted surge list; the commander is the next layer, built on the same surge system.
**Why:** Micah finds a deciding opponent more fun. Commander decisions sit above unit movement, so they don't add pathing cost; the real cost is tuning it to feel fair and beatable.
**Rejected:** scripted-only enemy for the full game.
**Revisit if:** the commander feels unfair or unreadable, or tuning it eats the schedule.

### D-020: Money comes from owned pads (2026-12-18)
Income comes from owned pads plus a small base trickle. Kills pay nothing.
**Why:** makes territory the economy and keeps attention on the map. Easy to adjust later.
**Revisit if:** players turtle on a few pads and still win.

### D-021: Only the hero captures pads (2026-12-18)
The hero captures a pad by standing on it, uncontested, for a few seconds. Enemy units retake pads by walking onto them. What capturing involves beyond that is open for more depth.
**Why:** keeps the hero central to every strategic move.
**Revisit if:** capturing feels like waiting rather than playing.

### D-022: Hero respawns at base (2026-12-18)
When the hero dies, they respawn at the base after a delay that grows each time. No game over from hero death.
**Why:** dying costs time and presence on the field without ending the match.
**Revisit if:** death feels meaningless or too punishing.

### D-023: Near-future America under a militarized religious sect (2026-12-18)
Supersedes D-014. A militarized religious sect has taken over the United States and rebuilt its cities as a temple-state: brutalist megastructures, monumental statues, white-spired temples, clergy and bureaucracy. The player leads a remnant US strike force fighting back. The sect is invented, with its own name, beliefs and symbols, and does not depict a real church. Confirmed by Micah: some Mormon aesthetic is welcome as inspiration (white spires, temple squares, orderly bureaucracy), but the game distances itself from the real religion, since the sect's militarism doesn't match it. Working art direction (not locked): monumental brutalist-industrial realism from TUPACABRA's "TEMPLES" clip, simplified for a solo build: blocky concrete, fog, desaturated grays and steel blues, warm color rationed to gameplay focal points (team colors, pads, call-in targets).
Setting maps onto the mechanics: freeways and overpasses are lanes, interchanges are lane networks, plazas are open areas, metro and underpasses are tunnels, hovering craft are the air class.
**Why:** Micah's choice; the temple-state fills the vibe of the reference clip. Rationed warm color keeps gray-on-gray battles readable.
**Rejected:** Vietnam-era jungle; Antarctica 1947; a Reich-descended regime; time-travel campaign (multiplies art cost).
**Revisit if:** the look can't stay readable at gameplay distance, or the statue and reflection work outgrows the art budget.

### D-024: Engine is Godot 4.8 with GDScript (2026-12-18)
Pointer: `docs/adr/0001-godot-gdscript.md`.
