# White Meridian (working title): design

_Approved by Micah 2026-12-18; revised the same day after an outside review (D-025 to D-033). Decisions are numbered in `docs/decisions.md`; terms are defined in `CONTEXT.md`. This describes the game as it is now, and changes with it (`AGENTS.md`, definition of done). Features not yet built are marked in the cut list._

## Pitch

A near-future America has fallen to a militarized religious sect that rebuilt its cities as concrete temple-states. You command a remnant US strike force, fighting on foot across fog-bound freeways and monumental plazas. You claim pads, build on them, and lead the squads they produce in pushes toward the sect's base, while the sect does the same to you under the same rules. Easy to pick up: move, shoot, claim a pad, lead a push. Deep over time: which pads to hold, what to build, when to commit, and which front to be on.

## Pillars

1. **The hero is the command.** Claiming, building, rallying and charging all happen through the hero.
2. **Send now or save up.** The core decision is when to commit your army, read against the enemy's visible strength.
3. **Readable at a glance.** Three unit classes, three damage types, and a gray world where only gameplay things carry warm color.
4. **Cheap unit AI.** Units find their own way round simple terrain on a flat plane (D-035). Depth comes from decisions, not movement simulation.

## Setting and tone (D-023, D-034)

**Style guide (2026-12-23, Micah's pick; decision log entry pending in #31).** This replaces the stylized gray-box look of D-033 and the charcoal palette of D-034 wherever they differ.

- **Feel:** a grounded, gritty near-future war with tech only a little ahead of today. Realistic lighting and photo-scanned, worn textures, not stylized shapes. References: The Ascent, Helldivers 2, Iron Harvest and Dune: Spice Wars, with less color. Nothing glows except lights, fire and effects. A few spectacular moments (fire, blasts, strikes) carry the fun.
- **Maps:** the first map is the sect's frontier in the high desert of the American West, in harsh daylight: dust, dry ground, wrecks and fortified compounds of blast walls, sand barriers and watchtowers. The sect still marks it as theirs: white spires on the horizon, dead-straight roads and numbered precinct markers. A later map is the foggy temple city of brutalist freeways, concrete and spires, so the campaign builds from the frontier to the heartland.
- **Sides:** Task Force Danbury wears worn, mismatched gear in sand and tan with small amber marks. The Called are clean and uniform, like a parade army: long charcoal coats, charcoal helmets with dark visors and chest plates, crimson collars, cuffs and armbands, no grime. White marks rank: the first soldier of each enemy squad is an officer in a white coat, helmet and plates, and the enemy commander on the field (the Proctor) wears white with a white cloak and a crested helmet. Their buildings are pale stone and concrete. Machines follow the same split: ours are worn olive drab with small amber lights; theirs are smooth, enclosed and spotless in charcoal with thin crimson trim, and only the commander's tank is white. A captured machine is repainted but keeps its shape.
- **Builds:** the PC build is the visual target; the browser build is a lighter version of the same look. The camera sits closer and lower than before (#65).

The sect is invented: its own name, beliefs and symbols. It borrows some Mormon aesthetic (spires, temple squares, orderly bureaucracy) and keeps clear distance from the real religion.

## World and factions (D-034)

This section is naming, briefing flavor, and palette and silhouette direction. It adds no art scope beyond the styled gray-box vibe pass.

**The sect: Church of the Third Calling** ("the Called" in everyday and radio speech). An invented, militarized near-future American religious movement that replaced the federal order with monumental temple-states. It calls old America "the Crooked Age", a time of moral and structural drift, and treats straight avenues, numbered precincts, spotless concrete and monumental sacred architecture as proof of divine alignment. Before force, paired envoys called Surveyors arrive to catalog addresses and offer peaceful compliance; refusal is processed as a structural defect to be cleared. It borrows select architectural and civic cues (white spires, temple squares, orderly bureaucracy, paired envoys) and distances itself completely from any real church.

**The sect's army: Civil Vigil.** A total-state fusion of creed, bureaucracy and modern military, with one austere, centralized design language across civic offices, uniforms and hardware. No real-world hate imagery and no glossy sci-fi armor.

- **Infantry (Linekeepers):** grounded near-future tactical gear over tailored, austere silhouettes. Clean charcoal coats and helmets with dark visors, crimson trim, officers in white (style guide above). No camouflage: built to be seen and obeyed.
- **Ground armor (Motor Pool):** grounded tracked or wheeled armored vehicles in matte concrete gray, bold white stenciled precinct numbers (`04`, `20`), crimson tactical stripes.
- **Air class (Helipad):** sleek white-and-charcoal hovering gunships with hot orange-red thruster plumes, the one overt near-future leap against grounded streets.
- **Ranks:** Linekeeper (infantry), Surveyor (paired civic envoys; briefing and lore only), Draftsman (armor and heavy weapons), Proctor (the enemy commander on the field, see Enemy), Chief Architect (the sector-level enemy commander, voiced by the enemy AI in briefings).
- **Symbols** (1 to 3 primitives each, readable from the camera):
  - **Plumb Needle:** a tall vertical white bar pierced by a solid crimson diamond. Bases, banners, monumental facades.
  - **Twin Bars:** two parallel vertical stripes. Armor roofs, hovercraft hulls, barricades.
  - **Split Square:** a hollow square bisected vertically by a glowing crimson line. Ground capture pads.

**The player's force: Task Force Danbury.** A lean, combined-arms remnant US strike force fighting back along the old highway and transit corridors, with a grounded modern-military silhouette. Named for Thomas Jefferson's 1802 letter to the Danbury Baptist Association, which made "a wall of separation between church and state" famous. Visual cue: high-visibility amber flares, tactical visors, pad beacons and bold amber chevrons cutting through desaturated fog.

**World architecture: grafted, not erased.** Near-future secular America is still there underneath: modern apartment blocks, dark glass office towers, wet highways, industrial corridors, subtle cyberpunk signage and lighting. The Called bolted colossal numbered concrete pylons, sky-bridges, white spires and ancient-inspired monuments (stepped sanctuaries, classical colonnades, colossal facade statues) directly over and beside the existing cities.

**Biomes.** The high-desert frontier (first map); overcast brutalist freeways; modern near-future urban districts with a light cyberpunk edge; dark-green forested hills and manicured temple grounds set against gleaming white spires.

**Landmark hook.** Stepped ancient-style sanctuaries, such as a central Founding Sanctum or Tribunal set against a wall of modern skyscrapers, are the high-contrast centerpieces for late-campaign destroy-key-target and final-assault maps (map 6, The Temple).

**Scope rule.** Playable arenas stay flat-plane (x, z) roads, plazas and parkland with blocky silhouettes. Colossal statues, skyscraper walls and towering sky-bridges live only as fogged horizon and map-border backdrops, never in the play space (D-026, D-033).

## Camera and space (D-026)

The world is rendered in 3D, but all gameplay happens on a flat ground plane (x, z), seen from a camera that never turns, so up on screen is always toward the enemy. By default it sits close and low behind the hero, for the fight. Zoomed out (scroll, or C to jump) it rises to a steep view of the field, for command. It leans toward where the player aims, and walls or buildings that hide the hero or nearby troops turn see-through. Arrows at the screen edge point to threats and the nearest free pad out of view. No vertical combat. No overpasses or bridges with walkable lanes underneath. Megastructures frame the map edges and the distance and never block the camera's view of play.

## Maps

Two so far, picked on the start screen. Both are open ground, the same turned half way round, and win by destroying the enemy base.

- **Open battlefield:** the desert. Ridges, ruins and canal crossings make the choke points.
- **Temple city:** street fighting in the Called's capital, in the rain, under a sheer precinct wall with colossal crimson banners, elevated freeways along both sides and the temples above it in fog. Wet streets mirror the walls and a few crimson, amber and cold white lights. Concrete bastions, colonnades, stepped sanctuaries, checkpoints and burnt buses make streets and alleys; the temple square in the middle is the big open space, with reflecting pools that stop movement but not shots. The camera looks lower here than on the desert, so the wall and skyline are in view.

## Core loop

**Moment to moment (seconds):** move and dash, aim and fire, swap weapons for the target, claim neutral pads, rally squads, charge.

**Match (5 to 8 minutes):** claim pads for income; spend on production buildings, which fill with free units up to a cap; read the enemy's caps and your own; commit a push at one pad or hold; break the objective.

**Campaign (sessions):** each map adds one new thing to your kit; replay cleared maps with modifiers for a better score.

## Controls (D-007, D-029, D-027)

PC first, keyboard and mouse or gamepad. It also runs in a desktop browser (`web/README.md`).

| Input | Keyboard and mouse | Gamepad | Does |
|---|---|---|---|
| Move | WASD | Left stick | Hero moves on the ground plane |
| Aim | Mouse cursor (raycast to ground) | Right stick | Manual aim |
| Fire | Left click | Right trigger | Fires the current weapon |
| Zoom | Mouse wheel | None yet | Moves the camera closer or farther |
| Dash | Space | A | Ground dash on cooldown; in a tank, a ram |
| Swap weapon | Q | Y | Next unlocked weapon, with a short equip delay |
| Ability | E | Left bumper | Calls an artillery strike where you aim, for money |
| Interact | F | X | Build or upgrade; fire, leave or take a cannon; get in or out of a tank. Standing on a neutral pad claims it |
| Build | 1 to 4 on an own pad with room, or at the main base, or click a card | X | Puts up that building or buys that upgrade |
| Pick a squad | 1 to 9, Tab, or its card | None yet | Selects one building's troops |
| Send the squad | Right click, or click the minimap | None yet | The selected squad goes there and holds it; X cancels its order |
| Rally | R (hold: Rally Horn) | B (hold: Rally Horn) | Nearby ready units follow you; hold calls all ready units map-wide |
| Attack a target | Right click on an enemy | Left trigger | The troops a right click would send go and kill that enemy first |
| Charge | Right click | Left trigger | Following squads charge the pad or base you aim at, then on toward the enemy base (with no squad picked) |
| Buy troops | G for riflemen, T for a tank, or their buttons (hold to keep buying) | None yet | They come out of your buildings and join your squads |
| Pause | Esc or P | Start | Resume, restart, map, difficulty, volume, camera shake |

Key bindings are a starting point, set in the input map.

## Key mechanics

**Hero (D-031, D-032).** An action-commander: strong enough to beat a small squad or snipe priority armor, not strong enough to solo a full push. Starts with the rifle (bullets). Respawns at base after 4 s, plus 2 s per death, capped at 10 s. Heals after a few seconds out of a fight.

**Weapons and the Armory (D-029).** The Armory is a paid unlock at your main base, not a pad building. It unlocks the Launcher (explosives) and Flak gun (flak) for the match. Once unlocked, swap any time with a short equip delay.

**Weapon drops.** Crates with a special weapon parachute onto contested ground through the match, about as far from one base as the other, announced and marked on the minimap before they land. The first to touch one gets it straight in hand, with limited ammo and no Armory needed. Three so far: the Scattergun (a fan of pellets, shreds infantry up close), the Missile Rack (three homing missiles a shot, best on armor) and the Autocannon (rapid fire that also hurts armor). The hero carries one at a time, can swap away and back, and loses it when the ammo runs out or on death. The Proctor goes for them too, and an alert says when it gets one.

**The tank.** Bought at the main base, one per side at a time, and driven by the hero in the usual top-down view. It has a big gun, crushes infantry and takes the hits for its driver, but turns before it moves. Destroyed, it throws the driver out hurt; left empty, either hero can take it. It is repaired at home. The answers to it are explosives: rockets, cannons, strikes, armor, base turrets (which switch to armor-piercing rounds) and the other side's tank.

**Pads (D-028).** Fixed spots on the map. Most are bases with three building slots, so a player mixes troops, money and defense; the small outlying ones hold one building. Each owned pad pays income. Enemy buildings have health, and destroying the last one neutralizes the pad. Only the hero claims a neutral pad (by standing on it for a moment) and builds on it. A pad with nothing standing on it can be claimed straight from its owner. Depots are pads off the direct route that pay double.

**Money (D-020, D-025).** Income comes from owned pads plus a small base trickle. A side that holds fewer pads gets a little extra, so one lost clash doesn't decide the match, pads past the first few pay less, and a destroyed building pays part of its price back. The hero earns a bounty for its own kills. Money is spent only on deliberate actions: pad buildings, upgrades, demolish-and-rebuild swaps, Armory unlocks and call-ins. Each building trains a few units for free; more cost money (see Reinforcements). Each pad building can be upgraded once: a bigger cap, faster training, more health and a guard turret.

**Buildings.**

| Building | Where | Does |
|---|---|---|
| Barracks | Pad | Trains soft infantry (bullets) for free on a timer, up to its cap |
| Motor pool | Pad | Trains armored vehicles (explosives), slower, up to its cap |
| Supply Post | Pad | Earns money; trains nobody |
| Cannon | Pad | Shells attackers. A hero of its side can fire it by hand, stronger and farther. Killing the crew silences it, and then either hero can take it |
| Shield Dome | Pad | Covers its whole pad: stops enemy shots, strikes and vehicles, but infantry can walk in and destroy the generator |
| Helipad | Pad | Trains hovercraft gunships (air), up to its cap |
| Air defense | Pad | Flak umbrella against air units and call-ins |
| Tunnel entrance | Pad | Hero fast travel between owned tunnel pads |
| Home Guard | Main base | Trains infantry for free, faster the more pads its side is behind |
| Armory | Main base | Paid unlock for the Launcher and Flak gun |
| Supply Works, Heavy Turrets, Thick Walls | Main base | One-time upgrades: more money, stronger rebuilt turrets, a tougher base |
| Defensive turrets | Bases (optionally pads) | Light fire, so trickles harass but a real push is needed to break through |

**Production and holding (D-010, D-025, D-027).** Production is free and timed. Ready units wait in formation slots at their own building, safe until committed. A full building wastes production time, which is the cost of holding. A new building's first few units arrive at once. Each building's living troops, and each side's whole army, have a limit, so a lead can't turn into endless numbers. Waiting troops go after enemies that come near and then return to their post.

**Squad orders.** All the troops one pad trains, and the Home Guard, are a squad. Without an order they gather at the front, just ahead of the owned pad nearest the enemy base, so new troops never pile up at home. Right click with nobody following sends every squad at once. The player picks one and sends it to any spot to hold; units it trains later follow. This decides which troops go where.

**Aimed orders.** The same right click on an enemy names it: those troops go after that one, ignoring nearer enemies, until it is dead. Following troops then come back to the hero (Rally calls them off early); squads hold the ground where it stood. A ring shows what a click would name, and a red ring and arrow mark what is under attack.

**Shield domes.** A dome never wears down, and its owner's troops shoot out of it freely, so shelling it is useless and tanks alone can't take the pad. The answer is to walk in with a squad: inside, nothing stops their shots, and rifles are enough for the generator. Troops outside don't waste shots at what is under a dome; infantry keeps walking until it is in, and armor waits at the edge or drives round. That includes a hero's tank, so its driver has to get out. The enemy raises domes too, sooner when it is behind, and sends its infantry for yours.

**Rally and Charge (D-027).** Rally pulls ready idle units within a generous radius to form up and follow the hero; holding it (or its on-screen button) sounds the Rally Horn and calls everyone map-wide. Charge sends following squads to the pad or base the hero aims at, then on toward the enemy base (D-035).

**Open ground and movement (D-035, D-030).** Maps have no lanes. Terrain makes the choke points: ridges, ruins and city blocks block movement and shots, canals block movement only, and bridges or gaps are the ways through. Units find their own way round it. Units hold formation slots while waiting or following and use light personal-space separation in combat, with no unit-to-unit physics.

**Reinforcements.** What saving up is for. Free troops are a thin garrison; money buys the army. Either side can buy riflemen, and tanks with a Motor Pool, at any time and as many as it can pay for, up to one limit on the whole army. They pour out of every building that trains that kind, so more buildings turn an army out faster. Spending little by little gives a trickle, and saving gives a flood. There is no attack button: the player raises the army and sends it. Main bases are dug in and take full damage only while an enemy army stands next to them, so raids win pads and armies win matches. The enemy saves too, and while it does it stops raiding and expanding, which is the lull before the storm. Then it spends everything at once, horns warn the player, and it marches with all it has. Later, each side gets one very expensive machine to weigh against a crowd of troops.

**Counters (D-017).** Unit classes: soft, armored, air. Damage types: bullets, explosives, flak. Starting multipliers (placeholders, tuned in play):

| | Soft | Armored | Air |
|---|---|---|---|
| Bullets | 100% | 15% | 50% |
| Explosives | 100% | 150% | 25% |
| Flak | 50% | 15% | 200% |

Units target the nearest enemy within weapon range on the ground plane, unless terrain hides it (D-030, D-035).

**Call-ins (D-011).** Hero abilities bought and triggered directly, with a warning on the ground so either side can get out of the way. The only one so far is the artillery strike, which both sides can use. Air defense will counter call-ins once it exists.

**Enemy (D-031).** The sect plays by your rules: pads, income, buildings, free timed production up to caps. A rule-based AI builds on its pads, holds ready troops until cap or a push threshold, and launches pushes or scrambles defense based on the board. It picks weakly held targets, flanks, raids, and pulls back from fights it is losing. From early on it also sends hunting squads after the hero, bigger as the match goes on, so standing still is never safe. Its commander, the **Proctor**, is on the field: it has to walk to a pad to claim or build, and while it is dead the sect does neither. With nothing to claim or build it goes after a weak pad or the player. It buys and drives a tank too, and when the player is in one, the sect puts anti-armor first. Easy, Normal and Hard change only the sect's income, training speed, aim, how long it waits before its first attack and how hard it hunts. Each map sets its starting pads, budget and personality.

**Readability (D-031).** World-space cap pips over both sides' production buildings (so you can read an incoming push off the board), unit state indicators (idle, following, charging), health bars on bases, buildings and armored units, and unmistakable pad ownership markers. During the match, one-line tips teach the basics and go away once done; some wait for the moment they are useful. Build cards say what each building does and what it is good and bad against. A bar at the top shows how the whole match is leaning. A minimap and short alerts cover what is off screen: a lost pad, an incoming push, a base under attack.

**The Juggernaut.** Once a match, about two and a half minutes in, a giant walking war machine from before the sect comes in from the east or west edge, announced and marked on the minimap. It attacks both sides. It walks to the middle, then goes for the pads of whoever is ahead, but never for a main base. Its shells mark the ground before they land and it stamps on a crowd at its feet. Bullets barely scratch it until it stops to cool: then its vents glow and everything hurts it more. A shield dome stops its shots, but it can walk in under one. When it falls, the side that holds the ground at the wreck restarts it, and it walks at the other base. By then its reactor is failing, so it burns out and blows up, hurting anyone near. The sect sends troops at it and at the wreck.

## Pacing and win conditions (D-032)

Target match length: **5 to 8 minutes**. Both sides play by the same rules; pressure comes from reading the other side's caps and turrets, not from a clock. Two reusable win conditions: destroy the enemy base (or a key target), and hold a majority of pads for a set time.

## Progression (D-018, D-032)

A campaign of 5 to 7 maps, each introducing one new thing and unlocking it for later maps. A first sketch:

1. **Overpass:** claim, barracks, rally and charge. Destroy the base.
2. **Interchange:** motor pool, armor, the Armory and Launcher.
3. **Line 4:** tunnels.
4. **Airspace:** helipads, air defense, the Flak gun.
5. **Temple Square:** hold a majority of pads.
6. **The Temple:** final assault on the sect's seat, with a key target.

Cleared maps replay with optional modifiers (faster enemy production, no tunnels, double enemy air) for score.

## Unit AI budget (D-003, D-030)

- **Movement:** routes found on a coarse grid round box-shaped terrain, on a flat plane (D-035). No navigation mesh.
- **Spacing:** formation slots while waiting and following; light separation in combat; no unit-to-unit physics.
- **Targeting:** nearest enemy in weapon range on the ground plane that terrain doesn't hide.
- **Commands:** Rally (follow the hero), Charge (to the pad or base aimed at, then the enemy base).
- **Enemy decisions:** a rule-based AI issuing the same commands as the player.
- **On screen:** target about 80 active units across both sides (a guess, checked in the prototype).

## Minimum playable version

The smallest build that proves the fun: does reading the enemy's caps and deciding "send now or save up" create real tension, and does leading a push feel good?

- One flat-plane map: open ground with terrain choke points (D-035), two bases, a fixed high-angle camera.
- Hero: movement, dash, manual aim, rifle and launcher with on-the-fly swap, capped respawn.
- Pad income, base trickle, money display; paid main-base Armory unlock for the launcher.
- Building on neutral pads; enemy pad buildings with health; light base turrets.
- Barracks (soft) and motor pool (armored), free timed production up to caps, formation waiting.
- Rally (with Rally Horn) and Charge.
- Two classes and two damage types from the table; spatial targeting; soft separation.
- A minimal symmetric rule-based enemy.
- Readability: cap pips on both sides, unit states, health bars, pad ownership markers.
- Win by destroying the enemy base; lose if yours falls; quick restart.
- One styled gray-box vibe pass (below).
- All stats in one editable data file, for tuning.

### Styled gray-box vibe pass (D-033)

_Historical: the style guide under Setting and tone replaced this look in December 2026._

One pass, on the same build track, after the map, hero and units move and before the first playtest. No custom 3D modeling and no parallel art work on gameplay scenes.

- **Atmosphere:** heavy desaturated steel-blue fog, one low-angle directional light with crisp shadows, subtle glow.
- **Palette:** dark-green matte parkland ground, pale monolith slabs at the map edges (never blocking the camera), amber (player) and crimson (enemy) emissive accents only on gameplay objects.
- **Silhouettes:** 2 to 4 primitives per class, no rigging. Infantry as a block figure with a glowing visor bar; armor as a low wide hull with a rotating turret box; production buildings as chunky bunkers with glowing vertical cap pillars.
- **Feedback:** glowing tracers, rocket trails, brief white hit flashes, simple muzzle and explosion flashes.
- **Faction read (D-034):** apply the World and factions palette to the same primitives, with no new models or textures. Linekeepers charcoal with a white helmet band and crimson trim; sect armor concrete gray with a crimson stripe; Task Force Danbury units with amber visors and chevrons; enemy pads marked with the Split Square and the enemy base with the Plumb Needle, each built from flat primitives. Stenciled precinct numbers and the air class wait until after the MVP.

If visual work is ever split onto its own branch: keep it inside `res://art_kit/` (environment presets, shared materials, backdrop props, visual-only unit and building scenes with fixed bounding boxes facing -Z), and never edit gameplay scripts, colliders or the main map scenes from there.

## Cut list (not now)

Lanes (D-035). Air class, helipad, air defense and flak (map 4). Tunnels (map 3). Call-ins beyond the artillery strike. Hold-the-pads objective. Campaign and modifiers. Auto-aim. Jump. Vertical combat and walkable overpasses. Scripted clock-driven surges. Rescue and escort objectives. Roguelite runs. Multiplayer. Phone or console. Upkeep costs. More than three damage types. Story beyond short briefing text. Unit veterancy. Building anywhere other than pads. Destructible environments. Wet reflections and dynamic weather. Photorealism and detailed statues. Procedural maps. Time travel.

## Prototype issues

Filed on GitHub under the **2. Prototype** milestone, in execution order.

## Open questions

Tracked in `docs/open-questions.md`.
