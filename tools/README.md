# Tools

Content generators. Their outputs are already committed, so you only need these when changing content.
All Blender scripts share `blender/tw_common.py` (mesh builder, procedural painted textures, normal maps).

## `blender/build_caravel.py` — the caravel
**No longer used** since Stage 1.97: `build_ship_hd.py --only lightCaravel` makes `caravel.glb` now, and running this would put the old ship back.
Built the first Caravela Latina, exported to `godot/assets/models/caravel.glb`.
- **Windows:** double-click `blender/build_caravel.bat` (uses Steam's Blender; edit the path inside if needed).
- **Any OS:** `blender --background --python tools/blender/build_caravel.py -- --out godot/assets/models/caravel.glb`

Node names Godot relies on: `Pivot_Main`, `Pivot_Mizzen`, `Sail_Main`, `Sail_Mizzen`, `FlagPole`, `EnsignPole`,
`Rudder` (turns about the sternpost) with child `Tiller`, and `HelmStand`.

## `blender/build_ships.py` — the rest of the fleet
Builds every other hull type at life size from the parameters in its `SPECS` table and exports
`godot/assets/models/ships/<type>.glb` (bergantim, barinel, fusta, caravelaRedonda, galley, nau, galleon).
- **Windows:** double-click `blender/build_ships.bat`
- **Any OS:** `blender --background --python tools/blender/build_ships.py -- --outdir godot/assets/models/ships [--only nau,galleon] [--preview previews/]`

Extra node names Godot reads: `Pivot_<Name>`/`Sail_<Name>` for every sail (names starting `Sq` are square sails),
`FlagPole*`, `Whipstaff`, `Tiller` > `TillerGrip`, `Crew_<job>_<n>[_A|_B]` deck stations,
`DeckProfile` (deck height every 0.25 m), `Rower_<L|R>_<n>` seats and `Oar_<L|R>_<n>` (with `OarGrip_*`).
Hull features a spec can ask for (Stage 1.46-1.47): `bow_w` (transom bow), `eyes`, `shields`, `sail_cloth`
('linen', 'mat' or 'hide'), `tumble`/`tumble_from` (sides curving in above the waterline, the Pomors' egg-shaped
ice hulls), `ice_belt` (a second skin of planking round the waterline), `sewn` (planks sewn with withies, no nails)
`clinker` (strakes from keel to sheer, lapstrake planking), `stem_posts` (height of the stem posts above the sheer) and `steering='sweep'` (a steering sweep over the sternpost; it still carries the `Rudder` > `Tiller` > `TillerGrip`
nodes, swinging on a vertical axis). Stage 1.50: `hulls=dict(offs=[x, ...], scale, beams, platform)` (more hulls: copies
of the shell at those offsets, decked over, joined by cross-beams and one platform -- double canoes, the lakatoi),
`outrigger=dict(..., sides=(1,))` (one float only), `sail_cross='pandanus'` (plaited pandanus matting) and, on a
lateen mast, `crab=True` (the Oceanic crab-claw sail: a `Boom_<name>` spar along the foot, a child of the sail so it
furls with it, and the free edge cut deep; `ang` sets the yard's rake).

## `blender/build_ship_hd.py` — the detailed ships (Stage 1.94)
`python tools/blender/build_ship_hd.py [--only barca]` -> `godot/assets/models/ships/<type>.glb`. Sixty so far: `HD_SHIPS` in `build_ships.py`. Ships listed in its `HD` table are left out of `build_ships.py`

`python tools/blender/build_canoes.py [--only tomol]` makes the canoes, double canoes, the balsa raft and the rowboats (twenty-three; `canoes_table.py` describes them). `build_rowboat.py`, which made the first rowboat, is kept only for reference.
(`HD_SHIPS` there), but their lines, masts and crew complement still come from `SPECS`. **To rebuild another ship this way:** give it an entry in `HD` (gun mounts at least as many as
its `cannons` in ships.json, the strakes from the waterline up, hatches, barrels, where ropes belay, crew places, wounds; `fore` and `oars` if she has them; `spec` for anything in `SPECS` that wants changing), add it to `HD_SHIPS`, and extend the builder for what
these haven't got: a second deck, bowsprits, tops and topsails (`build_ships.py` has them), lidded gun ports low in the side, a galley's bow battery (mounts `GunMount_B_<n>`).
Then run, in order: `ships/build_decks.gd`, `godot --headless --path godot -s tests/ship_guns_test.gd` (it finds the ship by its mounts), `tests/ship_pictures.gd -- <type>`.
Names the game reads besides those of the other ships: `GunMount_<P|S|B>_<n>` > `Rail_*`, `GunPort_<P|S|B>_<n>` (and, for a mount marked `'lid'`, `'low'`, `'deck'`, `'qdeck'` or `'qlid'` in `mounts`, its lid raised, `GunOpen_*`; one in the open waist has a child `OnDeck_*`; a galley's guns are all `GunMount_B_<n>`, set by `bow`, and those under her arrumbada have a child `Below_B_<n>`), `Ladder_<n>`, `Whole_<1|2>`, `Broken_<1|2>`.
- `blender/ship_later.py` (Stage 2.24): what ships after the galleon need, as methods mixed into the builder: `tiers`, `head`, `stern`, `jib`, `gal`, `gaff`, `wheel`, `boats`, `hammocks` (its docstring says what each takes). For any ship of the line start from the `santisimaTrinidad` entry.
- `ships/gun_clips.gd` (Stage 2.80): `godot --headless --path godot -s ../tools/ships/gun_clips.gd -- out.json [ship,ship] [kind,kind]` -- does any gun go through the ship? Every kind in every place, by the edges of its own model. Run it after a ship or a gun has changed; the pins of swivel guns in the rail are meant to be there.
- `ships/build_gun_places.gd` (Stage 2.23): where every ship's guns stand -> `godot/data/gun_places.json`, for their arcs of fire. Run it when a ship's gun mounts change, or for a new ship with guns.
- `data/build_ship_stats.py`, `LATER` (Stage 2.20): ships of later than 1502 while they are tried: free, and offered by Lisbon's yard only. The list of them is in `GUIDE.md`. A galleass has `bow_guns` in her `OVERRIDES`: so many of her cannons are ahead (mounts `GunMount_B_<n>`), the rest on her sides (`P`, `S`).
  In `HD` she shows how: `bow=dict(tower=True, y, len, w, up, ahead, yaw, side)` is the round castle, `castle` and `drise` in `spec` a quarterdeck sunk behind its sides, `'under'` a mount below it, `reach` and `loom` long oars.
- `blender/build_materials.py`: the plank, sail and bottom textures for ships built to order (Stage 2.12) -> `godot/assets/textures/shipbuilding/`. A new material goes in `godot/data/materials.json` and there.
- `encyclopedia/`: the encyclopedia (Stage 2.19). The texts are the `.txt` files, one line to an entry, columns parted by `|`; `python tools/encyclopedia/build.py` makes `godot/data/encyclopedia.json` of them and complains if anything in the game has no entry, text or picture.
  So a new ship, port, nation, good, gun or item needs a line here. New pictures go loose into `encyclopedia/new/`, and `pack.py` puts them on the sheets; `port_pictures.gd` and `people_pictures.gd` photograph ports and people in the game, `items/build_goods.py` models goods and materials.
- `blender/hd_mesh.py`: its mesh builder (`HB`), the timber "trim sheet" (`Trim`: 32 strips, one plank each; a palette per ship) and the sail painter.
- `data/guns_table.py` (Stage 2.81): every gun but the first nineteen, one to a line: year, weight in kg, pounds of ball, metal, carriage, length and bore, makers, text -> `godot/data/guns.json` and its lines in `encyclopedia/arms.txt`. It also holds the weights of the first nineteen, the cast irons, and how ships are armed (`own`: a ship with an armament of her own). A new gun: a line here, then `blender/build_ship_guns.py`, `items/build_guns.py gun_<id>`, `encyclopedia/build.py`, `ships/gun_clips.gd`, `tests/gun_weight_test.gd`.
- `data/build_ship_stats.py`, `bears()` (Stage 2.81): the tonnes of guns a ship bears, the heaviest single one, and `UNTIL`, the last year of guns she takes (1502 unless she is of a later day).
- `blender/build_ship_guns.py`: all the guns -> `godot/assets/models/guns.glb`; the first nineteen each have a function, the rest are built from their line in `guns_table.py` (`table_gun`) on one of its carriages. Each has a plain `Far_<id>` for a distance.
- `blender/build_sail_wear.py`: `godot/assets/textures/sail_wear.png`, where sails tear and in what order.

## `blender/ship_rig.py` — shared rigging
Used by both ship scripts: lateen and square yards and sails (with the second UV map the sail shader reads),
shrouds as one mesh per side, stays, and the marker pairs for live running rigging (`Rope_*`) and for the
obstacles the sail cloth is pushed around (`Line_*`). See the docstring at the top for every marker name.

## `blender/build_props.py` — towns, harbours, nature, terrain & ocean textures
Exports `godot/assets/models/props.glb` (houses incl. flat-roofed North African style, church, minaret,
fort tower, wall, warehouse, windmill, quay, pier, cargo, stone pine, cypress, olive, palm, bush, rocks)
and writes `godot/assets/textures/` (terrain textures, ocean ripple normal map, foam noise).
- **Windows:** double-click `blender/build_props.bat`

Material names decide shading in Godot (see `godot/scripts/toon_materials.gd`).

## `blender/build_crew.py` — captain and crew (placeholders)
Exports `godot/assets/models/crew.glb`: an anime-style sailor and the captain, built from rigid jointed parts
(`*_Hips`, `*_Torso`, `*_Head`, `*_ArmL/R`, `*_LegL/R`) that `godot/scripts/crew.gd` animates, plus hand props (Mop, Crate_Small, Hammer).
- **Windows:** double-click `blender/build_crew.bat`

## `blender/build_walkable.py` — hollow buildings and furniture for towns on foot (Stage 1.78)
Exports `godot/assets/towns/walk_buildings.glb` (the open world's houses, church, warehouse and towers, the same outside,
with rooms, stairs and doorways inside), `walk_furniture.glb` (76 pieces) and `godot/data/walkable.json` (their sizes, for
`town_plan.gd` and `town_rooms.gd`). It borrows functions from `build_props.py` and `build_lisbon.py`: if a building's
outside changes in `build_props.py`, change it here too. A new piece of furniture is an `item(...)` here plus its name in one of
the lists in `town_rooms.gd`. Don't end a name in `_wheel`, `_col` or `_vehicle`: Godot's importer gives those a meaning.
- **Windows:** double-click `blender/build_walkable.bat`

## `blender/build_town_kit.py` — a culture's kit for towns on foot (Stage 2.26)
Exports `godot/assets/towns/kit_iberia.glb` and `godot/data/kits/iberia_models.json` (sizes, solid boxes, sign boards). `row(...)` makes a house or shop that stands wall to wall with the next, `piece(...)`
anything that stands about. `godot/data/kits/iberia.json`, written by hand, says which nations use the kit, what each zone builds and in what proportion, what stands in its streets and yards, the kinds of street, and who has which sign.
- **Windows:** double-click `blender/build_town_kit.bat`

## `blender/build_sea_kit.py` and `towns/bake_sea_town.gd` — walkable towns as the sea shows them (Stage 2.29)
The first makes `godot/assets/towns/sea_iberia.glb` out of `kit_iberia.glb`: each building shut up, without its rooms and small mouldings. Run it after `build_town_kit.py`. The second notes down where everything in a walkable town stands (`godot/data/sea_towns/<port>.res`); run it after changing `data/town_layouts.json`,
the kit's zones or the terrain there. `tests/port_towns_test.gd` says when the two no longer agree.
- **Models:** double-click `blender/build_sea_kit.bat`
- **The plan:** `godot --headless --path godot -s ../tools/towns/bake_sea_town.gd -- lisbon` (or `lagos`; every town that is open has its own)

## `towns/build_ground.py` — paving for towns on foot (Stage 2.26)
Paints `godot/assets/towns/ground/streets.webp` and `streets_n.webp`: five layers one under another (cobbles, slabs, flags, earth, grass), imported as texture arrays (keep their `.import` files). Run: `python tools/towns/build_ground.py`

### Opening a town that has a finished plan (Stage 2.34; Lagos was the first)
For ports whose people have a town kit in `godot/data/kits/` (`iberia`, `italy`, `venetia`, `aegean`, `britain`, `scotland`, `france`, `lowlands`, `hanse`, `nordic`, `rus`, `maghreb`, `mashriq`, `ottoman`, `arabia`, `gujarat`, `malabar`, `coromandel`, `bengal`, `maldives`, `swahili`, `guinea`, `benin`, `kongo`, `khoikhoi`, `burma`, `siam`, `vietnam`, `malay`, `java`, `eastisles`, `ming`, `joseon`, `japan`, `ryukyu`, `ainu`, `mexico`, `maya`, `taino`, `tierrafirme`, `brazil`, `manteno`, `andes`, `chango`, `mapuche`, `patagonia`: 364 ports, `algonquian`, `iroquois`, `florida`, `chumash`, `nwcoast`, `tonga`, `fiji`, `polynesia`, `hawaii`, `rapanui`, `maori`, `micronesia`, `melanesia`: every people there is).
0. **A people without a kit there** (Stage 2.52): `python tools/towns/kits/build_kits.py <culture>`, then `python tools/towns/kits/walk_kit.py <culture>`: its houses made fit to be walked in (`godot/data/kits/<culture>.json` and `_models.json`, `assets/towns/cultures/<culture>_walk.glb` with foundations and side windows, `assets/towns/sea_<culture>.glb`). Open the project once so that they are imported. Then the outlines of its things (`dump_solids.gd -- iberia italy ... <culture>`, `build_solids.py`: all the cultures in use in one go).
   *A people's own ways* (Stage 2.64): `OWN` in `walk_kit.py`: the ring round a street tree (`bed`), what its streets are paved with, whether it sits on the floor, whose faith it is, what its houses of prayer are to the game. Give every new people an entry there: without one it gets Iberia's square kerb and Iberia's paving. A house about a court gets `ways_in=1` in `cultures/*.py`, so that its wings can be gone into.
   *Quays* (Stage 2.65): piers, lowered stretches and what is built of timber come from `godot/scripts/quay_works.gd` by the quay's length and the lists at its head; nothing need be drawn. After a change there: the ground (`dump_streets.gd`, `build_streets.py`, `pack_streets.gd`) and `bake_sea_town.gd` of the towns concerned.
   What people are called: `godot/data/people_names.json`. What is shared by several lands: `under` in `godot/data/town_names.json`.
   *What stands in its rooms* (Stage 2.68): `python tools/towns/build_blocks.py` writes `godot/data/room_blocks.json` (pillars, sills, forges, the true ends of the rooms round a court) for the furniture to keep clear of. Again after any kit has been built. After `build_walkable.py` or `build_town_kit.py` first `python tools/towns/open_windows.py`, then `python tools/towns/set_apart.py` (Stage 2.76: panes that lay in one plane with the wall behind them; `kits/panes.py` does the same for the culture kits while they are built).
   *A town on a plain* (Stage 2.72): the land climbs from every shore by the terrain's own rule. `python tools/towns/level_land.py <port>` lays it flat round a port that has an entry in `PLAINS` there (it changes `godot/data/terrain_*.dat`; doing it twice does nothing more); then steps 2 and 3 again for that port, its ground and its view from the sea.
   *Over the water* (Stage 2.71): ports in a culture's `water=[...]` get walks of boards (`boardwalk` streets) and its houses marked `water=1` (stilts of half a metre: they stand level with the walk).
   *Islets* (Stage 2.79): `ISLETS` in `build_layouts.py` cuts a town into islets with canals between them and bridges over those (Nan Madol, Leluh); `LOW` lets one build nearer to the water on an island hardly two metres high.
1. **Look at the plan.** `python tools/towns/draw_plans.py out.jpg 1 <port>`. Too large, a wall missing, wrong names? Put it right in `towns/cultures/<region>.py`, `by_port`: `open=1` (always, for a town to be walked in: no house may stand even with a corner in the next), `walled=1` (a wall round it, with gates), `pattern`, `districts`. Then `python tools/towns/build_layouts.py <port>`.
   *What one bumps into* (Stage 2.36) is a thing's true outline, not its box: after changing a kit, the furniture or the things of a people, run `dump_solids.gd` and `build_solids.py` (below). Without it new things have their boxes.
2. **Try it.** `godot --headless --path godot -s ../tools/towns/try_towns.gd -- iberia <port>`: is everything reached on foot, does anything not fit? Then `check_ground.gd -- <port>` the same way: any holes in the ground?
3. **Open it.** `godot/data/town_layouts.json`: `"<port>": {"plan": "iberia", "folk": {"adults", "children", "region", "from"}}`, and the port in `TOWN_SCENES` (`scripts/game.gd`).
4. **Names and voices.** `godot/data/town_names.json`: signs, keepers, what is said. What a town hasn't got is taken from the entry `""`, so this can come later.
   *Its ground* (Stage 2.37): `godot --headless --path godot -s ../tools/towns/dump_streets.gd -- <port>`, `python tools/towns/build_streets.py <port>` (needs numpy, scipy and shapely 2.1), `godot --headless --path godot -s ../tools/towns/pack_streets.gd -- <port>`. Again after every change of the plan, of the houses' sizes or of the streets; `town_streets_test` says if it no longer fits.
   *Look at it* (Stage 2.49): `godot --path godot -s ../tools/towns/fly_town.gd -- OUTDIR <port>` flies over it and takes pictures from above, from four sides, along the quay and low over the streets (`--only=top,quay`; `--at=t,u,height,distance,turn` for one place).
5. **From the sea:** `bake_sea_town.gd -- <port>`. **For builds:** `python tools/towns/export_filter.py`.
6. **Test:** `PORT=<port>` with `town_zones_test` and `town_ways_test --fixed-fps 60` (two minutes each, more for a capital; Stage 2.49: the captain walks every street from end to end, over every square, along the quay and out on every landing stage, from the quay to every street, and says where and by what he is held up; does the land meet the quay, is there a ledge across a street, is every floor of every house reached), and `walk_town_test --fixed-fps 30` (ten: every bed and seat reached, the captain up every stair, a whole day of its people); `port_towns_test`, `town_plans_test` (add the port to the list of those open).

**Castles, harbour towers, brick walls** (Stages 2.49, 2.58): `CASTLES`, `HARBOUR_TOWERS` and `brick` in `build_layouts.py`.

**Canals** (Stage 2.52): `canals`, `banks` and the streets of kind `bridge` of a plan (`build_layouts.py`: `canals_`, `bridge`) are dug, walled and built by `godot/scripts/town_canals.gd`. **Quays** are drawn along their line by `godot/scripts/quay_brush.gd`.

**True outlines** (Stage 2.36): `godot --headless --path godot -s ../tools/towns/dump_solids.gd -- iberia` (the people whose things), then `python tools/towns/build_solids.py` -> `godot/data/town_solids.json`: the outline of every piece, prop and thing between ankle and chest, which people and the walkable map go by.

**After a ship's model changes** (Stages 2.59, 2.62, 2.63): `godot --headless --path godot -s ../tools/ships/build_decks.gd`, then `build_gangways.gd` (it keeps every gangplank 0.74 m clear of a gunport; where one comes aboard from a quay, and her stem, for figureheads) and `hull_shapes.gd` (where the sea is cut out inside her) the same way.

**Figureheads and gear** (Stage 2.63): `python tools/build_gear_models.py [name]` (numpy, scikit-image, trimesh, fast-simplification), import, then `godot --path godot -s tests/gear_pictures.gd -- --only=new` for their pictures.

**Does a kit flicker?** `godot --headless --path godot -s ../tools/towns/dump_faces.gd -- lagos`, then `python tools/towns/check_flicker.py /tmp/dump_lagos`: faces of the buildings that lie in one another and can be seen, by building and material. (`build_walkable.py` and `build_town_kit.py` set apart what lies in one plane within an object; between a storey and the roof over it one has to see to it oneself.) After either, run `build_sea_kit.py` and bake the open towns again.

### Laying out another town by hand
Add it to `godot/data/town_layouts.json`. Places are `[t, u]`: metres along the quay from its middle (+ to the left as seen from the town) and metres inland. Give `kit`, `zone` (what lies outside every drawn zone), `zones`, `squares`, `streets`, `sites` (the special
buildings), `pieces`, `quay` and `meet`; the rest fills itself. `tests/town_zones_test.gd` tells what doesn't fit. A people with other houses needs its own kit.

## `towns/cultures/`, `towns/build_layouts.py`, `towns/kits/` — street plans and buildings for the other ports (Stages 2.31 and 2.32)
Lagos is made from its plan (Stage 2.34); nothing else is used by the game yet. They need Python with numpy, scipy, shapely, OpenCV and Pillow; no Blender.
1. `cultures/*.py` says for each of 59 cultures which nations and ports are its own, how its towns are laid out, which districts they have and what they call them, and lists its buildings: size, kind, zone, role, and how many a village, a port and a capital have. **A new port or building starts here.**
2. `godot --headless --path godot -s ../tools/towns/dump_ground.gd` notes down every port's ground, quay and walls (in `/tmp/ground/`). Again whenever the terrain or `towns.gd` changes.
3. `python tools/towns/build_layouts.py [ports...]` lays the towns out (all of them: two minutes) into `godot/data/town_plans/<culture>.json`. Then `python tools/towns/check_plans.py --mend`: does anything stand in something else, in a street or in the water, can every door be reached on foot? `python tools/towns/draw_plans.py out.jpg 3 venice goa ...` draws them.
4. `python tools/towns/kits/textures.py` paints the walls and roofs, `python tools/towns/kits/build_kits.py [cultures...]` builds the models (all: a minute and a half) into `godot/assets/towns/cultures/<culture>.glb` (under a node for each type: Residential, Commercial, ...) and notes their floors, doors and stairs in `godot/data/town_kits/<culture>.json`. **When a building's size changes, lay the towns out again.** `kits/preview.gd` takes pictures of them. `python tools/towns/kits/check_kits.py [--only=culture] [--json=file]` looks at every finished building from all round (it compiles `look.c` with gcc): parts that touch nothing, faces that flicker, backs of faces that can be seen, buried windows, holes in roofs, things in doorways. Doors (Stage 2.48): `doorway.py` cuts a real opening where a hut has only a painted one, a house one can't get into is built a little higher, and the JSON gets `enter` (one goes in), `head` (the height over each spot of a low house), `sill`, `aside` (the stair runs along the front) and `ladder` (`[x, y of its top, height, y of its foot, what it stands on]`). `python tools/towns/kits/headroom.py` lists how low each way in is; `godot --headless --path godot --fixed-fps 60 -s tests/low_doors_test.gd [-- cultures]` walks the captain into all of them.
5. `tests/town_plans_test.gd` checks that plans and kits fit each other.

**A plan:** places are `[t, u]` as in `town_layouts.json` (metres along the quay, metres inland). `zones` `[type, corners, name]`, `squares` `[name, paving, t0, u0, t1, u1, options]`, `streets` `[name, paving, width, points]`, `buildings` `[model, t, u, facing, number of its zone, role, trade]` (facing in degrees: 0 the water, 90 +t, 180 inland), `pieces`, `quay`, `meet`, `walls`, `fences`, `canals`. The Iberian towns use Lisbon's kit.

## `towns/things/` — furniture and street objects of every culture (Stage 2.33)
The Iberian ones are used in Lagos (Stage 2.34: `scripts/town_things.gd`), the others not yet. Python with numpy and Pillow; no Blender.
1. `catalog/<region>.py` lists the things: `A(cultures, name, how it is made, what it is for, measures...)`. **A new thing is a line here.** What is listed for several cultures is made once and shared. What it is for: indoors `sit table bed store shelf hearth cook water food light wall rug drink altar worship honour goods arms music play craft:<trade>`; outdoors the names the street plans use (`stall mat_goods tree pots garden well fountain bench fire firewood goods timber planks fish_baskets fish_rack net_rack boat pitch_pot`) and `cart lamp_post animal sign shrine yard quay banner square`. The main use comes first.
2. `home.py`, `work.py`, `street.py` and `sacred.py` make them, from the shapes in `shape.py` (metres, front toward -y).
3. `python atlas.py [regions...]` paints one sheet of 56 pictures and some plain colours for each of 8 regions (a minute). `python build_things.py [regions...]` builds the models (half a minute): `godot/assets/towns/things/<region>.glb` and `<culture>.glb`, each under `Inside` and `Outside`, and the lists `godot/data/town_things/<culture>.json`.
4. `python check_things.py`: has every culture what its streets and rooms ask for? `tests/town_things_test.gd` compares lists and models. `preview.gd` takes pictures (its first lines say how).

**The list:** `file` and `node` say where a thing is; `kind` how it is placed, as in `walkable.json` (`free`, `wall`: its back is at z = 0, `hang`, `rug`, `lamp`); `w d h` and `min` its size; `boxes` what one bumps into (x0, y0, x1, y1, height); `seats` where one sits (x, y, height, facing); `lie` where one lies. A thing uses one material, its region's sheet; a few have a second one for what shines, burns or grows. No name may end in `_wheel`, `_col` and the like: Godot makes something else of it when it imports.

## `blender/palace.py` — the Paço da Ribeira's outside (Stage 1.79)
Not run by itself: `build_props.py` makes the open world's `Palace` prop from it and `build_walkable.py` the one you walk
into, so a change to its walls needs both run again.

## `ships/build_decks.gd` — where one can stand on each ship (Stage 1.80)
Run with Godot, from the repository: `godot --headless --path godot -s ../tools/ships/build_decks.gd` (`-- --show=nau`
prints a deck as well). Drops rays onto every ship's hull and fittings and writes `godot/data/decks.json`: a 20 cm grid of
clear deck (`#`), places to clamber over (`+`), out of bounds (`.`), and the ladders between levels. **Run it again whenever
a ship's model is rebuilt or added**; a ship it hasn't measured gets a plain oval inside her sides.

## `blender/build_lisbon.py` — the old hand-made Ribeira of Lisbon (not used by the game since Stage 1.78)
Kept because `build_walkable.py` borrows its furniture functions.
Exports `godot/assets/towns/lisbon.glb` at life scale (1 unit = 1 m, street level 1.2 m above the river).
- **Windows:** double-click `blender/build_lisbon.bat`

`godot/scripts/town.gd` reads these object names (full list at the top of the script):
`<Key>_Walls`, `_Floor`, `_Interior`, `_Level<n>` (collide), `<Key>_Roof*` (hidden while you're inside), `<Key>_Level<n>*`
(hidden while you're on a lower storey), `<Key>_Stairs0` / `_Level<n>Stairs` (visual steps), `<Key>_Ramp<n>` (invisible walkable
slope), and empties `<Key>_Zone` (scale = half size of the room), `<Key>_Sign`, `<Key>_Keeper`, `<Key>_Light_n`,
`<Key>_Patron_n_<sit|stand|work>`, `Home<NN>_Bed_n`, `Home<NN>_Spot_n`, `Shop_n`, `Dock_n`, `Tavern_Serve_n`, `Lamp_n`,
`Moor_n_<shipType>`, `Edge_n_A/B`, `Spawn_Pier`, `Exit_Pier`, `Ship_Berth`.
Building keys: Palace, Shipyard, Guild, Market, Tavern, Inn, Church, Outfitter, Bank; townhouses are Home00…Home35.

## `audio/build_weather_sounds.py` — rain, wind and thunder
Synthesises `godot/assets/audio/rain_loop.wav`, `wind_loop.wav` and `thunder_0..2.wav` (plain Python + numpy).

## `audio/build_music.py` — background music
Composes and synthesises four mild instrumentals in early-16th-century style (recorder, fiddle, lute, hurdy-gurdy
drone, pipe and tabor; original modal tunes) into `godot/assets/audio/music/*.ogg`. Needs numpy, scipy and
ffmpeg (with libvorbis) on the PATH: `python tools/audio/build_music.py`. The `Music` autoload plays them.

## `audio/build_world_music.py` — music for the world's regions (Stage 1.72)
39 original tunes into `godot/assets/audio/music/*.ogg`, on the instruments of `audio/world_voices.py` (plucked strings,
flutes, reeds, bars, gongs, bells, voices, drums) and `build_music.py`'s. Name some to build only those:
`python tools/audio/build_world_music.py river_of_kings ice_blink`. The top of the file explains how a tune is written
(scale degrees in the tradition's own tuning). A new tune must be given to a region in `godot/scripts/regions.gd`
(`TUNES`); `region_audio_test` fails on one that isn't.

## `audio/build_theme.py` — the main theme (Stage 1.76)
`python tools/audio/build_theme.py` writes `godot/assets/audio/music/cape_and_crown.ogg`, the music of the prologue film,
timed to its shots (`FILM` at the top: the second each begins; change them with the film).

## `audio/build_region_sounds.py` — shores, beasts, towns, music from the shore (Stage 1.72)
`voices` (Stage 1.82) makes what people say to each other in a town on foot, and the tavern's murmur.
`python tools/audio/build_region_sounds.py [beds|calls|shore|voices]` writes `godot/assets/audio/region/*.ogg`: eight seamless
stereo beds, 31 single sounds, and 30 `shore_*` phrases made from `build_world_music.py`'s tunes. Where each is heard:
`CALLS`, `SHORE` and `habitat()` in `godot/scripts/regions.gd`.

## `terrain/build_sea.py` — swell, exposure and currents
Writes `godot/data/sea.dat` / `sea.json` (see the README, Stage 1.27). Run after `build_terrain.py`.

## `terrain/parts.py` — data files in parts (Stage 1.44)
`write_parts(dir, name, data)`: writes a data file as `name` plus numbered parts (`sea.dat`, `sea_1.dat`, ...) so that
none passes 20 MB, removing the parts of an earlier, bigger build; returns the list of names, which the builder puts in
the file's JSON (`terrain.json` "coarse_files", `route.json` "route_files" / "offing_files", `sea.json` "sea_files" /
"tex_files"). The game joins them with `World.read_parts`. Used by `build_terrain.py` and `build_sea.py`.

## `flags/build_flags.py` — Portuguese flags of c. 1500
Draws `godot/assets/textures/flags/royal_arms.png`, `order_of_christ.png` and `pennant.png` (numpy + Pillow).
Godot puts them on each ship's `Flag`, `Ensign` and `Pennant*` meshes.

## `data/build_ship_stats.py` — ship classes and stats
Writes `godot/data/ships.json` and `godot/data/ship_classes.json` from each hull's size and class
(adventure, cargo, combat, courier). Edit the `HULLS` or `CLASSES` tables at the top and re-run. Stage 1.73: it also
works out each ship's component slots (`slots()`); to set a ship's by hand, add her to `SLOTS_SET`.

## `terrain/med_coasts.py` — the Mediterranean, the east and Africa (Natural Earth)
Merges Natural Earth 1:50m land (public domain; cached in `terrain/ne_east.json`, `--refresh` downloads it again) east of
the hand-drawn coasts in `terrain/land_west.json` and writes `terrain/land.json`, with the straits as `channels`.
Needs `shapely`. Run order for the world: `north_coasts.py` → (`lakes.py` →) `med_coasts.py` → `data/med_ports.py` →
`data/build_trade.py` → `build_terrain.py` → `data/build_trade.py` (check) → `build_sea.py`.
Stage 1.66: the map runs to 84.8°N, and the script also writes the Arctic's pack ice (`ICE_REGIONS`, given a ragged
edge; written as "Pack ice" land polygons and as `ice` rings, which `build_terrain.py` levels flat) and its glaciers
(`glacier`, drawn white only; `build_terrain.py` writes `godot/assets/textures/ice_mask.png` for the terrain shader).
Between `FREEZE_S` (47.5°S, Stage 1.68) and `FREEZE_LAT` (71.5°N) the land is taken from `terrain/land_frozen_s.json`
(Stage 1.65's `land.json`) so new work in the far north or south never moves a coast or a port in between; delete that file to draw the whole world afresh.
To refresh the Natural Earth cache through the proxy: `curl -o /tmp/ne.geojson <NE_URL>` then
`NE_FILE=/tmp/ne.geojson python3 med_coasts.py --refresh`.

## `data/africa_ports.py` — African and Red Sea ports
Adds the ports of Africa south of Morocco, the Swahili coast, the Horn and the Red Sea (Stage 1.34) to
`terrain/ports_src.json`. Run order for the world: `north_coasts.py` → `med_coasts.py` → `data/med_ports.py` →
`data/africa_ports.py` → `data/shipyards.py` → `data/build_trade.py` → `build_terrain.py` → `data/shipyards.py` →
`data/build_trade.py` (check) → `build_sea.py`.

## `data/east_europe_ports.py` — the Slavic lands, the Baltic and the Russian north
Adds the ports of Stage 1.47 (Muscovy, Poland, Lithuania, the Teutonic Order, Livonia, Pomerania, the Hanse's Lübeck,
the Crimean Khanate, Ottoman Azak, Hungary-Croatia's Senj, Venetian Dalmatia, Denmark-Norway's Nidaros, Vardø and
Iceland) to `terrain/ports_src.json`. The map reaches 72°N for them (`terrain/med_coasts.py`, `LAT1`, with Natural
Earth everywhere north of `SEAM_ARCTIC`); channels open the Northern Dvina, the Pechora, the Narva, the Daugava, the
Trave, the Swine and Oder, the Frisches Haff, the Don, the Bay of Kotor and the Sound. A nation already on the map
gives a new port the yard of its other ports of the same size.

## `data/nordic_ports.py` — Sweden, Finland and the Sound
Adds the ports of Stage 1.48 (Sweden with Finland; Denmark's Copenhagen, Malmö and Visby) to `terrain/ports_src.json`;
run after `data/east_europe_ports.py`.

## `data/norway_ports.py` — Norway
Adds the ports of Stage 1.49 (Oslo, Tønsberg, Borg, Skien, Marstrand, Vågan) to `terrain/ports_src.json` and moves the
Norwegian crown's existing ports from Denmark to Norway; run after `data/nordic_ports.py`.

## `data/oceania_ports.py` — Oceania
Adds the ports of Stage 1.50 (Tonga, Fiji, Samoa, the Society Islands, Hawai'i, Maui, O'ahu, the Maori, Pohnpei,
Kosrae, the Chamorros, the Motu) to `terrain/ports_src.json`; run after `data/norway_ports.py`. Longitudes east of 180
are written as lon + 360: the map runs to 212°E (`terrain/med_coasts.py`, `LON1`), and `refresh()` takes Natural
Earth's western hemisphere again shifted by 360°. The flags are stand-ins (`flags/build_flags.py`, `oceania()`).

## `data/melanesia_ports.py`, `data/ainu_ports.py` — Melanesia and Ezo
Add the ports of Stage 1.51 to `terrain/ports_src.json`; run after `data/oceania_ports.py`. Stage 1.51 also makes the map
wrap: `terrain/med_coasts.py` runs from `LON0` = 165°W round to `LON1` = `LON0` + 360 (Natural Earth everywhere west of
`SEAM_WEST`, land drawn `WRAP_PAD` past `LON1`); `terrain/build_terrain.py` blends the first cells into those past the
seam; a stream across the seam in `terrain/build_sea.py` is given in two pieces. Longitudes in the data run from -165 to
195.

## `data/east_pacific_ports.py` — the eastern Pacific
Adds the ports of Stage 1.52 (eastern Polynesia; the Americas' Pacific coast from Haida Gwaii to Coquimbo) to
`terrain/ports_src.json`; run after `data/ainu_ports.py`. All lie west of the seam, as west longitudes.

## `data/caribbean_ports.py` — the Caribbean
Adds the ports of Stage 1.53 (Spanish Hispaniola, the Taino chiefdoms, the Lucayans, the Kalinago) to
`terrain/ports_src.json`; run after `data/east_pacific_ports.py`.

## `data/gulf_ports.py` — the Gulf, Yucatan and Central America
Adds the ports of Stage 1.56 (the Maya provinces of Yucatan, the Chontal of Tabasco, Coatzacualco, the Totonac, Aztec
Tochpan, the Huastec, the Calusa and Tocobaga of Florida, the Pech of the Bay of Honduras, the Guaymi of Veragua) to
`terrain/ports_src.json`; run after `data/caribbean_ports.py`.

## `data/south_atlantic_ports.py` — Brazil, Tierra Firme and the South Atlantic islands
Adds the ports of Stage 1.57 (the Tupi peoples of Brazil and the Arua of Marajo, the peoples of the Caribbean coast
of South America from Trinidad to Cartagena, Portuguese Angra and Vila Franca in the Azores and St Helena) to
`terrain/ports_src.json`; run after `data/gulf_ports.py`.

## `terrain/lakes.py` — the world's great lakes as in 1502
Stage 1.69: writes `terrain/lakes.json` from Natural Earth's 1:50 m lakes (download `ne_50m_lakes.geojson` and pass its
path), less every reservoir and other modern change, plus the Aral Sea whole (its 1950s shore), Lake Chad before the
droughts, the lakes of the Valley of Mexico and the Caspian (the hole in Natural Earth's land). `med_coasts.py` puts
them in `land.json` as `"lakes"`, apart from the land's polygons (no coast moves); `build_terrain.py` cuts them out of
the land, draws their shores from the coarse grid only, and closes them on the merchants' routing grid. Run it again
only to change the lakes (`lakes.json` is kept in the repository).

## `data/far_south_ports.py` — the far south of South America
Adds the ports of Stage 1.68 (the Charrua, Guarani and Querandi of the Rio de la Plata, the Tehuelche, Selk'nam,
Yaghan, Kawesqar, Chono, Huilliche, Mapuche and Chango, and the Inca's Aliamapu) to `terrain/ports_src.json`; run
after `data/north_atlantic_ports.py`. `terrain/med_coasts.py` runs the map to 70 S (keeping 47.5 S to 71.5 N as at
Stage 1.65 through `land_frozen_s.json`) and carves the Strait of Magellan and the Beagle channel; `build_terrain.py`
walls the route labels at 68.6 W south of 51.5 S so that no voyage is planned round Cape Horn.

## `data/north_atlantic_ports.py` — North America's Atlantic coast and Newfoundland
Adds the ports of Stage 1.58 (the Beothuk, Mi'kmaq, Innu, the St Lawrence Iroquoians of Stadacona and Hochelaga, the
Wabanaki, Wampanoag, Lenape, the Algonquians of the Chesapeake and Roanoke, the Guale, Timucua and Tequesta) to
`terrain/ports_src.json`; run after `data/south_atlantic_ports.py`. Channels in `terrain/med_coasts.py` open the St
Lawrence above Stadacona and Roanoke Inlet.

## `data/east_asia_ports.py` — East Asia
Adds the ports of Stage 1.46 (Ming China, Joseon Korea, Japan's shogun and clans, Ryukyu) to `terrain/ports_src.json`.
The map reaches 146°E for them; channels in `terrain/med_coasts.py` open the rivers to the inland capitals and
Japan's straits.

## `data/archipelago_ports.py` — the archipelago
Adds the ports of Stage 1.43 (Java, Sunda, Palembang, Bali, Brunei and Maynila, Sulu, Cebu, Butuan, Ternate, Tidore,
Banda, Hitu) to `terrain/ports_src.json`. The map reaches 131.5°E for them; a channel opens the Musi to Palembang.

## `data/mainland_ports.py` — mainland South-East Asia
Adds the ports of Stage 1.42 (Ayutthaya, Ligor, Chanthaburi, Patani, Kelantan, Pahang, Kampot, Prey Nokor,
Panduranga, Kauthara, Thuan Hoa, Van Don, Thang Long) to `terrain/ports_src.json`. The map reaches 110.5°E for them;
channels in `terrain/med_coasts.py` open the Chao Phraya, the Saigon river and the Red River.

## `data/bay_ports.py` — the Gulf's head, the Bay of Bengal and Sumatra
Adds the ports of Stage 1.41 (Basra, Bahrain, Qatif, Julfar, Masulipatnam, Puri, Arakan, Pegu, Martaban, Cosmin,
Tenasserim, Lamuri, Pedir, Pasai, Aru, Barus) to `terrain/ports_src.json`.

## `data/malacca_ports.py` — the Strait of Malacca
Adds the sultanate of Malacca's ports (Malacca, Kedah, Singapura; Stage 1.37) to `terrain/ports_src.json`. The map
reaches 105°E for them (`terrain/med_coasts.py`, `LON1`); the rest of South-East Asia is unpeopled.

## `data/india_ports.py` — Indian Ocean ports
Adds the ports of the Persian Gulf, southern Arabia, Sind, India, Ceylon, the Maldives and Bengal (Stage 1.36) to
`terrain/ports_src.json`. Run order for the world: `north_coasts.py` → `med_coasts.py` → `data/med_ports.py` →
`data/africa_ports.py` → `data/india_ports.py` → `data/malacca_ports.py` → `data/bay_ports.py` → `data/mainland_ports.py` → `data/archipelago_ports.py` → `data/east_asia_ports.py` → `data/east_europe_ports.py` → `data/nordic_ports.py` → `data/norway_ports.py` → `data/oceania_ports.py` → `data/melanesia_ports.py` → `data/ainu_ports.py` → `data/east_pacific_ports.py` → `data/caribbean_ports.py` → `data/gulf_ports.py` → `data/south_atlantic_ports.py` → `data/north_atlantic_ports.py` → `data/far_south_ports.py` → `data/shipyards.py` → `data/build_trade.py` → `build_terrain.py` →
`data/shipyards.py` → `data/build_trade.py` (check) → `build_sea.py`.

## `data/shipyards.py` — local shipyards
Takes out of each port's shipyard list the hull types its nation would not have built in 1502 (Stage 1.35), in
`terrain/ports_src.json` and `godot/data/ports.json`. Edit `RULES` / `ADD` and re-run.

## `data/med_ports.py` — Mediterranean ports
Adds the eastern ports (name, nation, position, kind, shipyard and terrain tweaks) to `terrain/ports_src.json`.

## `terrain/build_terrain.py` — heightmap, coast distance and ports
Turns the coastline polygons in `terrain/land.json` into the tiled terrain (`godot/data/terrain.json`, `terrain_c.dat` and
`terrain_tN.dat`: see the README, Stage 1.34) and the merchants' routing grids (`route.dat`, `route_offing.dat`, `route_band.dat`, `route_coarse.dat`)
and places each port's town and dock (`godot/data/ports.json`, from `terrain/ports_src.json`).
Requires Python 3 with `numpy`, `scipy`, `shapely` and `Pillow`: `python tools/terrain/build_terrain.py` (about 45 s)

## `people/` — people and their clothes (Stage 1.83)
`python tools/people/build_people.py` (about 6 minutes; needs `numpy`, `scipy`, `scikit-image`, `fast-simplification`) makes
`godot/data/people/man.bin`, `woman.bin` and `child.bin`; `--only=cloak,shirt,hair` redoes just those. `python tools/people/build_clothing.py`
writes `godot/data/clothing.json`. `shapes.py` describes bodies, heads, hair and beards; `faces.py` the features of faces and their expressions; `wear.py` the garments. Each garment is cut from
the shape of the body itself, so once written it fits men, women and children, thin, stout or strong.
- *Style (Stage 1.91):* `style.py` holds the proportions (`Body2`), features, hair and beards, and adapts `wear.py` to them; `build_people.py` installs it. `PARTS` are the
  seven sliders. A full build takes about six minutes.
- *A new garment:* a function in `wear.py` under `@item(name, label, slot, who, covers)`, returning its parts, each with a colour zone 0-3;
  `covers` says what it hides of the layers beneath, which are then drawn in so that they don't poke through. Run `build_people.py`.
- *What seamen wear* (Stage 2.22): `CREW` in `build_clothing.py`, one `crew(sailor, novice, boatswain, gunner, soldier, carpenter, pilot, rower)` for each region; leave out what a people had not.
- *A new outfit or people:* a line in `build_clothing.py`, such as `'pelote wool dark leather brass'` (garment, then a palette for each zone;
  `?0.3` at the end: worn by three in ten). Run it.
- *Bones:* thirteen that are posed as nodes (`BONES` in build_people.py, people.gd and character_rig.gd, in the same order) and, from Stage 2.38, sixteen more for hands, fingers, thumbs and toes (`People.FINE`; `hand_joints`, `hand_weights`), which only the near meshes use and `CharacterRig._fine` turns; what is tight below the ankle goes with the foot, what hangs loose there with the shin.
- *Mouths:* the head is cut finer about the mouth (`style.finer`) before the opening is made in it.
- *See it:* `godot --path godot -s tests/people_sheet.gd -- out.png iberia:woman japan:man:rich item:man:0.8:0.3:shirt,hose,cloak`
  (`--face`, `--far`, `--pose=walk|sit|kneel|crouch`). Then run `tests/people_test.gd`.

### Character models (`blender/build_crew.py` → `godot/assets/models/crew.glb`)
*(Superseded by `people/` in Stage 1.83; `crew.glb` is still used for what people hold: mop, hammer, crate, parrot.)*

Roots and part prefixes: Sailor `S`, Captain `C`, Townsman `M`, Woman `W`, Boy `B`, Girl `G`. Each has `<P>_Hips > <P>_Torso >
<P>_Head`, `<P>_ArmL/R`, `<P>_ArmL/R > <P>_ForeL/R` (origin at the elbow), `<P>_LegL/R > <P>_ShinL/R` (origin at the knee); townsfolk also have `<P>_Skirt` (standing) and `<P>_SkirtSit` (seated drape) and a head
piece (`M_Cap`, `B_Cap`, `W_Kerchief`, `G_Ribbons`). Townsfolk materials are named `Town<P><Part>` (Cloth1/2/3, Linen, Skin,
Hair…) and are recoloured per person by `scripts/character_rig.gd`.
Faces: the head's `*Face` material is replaced in Godot by `shaders/face.gdshader` (procedural eyes, brows and mouth on the
head's UVs), randomised and animated by `CharacterRig.randomize_face` / `face_update`.
Garments (`<P>_Skirt`, `<P>_SkirtSit`, the captain's `C_Hips`) and hair/head-cloths use `shaders/toon_cloth.gdshader`, which pushes
vertices out of limb capsules fed each frame by `CharacterRig.cloth_update`.

## items/build_icons.py (Stage 1.89)
- `tools/items/build_guns.py [gun_saker shot_bar ...]` (Stage 1.93): the pictures of guns and shot, in the same way.
The pictures of things the captain can carry: `godot/assets/items/<id>.png`, 160 px on a clear ground. Food, drink and physic are small models rendered in
Blender (Cycles on the CPU, some four seconds each); the maps are cut from the game's own chart and browned. `python tools/items/build_icons.py [id ...]`
(needs `bpy`, numpy, Pillow). A new thing: a function of its id here, and an entry in `godot/data/items.json`.

## `data/build_captains.py` — the captains for hire (Stage 2.39)
Writes `godot/data/captains.json` from the table in it: nation, name, home port, stars for sailing, trading and fighting, a line about him or her. It stops if a nation has none.
Plain Python: `python3 tools/data/build_captains.py`.

## `world/place_lairs.gd` and `blender/build_lair.py` — pirates' lairs (Stage 2.39)
The first looks along the coast near each place in its table for low, level ground with deep water close by and no port near, and writes `godot/data/lairs.json`: `godot --headless --path godot -s ../tools/world/place_lairs.gd`.
Run it again if the terrain changes. The second makes the huts, lookout, jetty and so on, and the casks and planks that float where a ship went down (`godot/assets/models/lair.glb`).

## `wildlife/build_wildlife.py` and `audio/build_wildlife_sounds.py` — sea animals and birds (Stage 2.39)
One function per kind, 59 of them, each a few hundred triangles with vertex colours and no texture; `python3 tools/wildlife/build_wildlife.py [kind ...]` writes `godot/assets/wildlife/<kind>.glb`. The UVs say how a point swims or flaps
(`godot/shaders/wildlife.gdshader`). Where, when and how each is met is in `godot/data/wildlife.json`. The sounds are those `build_region_sounds.py` had not made already.

## audio/build_town_sounds.py, audio/build_sea_music.py (Stages 2.53, 2.56)
`python tools/audio/build_town_sounds.py [voices|steps|doors]` writes the townspeople's voices (`say_*`), footsteps (`step_*`) and doors (`door_*`) to `godot/assets/audio/region/`.
`python tools/audio/build_sea_music.py [name ...]` writes the tunes of the open sea to `godot/assets/audio/music/`; where each is heard is `SEAS` in `godot/scripts/regions.gd`.

## items/build_gift_icons.py (Stage 2.55)
The pictures of presents, made like the rest of the captain's things: `python tools/items/build_gift_icons.py [id ...]`.

## Stages 2.68 to 2.70
- `python tools/people/build_fit.py`: where hats and garments lie, for hair and beards to keep clear of (`godot/data/people/fit.bin`). After `build_people.py`.
- `godot --headless --path godot -s ../tools/ships/build_tops.gd`: the shape of every hull from above, for ropes and sails to be stopped by (`godot/data/hull_tops.bin`). After a ship's model changes.
- `python tools/terrain/paint_chart.py`: the land on the world map and the small chart.
