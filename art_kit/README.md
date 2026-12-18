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

## Visual Scenes

Every scene rests on `Y = 0`, is centered in `X`/`Z`, and faces `-Z`. Each root uses `scripts/art_kit_piece.gd` (`ArtKitPiece`) to expose `bounding_box`, `accent_side` (`"neutral"`, `"player"`, `"enemy"`), and (on buildings) `active_cap_pillars`.

| Scene | Bounding Box (`W × H × D`, m) | Key Visual Details |
|---|---|---|
| `units/infantry_visual.tscn` | `1.0 × 1.8 × 1.0` | 4-box block figure with glowing `-Z` visor bar (`Visor`) |
| `units/armor_visual.tscn` | `2.6 × 1.8 × 3.6` | Low wide hull with glowing glacis bar (`HullAccent`) + rotatable `TurretPivot` (`TurretBox` + `Barrel`) |
| `buildings/barracks_visual.tscn` | `4.8 × 3.2 × 4.4` | Stepped concrete bunker with `-Z` front hood + 4 vertical pillars under `CapPillars` (fits inside `r = 3.5 m` pad slab) |
| `buildings/motor_pool_visual.tscn` | `5.2 × 3.0 × 4.6` | Open `-Z` U-shaped gantry bay + 2 chunky vertical pillars under `CapPillars` (fits inside `r = 3.5 m` pad slab) |
| `props/monolith_slab.tscn` | `12.0 × 28.0 × 6.0` | Pale stepped brutalist monolith on a dark plinth for map-edge framing |

## Preview

Open or run `preview/art_kit_preview.tscn` to inspect every material, unit, building (both player amber and enemy crimson), and backdrop monolith under the fixed high-angle `TacticalCamera` reading `data/tuning.json`.
