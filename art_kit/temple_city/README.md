# Temple city

The look of the `temple_city` map: the Called's capital: sheer rain-stained concrete, wet highway slabs, pale
temples in white fog, and crimson kept for one colossal banner and a few small marks. Visual only. North star: TUPACABRA's
"TEMPLES" clip (D-023, D-033) and the picture Micah called "much closer" (2026-12-23).

| File | Does |
|---|---|
| `temple_city.py` | Builds every model: `blender -b -P temple_city.py -- models` |
| `city_visuals.gd` (`CityVisuals`) | Streets, square, blocks, litter, lamps, burning buses, the precinct wall and the temples |
| `city_skin.gd` (`CitySkin`) | Materials by the models' material names; `cool()` swaps the desert's sandy concrete |
| `city_wall.gdshader`, `city_ground.gdshader` | Stained concrete with rain streaks; wet asphalt with puddles |
| `city_lighting.tscn`, `city_environment.tres` | Overcast light and fog. `BrowserLook` on it carries `sun_scale` and `sky_scale`, since the browser renderer shows pale stone much brighter |

- A map uses this look with `"look": "city"` in its data and a `"lighting"` entry in `MapPicker.MAPS`.
- **A new block:** add a line such as `bastion(...)` or `ziggurat(...)` with the exact footprint, then a `"kind": "block"`
  terrain box of that size naming the model. `tests/test_temple_city.gd` checks that they match and that
  streets stay at least 4 m wide.
- **Keep blocks in play under about 6 m.** The camera sits about 8 m up on this map (`camera` in the map data).
- The camera looks down 22 degrees here, just enough to see over the precinct wall from the middle of the map.
