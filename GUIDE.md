# Cape & Crown: guide

The patch notes are in [README.md](README.md).

## Play
Open Godot → **Import** → choose `godot/project.godot` → **Import & Edit** → press **F5**.

A new game starts in the captain's own house in Lisbon, with a first errand that teaches the ropes: follow the gold mark to the tavern, then to your barca at the quay. Press **F** beside her to board (other hulls can be chosen from the port screen while docked). Back at the berth, press **F** to dock, then **Go Ashore**.

At sea: **A/D** put the helm over (eases back amidships when released) · **W/S** raise/lower sail · **R** oars (bergantim, barinel, fusta, galley) · **V** through the captain's eyes · **K** officers · **E** leave the helm / back to it · **F** dock at a port, anywhere inside the dashed line round its quay · **I** ship components · **O** the captain's clothes · **J** journal · **P** belongings · click a ship or **T** to look at her · **U** your record · mouse drag to orbit, wheel to zoom · **C** reset camera · **H** help.

The game opens on the start menu: **Continue** (newest save), **New Game**, **Load Game**, **Settings**, **Quit**. In game, **Esc** opens the pause menu (resume, save, load, settings, main menu, quit); **F5** quick-saves to slot 1, **F9** loads the newest save. **Space** skips a film or scene. **F11** (or Alt+Enter) changes between a window and borderless full screen; **Settings → Display → Window** has both, and exclusive full screen.

*A bed for the night (Stage 2.65):* between half past five in the evening and half past five in the morning (or when he is tired out), talk to the keeper of an inn or tavern and rent a bed; a gold mark hangs over it. Walk there and press **F** to sleep. In your own house in Lisbon the bed costs nothing.

*Officers and the helm (Stage 2.38):* sign on a first mate, a pilot or a quartermaster in port (**Harbour → Officers**, or **K**), pick a port to make for there or by clicking it on the World Map (**M**), and press **E** at sea: he takes the helm and sails there while you walk the deck (**WASD**, **Shift** hurries, **V** first person, **F** at the shrouds climbs to the crow's nest). **E** again walks the captain back to the helm; there is no need to in a fight: the mate handles her (a cargo ship or courier runs; an adventure or combat ship fights whoever is no stronger, with her guns from a distance or by boarding, and runs from the rest), and at the port he was given he docks her himself.

*Captains, fame and pirates (Stage 2.39):* **Harbour → Captains** signs on captains for your other ships and sends them trading or after corsairs by themselves, for some days or until you call them back; choose there how much hull, crew or money they may lose before they give it up (Stage 2.69). **U** is your record: points to spend on what you have learnt, your fame and infamy, and how each nation stands to you. Sail slowly over goods in the water (◆ on the small chart; 🏴 with a battle trophy) to haul them in; trophies are handed in at a capital (**Harbour**). Think before you fire on honest ships: whoever sees it will tell. **T** close to a ship may show that she is a smuggler.

*Money (Stage 2.86):* the **Bank** page of the port screen (or the money changer himself, in a town) changes ducats for the money of the place and back, keeps your money at interest, and lends. Markets deal in the money of the place or in ducats with a little put on: choose at the top of the page. Where no money passes the Market page is called **Barter**: set what you give against what you take, or press *What would they take for it?* A loan wants both fame and standing with the nation (**U**), and is paid back at any of its banks. **P → Money** shows the coins you carry, what you have left where, and what you owe.

In town: **WASD** walk · **Shift** run · **X** (or **Ctrl**) stoop and stand up again (under a low door he does it by himself) · **Space** jump, or climb onto what is before you · **F** talk to anyone nearby, open, shut or knock at a door, board your ship (at the quay) · **M** the whole town on a map · **J** journal (several errands at once: *Follow this one* chooses which has the gold mark) · **P** belongings, and the people you know (*Social*) · **O** clothes · mouse drag to look, wheel to zoom · **V** (or the wheel all the way in) through his own eyes, the mouse turning his head · **C** reset camera · **H** help. The clock runs in town: a day lasts 24 real minutes. At sea, under way, days pass 8 times faster (a day in 3 real minutes; **Settings → Gameplay → Time at sea** sets 4x–12x), so an ocean crossing takes about the weeks it did in 1502.

In the towns one can walk in (Iberia, Italy, the Adriatic, the Greek islands, Northern Europe) ships, armour and sails are bought of the master shipwright in the shipyard, guns and shot of the gunfounder (*Guns* on the map); elsewhere on the port screen. Armour and sails come in four conditions, a new lot every eight days.

## Making a test build (export)
Everything is set up in `godot/export_presets.cfg` (Windows and Linux, x86_64, each a single executable with the game
data packed inside). Once, install the export templates: in the editor, **Editor → Manage Export Templates →
Download and Install** (they must match the editor version, 4.8.stable).

Then **Project → Export…**, choose **Windows Desktop** (or **Linux**) and **Export Project**. Untick **Export With
Debug** for a release build. The file lands in `builds/windows/CapeAndCrown.exe` (`builds/` is not committed). Hand out
that one file: no install, no other files needed. From the command line instead:

    godot --headless --path godot --export-release "Windows Desktop" ../builds/windows/CapeAndCrown.exe

Notes for test builds:
- The version testers see (bottom right of the main menu, and in the .exe's file properties) is
  `application/config/version` in `project.godot` and `application/file_version` / `product_version` in the
  preset. Bump them together for each build you hand out.
- The game's data (`godot/data/*.json`, `terrain.dat`, `terrain_s.dat`) is read straight from disk, so the presets include `*.json`
  and `*.dat` explicitly; the headless test scripts (`godot/tests/`) are left out.
- Saves and settings live in the player's own folder: `%APPDATA%\CapeAndCrown` on Windows,
  `~/.local/share/CapeAndCrown` on Linux.
- The exe isn't code-signed, so Windows SmartScreen will warn on first run ("More info → Run anyway").
- On PCs without Vulkan/Direct3D 12 the game falls back to OpenGL by itself.

## Branches
- `main` — the last working build you have approved. Never broken.
- `stage-*` — work in progress for each stage. Tested there, then merged into `main`.

## Folder layout
```
godot/            Godot 4 project (open godot/project.godot)
  assets/models/  caravel.glb, props.glb, crew.glb, ships/<type>.glb (generated — see tools/)
  assets/towns/   walk_buildings.glb, walk_furniture.glb — hollow buildings and furniture for towns on foot (generated —
                  see tools/); lisbon.glb and lisbon_town_*.png are the old hand-made Ribeira, no longer used
                  kit_iberia.glb — houses and street furniture for the towns of a culture, sea_iberia.glb the same as seen from the sea; ground/ — paving
                  cultures/<culture>.glb — buildings for the towns of every other culture, by type (in use: those with a <culture>_walk.glb; see tools/)
  assets/wildlife/ sea animals and birds (generated: tools/wildlife/)
  assets/textures terrain, ocean and foam textures (generated)
  data/           game data: ports, goods, ships, discoveries, officers, terrain heightmap; sea_towns/ — walkable towns noted down
                  for the open world (after changing such a town's plan run tools/towns/bake_sea_town.gd)
                  town_plans/ — street plans for the other ports, town_kits/ — measures of their buildings, town_things/ — furniture and
                  street objects of every culture (none of them in use yet)
  scenes/         main.tscn (at sea), ship.tscn, town.tscn (on foot in a town)
  scripts/        GDScript (World + Game autoloads, ship, crew, camera, terrain, towns, ocean, wake, HUD, port screen,
                  town, town_plan/town_walk/town_rooms (a town on foot), town_layout (zones and streets), town_streets (its ground), town_floor (the same as built beforehand), town_routes, town_signs, townsfolk (with town_poses: what they do, hand_props: what they hold), greenery, town_solids (outlines of what one bumps into), player,
                  town camera/HUD/minimap, character rig)
  shaders/        cel shading, outlines, terrain, ocean, wake, ropes, waving flags; waves.gdshaderinc: the sea's shape,
                  which must agree with World.wave_height()
tools/            content generators (Blender model script, terrain builder)
```

## Design notes (decided, not built yet)
- **Fame and what it brings** (Stage 2.39). The numbers are all in `godot/data/renown.json` and `skills.json`, to be tuned. Fame comes only from corsairs and their trophies so far; random errands, the storyline and royal
  commissions are to give it too. The thresholds for a third and fourth ship besides the flagship (300 and 1200) are guesses made for that.
- **Wrecks** (Stage 2.63). `data/wrecks.json` holds the ships there is only one of ("named"): hull, the port off which she lies, what is told of her, what her restoration costs. A restored one keeps its mark (`relic` in her own
  dictionary, `Game.ship_relic` for the flagship), saved with her; what such a ship can do that others can't is still to be decided. Of the special equipment only the salvage tackle does anything yet; of the figureheads, none.
- **Not yet:** nobody lives in the pirates' lairs and one can't go ashore there; captains can't be talked to in person.

- **The other towns on foot.** Lagos was the first to be made from its finished plan (Stage 2.34); the other 26 Iberian towns followed in Stage 2.49, Italy, the Adriatic and the Greek islands (29) in Stage 2.52, Northern Europe (70) in Stage 2.58, the Maghreb, the Levant, the Ottoman coasts and Arabia (46) in Stage 2.64, India and Ceylon (22) in Stage 2.66, Africa south of the Sahara (20) in Stage 2.67, Southeast Asia (43) in Stage 2.71, East Asia (34) in Stage 2.73, Mexico and the Caribbean (39) in Stage 2.74, South America (34) in Stage 2.75, North America (23) in Stage 2.77, Polynesia (21) in Stage 2.78, and Micronesia and Melanesia (14) in Stage 2.79: every port of the game can be walked in now. How one is opened is in `tools/README.md`, "Opening a town that has a finished plan". Plans of 422 ports in `godot/data/town_plans/`, buildings of 58 cultures in `godot/assets/towns/cultures/` with their measures in `godot/data/town_kits/`, things in `godot/data/town_things/`. Only those of open towns are in builds (`tools/towns/export_filter.py`). A town is open when `godot/data/town_layouts.json` and `TOWN_SCENES` in `game.gd` have it. All ports by culture, with a suggested order, are in the sheet "Cape & Crown ports by culture".
  What was learned from them:
  - **A town on a slope** (`TownPlan.ramped()`, every finished layout): the land behind the quay is cut back until one can walk up it; streets steeper than 0.40 become steps as the town is built (`town_streets.gd`, `_stairs`); a house stands no higher than one can get to from the street before it; where the ground beside it falls more than three metres it gets a plinth (`town_walk.gd`, `_plinths`); no bank is steeper than about forty degrees (`_ease`). Porto is the hardest test of all this.
  - **What a town is known by** (`CASTLES`, `HARBOUR_TOWERS` in `tools/towns/build_layouts.py`): a castle is a court within a wall with four towers, an open gate and a keep (`castle` in the plan, `town_walls.gd`, `_landmarks`); the round tower over the harbour is `towers`. Particular great churches, the Giralda or the Torre del Oro in their own shapes, are not made: the towns have the kit's church and round tower.
  - **Every other culture** still needs: its buildings read from `town_kits`/`cultures` as a walkable kit (`town_walk.gd` and `town_layout.gd` know only `data/kits/`: street kinds, zones, signs, what the pieces are for); light models for the sea (`build_sea_kit.py`); clothes and faces for its people; a way of sitting on the ground, for low tables, mats and carpets; and its own words in `town_names.json` (the entry `""` serves meanwhile, but speaks of priests and candles).
  - **No town of more than 300 buildings:** Godot cannot lay the ways of a much larger one in one piece (Barcelona failed with 367; 332 worked). `CAP` in `tools/towns/build_layouts.py` sees to it (Stage 2.35).
  - **Holes and flickering** (Stage 2.35): before a town is opened, `check_ground.gd` and, for a kit not used before, `dump_faces.gd` with `check_flicker.py`. The buildings of the other cultures (`tools/towns/kits/`, with a mesh builder of their own) have all been checked (Stage 2.47, `kits/check_kits.py`), and into every one of the 861 one is meant to enter a man can walk (Stage 2.48, `tests/low_doors_test.gd`), stooping where it is low: `head` in the kit's JSON is the height over each spot, which `town_walk.gd` gives to the player and the townsfolk. Stairs with air between the treads (`ladder`) need a slope laid over them when such a town is opened; Iberia's are set apart by `MB.part_faces` (`tools/blender/tw_common.py`). A building that isn't one rectangle needs its `parts` in `town_plan.gd`.
  - **Disk:** a town from the sea takes 100 to 250 KB, so some 60 MB for all.
- **Residents of walkable towns** (agreed December 2026; made and tested with Lagos, Stage 2.34). People are not saved: a town's are made again from its seed each time (Lisbon 1502, others 1502 and their name) and dropped on leaving; bodies and clothes are one shared library. Measured: the same people every time; no memory kept by going to and fro (0 MB in four journeys, once the plans were let go of); 0.8 to 1.7 ms a frame for the folk of either town, 165 to 225 of them, on a slow processor; nothing of them in the save. A town that says nothing of its people in `town_layouts.json` has seven grown ones to ten houses.
  *Not built yet:* when people can die, save only what differs from the seed: town, who, what (dead since a day, replaced by seed n, story marks). A replacement moves into the empty home, so no town empties. 423 ports of 20 come to some 0.3 MB if every one had a record of seed and id, 9 MB with full looks. A change to how people are made reshuffles them: before a release freeze the maker, or save the looks of those the player has met.
- **Time advances with the story.** The game stays set in 1502 while the world's regions are built; later the date
  moves forward with story progress (not with days at sea), and ports, nations and borders are revisited then to
  follow history (e.g. Portuguese Sofala 1505, Mozambique 1507, Hormuz 1507, Goa 1510, Malacca 1511; the Ottoman
  conquest of Egypt 1517; the Hospitallers to Malta 1530).
- **Ship types follow the date.** New designs appear as the story reaches their era (the galleass after 1571, the
  xebec, the fluyt, frigates and ships of the line in the 1600s–1700s, ...). Designs that are superseded leave the
  ordinary shipyards and grow rarer at sea, but stay buildable in a **player-owned shipyard**, so a player can keep
  sailing the old ships they like.
- **Each ship model is to be built by hand, later.** The hulls in the game now are prototypes, made by Blender
  scripts (nearly all by `tools/blender/build_ships.py`, from a table of specs). They are to be replaced one at a time, as each is
  needed, by a model built individually for that ship. Until that work is asked for, the ship models are left as they
  are. **That work has begun** (Stage 1.94, `tools/blender/build_ship_hd.py`, which is the way for all of them). The order agreed, a chunk at a time; what is new in one serves the next. The old ships' files are all gone:
  1. ~~barca~~, ~~barinel~~ (forecastle, second mast, lateen, sweeps)
  2. ~~her relatives: crayer, balinger, barque, pinasse, buss~~
  3. ~~caravels: lightCaravel, caravelaRedonda, naveLatina~~
  4. ~~nau (tall castles, bowsprit, topsails and tops, lidded gun ports; guns drawn together, and more simply far off)~~
  5. ~~the other round ships: bark, nef, hulk, cog, marciliana, caramoussal~~
  6. 6.1: ~~galleon~~ (two gun decks, 40 guns); 6.2: ~~greatShip, carraque~~ (58 and 50 guns)
  7. ~~small galleys: bergantim, fusta, fragata, feluca, caique~~ (benches, outrigger, spur, bow battery `GunMount_B_*`)
  8. ~~large galleys: galley, galiot, bastarda, galeaGrossa, tarida~~
  9. ~~the North: knarr, birlinn, koch, lodya, ushkuy, shnyaka, skuta, femboring, itaomachip~~ (lapped and sewn planking)
  10. ~~Indian Ocean and Nile: sambuk, mtepe, dhoni, parao, djerm~~
  11. ~~Southeast Asia: lancaran, jong, ghe, korakora, karakoa, balangay~~ (tanja sails, floats and paddlers)
  12. 12.1: ~~China: wangkang, fuchuan, shachuan~~; 12.2: ~~Korea: maengseon, jounseon~~; 12.3: ~~Japan: kenminsen, sekibune, kobaya~~ (junk sails, flat bows, shield walls)
  13. ~~Pacific canoes under sail and the balsa raft: tongiaki, kaulua, proa, lakatoi, wakataua, masawa, balsa~~
  14. ~~canoes and boats: tomoko, tomol, tluu, acalli, canoa, chem, twincanoe, igara, birchbark, mishoon, barkcanoe, dalca, wampo, piragua, rowboat, tubeboat~~

  The plan covers the look only: a ship's type id, stats, crew places and guns stay, so a new model must bring the
  named nodes the game looks for (see `tools/README.md`).
- The aim is every sailing-ship type up to the coming of steam (early 1800s), available as the story's clock allows. The list of those to come is at the end of this file.

- **The first plan** had two stages: Stage 1, the sailing slice (patches 1.1 on), and
  **Stage 2 — Core loop:** trading, provisions, fleet officers, combat, discoveries, world map.

## Ships after 1502 (the list, December 2026)

The 112 types from 1503 to the coming of steam, lightest first. Tons are a typical ship of the type, in the measure of `ships.json`; all sizes and dates are rough, those marked (?) most of all: look each up properly before she is built.

- **Only build those that are asked for.** When one is finished, mark her done here.
- **While they are being tried, every ship on this list is free and to be had at Lisbon's port only**, so that she can be sailed at once without debug commands: put her in `LATER` in `tools/data/build_ship_stats.py` (with the year she comes in). She is taken with all her guns, shot, a full crew and thirty days' stores, and hands them back when she is changed for another. No other yard, no merchant, no corsair has her until the story's clock runs.
- **Guns of later than 1502** are tried in the same way (Stage 2.81): free, at Lisbon's gunfounder only, and only on ships of their own time. A new later ship needs her year in `UNTIL` in the same script, or she will take nothing but the guns of 1502.
- **Shared hulls:** schooner, brigantine, brig and snow could share one or two hulls; so could the fluyt, hagboat and collier.
- **Names:** the game has a small "Barque", "Bark", "Galiot" and "Fragata" already; the later barque, the Dutch galliot and the frigates need names nobody can mistake for theirs.
- **The slave ship** perhaps only in the encyclopedia or as an enemy, not to be bought: to be decided.
- Kayaks and umiaks are missing too, but they are older than 1502. The clippers and 120-gun ships of the 1840s–50s are the end; paddle steamers (from 1807) could close the story.
- **What a big ship costs to draw** (measured in Stage 2.20) does not grow with her guns, oars or crew any more: guns of one kind, shut ports, oars, distant oarsmen and most of a fighting crew are each drawn together. A new ship keeps that up if her nodes have the names in `tools/README.md` (`GunMount_*`, `GunPort_*`, `OarMesh_*`, `Rower_*`). What still counts: kinds of gun aboard at once, whole people near the camera (`Muster.RIGS`, `Oarsmen.WHOLE`), triangles in the hull (the galleass has 104,000).

| No. | Ship | From | In use | Tons | Built |
|---|---|---|---|---|---|
| 1 | Pilot gig | Cornwall | 1790s–1900s | 1 |  |
| 2 | Whaleboat | Basques, Netherlands, Britain, America | 1600s–1900s | 2 |  |
| 3 | Bateau | New France, British America | 1660s–1800s | 3 |  |
| 4 | Vinta (?) | Sulu, Mindanao | 1600s–today | 3 |  |
| 5 | Canot du maître (Montreal canoe) | New France | 1700s–1800s | 4 |  |
| 6 | Shallop | Europe, colonial America | 1500s–1700s | 8 |  |
| 7 | Peleleu | Hawaii | 1790s–early 1800s | 10 |  |
| 8 | Pahi (?) | Tahiti, Tuamotus | 1600s–1800s | 12 |  |
| 9 | Speronara | Malta, Sicily | 1600s–1800s | 12 |  |
| 10 | Galway hooker | Ireland | 1700s–1900s | 12 |  |
| 11 | Gun yawl (kanonjolle) | Sweden | 1770s–1800s | 15 |  |
| 12 | Chaika | Zaporozhian Cossacks | 1500s–1600s | 15 |  |
| 13 | Drua | Fiji | 1700s–1800s | 20 |  |
| 14 | Kalia | Tonga, Samoa | late 1700s–1800s | 20 |  |
| 15 | Trechandiri | Greece | 1600s–today | 20 |  |
| 16 | Botter | Netherlands | 1700s–1900s | 20 |  |
| 17 | Fast crab | Pearl River smugglers | 1820s–1840s | 25 |  |
| 18 | Penjajap | Malay world | 1500s–1800s | 30 |  |
| 19 | Shitik | Siberia, Okhotsk | 1600s–1700s | 30 |  |
| 20 | Padewakang | Sulawesi | 1700s–1900s | 35 |  |
| 21 | Saveiro | Brazil (Bahia) | 1600s–1900s | 35 |  |
| 22 | Norfolk wherry | England | 1600s–1900s | 35 |  |
| 23 | Garay | Sulu, Iranun raiders | 1700s–1800s | 40 |  |
| 24 | Gun sloop (kanonslup) | Sweden, Denmark, Russia | 1770s–1850s | 40 |  |
| 25 | Pinky | New England | 1700s–1800s | 40 |  |
| 26 | Jahazi | Swahili coast | 1800s–today | 45 |  |
| 27 | Sacoleva | Greece, Turkey | 1600s–1800s | 45 |  |
| 28 | Boeier | Netherlands | 1500s–1800s | 50 |  |
| 29 | Jekt | Norway | 1500s–1900s | 50 |  |
| 30 | Yathra dhoni | Ceylon | 1800s–1930s | 50 |  |
| 31 | Barca longa | Spain, France | 1600s–1700s | 50 |  |
| 32 | Patache | Spain, Portugal | 1500s–1700s | 60 |  |
| 33 | Chasse-marée | Brittany | 1700s–1800s | 60 |  |
| 34 | Tartane | France, Italy, Spain | 1500s–1800s | 60 |  |
| 35 | Scampavia | Russia (Baltic) | 1700s | 60 |  |
| 36 | State yacht (jacht) | Netherlands, England | late 1500s–1700s | 60 |  |
| 37 | Tjalk | Netherlands, north Germany | 1600s–1900s | 70 |  |
| 38 | Gallivat | Maratha coast | 1600s–1700s | 70 |  |
| 39 | Ketch | England, New England | 1600s–1800s | 70 |  |
| 40 | Smack | North Sea | 1600s–1800s | 70 |  |
| 41 | Chialoup | Dutch East Indies, Java | 1600s–1700s | 70 |  |
| 42 | Bermuda sloop | Bermuda, Jamaica | 1600s–1800s | 80 |  |
| 43 | Scout yacht (*Halve Maen* type) | Dutch East India Company | 1590s–1600s | 80 |  |
| 44 | Pattamar | Malabar, Konkan | 1500s–1900s | 80 |  |
| 45 | Lugger | England, France | 1700s–1800s | 80 |  |
| 46 | Trabaccolo | Venice, Dalmatia | 1600s–1900s | 90 |  |
| 47 | Schooner | New England, then worldwide | c. 1700–1900s | 90 |  |
| 48 | Lanong | Iranun, Mindanao | 1700s–1800s | 100 |  |
| 49 | Lorcha | Macau | 1500s–1800s | 100 |  |
| 50 | Maransen | Ryukyu | 1700s–1800s | 100 |  |
| 51 | Thames sailing barge | England | 1700s–1900s | 100 |  |
| 52 | Bilander | Netherlands, England | 1600s–1700s | 100 |  |
| 53 | Sumaca | Brazil, River Plate | 1600s–1800s | 100 |  |
| 54 | Full-rigged pinnace | England, Netherlands | 1500s–1600s | 100 |  |
| 55 | Naval cutter | Britain | 1740s–1830s | 120 |  |
| 56 | Dutch galliot (galjoot) | Netherlands, Baltic | 1600s–1800s | 120 |  |
| 57 | Brigantine (two-masted) | Europe, America | 1600s–1800s | 130 |  |
| 58 | Kuff | Netherlands, north Germany | 1700s–1800s | 130 |  |
| 59 | Panokseon | Korea | 1555–1800s | 140 |  |
| 60 | Pojama | Sweden | 1760s–1800s | 140 |  |
| 61 | Bezaisen (higaki, taru and kitamae ships) | Japan | 1600s–1800s | 150 |  |
| 62 | Turtle ship | Korea | 1592–1800s | 150 |  |
| 63 | Tong'an ship | Qing navy, Fujian pirates | 1700s–1800s | 150 |  |
| 64 | Zabra and galizabra | Spain | 1500s–early 1600s | 150 |  |
| 65 | Pinisi | Sulawesi | 1800s–today | 150 |  |
| 66 | Settee | Spain, Italy, Levant | 1500s–1800s | 150 |  |
| 67 | War caravel (caravela de armada) | Portugal | 1500s–1600s | 160 |  |
| 68 | Mediterranean pink (pinco) | Genoa, Spain | 1600s–1800s | 170 |  |
| 69 | Baltimore clipper | Chesapeake | 1780s–1820s | 180 |  |
| 70 | Snow | Britain, Scandinavia | 1600s–1800s | 180 |  |
| 71 | Guineaman (slave ship) | Britain, France, Portugal, others | 1600s–1800s | 180 |  |
| 72 | Bomb ketch | France, Britain | 1680s–1820s | 200 |  |
| 73 | Polacca | Mediterranean | 1600s–1800s | 200 |  |
| 74 | Ghanjah | Oman, Gujarat | 1700s–1900s | 200 |  |
| 75 | Brig | Europe, America | 1700s–1800s | 200 |  |
| 76 | Dunkirk frigate | Spanish Netherlands | early 1600s | 200 |  |
| 77 | Xebec | Barbary coast, Spain, France | 1600s–1800s | 220 |  |
| 78 | Udema | Sweden | 1760s–1790s | 220 |  |
| 79 | Grab (ghurab) | Maratha coast, Oman | 1600s–1800s | 250 |  |
| 80 | Baghlah | Kuwait, Oman, Persia | 1700s–1900s | 250 |  |
| 81 | Red-seal ship | Japan | 1590s–1635 | 270 |  |
| 82 | Fluyt | Netherlands | 1595–1700s | 300 |  |
| 83 | Corvette and ship-sloop | France, Britain | 1670s–1800s | 300 |  |
| 84 | Whaleship | Netherlands, Britain, Nantucket | 1600s–1800s | 300 |  |
| 85 | Dutch pinas | Netherlands | 1600s | 300 |  |
| 86 | Atakebune | Japan | 1500s–1609 | 300 |  |
| 87 | Red-head junk | Teochew coast, Siam trade | 1720s–1800s | 300 |  |
| 88 | Collier (cat-bark, as Cook's *Endeavour*) | England | 1700s–1800s | 350 |  |
| 89 | Three-masted barque | Europe, America | late 1700s–1900s | 350 |  |
| 90 | Turuma | Sweden, Finland | 1760s–1800s | 350 |  |
| 91 | Hagboat | Northern Europe | 1600s–1700s | 380 |  |
| 92 | Race-built galleon | England | 1570s–early 1600s | 400 |  |
| 93 | Great ghali (?) | Aceh | 1500s–1600s | 400 |  |
| 94 | Atlantic packet | United States | 1818–1850s | 500 |  |
| 95 | Date Maru type (Japanese-built galleon) | Sendai | 1613 | 500 |  |
| 96 | Hemmema | Sweden, Russia | 1760s–1800s | 550 |  |
| 97 | Sixth-rate frigate (20–28 guns) | Britain, France | 1690s–1810s | 550 |  |
| 98 | Galleass and Ottoman mahone | Venice, Naples, Ottomans | 1500s–1700s | 700 | **done** (2.20: `galleass`) |
| 99 | East Indiaman | England, France, Denmark, Sweden | 1600–1830s | 800 |  |
| 100 | Retourschip | Dutch East India Company | 1600s–1700s | 900 |  |
| 101 | Two-decker of 44–50 guns | Britain, Netherlands, Russia | 1650s–1800s | 900 |  |
| 102 | Fifth-rate frigate (32–40 guns) | Britain, France, Spain | 1750s–1830s | 950 |  |
| 103 | Manila galleon | Spanish Philippines | 1565–1815 | 1,000 |  |
| 104 | Blackwall frigate | Britain | 1837–1870s | 1,000 |  |
| 105 | Clipper | United States, Britain | 1840s–1870s | 1,100 |  |
| 106 | Mughal great ship (*Ganj-i-Sawai* type) (?) | Surat | 1600s | 1,200 |  |
| 107 | India nau, the giant carrack | Portugal | 1550s–1650s | 1,400 |  |
| 108 | Early great ship of the line (*Sovereign of the Seas*, *Vasa*) | England, Sweden, France, Denmark | 1610s–1680s | 1,400 |  |
| 109 | 44-gun heavy frigate (*Constitution*) | United States | 1797–1850s | 1,500 |  |
| 110 | Third rate: the 64 and the 74 | France, Britain, Spain, others | 1740s–1830s | 1,700 |  |
| 111 | Three-decker first rate (90–120 guns) | Britain, France, Spain, Russia | 1670s–1850s | 2,300 |  |
| 112 | Four-decker (*Santísima Trinidad*) | Spain | rebuilt with four decks 1790s–1805 | 2,900 | **done** (2.24: `santisimaTrinidad`) |
