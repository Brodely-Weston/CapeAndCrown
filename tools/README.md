# Tools

Content generators. Their outputs are already committed, so you only need these when changing content.
All Blender scripts share `blender/tw_common.py` (mesh builder, procedural painted textures, normal maps).

## `blender/build_caravel.py` — the caravel
Builds the Caravela Latina and exports `godot/assets/models/caravel.glb`.
- **Windows:** double-click `blender/build_caravel.bat` (uses Steam's Blender; edit the path inside if needed).
- **Any OS:** `blender --background --python tools/blender/build_caravel.py -- --out godot/assets/models/caravel.glb`

Node names Godot relies on: `Pivot_Main`, `Pivot_Mizzen`, `Sail_Main`, `Sail_Mizzen`, `FlagPole`, `EnsignPole`.

## `blender/build_props.py` — towns, harbours, nature, terrain & ocean textures
Exports `godot/assets/models/props.glb` (houses incl. flat-roofed North African style, church, minaret,
fort tower, wall, warehouse, windmill, quay, pier, cargo, stone pine, cypress, olive, palm, bush, rocks)
and writes `godot/assets/textures/` (terrain textures, ocean ripple normal map, foam noise).
- **Windows:** double-click `blender/build_props.bat`

Material names decide shading in Godot (see `godot/scripts/toon_materials.gd`).

## `terrain/build_terrain.py` — heightmap, coast distance and ports
Turns the coastline polygons in `terrain/land.json` into `godot/data/terrain.dat` (height + coast distance)
and places each port's town and dock (`godot/data/ports.json`, from `terrain/ports_src.json`).
Requires Python 3 with `numpy`: `python tools/terrain/build_terrain.py`
