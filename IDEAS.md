# Cape & Crown: ideas and open items

Nothing here is being worked on. It is what has been talked over, so that it can be taken up later. Started 1 January 2027, at patch 2.87.

## 1. Left over from earlier work, to be looked at

- **Barca with the longest guns:** men still brush a cannon about 4% of the time. The man who hauls at her mast touches it (his place is marked in the model).
- **Short halts on deck:** men stand still for about three seconds, then find another way, somewhat oftener than before 2.87 (65 times in the whole of `deck_ways_test`, 38 before).
- **Tarida at quarters:** one loader jumped 0.8 m in `all_hands_test`.
- **Tests that reported failures and were not traced:** `aloft_cloth_test` (galleon's mizzen, a man holding nothing for 1.15 s), `crew_clothes_test` (one check, number of outfits), `acts_test` (swab, jar, tray).
- **Captains' orders:** in some runs of `orders_test` the trading captain is home before his time. Cause not found.
- **Coins:** seen only in the simpler renderer; brightness to be judged on the real machine.
- **Barter ports:** crew, ships and repairs are still paid for in ducats there.
- **Put off before:** what the other special equipment and figureheads do; rounded streets in the open-world models of towns already open.

## 2. Sandbox mode (proposed)

**Asked for:** a mode the player can open: 1 km by 1 km of sea, an island or two, a test town to go into; for quick trials of ships in battle and under sail, and of the walking animations of the captain and others.

**Ideas**
- Choose any ship, guns, sails, crew and condition from a panel, and change them on the spot.
- Call up enemies and friends: type, number, distance, bearing, skill. Presets: duel, chase, 3 against 3, fleet.
- Set wind, weather, sea and hour. Freeze, slow motion, one step at a time. Nobody is hurt, endless shot, mend at once.
- Show what is hidden: speed and turning figures, arcs of fire, where men may walk, the paths they take, frame time.
- In the town: call up any person, clothing or people; play any animation on a loop, slowly; stairs, slopes, doorways and narrow lanes to walk.
- Saved apart from the real game; nothing won there counts.
- It would also be where mods are tried, and the ground for a first multiplayer battle.

**How:** the sea scene, town and battle code as they are, over a small map of its own in place of the world's (heights, one port, no merchant traffic).
**Watch for:** the world map, harbours and traffic are read as one world everywhere; the small map has to stand in for it cleanly. 1 km is tight: long guns reach about 285 m, but a fast ship crosses it in two minutes or so. Perhaps 1 km of islands with open sea beyond, or a choice of size.

**Decided (1 Jan 2027):** open to every player. It is a game mode as well as a debugging tool: a toy and a showcase of every ship and gun in the game, for those who haven't the hours to come by them in the campaign.
**What follows from that:** everything unlocked from the start; a gallery to choose from (ship turning, her history from the encyclopedia, figures side by side); ready-made battles one click away; quick restart; photo mode. The debugging overlays sit in a tab of their own.
**To be decided:** size; one test town with pieces of every culture, or any town of the game.

## 3. Modding (proposed)

**What Godot gives:** a finished game can read pictures, sound, fonts and glTF models from a player's own folder. Packs made in the editor (`.pck`, `.zip`) can add to or replace any file of the game.
**What helps here:** ships, guns, goods, ports, moneys, clothing and quests are already tables in `godot/data` (42 files, read in about 43 places).

**Levels**
1. *Tables and pictures:* new goods, prices, guns, quests, names, flags, sail marks, music, clothing colours. Safe: no code.
2. *New models:* weapons, goods, coins, clothing first; ships after.
3. *Packs with code:* anything. Not safe: a script in a pack can do whatever the game can do on the player's computer. If allowed at all, behind a clear warning.

**Work:** one loader for all tables that lays mods over the game's own, by id; a mods folder and a screen to turn them on and off and order them; errors told plainly; a save remembers its mods; a guide and an example mod.
**Ships are the hard part:** a hull needs markers for decks, crew, guns, sails and ladders, and tables measured from it (walkable deck, hull shape, gun places). The measuring tools would have to run in the game when a mod is added.
**Later:** Steam Workshop. In multiplayer all must have the same mods.
**Thought now (1 Jan 2027):** players' own ships will be the chief attraction, and the ship designer (section 4) is the better way to them than importing models. Importing hulls made elsewhere is put behind it; tables and pictures stay worth doing.

## 4. Ship designer (proposed)

**Asked for:** something in the spirit of ShipShaper: choose parts and shapes (masts, oars or none, bow, hull, stern, keel); the game bakes them into a ship that works, so long as nothing needful is missing.

**Why it is within reach:** every ship in the game is already made this way. `tools/blender/build_ship_hd.py` and the files beside it turn a short recipe of numbers and choices (length, beam, draught, decks, castles, masts, oars, gun ports, paint) into the model, with every marker the game needs. A great ship takes some seconds. Blender itself does little there (making and saving the meshes); the shapes are plain arithmetic. So it is a matter of carrying the builder over into the game, not of inventing one. About 4,500 lines of Python, closely written.

**The parts of it**
1. *The builder in the game*, giving the same hulls as the present one. To be proved by building the 80 ships both ways and comparing.
2. *The measuring tools in the game:* walkable deck, ladders, hull shape, gun places, gangways. Most are already scripts for the engine and need to be made to run on one ship at a time.
3. *Her figures from her form:* speed, turning, hold, strength, crew, guns, price (now `tools/data/build_ship_stats.py`), and a check that she floats upright and bears her guns.
4. *The designer's screen:* start from any ship in the game; sliders for the hull, lists for bow, stern, castles, masts, sails, steering, oars; places for guns, hatches, ladders; paint and figurehead. Shape shown at once in plain wood, all the detail when baked.
5. *The rest of the game told of it:* ship tables are read from fixed files in about 170 places; pictures, saves, yards, a lighter version for the distance.

**Needful, or she isn't accepted:** a helm and somewhere to stand at it; sails or oars; deck enough for the least crew; a way between decks; floats, and not too tender; guns with room behind them.

**Free or by parts:** free pulling and pushing of any form would break decks, planking and ladders. Shapes along sliders within safe bounds, and parts that fit places, always give a sound ship. That is the way to go.

**In the campaign:** designed ships built at a yard, for money, timber and days, limited by rank and by what that country's yards know (no junk sails in Lisbon). In the sandbox anything goes.

**Sharing:** a ship is her recipe, a few kilobytes of text. It can be posted, mailed, put on the Workshop, or sent to the others in a multiplayer game, whose machines build her for themselves. There is no code in it, so it is safe.

**Steps:** (a) the builder brought over, one hull family first (the caravels and naus); (b) hull sliders, masts and paint in the sandbox; (c) bow, stern, castles, gun decks; (d) oars, galleys, then junks; canoes and outriggers last; (e) into the campaign's yards.

**Decided (1 Jan 2027):** in the sandbox any design is allowed. In the campaign the designer comes to the shipyard as an experimental option, locked behind requirements in the game.

**Ideas for the lock**
- *To open it:* fame (say Respected, 300) and good standing with the yard's nation; a master shipwright won over by an errand, or a ship or two already built to order there.
- *What may be drawn:* each yard builds after its own country's fashion. Parts of other countries are learnt: by owning such a ship, by taking one and having her lines drawn, or from a shipwright met abroad. So travel fills the parts list.
- *How big:* by fame, and by the yard (a village slip builds no nau).
- *What it costs:* more than a ship of the yard's own pattern, and longer; the first of a design dearest, her sisters cheaper.
- *Within the year:* in the campaign only parts of 1502; the sandbox has all.
- *Fair figures:* a design's figures come from her form by the same rule as every other ship's, so that none beats them all.
- Marked as experimental, with a switch in the settings.

**To be decided:** placing of small things by hand, or by the builder.

## 5. Multiplayer (proposed)

**Shape that fits:** one player hosts and his game decides; the others join through a Steam lobby. No server to rent. Steam's relay carries the traffic. During development, two copies on one machine over plain networking, without Steam.
**Not possible:** every machine working the same world out for itself in step. There are some 900 random draws in the code, and the results would part company.

**The host decides:** clock and calendar; wind and weather; all other ships, patrols and corsairs; port stocks, prices and exchange rates; where every ship is; shots, hits, damage, fire, sinking; collisions; boarding; loot and wrecks; each player's money, cargo, crew, standing, debts and quests.
**Each player's own machine:** steering felt at once and then corrected; camera, menus, sound; waves (worked out from the shared clock); sails, ropes, smoke, splashes; sailors and townspeople as decoration.

**What stands in the way**
- *One player everywhere:* `Game`, `Economy`, `Inventory`, `Renown`, `Fleet`, `Money` each hold one captain's state. The greatest single piece of work.
- *Time:* a day is 3 minutes at sea and 24 in town; sleeping skips hours; menus pause (17 places). Together there can be one clock and no pause.
- *One point of attention:* traffic is worked out in full only round one player.
- *Places:* sea and town are separate scenes; two players may be in different ones.

**Steps**
1. Battle lobby in the sandbox: 2 to 8 ships, no economy, no saving.
2. Sail together in the host's world: own ships, shared sea, trade and battle; towns perhaps each for himself at first.
3. Towns together; several captains' progress kept in the host's save.
4. A standing world on a server: a different game to run and pay for. Not advised.

**Decided (1 Jan 2027):** a shared world played together, after the manner of Uncharted Waters Online, not chiefly fighting one another. Up to 4 players. Each has a ship of his own (and may have his fleet); nobody serves aboard another's.

**What follows from that**
- The battle lobby is still the first step, for trying out the network code, but players side by side against the computer's ships. Step 2, sailing together in the host's world, is the real aim.
- Towns matter more: meeting on the quay, the same tavern, the same market.
- Things to do together: convoys, a rescue when a friend is attacked, shared quests and lairs, goods and money handed over, discoveries told to all, a company with a common chest.
- Four players may be in four places: the world must be lively round each of them. Traffic is cheap now (about 1.2 ms a frame for all), but the near, full part of it would be worked out up to four times on the host's machine.
- No pause, and one clock. Long voyages: time may run fast only when all are at sea and agree, or the clock keeps one middling pace.
- The world is open only while its host plays.

**Decided (1 Jan 2027)**
- *Put by.* It is a very large undertaking and goes against the main philosophy of the game, which is a single-player one. Kept here for the record; nothing else is to be bent to suit it.
- Were it done: every captain belongs to the host's save, and nothing is kept on the others' machines.
- One pace of time for all, at sea and ashore, in multiplayer. No speeding up by vote.

**On one pace of time:** a day is 3 minutes at sea now and 24 in town; something between, 8 to 12, would be a beginning. How fast ships move over the sea is a separate matter and need not change. A voyage would then take fewer days, so food, wages, interest and repairs, which go by the day, would want weighing again. Sleep: a bed rests the captain without moving the clock.

## 6. Order suggested

1. Sandbox. 2. Ship designer in the sandbox, any design allowed. 3. The designer in the campaign's shipyards, locked and experimental. 4. Sharing of designs; tables and pictures as mods. Multiplayer is put by.

New code meanwhile: read tables, the ships' above all, through one door.
