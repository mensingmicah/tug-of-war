# Gritty look (art direction since 2026-12-23)

Grounded, worn, dusty near-future desert war: harsh daylight, photo-scanned ground and props,
coated and masked troops. References Micah picked: The Ascent, Helldivers 2, Iron Harvest
(modern paint), Dune: Spice Wars with less color. The PC build (Forward+) is the visual target;
the browser build (Compatibility) is a lighter fallback.

## Folders

- `models/` GLB models. Props are Poly Haven CC0, decimated in Blender to 512 px textures.
  `soldier.glb` is our own (generator in `source/soldier.py`); `VARIANT=sect`, `officer` and `commander` build the enemy's `sect_soldier.glb`, `sect_officer.glb` and `commander.glb`; the visuals swap them in on the enemy side (`GrittyFigure.enemy_model`, `enemy_officer_model` for each squad's slot-0 unit).
- Buildings and the compound kit (blast wall, sand barrier, watchtower) are ours too: `source/buildings.py` and `source/compound.py`. Ruins in `art_kit/scripts/terrain_visuals.gd` are built from the kit and stay inside their terrain box.
- Map backdrop: `MapDressing.backdrop` picks "frontier" (first map: buttes, sect spires and precinct blocks, straight roads with marker pylons, painted precinct numbers) or "city" (the fogged temple-city skyline). Backdrop pieces are baked into one mesh per kind, so object-space textures keep their real size.
- `textures/` Poly Haven CC0 1k scans (diff, nor_gl, arm).
- `shaders/terrain.gdshader` desert ground; `shaders/worn_paint.gdshader` worn paint, cloth and
  metal for models with no UVs (triplanar photo detail, chips, grime, dust rising from the ground).
- `scripts/gritty_skin.gd` (`GrittySkin`) re-skins imported models by material name per side, with
  shared cached materials. `scripts/gritty_figure.gd` (`GrittyFigure`) wraps an animated model as
  an `ArtKitPiece` (bounding box, side, flash, turret aim, Walk/Idle by speed).
- `proof/` the mock-up scene. Env vars: `MOOD` (dusk, night, storm), `CAM_DIST`, `CAM_PITCH`.

## Side colors

| | Task Force Danbury (player) | The Called (enemy) |
|---|---|---|
| Coats | sand `(0.5, 0.43, 0.32)` | pale `(0.64, 0.62, 0.58)` |
| Wraps | khaki `(0.42, 0.36, 0.26)` | dark red `(0.36, 0.07, 0.06)` |
| Vehicle paint | worn olive drab | clean charcoal; white only for the commander's tank |
| Marks | small amber | small crimson |

No glowing eyes or stripes; goggles are dark glass.

## Pipeline

1. Fetch from `api.polyhaven.com/files/<name>` (needs a User-Agent header).
2. Decimate and shrink textures in headless Blender (`apt install blender python3-numpy`); export
   foliage with PNG so alpha survives; make mesh data single-user before applying modifiers.
3. Check in both renderers: Forward+ under `xvfb-run` with lavapipe, and
   `--rendering-method gl_compatibility --rendering-driver opengl3` for the browser.

## Machines (`machines/`)

The tanks, armored vehicles, cannons and the Juggernaut are our own Blender models. Ours are worn,
patched and strapped with kit. The Called's (`enemy_tank`, `crawler`, `enemy_cannon`) are smooth and
enclosed, clean and all alike, with thin crimson trim and a light strip at the tail. No lights that
read as eyes. Colors are in `MachineSkin.COLORS` and `STRIPS`.

- `source/<machine>.py` builds one with the helpers in `source/machine_kit.py`, bakes its mask and
  writes `models/<machine>.glb` and `models/<machine>_mask.png`. From `machines/`:
  `blender -b --factory-startup -P source/tank.py -- models` (`DRAFT=1` in front for a quick, rough
  bake). Then import the project.
- `shaders/machine.gdshader` draws a whole part with one material. Vertex color says which surface a
  face is (paint, side paint, steel, rubber, glass, lamp, vent...), the mask holds shading, worn edges
  and crevices, and `textures/machine_grunge.png` (three CC0 Poly Haven scans packed by
  `source/grunge.py`) breaks up the paint. `wear` runs from 0 (new) to 1 (decades old).
- `Shell` in `machine_kit.py` makes the smooth bodywork: sections lofted along the machine, with
  `patch` and `seam` laying panels, trim and gaps exactly on its skin.
- The global shader parameter `wetness` (0 dry, 1 raining) wets every machine. The map sets it.
- `scripts/machine_skin.gd` (`MachineSkin`) holds each side's colors and the machines' faint hit flash.
- `scripts/machine_visual.gd` (`MachineVisual`) is the `ArtKitPiece` for the tank, vehicles and
  cannon. It finds parts by node name: `Turret`, `Gun` (recoils on `fire()`), `Wheel*`, `Link` (one
  track link, copied round `track_wheels`), `MarkPlayer` and `MarkEnemy`. `maker` is the side that
  built it: a captured machine is repainted but keeps its shape.
- `art_kit/units/juggernaut_visual.gd` poses the boss's legs, head, barrels and vent flaps.
