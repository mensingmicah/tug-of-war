# Temple city

The look of the `temple_city` map: the Called's capital: sheer rain-stained concrete, wet highway slabs, pale
temples in white fog, and crimson kept for colossal banners and a few neon marks. Visual only. North star: TUPACABRA's
"TEMPLES" clip (D-023, D-033) and the picture Micah called "much closer" (2026-12-23).

| File | Does |
|---|---|
| `temple_city.py` | Builds every model: `blender -b -P temple_city.py -- models` |
| `city_visuals.gd` (`CityVisuals`) | Streets, square, blocks, litter, lamps, burning buses, rain, the few bright lights, the stored reflection, and the precinct wall, freeways and temples |
| `city_skin.gd` (`CitySkin`) | Materials by the models' material names; `cool()` swaps the desert's sandy concrete |
| `city_wall.gdshader`, `city_ground.gdshader` | Stained concrete with rain streaks; wet slabs with puddles and rain rings |
| `rain.gdshader` | Falling streaks that wrap round the camera, with no simulation |
| `city_lighting.tscn`, `city_environment.tres` | Overcast light and fog. `BrowserLook` on it carries `sun_scale` and `sky_scale`, since the browser renderer shows pale stone much brighter. `PcLook` on it lowers edge smoothing, then 3D resolution (with FSR), while a PC can't hold 60 frames a second |

- **Rain is per map:** `"rain": 1.0` in the map data (0 to 1, default 0) drops rain and sets the global shader
  parameter `wetness`, which any material can read to look wet. A dry map leaves it out.
- **Reflections come from three places:** screen-space reflections (PC only) mirror what is on screen; one
  `ReflectionProbe`, drawn once, supplies the walls, freeway and temple off screen (`SCENERY_LAYER`); the cloudy sky
  fills the rest. Bright lights are glowing model parts (`Neon`, `Beacon`, `Tube`, `Lit`) plus a lamp that only tints
  what is near. Its highlight is off, because on wet ground it burns a white spot.
- Keep bright lights few: the city is gray so that they count.
- A map uses this look with `"look": "city"` in its data and a `"lighting"` entry in `MapPicker.MAPS`.
- **A new block:** add a line such as `bastion(...)` or `ziggurat(...)` with the exact footprint, then a `"kind": "block"`
  terrain box of that size naming the model. `tests/test_temple_city.gd` checks that they match and that
  streets stay at least 4 m wide.
- **Keep blocks in play under about 6 m.** The camera sits about 8 m up on this map (`camera` in the map data).
- The camera looks down 22 degrees here, just enough to see over the precinct wall from the middle of the map.
