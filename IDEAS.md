# Cape & Crown: ideas and open items

Nothing here is being worked on. It is what has been talked over, so that it can be taken up later. Started 1 January 2027, at patch 2.87.

**Standing rule (1 Jan 2027):** every brainstorming session, and every test or check proposed to the player, goes into this file.

**Sorted from the simplest to the hardest** (1 Jan 2027). The sizes are estimates from reading the code, not measured.

| No. | What | Size | Needs first |
|---|---|---|---|
| 1 | Left over from earlier work, to be looked at | Small | nothing |
| 2 | Tavern quests, named pirates, quest chains | Small to middling | nothing; named pirates need 5 (the saved world) |
| 3 | A captain taken captive | Small to middling | nothing; better with 12 |
| 4 | Sandbox mode | Middling | nothing |
| 5 | Holds, purses, fleets and saves | Middling | nothing |
| 6 | Towns partly occupied | Middling | 4, to try it out |
| 7 | Mods: tables, pictures, music | Middling | nothing |
| 8 | Stories of townspeople | Middling to large, mostly writing | nothing |
| 9 | Marriage and heirs | Large, mostly writing | 8, for the orphan |
| 10 | Ship designer | Large | 4 |
| 11 | Diplomacy and settlements | Large | 6 and, for the yard, 10 |
| 12 | Going on land, a militia, boarding man to man | Very large | 4, to try it out |
| 13 | History, eras and later protagonists | Very large: the most to make of all | 9, 11 in part, 6 |
| 14 | Multiplayer | Largest of all; put by | nearly everything |

## 1. Left over from earlier work, to be looked at

*Size: Small.*

- **Barca with the longest guns:** men still brush a cannon about 4% of the time. The man who hauls at her mast touches it (his place is marked in the model).
- **Short halts on deck:** men stand still for about three seconds, then find another way, somewhat oftener than before 2.87 (65 times in the whole of `deck_ways_test`, 38 before).
- **Tarida at quarters:** one loader jumped 0.8 m in `all_hands_test`.
- **Tests that reported failures and were not traced:** `aloft_cloth_test` (galleon's mizzen, a man holding nothing for 1.15 s), `crew_clothes_test` (one check, number of outfits), `acts_test` (swab, jar, tray).
- **Captains' orders:** in some runs of `orders_test` the trading captain is home before his time. Cause not found.
- **Coins:** seen only in the simpler renderer; brightness to be judged on the real machine.
- **Barter ports:** crew, ships and repairs are still paid for in ducats there.
- **Never run to the end:** `economy_test` (too slow to finish; it sorts some ten million pairs). To be made lighter, then run: prices and trade have had no full check since.
- **Proposed checks, not yet agreed to:** coins' brightness on the player's machine; the six untraced test failures above; a longer look at halts on deck.
- **Put off before:** what the other special equipment and figureheads do; rounded streets in the open-world models of towns already open.

## 2. Tavern quests, named pirates, quest chains

*Size: Small to middling.*

**How it is:** both. Seven kinds (delivery, letter, goods wanted, corsairs, strange sight, news, smugglers) are written out in `quests.gd`, `make()`; that draws place, goods, number, pay and days. Words and pay figures are in `data/quests.json`, 1 to 3 wordings a kind. New words need no code; a new kind does.

**Ideas**
- More wordings first: cheapest gain, since repeats show soonest there.
- Kinds put together from the steps there are (reach, beat, hand over, catch, dock), in the table and not in code; so mods could add some too.
- Twists now and then: the buyer has gone, a rival comes, the cargo isn't what was said.
- Quests from what is truly so: a real shortage, a real corsair, a war, later diplomacy.
- Short chains from one giver who remembers the captain.
- New kinds: escort, rescue, passengers, salvage of a wreck, ransom carried.

**Asked for (1 Jan 2027, later):** tavern quests stay guidance, not the main attraction; some more words and kinds are enough. Beside them:
- *Named pirates with a bounty:* stronger, with one-of-a-kind ships where history has them. One of each in the world; once beaten, gone for good. Candidates, to be looked up before building: Kemal Reis; the Barbarossa brothers' beginnings; Timoji of Honavar; Andrew Barton with the Lion. Some served a crown, so a bounty by one nation is a wrong to another. Needs the saved world (section 5), so that he is still there after loading.
- *Quest chains* in a fixed order with a large pay-off, apart from the main story.

## 3. A captain taken captive

*Size: Small to middling.*

**Decided (1 Jan 2027): a fallen captain is taken, not dead,** as in Mount & Blade, so long as his standing with the captor isn't extremely low.
- *Ways out:* ransom (by wealth and rank), an escape, a friend or officer who pays or comes for him, an exchange, service in return for freedom. Days pass meanwhile.
- *What is lost:* the ship he stood on, with her cargo, and some of the purse. The rest of the fleet sails home under his officers; the bank keeps what is there.
- *At very low standing:* **decided:** execution, and back to a saved game. No heir steps in within an age: it would skip story the later chapters need. He should be warned beforehand that this captor gives no quarter, and the game should save by itself before such a fight.
- *Corsairs* have no crown's standing: they want money, so they nearly always ransom.
- `renown.gd` already keeps the standing that decides it.

## 4. Sandbox mode

*Size: Middling.*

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
**Decided (1 Jan 2027):** the town is a large square plot that can load any existing town of the game, chosen from a list. Not one town of every culture: to hold them all it would have to be cut into several instances.
**What follows:** nothing new to build, and every town can be looked over quickly. The plot must take the largest town, and its shore, quay and ground must meet the sandbox's sea. Towns are separate scenes now, so at first one would go in by the gate or quay, as in the campaign.
**To be decided:** size of the sea.

## 5. Holds, purses, fleets and saves

*Size: Middling.*

**Asked for**
- Merchants carry their money as real coins in the hold, to be looted if they are sunk.
- Every ship's hold is an inventory like the player's: goods, coins, provisions and other things as objects.
- Look again at how fleets are replaced: destroyed ones must leave nothing behind in the save.
- Review what saves hold, and how they grow. Check memory (RAM and VRAM) from time to time; none seen leaking in some hours of play.

**Ideas**
- *Made when looked at:* a far ship keeps a short list (goods and amounts, purse, food); the objects with places in the grid are made only when her hold is opened, boarded or her wreck searched, always alike from the same seed. Only holds the player has changed are kept in full.
- *Coins:* of her own nation and of the ports she traded in, by what she has really sold and bought; a ship homeward bound after selling is the rich one. Heavy chests sink with her: part floats or is saved by boarding, the rest goes down with the wreck. So capture pays better than sinking.
- *Provisions:* casks and sacks with a place in the hold; food, water and shot then compete with cargo for room. To be decided: does this make stowing a chore? An "arrange for me" button, and stacks.
- *Money in balance:* looted coin is new money; purses must come out of the same trade figures, or piracy floods the player with gold.
- *Saves:* give every kept thing an end (wrecks, looted holds, grudges, old loans, news); ids of the dead are forgotten.

**Decided (1 Jan 2027)**
- *Sunk merchant's coin:* a random share up to 30% of what she carried can be taken at once; a random share up to 70% lies in the wreck, had by raising her with the salvage gear. She need only be raised, not towed to a port. Both shares are drawn once, when she sinks, and kept with the wreck. The rest is lost.
- *Cargo by the same rule as coin:* up to 30% at once, up to 70% in the wreck, so that lone merchants aren't easy farming for corsairs or the player. To be settled: drawn for each kind of goods or for the whole; goods spoilt by water (sugar, salt, gunpowder, paper) lost in the wreck, metal and stoneware sound; corsairs of the computer only get the first share.
- *Purse aboard* is only a part of the merchant's wealth, against inflation.

**Asked for: the world saved as it is.** Ships and all else should be found after loading as they were left. (Now other ships and the weather are not saved; the sea fills afresh on loading.)
- No overhaul of saving itself: it gathers each system's own state already, and this adds more such states. The work is in the traffic (`merchants.gd`), which must be able to write down each fleet and set it up again, and in all that points from one fleet to another.
- *Kept:* each fleet's id, nation, ships (type, hull, crew, guns, hold as a list, purse), place, heading, errand, route's end, foes, what it means to do next; weather and wind; running chances.
- *Not kept, made again:* models, men on deck, paths, sails' cloth, smoke.
- *Steps:* (1) weather and far fleets; (2) ships near the player, with hull, crew and holds; (3) saving in the middle of a battle: shot in flight, fires, boarding. Until (3), no saving in a fight, or the fight begins again from its start.
- *Size:* the living world has a bounded number of fleets, so the save grows once and not on and on. Compressed; written off the main thread so that there is no hitch.
- *Towns:* people in the street needn't be kept man for man; the same seed for the same day gives the same crowd.
- *Test:* save, load, save again: both files must be alike; and the same ships stand in the same places.

**Tests proposed**
1. Save growth: play a year, five and twenty without a picture; print the size of each part of the save. Anything that grows without end is a fault.
2. Fleets: sink a hundred, pass a season; numbers at sea come back and no trace of the dead remains.
3. Memory: go in and out of towns and battles fifty times; RAM, VRAM and node counts level off.
4. Money: total coin in the world before and after the years.

## 6. Towns partly occupied

*Size: Middling.*

**Occupied towns: how it stands in the code.** A town's nation and its culture are already separate things, so a change of flag alone leaves the looks as they are. Street plans are made beforehand (`data/town_plans`), but houses, rooms and people are put together from a culture's pieces when the captain enters. The view from the sea is a baked model (`data/sea_towns`).
- *Level 1:* flag, realm's name, guards, officials, tolls, standing, some quests, price of trade.
- *Level 2, on entering:* a handful of places given over: governor's house, customs house, a church or mosque or other house of prayer, a tavern, guard posts; each swapped for the occupier's piece of like size, and a few dozen of his people among the crowd. The save keeps only who holds the town, since when, and which places. No combinations to bake: 423 towns with any occupier.
- **Decided (1 Jan 2027):** level 2 is tried in the sandbox first (any town, any occupier, from a list), and goes into the main game only if it does well there.
- *Level 3:* a quarter or a fort of its own. Only by hand, for the few great conquests of history.
- *To mind:* pieces must fit the plot and the doors; from the sea only flags (and perhaps one fort) would show; some story people belong to the old rulers.

## 7. Mods: tables, pictures, music

*Size: Middling.*

**What Godot gives:** a finished game can read pictures, sound, fonts and glTF models from a player's own folder. Packs made in the editor (`.pck`, `.zip`) can add to or replace any file of the game.
**What helps here:** ships, guns, goods, ports, moneys, clothing and quests are already tables in `godot/data` (42 files, read in about 43 places).

**Levels**
1. *Tables and pictures:* new goods, prices, guns, quests, names, flags, sail marks, music, clothing colours. Safe: no code.
2. *New models:* weapons, goods, coins, clothing first; ships after.
3. *Packs with code:* anything. Not safe: a script in a pack can do whatever the game can do on the player's computer. If allowed at all, behind a clear warning.

**Work:** one loader for all tables that lays mods over the game's own, by id; a mods folder and a screen to turn them on and off and order them; errors told plainly; a save remembers its mods; a guide and an example mod.
**Ships are the hard part:** a hull needs markers for decks, crew, guns, sails and ladders, and tables measured from it (walkable deck, hull shape, gun places). The measuring tools would have to run in the game when a mod is added.
**Later:** Steam Workshop. In multiplayer all must have the same mods.
**Thought now (1 Jan 2027):** players' own ships will be the chief attraction, and the ship designer (section 10) is the better way to them than importing models. Importing hulls made elsewhere is put behind it; tables and pictures stay worth doing.

## 8. Stories of townspeople

*Size: Middling to large, mostly writing.*

**Small stories of townspeople:** opened by getting to know someone; more of the town than of the sea. Examples: an orphan who asks for food and shelter; a drunken sailor who has lost something; an ambitious young man with something to smuggle; a lonely woman who wants passage to where her husband is said to work. Rewards: a unique item, captain, officer, rare special equipment, clothes, rare goods.
- *Fixed people*, the same in every game: a table of them (id, name, town, looks, where he is at what hour, acquaintance, story), laid over the crowd that is made up anew.
- *Acquaintance* in a few steps (stranger, known, trusted), by visits, talk, help and small gifts; not by giving gifts without end.
- *Two or three endings* to a story; the person is changed by it: the orphan grows into the cook's boy or is taken in by a family, the husband is found or not.
- *Number:* 10 to 15 good ones first, in the greatest ports, one or two a culture. Not one for each of 423 towns.
- Steps for quests in town (go to a house, talk, fetch, follow, wait for an hour) are partly there from the Lisbon story.

## 9. Marriage and heirs

*Size: Large, mostly writing.*

**Marriage:** the captain may win a wife; candidates from the nations of the game, with conditions by culture. Ties in with the heirs of later chapters.
- *By culture, not by nation at first:* 192 nations are too many to write well. Some 8 to 12 women with a full character, later more.
- *She is somebody:* grown woman, own aims, opinions, trade or learning; may refuse, and judges by what he does. Not a prize for points.
- *Conditions:* her own wish, the family's consent, faith (marrying across faiths was often barred, or one had to convert), rank, standing with her people, dowry or bride gift. To be looked up for each.
- *In play:* she runs the house or the company ashore, has connections in her home port, or sails along; letters. One wife at a time.
- *For the story:* one fact of the handful carried to the 1700s: the heir's name, tongue, far kin and place of birth.
- **Decided (1 Jan 2027):** not every culture has a candidate. 8 to 12 to begin with, 20 at the very most, by how well they fit the story.
- **Decided: if he never marries,** no child out of wedlock is hinted at. He leaves his estate to an orphan he took in, or to a trusted nephew or niece, grown close to him off-screen. The heir of the 1700s descends from that one.
  - Idea: if the player finished the orphan's story (section 8) well, it is that orphan; otherwise the nephew or niece, who needs nothing beforehand and so is the standard. An adopted heir has the name and the estate, but rivals of the blood may contest the will: a reason why the inheritance was scattered.
- **Decided (1 Jan 2027): the orphan belongs to the main story,** so every player meets him or her. The choice is saved and takes effect at the end of the chapter in which the first captain dies.
  - Married: the child succeeds (also if the orphan was helped; the orphan may then turn up as a friend of the house). Unmarried and the orphan helped or taken in: the orphan. Otherwise: nephew or niece.
  - Same story beats for all: winning back the estate. Easiest for the child, middling for the nephew or niece, hardest for the orphan, who has least to his name.
  - Fits the four starts: child as noble or captain, nephew or niece as captain or worker, orphan as pauper. So the start is given by the first age, and chosen freely only by those who begin with the second.
  - Hard must not feel like a punishment for kindness: the orphan's line gets something of its own (friends in the streets and harbours, loyal old crew, a last letter from the captain).
- *To settle: the 200 years.* Is the successor himself played, or his descendant in the 1700s? (a) the descendant only: the line sets name, home and start; simplest. (b) a short chapter as the successor, about the 1520s to 30s, with the ships and towns there are already, in which the estate is lost; then the 1700s. Suggested: plan for (a), leave room for (b).
- *To settle:* may the story's captain marry anyone, or only some, so that his noble ending holds?

## 10. Ship designer

*Size: Large.*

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

**Decided (1 Jan 2027): blueprints.** Parts are unlocked by buying their blueprints at shipyards, with money. Not by travel or capture: that would favour explorers and fighters over traders and couriers. Money can be earned by any way of playing.

**Ideas for the blueprints**
- Single parts (a bow, a stern, a rig, a castle, a gun deck, a bank of oars) and hull families; a bundle for a whole family somewhat cheaper.
- Bought once, kept for good, good at every yard that has the designer.
- Small craft's parts cheap, so that trying things begins early; great ships' parts are for the rich.
- **Decided (1 Jan 2027):** each yard sells its own country's. Great ports also have some foreign ones, a changing choice drawn anew after a time, and only from nations near by or with which that port had dealings in history (no South American parts in an African capital).
  - How: one table of who knew whom, by groups of peoples and not by each of the 192 nations; nearness worked out from the map. The draw is kept in the save, so that reloading doesn't change it. Perhaps a new choice each month or two, 2 to 4 parts, dearer than at home.
  - The encyclopedia or a tavern might tell which port has a part now.
- A few plain parts free at the start, enough for one small sound ship.
- Only parts of 1502 in the campaign; the sandbox has all, free.
- A design's figures come from her form by the same rule as every other ship's, so that none beats them all.
- Marked as experimental, with a switch in the settings.

**Decided: who else sails them.** Other nations' fleets do not. A settlement the player owns, if it has a shipyard, may build his designs and send them out under its own ships. Waits for section 11.

**To be decided:** placing of small things by hand, or by the builder.

## 11. Diplomacy and settlements

*Size: Large.*

Order of need: (a) diplomacy between the nations of the world; (b) empty places along the coasts where a settlement may be founded; (c) settlements owned by the player; (d) a shipyard there, building his own designs for the settlement's ships.

**Decided (1 Jan 2027)**
- Diplomacy covers war, peace, alliances, trading rights, rights to settle, and long story quests tied to these. Models: X4: Foundations, Mount & Blade II: Bannerlord, Starsector.
- A settlement may be held under a crown, as its governor, or founded free, the player making a faction of his own. Both, by different ways of playing. His faction draws on the cultures in the game. It is not history, and may take liberties for the game's sake.

**What is there now:** 192 nations over 423 ports; 86 have two ports or more (24 have four or more), 106 a single one. Each keeps a standing toward the player (`renown.gd`). Nations have no relations with one another at all: nothing stored, nothing that reads it.

**What it costs the machine:** little, if it goes by the day. 192 nations make about 18,000 pairs; most never meet, and need storing only when they differ from "no dealings". A few hundred matter. Each nation thinks once every week or so, a few each day, spread over frames. What costs is ships fighting near the player, and they are worked out already; battles far off are settled by a throw weighed by strength, as a line of news. X4 is heavy because it runs every ship and factory; that isn't needed here.

**Ideas**
- *Tiers:* perhaps 20 to 30 powers that act for themselves; lesser ones follow a patron or neighbour, or only answer; chiefdoms deal with whoever comes to them.
- *Between two nations:* a figure of regard, a state (war, truce, peace, alliance), treaties with an end date, and the reasons, readable by the player. Without reasons shown, wars look like chance.
- *Start of 1502* from history (who was at war, who allied), then free to go its own way.
- *What war does at sea:* patrols hunt the enemy's traders, prices rise, ports close to the enemy, letters of marque, convoys wanted, blockade. Every way of playing gets work by it.
- *Story quests:* must hold when the world has gone another way; each needs its conditions and another road.
- *Keeping it in hand:* war weariness, truces, a limit on wars at once, so that the world neither freezes nor burns. Needs a test that runs 50 years without a picture and prints what came of it.

**Two roads to a settlement**
- *Governor:* rank and standing, a charter from the crown. Its protection, its supplies, lower cost; a share paid, its wars are his, and it can recall him.
- *Free:* dearer, no help, every claimant a possible enemy; own flag, taxes, treaties. Needs to be recognised by others.
- *From one to the other:* a governor may break away, and his crown takes it ill; a free lord may swear to a crown.

**Steps:** (1) relations, states and reasons, with news in taverns; a screen to see them; (2) wars felt at sea and in markets; (3) the player's part: envoy, smuggler, privateer, treaties carried; (4) rights to coasts and empty places; (5) settlement as governor; (6) own faction; (7) its yard and ships. Story quests from (3) on.

**Decided (1 Jan 2027), second round**
- *Ports may change hands.* The flag and the name of the realm change; the people, their dress, goods and buildings stay those of the place.
- *Partly occupied towns* (some buildings or a small quarter in the occupier's manner): liked, but only if the town pipeline can do it on entering, without every combination being made beforehand.
- *History after 1502 is followed closely*, with leeway for the player to take part without turning its great course. He may fight on a side already bound to win or lose, and play the story one way, with branches into what-ifs here and there.
- *Settling near others* needs diplomacy: talks, tribute, trade; some peoples are hostile to all strangers.

**To be talked over:** how a settlement grows, is supplied and is attacked.

## 12. Going on land, a militia, boarding man to man

*Size: Very large.*

**Asked for:** land to walk outside the towns, and fights there with settlers and sailors under the captain's orders. Perhaps an isometric camera; the captain always in third person, his men following and attacking at his word. Must not turn the game into another kind.

**What is there:** up to some 220 people walk in a large town at once, simpler when far; captain on foot; paths found by grid. Boarding shows 10 men a side and is settled by numbers (`boarding_sim.gd`): men don't aim, strike and fall one by one. The world's ground has a height every 15 m (towns every 1 m), fit to be seen from a ship and not to be walked on.

**What fits**
- *Places, not continents:* landing places made finely when one lands, a few hundred metres across: a beach, a village's edge, a ruin, the player's settlement. Same way as towns.
- *Camera:* easy. Third person as in towns, and a raised view for orders, switched with a key. The captain stays in the field and can be hurt. No choosing of men with a box, no building in battle, no gathering.
- *Orders, five or so:* follow, hold here, attack that, fall back, fire at will. To groups (musketeers or archers, pikes, sailors), not to single men.
- *Size:* 20 to 40 a side shown, to be proved by a trial. Larger fights as numbers behind, as boarding has it.
- *A man's fight* is the new and hard part: aim, blow, guard, flight, cover, paths for groups, and making it look well.
- *Militia:* settlers who drill cost the settlement work; sailors landed leave the ship short-handed. That keeps it within the game's own trades of crew and money.
- *Most landings need no fight:* water, trade, talks, finds. Fighting is the exception.

**Steps:** (1) a small trial in the sandbox: one island, 20 against 20, five orders, both cameras; stop there if it isn't good; (2) landing places for water, trade, finds; (3) defending a settlement; (4) battles of the history table.

**Decided (1 Jan 2027)**
- Walkable land is only landing places and the ground just outside town gates. No continents (Daggerfall's empty land is the warning).
- Simple group orders. Skirmishes, mostly of 100 people or fewer on both sides together. No standing army of hundreds or thousands.
- If land fighting comes, boarding uses it too. Men come up from below to take the places of the fallen. A long boarding between two great ships is a risk the player takes: others of the fleets may fire on them meanwhile. To take her or to sink her is a tactical choice.
- Blows and shots must land where they seem to; men may block and parry.
- Good to add, but later.

**How boarding might do it**
- *Crew numbers needn't be made anew:* they are counts by kind already, and `crew.gd` already has men who wait below, dressed beforehand, and come up for a fight. A cap on men shown (say 40 to 50 a side), the rest as a reserve below, by kind. When one falls the next comes up by a hatch, so many seconds apart. The hatch becomes a place to hold: who takes it stops the reserve.
- *Equipment:* kept for the kind of man (weapon, armour, quality), not for each of hundreds. Single men keep their own: captain, officers, those shown.
- *Ends before the last man:* heart breaks by losses, captain down, hatch or helm lost; then she strikes. Otherwise 300 against 300 would take an hour.
- *Far fights* stay numbers (`boarding_sim.gd`); the same rule settles the reserve, so near and far come out alike. To be proved by running both many times.
- *Two hulls:* fighting is reckoned in the ship's own space, both held together; crossings at a few places (rail, plank, rope), one man at a time.
- *Clipping:* decks are narrow. Men hold places in a loose grid, only the front fights, no free pushing. Short weapons below the castles.
- *Shots into a melee* strike friend and foe; an enemy captain may weigh that, or not care.

**Blows that land, without much reckoning**
- Each blow has its moment of contact; only then is it asked who stands in its reach and arc (a capsule for the body, one for head). Not a body of physics for every blade.
- Foe's answer at the start of the blow: block, parry, step back or take it, by skill, breath, facing, weapon; then both play the matching movement. That looks right and is cheap.
- The captain's own blows are tested against the true path of the blade; he is one man.
- Shot, bolts, arrows: a ray with spread; rails, masts and walls give cover. Firearms of 1502 are slow: one volley, then steel.
- Men think in turns, a few each frame.

**To be talked over:** does the captain fight by hand; what is done with prisoners.

## 13. History, eras and later protagonists

*Size: Very large: the most to make of all.*

**The plan as it stands**

- **Decided (1 Jan 2027): five eras, of unequal fullness:** 1502-1522, 1571-1588, 1715-1722, 1756-1783, 1805-1827. Three or four fuller, one or two thinner. They are above all a natural progress: new ships and guns, and perhaps new nations to deal with. (Takes the place of the two or three eras spoken of before.)
  - *Family:* 1522 to 1571 a grandchild; 1588 to 1715 the one long gap (some 130 years), where the estate lies lost; 1722 to 1756 a child or grandchild; 1783 to 1805 a child. So: built, lost, won back, put to the test, farewell to sail.
  - *Fullness suggested:* full 1502, 1715, 1756; middling 1571; thin 1805.
  - *Two sets of looks, not five:* towns and clothing of 1502 serve 1571 with some additions; one later set serves 1715, 1756 and 1805. The later set first for the ports the story needs, the rest stay as they are for a time.
  - *Nations by era, to be looked up:* the Dutch Republic, the Mughals, the Qing for the Ming, Russia for Muscovy, the United States at the end; others gone. One table of who holds each port in each era.
  - *Made and given out one at a time;* each era ends whole in itself.
- **Decided (1 Jan 2027): where the starts apply.** Child, nephew or niece, orphan: in the second era, 1571. Later eras may have other protagonists, to be chosen later. The start in 1715 (the third era) depends on how the player ended the second: how much of the estate was hidden or saved.
- **Decided (1 Jan 2027): the change of era.** The player is warned before an era ends and the next begins. A cutscene leads over each time; it shows the choices he made and what they do to the next era.
  - **Decided: a finale quest.** An era ends only when the player talks to a certain important person of the story, and says yes. Until then he may go on playing the era as long as he likes. This talk is also the warning. (1715 is confirmed as the third era.)
  - To mind: that person must always be there to be found and can't be lost; the quest stays in the journal without a time limit; what he does before the talk still counts for the handful of facts.
  - Ideas: the warning says what will be lost and what is carried over, and lets him put it off; the game saves by itself in a slot of its own beforehand, so that the old era can still be played. The scene is put together from short pieces, one for each fact of the handful, so that every mixture of choices works.

**How it came to that** (older notes; where they differ, the plan above holds)

- **Put off (1 Jan 2027)** until the great years are chosen. Years to choose from (dates from general knowledge, to be checked):
  - *First captain:* 1502; 1509 Diu; 1511 Malacca; 1519-22 Magellan's voyage; 1521 Tenochtitlan. He could die in the 1520s or 30s.
  - *His grandchildren's time:* 1571 Lepanto (the galleass); 1588 the Armada; 1592-98 the war in Korea.
  - *1600s:* 1602 the Dutch company; 1652-74 the Anglo-Dutch wars.
  - *1700s:* about 1715-22 the great age of piracy; 1756-63 the Seven Years' War; 1768-79 Cook's voyages; 1775-83 the American war.
  - *Ending:* 1805 Trafalgar (the Santisima Trinidad); 1827 Navarino, the last great battle under sail; then steam.
  - Suggested: 1502-22, then 1715-22, then 1805 as a short ending. If there is strength for a fourth, 1571-88 between: a grandchild plays it, the estate is lost there, and the gap of 200 years is bridged.

**History's calendar**
- A table of events: date, place, who, what changes, what must be true beforehand, what the player may do, how it may end. Examples: Cannanore 1506, Hormuz 1507, Diu 1509, Goa 1510, Malacca 1511, the fall of the Mamluks 1517, Tenochtitlan 1521, Rhodes 1522. To be looked up with care before building.
- *Course and detail:* the outcome stands; what the player changes is the detail: who lives, what is saved, terms, his own gain and name. A few marked events may turn out otherwise, and then the what-if runs in that region only.
- *Diplomacy between events* is free within bounds: trade, rights, small wars. An event overrules it.
- *The clock is a difficulty:* at 3 minutes a day, a year at sea is about 18 hours of play, so 1511 lies some 160 hours off. Most players would never see it. Choices: later starting dates; a way to let months pass (wintering, refit, governing a settlement); events told as quests that carry the calendar forward.
  - *Best fit:* the game already keeps to 1502 "until the story moves the date on" (`game.gd`, design notes); the seasons go round meanwhile. So years as chapters: the player closes one when he is ready, and the world steps to the next great year with its changes made. Nobody is hurried, nobody waits 160 hours. Later chapters may bring later ships and guns.

**Decided (1 Jan 2027): chapters and several protagonists.** The great years are chapters of the storyline, as was planned already. If the game is to reach the 1800s, later chapters need other protagonists, since events lie decades apart.
- *What binds them:* a house or trading company handed down. The heir has part of the fortune, a ship or her lines, blueprints, the settlement, the name's repute; rank and friendships he must earn himself. Or a stranger begins afresh, for players who come for one age only.
- *What an age costs to make:* ships and guns (some later ones are there), clothing, flags and realms, prices and goods, and the towns. Towns are the dearest: 1502's looks can't serve 1800 everywhere. So few ages, well filled, rather than an even run of years. For example: 1502 to the 1520s; the 1570s and 80s; the later 1600s; about 1800.
- *First one age whole*, with its end, before the next is begun. But save and tables should allow for more than one captain and for an age.

**Protagonists and eras (1 Jan 2027)**
- The captain of 1502 comes, by the story, to noble rank, marries, and has children at the end of his chapters. Later protagonists are named characters tied to him in some way, and perhaps begin in a part of the world the player hasn't thought of visiting.
- The trouble: what the player has earned must not simply be lost. Either the new one is named heir to ships and gear, or has to trace them and win them back with some effort.
- Eras that matter most: 1502, and the 1700s, when most of the ships and guns were to be had. The 1800s for what is ashore: trains, firearms, first electricity.

**Ideas for it**
- *Between 1502 and the 1700s lie some 200 years, seven generations or so:* the heir is a far descendant, and no hull lasts so long. What can come down: ships' lines (blueprints), the name and arms, the company, the settlement grown into a town, money turned into land and debts, a sword, a figurehead, the logbook.
- *The lost inheritance:* at the end of the first age the game writes down the estate. It is scattered since: a part with the heir from the start, the rest to be found: papers in an archive, a hoard on an island, a rival house holding the deeds, the figurehead in another's hall, a wreck. The old logbook, made from the player's own voyages, gives the clues. So the trail leads through places he knew, seen 200 years on.
- *Start far off:* the heir grew up away from the family, in another people's port, and learns of it there. Both wishes met.
- *Fair to all:* who did little in the first age, or starts with the second, gets a plain standard estate. Nothing of the story needs the finds; they make it easier and richer.
- *The old save stays:* the first captain can still be played after his last chapter.
- *1800s:* as a short last age or epilogue: first steam railways (1804, 1825), the electric telegraph (1830s and 40s), steamers ending the age of sail. A fitting end, but ashore nearly everything would be new to make.

**Decided (1 Jan 2027), third round**
- *Protagonists are fixed characters* with a set personality, for the sake of a story cut to them (as in Caribbean Legend / Sea Dogs: To Each His Own, which the player knows and likes).
- *The 1700s go back to real history.* No branching world carried over: too much for a game of this size, and hard to keep sound.
- *A small handful of things may carry over*, such as who the protagonist is and what his story beats are, by the player's earlier choices.

**Ideas for the handful**
- A short list written once, at the end of the first age: five to eight facts, each with two or three values. For example: whom he married; the crown he served, or none; how he was remembered (trader, explorer, fighter, corsair); what became of the settlement; one great choice of the story; the size of the estate.
- Every later line or scene asks only this list, never the old save. So it can be tested: each value by itself, and a standard list for those who begin with the second age.
- *One protagonist, differently placed*, rather than several: same person, voice and main story; what changes is family name and arms, mother tongue or port of birth, who helps and who bears a grudge, one or two side quests. Two or three whole protagonists would mean two or three whole stories.
- **Decided (1 Jan 2027):** one and the same later protagonist, main story beats alike for all; his starting circumstances change: a pauper, a worker, a captain, or a noble. Each start is another way into the same beats: other money, ship, standing, first quest, doors open or shut. All should meet at one early point of the story. (Open: chosen by the player, or given by what the first age left?)
- *Free play stays:* the other starting ports of New Game are captains without the story; there the player may be whom he likes.

## 14. Multiplayer

*Size: Largest of all; put by.*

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

## Order of building suggested

Not the same as from simple to hard: the sandbox comes first, because much else is tried out in it.

1. Sandbox, with any town to load. 2. Ship designer in the sandbox, any design allowed. (A trial of land fighting belongs in the sandbox too, whenever wanted.) 3. Blueprints and the designer in the campaign's shipyards (needs no settlements). 4. Sharing of designs; tables and pictures as mods.
On a road of its own: diplomacy, empty places, the player's settlement, its shipyard and ships. The two roads meet at the last step. Multiplayer is put by.

New code meanwhile: read tables, the ships' above all, through one door.
