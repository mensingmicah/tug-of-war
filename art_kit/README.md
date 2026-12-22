# Art Kit (`res://art_kit/`)

Visual-only stylized brutalist kit: the styled gray-box vibe pass (D-033, issue #15), raised to a finished-game look in the visual upgrade pass (2026-12-19). No gameplay scripts, physics, or colliders live here.

## Environment

- `environment/temples_environment.tres` — `Environment` preset, overcast dusk: procedural steel-blue sky for ambient light and reflections, AgX tonemapping, SSAO and SSIL for contact shadows and bounce light, screen-space reflections on wet concrete, volumetric fog (sun shafts, lamp cones) over depth fog, HDR glow (threshold `1.0`, so only emissive accents bloom), mild contrast and saturation.
- `environment/temples_lighting.tscn` — Drop-in `WorldEnvironment`, a warm low `Sun` (38° up, soft 4-split shadows, lights the volumetric fog) and a weak cool `SkyFill` from the other side.
- `scripts/browser_look.gd` (class `BrowserLook`, in the lighting scene) — browser builds only: swaps in an environment without the effects the Compatibility renderer lacks, and lowers render resolution on slow computers. It removes itself on PC. New effects need a check in both renderers.
- `project.godot` sets MSAA 2x plus FXAA, anisotropic filtering, 8K directional shadows and soft-shadow quality. These are the expensive knobs if a PC struggles: volumetric fog, SSIL, SSR, then SSAO.

## Map dressing (`scripts/map_dressing.gd`, class `MapDressing`)

`GameMap` calls it while building a map. Everything is seeded, so a map looks the same every run.

- `build_ground()` — the ground plane, the play area plus 260 m of margin, with `shaders/ground.gdshader`: mottled grass, dry and dirt patches, damp glossy spots, gravel shoulders and worn dirt beside the lanes, and trampled rings round the sites (lane segments and site centres are passed in as uniforms).
- `lane_material()` — `shaders/lane.gdshader` per lane strip: poured concrete panels with seams, worn painted edge and centre lines, tire tracks, cracks and reflective puddles. `add_curbs()` adds low curbs that stop short of the sites.
- `dress()` — conifers and broadleaves in clumps (sparse between the lanes, dense in the margins), rocks, 14k grass tufts (`shaders/foliage.gdshader`, wind sway), jersey-barrier runs and highway lamps with cool downlights along the lanes (every fifth lamp dead), and a skyline of brutalist towers (`shaders/tower_windows.gdshader`, lit window grids) and white spires with crimson beacons beyond the sides and far end. Nothing goes beyond the player base (+Z) or within `LANE_CLEAR`/`PAD_CLEAR`/`BASE_CLEAR` of play.

## Open map terrain (`scripts/terrain_visuals.gd`, class `TerrainVisuals`)

`GameMap` calls `build()` for a map whose data has `terrain` (the open battlefield): faceted rock ridges, roofless ruins, walled canals and flush bridge decks, each filling its gameplay box and kept low so the camera sees behind it. On such a map `MapDressing` draws no lanes, lamps or barriers and keeps trees and rocks out of the play area, because anything there that looks solid should be solid.

## Animation (`scripts/gait.gd`, class `Gait`)

A `Gait` child in a unit or hero scene watches how fast the piece moves and swings its hip and shoulder pivots, bobs `Body`, and breathes at idle. With `vehicle = true` it adds engine shudder and a nose dip instead.

## Shared Materials (`materials/`)

| File | Role |
|---|---|
| `mat_concrete_dark.tres` | Dark matte concrete (lanes, primary unit/bunker hulls) |
| `mat_concrete_mid.tres` | Mid-tone matte concrete (secondary silhouette contrast) |
| `mat_parkland_ground.tres` | Dark-green matte parkland ground |
| `mat_monolith_pale.tres` | Pale sect stone: enemy armor, the sanctuary, skyline crowns and spires |
| `mat_accent_player.tres` | Amber emissive player accent |
| `mat_accent_enemy.tres` | Crimson emissive enemy accent |
| `mat_accent_neutral.tres` | Muted slate neutral / unlit cap-pillar material |
| `mat_charcoal.tres` | Linekeeper (sect infantry) charcoal body, hero rifle |
| `mat_trim_white.tres` | White helmet band and Twin Bars (sect trim, D-034) |
| `mat_gunmetal.tres` | Weapons, vents, masts, hardware |
| `mat_glass_dark.tres` | Doorways and gates |
| `mat_tread.tres` | Armor tracks |
| `mat_lamp_white.tres` | Emissive work lights and headlights |
| `mat_ground_parkland.tres`, `mat_lane_concrete.tres` | Shader materials used by `MapDressing` |
| `tex_*.tres` | Generated noise textures: grime (triplanar on the concrete materials), detail normal, and the ground and lane noises |

Concrete and charcoal materials carry the grime texture and a detail normal map in object-space triplanar, so moving units don't swim.

## Visual Scenes

Every scene rests on `Y = 0`, is centered in `X`/`Z`, and faces `-Z`. Unit, hero and building scenes are generated as primitives arranged by hand (no imported models): units and the hero have `HipL`/`HipR` leg pivots and a `Body` node with shoulder pivots for `Gait`; armor nests everything under `Body` (turret at `Body/TurretPivot`). Each root uses `scripts/art_kit_piece.gd` (`ArtKitPiece`) to expose `bounding_box`, `accent_side` (`"neutral"`, `"player"`, `"enemy"`), and (on buildings) `active_cap_pillars`. It also shows or hides per-side faction details (`player_only_paths`, `enemy_only_paths`), re-skins enemy bodies (`enemy_body_paths` + `enemy_body_material`), turns an optional `turret_path` pivot with `aim_turret(point)`, and plays a brief white hit `flash()`. `accent_light_paths` tints floodlights and beacons with the side's accent (off when neutral). `ArtKitPiece.accent_name(side)` maps a `Side` number to the accent name.

The live game instances these scenes as a child named `Visual` (units, hero, pad buildings, bases, turrets); `Vfx.flash_target()` looks for that name.

| Scene | Bounding Box (`W × H × D`, m) | Key Visual Details |
|---|---|---|
| `units/infantry_visual.tscn` | `1.0 × 1.8 × 1.0` | Soldier: legs on hip pivots, vest, pack, rounded helmet, rifle, glowing `-Z` visor; amber shoulder marks and pack light (player) or white helmet band (sect) |
| `units/armor_visual.tscn` | `2.6 × 1.8 × 3.6` | Tracked hull with skirts, sloped glacis, headlights, glowing deck stripes and a turning `Body/TurretPivot` (turret, mantlet, barrel, hatch, antenna) |
| `buildings/barracks_visual.tscn` | `4.8 × 3.2 × 4.4` | Bunker with eave, doorway under a hood, side light slits, roof vents and antenna, sandbags, a side-tinted floodlight and 4 cap pillars under `CapPillars` |
| `buildings/motor_pool_visual.tscn` | `5.2 × 3.0 × 4.6` | Ribbed open bay with roll door, crane beam, drums and crate, deck stripe, side-tinted floodlight and 2 cap pillars under `CapPillars` |
| `props/monolith_slab.tscn` | `12.0 × 28.0 × 6.0` | Pale stepped monolith on a dark plinth. No longer placed by the map (the skyline replaced it); kept for the preview |
| `units/hero_visual.tscn` | `1.4 × 2.6 × 1.6` | Task Force Danbury commander: armored figure on hip pivots, pauldrons, crest helmet, amber visor and chevrons, radio pack with amber-tipped antenna, scoped rifle |
| `buildings/turret_visual.tscn` | `1.6 × 2.6 × 2.2` | Octagonal plinth with accent band, post, turning `TurretPivot` head with twin barrels, ammo box and sensor |
| `buildings/base_player_visual.tscn` | `11.0 × 6.8 × 9.4` | Command post: bunker with sloped glacis, gate, roof deck with chevron, AC units and dish, radio mast, container, sandbag lines and two white floodlights |
| `buildings/base_enemy_visual.tscn` | `11.0 × 17.6 × 8.0` | The Called's stepped pale sanctuary with white cornices, a six-column portico, the Plumb Needle (crimson bob and cap), a crimson beacon light and two crimson uplights |
| `props/split_square.tscn` | `2.4 × 0.06 × 2.4` | Split Square emblem for sect-held pads (two flat halves) |
| `props/chevron.tscn` | `2.4 × 0.06 × 1.4` | Flat amber chevron for player-held pads |
| `props/weapon_crate_visual.tscn` | `3.6 × 14.0 × 3.6` | Weapon drop placeholder: crate with chute (`Box`, `Box/Chute`), landing ring, light column and name label |

Faction read (D-034) on units: Linekeepers (enemy infantry) are charcoal with a white helmet band and crimson visor; Task Force Danbury infantry carry amber visors and chevrons. Sect armor is pale concrete with a crimson stripe and white Twin Bars on the turret; player armor is dark concrete with amber stripes and a roof chevron.

## Combat VFX (`scripts/vfx.gd`, class `Vfx`)

Static helpers, each freeing itself and never touching gameplay state: `shot_visual()` (side-colored tracer, or a rocket with a glowing tail and a smoke trail), `muzzle_flash()` (plus a brief ground light: always for launchers, about a third of rifle shots), `hit_spark()` (a spray of hot sparks), `explosion()` (white-hot flash and light, rolling fireball particles turning to smoke, tumbling debris, a ground shock ring and a scorch decal that fades after about 10 s), `unit_death()` (dust and shards for infantry, an explosion for armor), `building_collapse()` (two staggered blasts), `release_trail()` and `flash_target()`. `Projectile`, `Unit`, `PadBuilding` and `Base` call them.

## UI

- `ui/hud_theme.tres` — project-wide theme (`gui/theme/custom`): Barlow Condensed SemiBold (`fonts/`, SIL OFL, see `fonts/OFL.txt`) with a soft drop shadow. Building name labels use the same font.
- The HUD itself is `scripts/hero/hero_hud.gd`: a status panel bottom-left, supply top-centre, the Interact prompt bottom-centre, squad status bottom-right.

## Preview

Open or run `preview/art_kit_preview.tscn` to inspect every material, unit, building (both player amber and enemy crimson), and backdrop monolith under the fixed high-angle `TacticalCamera` reading `data/tuning.json`.
