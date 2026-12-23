# Temple city

The look of the `temple_city` map: an overcast, wet capital where the Called's pale halls stand among
shelled concrete blocks. Visual only. North star: TUPACABRA's "TEMPLES" clip (D-023, D-033).

| File | Does |
|---|---|
| `temple_city.py` | Builds every model: `blender -b -P temple_city.py -- models` |
| `city_visuals.gd` (`CityVisuals`) | Streets, square, blocks, litter, lamps, burning buses, freeways and the temple |
| `city_skin.gd` (`CitySkin`) | Materials by the models' material names; `cool()` swaps the desert's sandy concrete |
| `city_wall.gdshader`, `city_ground.gdshader` | Stained concrete with rain streaks; wet asphalt with puddles |
| `city_lighting.tscn`, `city_environment.tres` | Overcast light and fog. `BrowserLook` on it carries `sun_scale` and `sky_scale`, since the browser renderer shows pale stone much brighter |

- A map uses this look with `"look": "city"` in its data and a `"lighting"` entry in `MapPicker.MAPS`.
- **A new block:** add a `shell(...)` or `civic(...)` line with the exact footprint, then a `"kind": "block"`
  terrain box of that size naming the model. `tests/test_temple_city.gd` checks that they match and that
  streets stay at least 4 m wide.
- **Keep blocks in play under about 7 m.** The game camera sits about 10 m up, so taller ones would block it.
- The game camera never sees the horizon. Detail on the ground, steps and lower walls shows; spires don't.
