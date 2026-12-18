# Art Kit (`res://art_kit/`)

Visual-only stylized brutalist kit for the styled gray-box vibe pass (D-033, issue #15). No gameplay scripts, physics, or colliders live here.

## Environment

- `environment/temples_environment.tres` — `Environment` preset: heavy desaturated steel-blue depth fog, cool overcast ambient fill, ACES tonemapping, and subtle HDR glow (threshold `1.15`, so only emissive gameplay accents bloom).
- `environment/temples_lighting.tscn` — Drop-in `WorldEnvironment` + low-angle `DirectionalLight3D` (`Sun`, crisp 4-split shadows out to `160 m`).

## Shared Materials (`materials/`)

| File | Role |
|---|---|
| `mat_concrete_dark.tres` | Dark matte concrete (lanes, primary unit/bunker hulls) |
| `mat_concrete_mid.tres` | Mid-tone matte concrete (secondary silhouette contrast) |
| `mat_parkland_ground.tres` | Dark-green matte parkland ground |
| `mat_monolith_pale.tres` | Pale brutalist monolith slabs at map edges |
| `mat_accent_player.tres` | Amber emissive player accent |
| `mat_accent_enemy.tres` | Crimson emissive enemy accent |
| `mat_accent_neutral.tres` | Muted slate neutral / unlit cap-pillar material |
| `mat_charcoal.tres` | Linekeeper (sect infantry) charcoal body, hero rifle |
| `mat_trim_white.tres` | White helmet band and Twin Bars (sect trim, D-034) |

## Visual Scenes

Every scene rests on `Y = 0`, is centered in `X`/`Z`, and faces `-Z`. Each root uses `scripts/art_kit_piece.gd` (`ArtKitPiece`) to expose `bounding_box`, `accent_side` (`"neutral"`, `"player"`, `"enemy"`), and (on buildings) `active_cap_pillars`. It also shows or hides per-side faction details (`player_only_paths`, `enemy_only_paths`), re-skins enemy bodies (`enemy_body_paths` + `enemy_body_material`), turns an optional `turret_path` pivot with `aim_turret(point)`, and plays a brief white hit `flash()`. `ArtKitPiece.accent_name(side)` maps a `Side` number to the accent name.

The live game instances these scenes as a child named `Visual` (units, hero, pad buildings, bases, turrets); `Vfx.flash_target()` looks for that name.

| Scene | Bounding Box (`W × H × D`, m) | Key Visual Details |
|---|---|---|
| `units/infantry_visual.tscn` | `1.0 × 1.8 × 1.0` | 4-box block figure with glowing `-Z` visor bar (`Visor`) |
| `units/armor_visual.tscn` | `2.6 × 1.8 × 3.6` | Low wide hull with glowing glacis bar (`HullAccent`) + rotatable `TurretPivot` (`TurretBox` + `Barrel`) |
| `buildings/barracks_visual.tscn` | `4.8 × 3.2 × 4.4` | Stepped concrete bunker with `-Z` front hood + 4 vertical pillars under `CapPillars` (fits inside `r = 3.5 m` pad slab) |
| `buildings/motor_pool_visual.tscn` | `5.2 × 3.0 × 4.6` | Open `-Z` U-shaped gantry bay + 2 chunky vertical pillars under `CapPillars` (fits inside `r = 3.5 m` pad slab) |
| `props/monolith_slab.tscn` | `12.0 × 28.0 × 6.0` | Pale stepped brutalist monolith on a dark plinth for map-edge framing |
| `units/hero_visual.tscn` | `1.4 × 2.6 × 1.6` | Task Force Danbury commander: larger block figure, pauldrons, amber visor and chevrons, radio pack with an amber-tipped antenna, rifle |
| `buildings/turret_visual.tscn` | `1.6 × 2.6 × 2.2` | Base turret: plinth and post with a turning `TurretPivot` head and accent bar |
| `buildings/base_player_visual.tscn` | `11.0 × 6.8 × 9.4` | Task Force Danbury command post: bunker, front blast wall, amber roof chevron and bands, short radio mast |
| `buildings/base_enemy_visual.tscn` | `11.0 × 17.6 × 8.0` | The Called's stepped pale sanctuary under the Plumb Needle (needle, crimson bob and cap) |
| `props/split_square.tscn` | `2.4 × 0.06 × 2.4` | Split Square emblem for sect-held pads (two flat halves) |
| `props/chevron.tscn` | `2.4 × 0.06 × 1.4` | Flat amber chevron for player-held pads |

Faction read (D-034) on units: Linekeepers (enemy infantry) are charcoal with a white helmet band and crimson visor; Task Force Danbury infantry carry amber visors and chevrons. Sect armor is pale concrete with a crimson stripe and white Twin Bars on the turret; player armor is dark concrete with amber stripes and a roof chevron.

## Combat VFX (`scripts/vfx.gd`, class `Vfx`)

Static helpers built from primitives, each freeing itself: `shot_visual()` (side-colored tracer, or a rocket with a glowing tail and a smoke trail), `muzzle_flash()`, `hit_spark()`, `explosion()` (expanding fireball plus a short light, sized to the splash radius), `release_trail()` (lets a rocket's smoke fade after impact) and `flash_target()`. `Projectile` calls them; none of them touch gameplay state.

## Preview

Open or run `preview/art_kit_preview.tscn` to inspect every material, unit, building (both player amber and enemy crimson), and backdrop monolith under the fixed high-angle `TacticalCamera` reading `data/tuning.json`.
