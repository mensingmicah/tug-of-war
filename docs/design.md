# Tug of War (working title): design

_Approved by Micah, 2026-12-18. Decisions are numbered D-001 to D-023 in `docs/decisions.md`; terms are defined in `CONTEXT.md`._

## Pitch

A near-future America has fallen to a militarized religious sect that rebuilt its cities as concrete temple-states. You are the commander of a remnant US strike force, fighting on foot through fog-bound freeways and monumental plazas. You capture pads, build on them, and lead the squads they produce in pushes toward the sect's base, while its commander sends growing surges back at you. Easy to pick up: move, shoot, stand on a pad, lead a push. Deep over time: which pads to hold, what to build, when to save up, and which front to be on.

## Pillars

1. **The hero is the command.** Every strategic act happens through the hero's body: capturing, building, rallying, leading the push.
2. **Send now or save up.** The core decision is when to commit your army.
3. **Readable at a glance.** Three unit classes, three damage types, and a gray world where only gameplay things carry warm color.
4. **Cheap unit AI.** Units live on lanes. Depth comes from map shape and decisions, not from movement simulation.

## Setting and tone (D-023)

Monumental brutalist-industrial realism, simplified for a solo build: blocky concrete megastructures, carved statues, white-spired temples, overpasses in fog, desaturated grays and steel blues. Warm color is rationed to gameplay: amber for your side, red for theirs, beacons on call-in targets. The tone is restrained and ominous; the combat is crisp. The sect is invented: its own name, beliefs and symbols. It borrows some Mormon aesthetic (spires, temple squares, orderly bureaucracy) and keeps clear distance from the real religion.

The setting maps onto the mechanics: freeways and overpasses are lanes, interchanges are lane networks, plazas are open areas, metro lines and underpasses are tunnels, hovering craft are the air class.

## Core loop

**Moment to moment (seconds):** move the hero, fight in the direction you face, stand on a pad to capture it, choose its building, rally nearby squads.

**Match (minutes):** capture pads, which grow income and production; barracks fill with units up to a cap; decide when to push and down which lane; survive the enemy's surges, which grow every 60 to 90 seconds; break the objective.

**Campaign (sessions):** each map adds one new thing to your kit; replay cleared maps with modifiers for a better score.

## Controls (D-008)

PC first (D-007), on keyboard or gamepad. No mouse aiming. About six inputs:

| Input | Does |
|---|---|
| Move | Hero moves freely in 3D |
| Jump or dodge | Movement skill (exact verb to settle in prototype) |
| Attack | Fires the current weapon at the nearest target in front of the hero |
| Ability | Uses the bought call-in |
| Interact | Hold on a pad to capture; press on an owned pad to build, swap weapon or enter a tunnel |
| Rally | Tap: nearby squads follow you. Hold: send them charging down the lane you face |

Auto-aim is provisional (D-013). The prototype carries a toggle between auto-aim and manual aim so Micah can feel both before it is locked.

## Key mechanics

**Hero.** Carries one weapon at a time: rifle (bullets), launcher (explosives) or flak gun (flak). Swaps at an owned armory (D-017). On death, respawns at base after a delay that grows each time; no game over (D-022).

**Pads.** Fixed spots on lanes. Only the hero captures them, by standing on an uncontested pad for a few seconds; enemy units retake pads by walking onto them (D-021). Each owned pad pays income and holds one building (D-020).

**Buildings.**

| Building | Does |
|---|---|
| Barracks | Trains soft infantry (bullets) |
| Motor pool | Trains armored vehicles (explosives) |
| Helipad | Trains hovering gunships (air) |
| Air defense | Flak umbrella against air units and call-ins |
| Armory | Hero weapon swap |
| Tunnel entrance | Hero fast travel between owned tunnel pads (D-014, kept by D-023) |

**Production (D-011).** Each production building trains its own unit type automatically while you have money, in its own line: heavy units cost more and take longer. Ready units wait at the building up to a cap; a full building wastes production (D-010).

**Holding and pushing (D-009, D-010).** Your units gather at your forward-most pad instead of marching out. Trickle them out, or save up and lead one big push. Holding costs you: caps waste production, and while you hold, enemy surges push the front back and take pads.

**Lanes and maps (D-006, D-012, D-013, D-015).** Each map has its own lane network: wide stretches where units spread out, choke points where they bunch up, open plazas where the hero roams. Units always travel on lanes; rallied units follow the hero along them. Free unit movement in open areas is a later upgrade, not in the first build.

**Counters (D-017).** Unit classes: soft, armored, air. Damage types: bullets, explosives, flak. Starting multipliers (placeholders):

| | Soft | Armored | Air |
|---|---|---|---|
| Bullets | 100% | 15% | 50% |
| Explosives | 100% | 150% | 25% |
| Flak | 50% | 15% | 200% |

Explosives fire slowly and cost more, so bullets stay the efficient answer to infantry.

**Call-ins (D-011).** Hero abilities bought and triggered directly, such as a gunship strafing run or a mortar barrage. They never follow the hero. Enemy air defense can counter them.

**Enemy commander (D-019).** A rule-based opponent that chooses which lane to surge, which pads to retake, what to build, and how to answer your army. Each map sets its starting pads, budget and personality. The first build uses a scripted surge list; the commander is the next layer on the same surge system.

## Pacing and win conditions (D-009, D-016)

Target match length: **12 to 15 minutes** (estimate, tuned in play). The match is continuous. The enemy surges every 60 to 90 seconds, and surges grow, so the clock forces a result and stalemates break. Your side has no clock: you choose when to push.

Each map has its own objective: destroy the enemy base, hold most pads for a set time, destroy a key target, or rescue and extract someone. Expected swings: two or three per match, as surges and pushes trade pads.

## Progression (D-018)

A campaign of 6 to 10 maps, each introducing one new thing and unlocking it for later maps. A first sketch:

1. **Overpass:** capture, barracks, push. Destroy the base.
2. **Interchange:** motor pool and armor; the launcher.
3. **Line 4:** tunnels.
4. **Airspace:** helipads, air defense, the flak gun.
5. **Archive:** destroy a key target.
6. **Temple Square:** hold most pads for a set time.
7. **Extraction:** rescue and get out.
8. **The Temple:** final assault on the sect's seat.

Cleared maps replay with optional modifiers (faster surges, no tunnels, double enemy air) for score.

## Unit AI budget

The main scope risk (D-003), and how this design contains it:

- **Movement:** units follow lane paths with a sideways offset for width. No pathfinding.
- **Targeting:** nearest enemy in range on the same lane. Units pass through each other (no collision between units).
- **Commands:** two (follow the hero along lanes; charge forward).
- **Enemy decisions:** scripted first, then a rule-based commander that issues the same commands.
- **On screen:** target about 80 active units across both sides (a guess, to be checked in the prototype).

## Minimum playable version

The smallest build that proves the fun: does leading a saved-up push feel good, and is "send now or save up" a real decision?

- One gray-box map: two lanes crossing at a middle pad, five pads, two bases.
- Hero: movement, rifle and launcher, auto-aim with a manual-aim toggle, respawn.
- Pad capture, pad income, a money display.
- Two buildings: barracks (soft) and motor pool (armored), with caps.
- Rally (tap) and push (hold).
- Two classes and two damage types from the table.
- Scripted enemy surges that grow over time.
- Win by destroying the enemy base; lose if yours falls.
- All stats in one editable data file, for tuning.

No art beyond colored shapes, no audio beyond placeholder sounds, no menus beyond start and restart.

## Cut list (not now)

Free unit movement in open areas (later upgrade, D-015). Enemy commander brain (next layer after the minimum version). Air class, helipad, air defense and flak (campaign map 4). Tunnels (map 3). Call-ins. Objectives other than base destruction. Campaign and modifiers. Mouse aim (unless the toggle wins). Roguelite runs. Multiplayer. Phone or console. Upkeep costs. A shared buy queue. More than three damage types. Story beyond short briefing text. Unit veterancy. Building anywhere other than pads. Destructible environments. Wet reflections and dynamic weather. Procedural maps. Time travel.

## Candidate GitHub issues

1. **Choose engine and platform:** compare options against this doc's platform needs; record an ADR.
2. **Gray-box test map:** two lanes crossing at a middle pad, five pads, two bases.
3. **Hero movement and camera:** free 3D movement, jump or dodge, a camera that keeps the nearby lane readable.
4. **Hero attack with aim toggle:** facing-direction auto-aim and manual aim, switchable for playtesting.
5. **Pad capture:** hold to capture when uncontested; enemy units retake by walking on.
6. **Economy:** pad income, base trickle, money display.
7. **Production buildings with caps:** barracks and motor pool train on their own lines and stop at the cap.
8. **Lane movement and targeting:** units follow lane paths with width offset and attack the nearest enemy in range.
9. **Rally and push:** tap to follow the hero along lanes, hold to charge.
10. **Damage table:** classes, damage types and multipliers from the data file.
11. **Scripted enemy surges:** timed, growing surge list per map.
12. **Win, lose and respawn:** base destruction, hero respawn with growing delay, restart.
13. **Tuning data file:** every unit, building and timing number in one editable file.
14. **First playtest pass:** play ten matches and record whether holding versus sending is a real choice.

## Open questions

Tracked in `docs/open-questions.md`.
