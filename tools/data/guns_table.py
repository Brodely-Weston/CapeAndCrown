"""Stage 2.81: every gun added after the first nineteen, and what all of them weigh -> godot/data/guns.json and tools/encyclopedia/arms.txt.

    python tools/data/guns_table.py            (run it again after a change; then build_ship_guns.py, build_guns.py, encyclopedia/build.py)

year  the year a gun of this kind was first met with aboard ship, as nearly as it is known: ships of 1502 carry none that came after them (scripts/guns.gd: fits())
kg    the barrel without its carriage. English guns from the establishments of the 16th and 18th centuries (Manucy, Artillery through the Ages; the cwt marked on Blomefield's guns), Spanish ones by the
      ordinance of 1784, Korean ones from those that are left, the rest from guns of their size
shape how tools/blender/build_ship_guns.py makes it: (kind of mount, length, half its thickness at the breech, {the rest})
"""
import json, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
KG = dict(berco=90, serpentine=150, falconet=230, falcon=310, bombard=700, camelete=480, camelo=1100, saker=640, demiculverin=1540, culverin=2200, basilisk=2400, courser=2900, zarbzan=300, cetbang=80, lela=120, bowlmouth=150, general=420, hwangja=60, jija=130)

# id: (name, native name, year, kg, pounds, metal, mount, length, half thickness, range, accuracy, makers, sizes' greatest, {more}, when, blurb, encyclopedia)
B, I, C = 'bronze', 'iron', 'castiron'
W, M, WM, ISL, IND, SEA, CHI, KOR, JAP = ['west'], ['med'], ['west', 'med'], ['islam'], ['india'], ['sea'], ['china'], ['korea'], ['japan']
T = {
 # ---------------------------------------------------------------- as old as 1502, or older
 'esmeril': ('Esmeril', 'esmeril', 1470, 90, .5, B, 'swivel', 1.55, .070, 165, .84, WM, 16, {}, 'c. 1470 – 1700s', "The least of the serpent's family, named for the merlin. One man aims it from the rail and picks his mark.",
   "The smallest true gun in Spanish lists, throwing a ball of half a pound. Long for its bore, it was aimed like a great musket at men rather than timber. The Santísima Trinidad still carried a few esmeriles among her great guns three centuries after the first were cast."),
 'cerbatana': ('Cerbatana', 'cerbottana', 1440, 210, 2, I, 'hoop_swivel', 2.0, .080, 190, .80, WM, 12, {}, 'c. 1440 – 1520s', "The blowpipe, they call it: a long thin tube of iron staves, easily moved and quickly bent.",
   "Its name means a blowpipe. The cerbatana was one of several light, long guns of the fifteenth century that could be moved about in a fight, where the great bombards could not. Cast falconets took its place within a lifetime."),
 'ribadoquin': ('Ribadoquín', 'ribadoquín', 1440, 160, 1.5, B, 'swivel', 1.75, .078, 180, .81, WM, 14, {}, 'c. 1440 – 1560s', "Once a name for carts bristling with little tubes, now for a single slim gun of a pound and a half.",
   "In Burgundy and Flanders a ribaudequin was a cart with several small barrels side by side. In Spain the name passed to one light gun, shorter than a falcon and thinner. Galleys and caravels carried them where a heavier piece would have strained the rail."),
 'crapaudeau': ('Crapaudeau', 'crapaudeau', 1420, 180, 2, I, 'hoop', 1.35, .105, 130, .66, W, 14, {'stone': 1, 'load': 'breech'}, 'c. 1420 – 1500s', "The little toad: a squat iron breech-loader, low on its block, spitting stone.",
   "Burgundian ordnance books of the fifteenth century set the crapaudeau below the veuglaire: an iron breech-loader with two or three loose chambers and a stone ball of a few pounds. Cheap to forge and easily mended, it stood on many a Flemish merchantman."),
 'veuglaire': ('Veuglaire', 'fowler', 1420, 520, 8, I, 'hoop', 1.65, .175, 145, .60, W, 12, {'stone': 1, 'load': 'breech'}, 'c. 1420 – 1560s', "A hooped iron tube with a separate chamber, half-way between a toad and a bombard. The English say fowler.",
   "The Flemish vogheler, in English the fowler. It came between the small crapaudeau and the great bombard, and was loaded at the breech with a chamber wedged tight. Fowlers were still listed in English ships under Elizabeth, when most wrought-iron guns had gone."),
 'lombarda': ('Great lombard', 'lombarda gruesa', 1400, 1650, 26, I, 'hoop', 2.05, .268, 150, .50, WM, 6, {'stone': 1, 'load': 'breech', 'tier': 2, 'cup': 1}, 'c. 1400 – 1530s', "Hoop upon hoop of iron about a bore a man can put his head to. It needs a strong deck, and some patience.",
   "Lombardas armed the ships of Castile in the time of Columbus, who had a few aboard for his first voyage. The great ones threw stones of twenty pounds and more. They were built of bars and hoops like a barrel, lay flat on a baulk of timber, and could be fired only a few times in an hour."),
 'pasavolante': ('Pasavolante', 'passavolante', 1480, 950, 6, B, 'carriage', 3.15, .145, 270, .80, WM, 8, {'tier': 2, 'takes': ['lead', 'iron', 'hail']}, 'c. 1480 – 1580s', "Forty times as long as its bore. The ball is iron with lead run round it, and it goes a very long way.",
   "The longest gun of its time for its bore, forty calibres and more, where a culverin had thirty. Italian founders were casting them in the 1480s. The great length was thought to carry the ball further; by 1600 gunners had found out that it chiefly made the gun heavy."),
 'roqueira': ('Roqueira', 'falcão pedreiro', 1450, 110, 3, I, 'swivel_cup', 1.05, .105, 95, .68, WM, 16, {'stone': 1, 'load': 'breech'}, 'c. 1450 – 1600s', "A wide-mouthed swivel for stones and scrap. Nobody has to aim it with much care.",
   "From roca, a rock. Short wide swivels that threw a stone or a bag of pebbles lined the castles of Portuguese and Spanish ships, pointed down into the waist, where boarders would come over the side. Loaded chambers were kept ready in a tub."),
 'prangi': ('Prangi', 'prangı', 1450, 85, .5, B, 'swivel_breech', 1.30, .080, 120, .80, ISL, 16, {'load': 'breech'}, 'c. 1450 – 1700s', "The Sultan's ships carry it by the dozen: a small breech-loader with a pole for a tail.",
   "The name comes from Frank, or perhaps from braga, the breech. Ottoman galleys had prangis on both sides to sweep an enemy's deck. The word travelled east with the gun: in India it became farangi and in China folangji."),
 'zhankou': ('Cup-mouth gun', 'zhankou chong', 1370, 45, 2, B, 'swivel_cup', .75, .075, 90, .58, CHI, 16, {'stone': 1}, 'c. 1370 – 1550s', "A bronze cup on a short tube. Half its load is the ball, and half whatever lies on deck.",
   "The smaller brother of the bowl-mouth bombard. Several are left from the first years of the Ming dynasty, marked with the year, the weight and the guard they were made for; some were issued to river and coast fleets. They threw a small ball or a handful of shot."),
 'cheonja': ('Cheonja gun', 'cheonja chongtong', 1425, 300, 13, B, 'truck', 1.62, .190, 190, .66, KOR, 6, {'tier': 3, 'takes': ['iron', 'stone', 'hail'], 'rings': 8}, '1425 – 1800s', "Heaven, the first letter of the primer, and the first of the King's guns. It also shoots an arrow as long as a mast is thick.",
   "Korean guns were lettered by the first words of the Thousand Character Classic: heaven, earth, black, yellow. Cheonja, heaven, was the greatest. One made in 1555 is 1.31 metres long and weighs about 296 kilos. Besides balls it could fire a huge iron-headed arrow with fins."),
 'hyeonja': ('Hyeonja gun', 'hyeonja chongtong', 1425, 80, 4, B, 'truck', 1.35, .125, 175, .74, KOR, 12, {'takes': ['lead', 'iron', 'hail'], 'rings': 7}, '1425 – 1800s', "Black, the third letter: light enough for two men and a pole.",
   "Third of the four lettered guns of Joseon. One that was made in the sixteenth century is some eighty centimetres long. In the war of 1592 such guns stood along the sides of the panokseon and, by the admiral's diary, were fired with iron darts as well as with shot."),
 # ---------------------------------------------------------------- the sixteenth century
 'robinet': ('Robinet', 'rabinet', 1530, 135, 1, B, 'carriage', 1.55, .075, 175, .84, W, 16, {}, 'c. 1530 – 1650s', "The smallest gun that is thought worth a carriage.",
   "In the English table of guns the robinet comes first and least, weighing three hundred pounds and throwing a ball of less than one. It was useful aboard small ships and boats, and for little else. Two men could carry it ashore."),
 'minion': ('Minion', '', 1540, 475, 5, B, 'carriage', 2.0, .140, 215, .83, W, 16, {}, 'c. 1540 – 1720s', "The darling, in French. Near a saker's work for three quarters of the weight.",
   "From the French mignon, a favourite. At about a thousand pounds it weighed a good deal less than a saker and threw almost as heavy a ball, which made it the favourite gun of small merchant ships. The Mayflower is believed to have carried one."),
 'moyana': ('Moyana', 'moyenne', 1540, 850, 9, B, 'carriage', 2.1, .180, 215, .78, WM, 12, {}, 'c. 1540 – 1650s', "A saker's big brother, cut short so that it will stand on a galley's rambade.",
   "Collado's table of 1592 gives the moyana a ball of eight to ten pounds and notes that it was shorter than the saker. A short gun was no great loss at the ranges of a sea fight, and it could be run in and loaded on a narrow deck."),
 'aspide': ('Aspide', 'aspide', 1540, 740, 12, B, 'carriage', 1.85, .190, 195, .76, M, 10, {}, 'c. 1540 – 1700s', "Venice's asp: twelve pounds of iron from a short fat barrel, made for the bow of a galley.",
   "The Arsenal of Venice named many of its guns after snakes and birds. The aspide threw twelve Venetian pounds, and was cut short to stand beside the great gun in the bow of a galley. At Lepanto in 1571 nearly every Venetian galley had a pair."),
 'portpiece': ('Port piece', '', 1510, 1150, 12, I, 'hoop_wheels', 2.3, .225, 150, .58, W, 8, {'stone': 1, 'load': 'breech'}, 'c. 1510 – 1580s', "A breech-loader of the old sort on a sledge with two wheels, made to fire through a port.",
   "The great breech-loaders found in the Mary Rose, lost in 1545, were port pieces: wrought-iron tubes laid in a hollowed elm trunk that ran on a pair of wheels. They threw stone. Two chambers went with each, so that one could be filled while the other was fired."),
 'quartercannon': ('Quarter cannon', 'cuarto de cañón', 1540, 910, 12, B, 'carriage', 2.1, .200, 210, .77, WM, 12, {}, 'c. 1540 – 1700s', "A quarter of the King's cannon, by the weight of its ball.",
   "When a whole cannon threw a ball of some forty-eight pounds, its fractions named the lesser ones: half cannon, twenty-four; quarter cannon, twelve. These numbers outlived the names, and are the root of the twenty-four- and twelve-pounders of later navies."),
 'bastardculverin': ('Bastard culverin', 'culebrina bastarda', 1530, 1360, 11, B, 'carriage', 2.6, .195, 255, .78, WM, 10, {}, 'c. 1530 – 1660s', "Shorter than a true culverin should be, and for a ship the better for it.",
   "A legitimate culverin was thirty times as long as its bore. One that was shorter was a bastard. The English table gives this one eight and a half feet and three thousand pounds for a ball of eleven. Seamen cared little about its birth and liked its length."),
 'perier': ('Cannon perier', 'pedrero', 1510, 1700, 24, B, 'carriage_cup', 1.95, .215, 185, .64, WM, 8, {'stone': 1}, 'c. 1510 – 1620s', "A stone-thrower cast by the new masters: light in front, and deadly near at hand.",
   "Guns that threw stone were chambered, with a narrow breech and thin walls, as a stone ball weighs a third of an iron one. The perier threw twenty-four pounds and weighed less than half of a gun that threw as much iron. They went out of use as masons grew dearer and iron cheaper."),
 'demicannon': ('Demi-cannon', 'medio cañón', 1530, 2300, 32, B, 'carriage', 2.75, .265, 235, .72, WM, 8, {}, 'c. 1530 – 1710s', "Half a cannon is as much as most ships can bear, and more than most can take.",
   "The heaviest gun commonly found in English galleons, at four to six thousand pounds of bronze with a ball of some thirty-two. In the seventeenth century it filled the lower decks of great ships, and turned at last into the thirty-two-pounder that Nelson's fleet still used."),
 'cannonserpentine': ('Cannon serpentine', 'cannon of seven', 1540, 2900, 42, B, 'carriage', 2.75, .295, 225, .68, WM, 6, {}, 'c. 1540 – 1760s', "Seven inches across the bore. Two of these outweigh the rest of a small ship's guns together.",
   "Called in England the cannon of seven, from its bore in inches, it threw forty-two pounds. First-rates carried it on the lowest deck until the thirty-two-pounder, more quickly loaded, took its place in the eighteenth century."),
 'cannonroyal': ('Cannon royal', 'doble cañón', 1540, 3630, 66, B, 'carriage', 2.55, .325, 210, .60, WM, 4, {'takes': ['iron', 'fire']}, 'c. 1540 – 1650s', "Eight thousand pounds of bronze. Masters have been known to leave it on the quay.",
   "The greatest gun in the English table: eight and a half inches in the bore, four tons in weight, with a ball of sixty-six to seventy-four pounds. It was meant for battering walls. A few went to sea in the largest ships, and were mostly soon taken out again."),
 'kolunburna': ('Kolunburna', 'kolunburna', 1515, 1500, 11, B, 'carriage', 3.0, .180, 275, .78, ISL, 8, {}, 'c. 1515 – 1750s', "The Ottoman founders' culverin, and its name is the Italian word as they heard it.",
   "Ottoman lists keep the Italian colubrina as kolunburna. The foundry at Tophane in Constantinople cast them in many sizes for galleys, galleons and fortresses, and sent them as far as the fleets of Suez and Basra."),
 'shayka': ('Şayka gun', 'şayka topu', 1540, 1900, 44, B, 'bed_cup', 1.75, .205, 165, .54, ISL, 4, {'stone': 1}, 'c. 1540 – 1700s', "Made for the boats of the Danube, which are hardly bigger than it is.",
   "Named for the şayka, the river boat of the Danube and the Black Sea. These short guns had a very wide bore and threw stones of forty pounds and more at close range, over the bow, to break down a stockade or another boat."),
 'balyemez': ('Balyemez', 'balyemez', 1580, 3100, 38, B, 'carriage', 3.0, .285, 260, .68, ISL, 6, {}, 'c. 1580 – 1800s', "The name sounds like 'eats no honey'. Nobody has found out what it does eat.",
   "A heavy long-range gun of the Ottoman siege train that also armed the largest galleons. Its name, which in Turkish means that it eats no honey, is thought to be a German one, Faule Metze, taken over by ear."),
 'folangji': ('Folangji', 'folangji chong', 1523, 120, 1, B, 'swivel_breech', 1.55, .090, 140, .80, CHI + KOR + SEA, 16, {'load': 'breech'}, '1523 – 1800s', "The Frankish gun, taken from Portuguese ships and copied better than they made it.",
   "The Ming took such guns from Portuguese ships in 1521 and 1522 and were soon casting their own, by the thousand, with five or more chambers to each. The Koreans had it from China as bullanggi, and the Japanese from the Portuguese as furanki."),
 'fagong': ('Fagong', 'fa gong', 1545, 295, 4, B, 'truck', 1.45, .135, 180, .70, CHI, 12, {'rings': 5}, 'c. 1545 – 1640s', "Five hundred catties of bronze. It is said to sink a pirate with one ball, if he waits for it.",
   "Coastal commanders of the Ming wrote that one of these could break a pirate ship's side with a single ball of four catties. It weighed some five hundred. The recoil was so heavy that the handbooks of the time told gunners to keep well away from it, on ship or shore."),
 'hudunpao': ('Crouching tiger', 'hudun pao', 1560, 22, .5, I, 'claws', .62, .060, 80, .62, CHI, 16, {'hail_first': 1}, 'c. 1560 – 1640s', "A cub of thirty-six catties, pinned down by its claws. It spits a hundred bullets at once.",
   "General Qi Jiguang had these made for his war against the pirates of the coast. Two feet long and weighing thirty-six catties, it was pinned down with iron staples like claws and sat like a crouching tiger. It fired a hundred small bullets with one larger on top."),
 'ozutsu': ('Ōzutsu', 'ōzutsu', 1575, 32, .5, I, 'swivel', 1.45, .055, 150, .82, JAP, 16, {}, 'c. 1575 – 1860s', "A matchlock for a giant. On a ship's rail an ordinary man can manage it.",
   "Great matchlocks with a ball of a hundred to several hundred grams, forged by the gunsmiths of Sakai and Kunitomo. Strong men fired them from the hip. On the tall warships of the 1570s they were rested in the loopholes to break the shields of other ships."),
 'kunikuzushi': ('Kunikuzushi', 'kunikuzushi', 1576, 1000, 10, B, 'bed_breech', 2.5, .165, 200, .64, JAP, 4, {'load': 'breech'}, '1576 – 1600s', "Destroyer of provinces: a great breech-loader that came to Japan with the Jesuits' friends.",
   "Ōtomo Sōrin, lord of Bungo and a friend of the Jesuits, received large bronze breech-loaders from the Portuguese in 1576. He called them destroyers of provinces. The name was passed on to other great guns of the kind, one of which is left at the Yasukuni shrine in Tokyo."),
 'byeolhwangja': ('Byeolhwangja gun', 'byeol-hwangja chongtong', 1587, 65, 2, B, 'swivel', .98, .078, 175, .78, KOR, 16, {}, 'c. 1587 – 1700s', "Yellow, made anew: with trunnions, and a pin to stand on the rail.",
   "An improved hwangja gun from about the time of the Japanese invasion of 1592. It has trunnions and a spike below, so that it could be set on a cart or a ship's side, and a grip behind to aim it by. One dated 1592 is kept in Korea."),
 'rentaka': ('Rentaka', 'lantaka', 1550, 70, 1, B, 'swivel_flare', 1.65, .066, 150, .80, SEA, 16, {}, 'c. 1550 – 1900s', "Slender, with dragons at the breech. In Brunei a bride's price is counted in them.",
   "Small cast swivels of the Malay world, often covered with leaves, crocodiles and dragons. The best came from Brunei. They stood on the rails of prahus, were fired at weddings and funerals, and served as money for fines and dowries."),
 'jinjal': ('Jinjal', 'janjal', 1550, 40, .5, I, 'swivel', 1.85, .050, 160, .80, IND, 16, {}, 'c. 1550 – 1880s', "Half a musket and half a gun, and too much of either for one man.",
   "From the Arabic for a great noise, it is thought. Long heavy wall-pieces that turned on a pin were used in forts, on camels and in ships from India to China. British sailors were still being shot at with them in the nineteenth century."),
 'zuogo': ('Moschetto da zuogo', 'moschetto da zuogo', 1550, 105, 1, B, 'swivel', 1.50, .078, 165, .83, M, 16, {}, 'c. 1550 – 1750s', "A swivel of the Arsenal: it plays, as they say in Venice, which is to say it turns.",
   "Zuogo is play in the speech of Venice: the gun played on its swivel. The Arsenal cast them by the hundred for the rails of galleys and galleasses, with a ball of one Venetian pound. Several have come up from wrecks in the Adriatic and the Levant."),
 'braga': ('Petriera da braga', 'petriera da braga', 1520, 125, 6, B, 'swivel_cup', 1.10, .115, 100, .68, M, 16, {'stone': 1, 'load': 'breech'}, 'c. 1520 – 1750s', "Six pounds of stone, or as much scrap, from a swivel with its breech in a stirrup.",
   "Braga is the iron frame that holds the loose chamber. Venetian galleys had such stone-throwing swivels beside the rambades and at the stern. The chambers could be changed so quickly that they were used until the end of the galleys."),
 # ---------------------------------------------------------------- the seventeenth century
 'murderer': ('Murderer', '', 1600, 95, 2, I, 'swivel_cup', .95, .095, 90, .66, W, 16, {'load': 'breech', 'hail_first': 1}, 'c. 1600 – 1720s', "It looks down into your own waist. That is where they will be when it is wanted.",
   "English seamen's name for an iron breech-loading swivel filled with small shot. They were set in the bulkheads of the castles, pointing inboard, so that if the ship was boarded the crew could shut themselves in and sweep their own deck."),
 'shahi': ('Şahi', 'şahi', 1600, 180, 1.5, B, 'carriage', 1.60, .092, 180, .81, ISL, 16, {}, 'c. 1600 – 1800s', "The royal one, they call it, though it is the smallest that has wheels.",
   "Şahi means royal, and the name was given to guns of every size, from the monster of 1464 down. In the lists of the seventeenth and eighteenth centuries a şahi is mostly a light bronze piece with a ball of a pound or a little more, for field and ship."),
 'shahaloz': ('Şahaloz', 'şahaloz', 1600, 45, .5, C, 'swivel', 1.10, .062, 125, .76, ISL, 16, {}, 'c. 1600 – 1800s', "A cheap cast-iron swivel for riverboats, sold by weight.",
   "A light gun of cast iron used mainly on river boats and in small forts of the Ottoman north. They weighed a few dozen kilos and threw half a pound. Being cheap, they were made in numbers and seldom written about."),
 'finbanker': ('Finbanker', 'finbankare', 1625, 1020, 8, C, 'naval', 2.35, .185, 215, .76, W, 14, {}, 'c. 1625 – 1720s', "Cast iron out of Sweden: heavier than bronze, a quarter of the price.",
   "From the 1620s the Dutch masters Louis de Geer and his partners cast iron guns at Finspång in Sweden, with a plain ringed barrel that was sold all over Europe. Merchant ships of every flag carried finbankers. With them, cast iron began to drive bronze from the sea."),
 'demidrake': ('Demi-culverin drake', '', 1625, 800, 9, B, 'naval', 2.45, .165, 195, .76, W, 14, {}, 'c. 1625 – 1690s', "A demi-culverin with half its metal taken away, and half its powder.",
   "Drakes were guns with thin walls and a tapered chamber, taken up in the English navy in the 1620s. They needed less powder and weighed half as much as common guns, so that a ship could carry more of them higher up. They leapt back hard and grew hot quickly."),
 'culverindrake': ('Culverin drake', '', 1627, 1180, 18, B, 'naval', 2.6, .205, 205, .74, W, 12, {}, 'c. 1627 – 1690s', "The Sovereign of the Seas is full of them. Without them she could not stand upright.",
   "When Charles I asked for a hundred guns in the Sovereign of the Seas of 1637, most had to be drakes, cast light in bronze and richly chased. Even so she was later cut down by a deck. Thinner guns let ships carry more of them, at the price of range."),
 'lightkartouw': ('Light 24-pounder', 'halv kartog', 1620, 1230, 24, B, 'naval', 2.7, .215, 205, .74, W, 14, {}, 'c. 1620 – 1680s', "King Gustavus wants twenty-four pounds of iron from every port, and a ship that still floats.",
   "The Vasa, which capsized on her first day in 1628, carried forty-eight of these. Gustavus Adolphus had asked for guns all of one size, cast light in bronze at about twelve hundred kilos. The guns were raised in the 1660s and sold; three were left behind."),
 'hongyipao': ('Hongyipao', 'hongyi dapao', 1621, 1800, 13, C, 'naval', 2.6, .210, 255, .72, CHI + KOR, 8, {}, '1621 – 1860s', "The red barbarians' gun. Priests in Beijing explain how it is to be cast.",
   "Red barbarian was the Chinese name for the Dutch. From the 1620s the Ming bought and copied long European guns, with the help of Jesuits and of founders in Macau. Their own were often cast with an iron core in a bronze coat, which was stronger than either alone."),
 # ---------------------------------------------------------------- the eighteenth century
 'swivelhalf': ('Half-pounder swivel', 'pedrero de borda', 1700, 65, .5, C, 'swivel', .92, .070, 135, .82, WM, 16, {}, 'c. 1700 – 1850s', "On every rail and in every top. It hardly counts as a gun, and is not counted.",
   "Small iron swivels stood on the rails, in the tops and in the boats of every eighteenth-century ship, and were never reckoned in her number of guns. Royal Navy sloops had as many as fourteen. Merchantmen kept them against pirates, and slavers against the people below."),
 'long3': ('3-pounder', 'cañón de a 3', 1700, 370, 3, C, 'naval', 1.38, .110, 190, .84, WM, 16, {}, 'c. 1700 – 1820s', "For cutters and quarterdecks. It makes a good deal of noise for its size.",
   "The smallest carriage gun of the British establishment: four and a half feet long and a little over seven hundredweight. Small cruisers, packets and merchantmen mounted it. By 1800 the twelve-pounder carronade had taken its place nearly everywhere."),
 'long4': ('4-pounder', 'cañón de a 4', 1690, 560, 4, C, 'naval', 1.85, .125, 205, .84, WM, 16, {}, 'c. 1690 – 1820s', "The least of the seven calibres in the King's ordinance.",
   "French and Spanish ordinances counted seven sizes of sea gun: 36, 24, 18, 12, 8, 6 and 4 pounds. The smallest served corvettes, packets and the forecastles of frigates. British sloops carried one much like it."),
 'long6': ('6-pounder', 'cañón de a 6', 1690, 1000, 6, C, 'naval', 2.3, .148, 225, .84, WM, 16, {}, 'c. 1690 – 1830s', "A saker by another name, and in iron.",
   "With the eighteenth century guns lost their names of birds and snakes and went by the weight of their ball alone. The six-pounder did the saker's work: the main battery of sloops and small frigates, and the upperworks of larger ships."),
 'long8': ('8-pounder', 'cañón de a 8', 1690, 1180, 8, C, 'naval', 2.5, .165, 235, .83, WM, 16, {}, 'c. 1690 – 1820s', "French and Spanish frigates are built round it.",
   "A French pound was heavier than an English one, so the French eight-pounder matched the English nine. It was the gun of the first true frigates in the 1740s. The Santísima Trinidad had eighteen on her quarterdeck and forecastle."),
 'long9': ('9-pounder', '', 1690, 1370, 9, C, 'naval', 2.55, .172, 240, .84, W, 16, {}, 'c. 1690 – 1830s', "A demi-culverin that has learned to sit on four small wheels.",
   "Long nines had a name for shooting straight, and were put in the bows as chase guns long after carronades had cleared the rest of the quarterdeck. The ball was the old demi-culverin's, and so nearly was the barrel."),
 'long12': ('12-pounder', 'cañón de a 12', 1690, 1690, 12, C, 'naval', 2.7, .190, 255, .83, WM, 16, {}, 'c. 1690 – 1850s', "For the upper decks of great ships and the only deck of good ones.",
   "The gun of the frigate through the middle of the century, and of the third deck of three-deckers. The Victory had thirty at Trafalgar on her upper gun deck, and the Santísima Trinidad thirty-six on hers."),
 'long18': ('18-pounder', 'cañón de a 18', 1690, 2100, 18, C, 'naval', 2.75, .213, 265, .81, WM, 16, {}, 'c. 1690 – 1850s', "What a culverin was, less a third of its length. Nobody misses it.",
   "On the upper deck of a seventy-four, and from about 1780 on the gun deck of the heavy frigates, which outclassed every frigate before them. The ball was that of the old culverin. Its crew was nine or ten men."),
 'long24': ('24-pounder', 'cañón de a 24', 1690, 2500, 24, C, 'naval', 2.85, .236, 275, .79, WM, 16, {}, 'c. 1690 – 1860s', "The middle deck's gun. It goes through two feet of oak at a hundred paces.",
   "Known everywhere in the same size: on middle decks of three-deckers, lower decks of fifties and sixty-fours, in forts, and later in the big American frigates. The Santísima Trinidad's second deck had thirty-four. It wanted eleven or twelve men."),
 'long32': ('32-pounder', '', 1700, 2850, 32, C, 'naval', 2.9, .255, 280, .78, W, 16, {}, 'c. 1700 – 1860s', "Fifty-five hundredweight of iron. Good crews fire it three times in five minutes.",
   "From the middle of the eighteenth century the lower-deck gun of every British ship of the line. It was preferred to the forty-two-pounder because a ball of thirty-two pounds could be handled quickly by one man. The Victory had thirty of them at Trafalgar."),
 'long36': ('36-pounder', 'cañón de a 36', 1690, 3250, 36, C, 'naval', 2.95, .268, 280, .77, WM, 16, {}, 'c. 1690 – 1850s', "The lowest deck of the Trinidad. In a seaway her ports for them are kept shut.",
   "The great gun of the French and Spanish navies, its ball weighing nearly thirty-nine English pounds. Thirty-two stood on the Santísima Trinidad's lowest deck. Each needed fourteen or fifteen men, and in bad weather the ports so near the water could not be opened."),
 'long42': ('42-pounder', '', 1690, 3300, 42, C, 'naval', 2.95, .272, 275, .73, W, 14, {}, 'c. 1690 – 1800s', "More than a crew can keep up with for long, but the first broadside is remembered.",
   "British first-rates carried forty-twos on the lower deck for most of the century. The Royal George and, when she was new, the Victory had them. The ball was too heavy for quick work, and they were changed one ship after another for thirty-twos."),
 'carronade12': ('12-pounder carronade', '', 1779, 300, 12, C, 'slide', .80, .125, 125, .76, W, 16, {'smash': 1}, '1779 – 1850s', "Six hundredweight, and it throws what a gun of thirty-two does.",
   "Carronades came from the Carron ironworks by Falkirk in Scotland. They were short, thin and bored to fit their ball closely, so that a small charge was enough. The twelve-pounder weighed less than a common three-pounder, and went to cutters, brigs and merchantmen."),
 'carronade18': ('18-pounder carronade', '', 1779, 460, 18, C, 'slide', 1.0, .145, 135, .76, W, 16, {'smash': 1}, '1779 – 1850s', "For brigs that wish to be taken for frigates, at short range.",
   "Carronades were not counted in a ship's number of guns at first, so that a ship called a thirty-eight might carry forty-six pieces. The eighteen-pounder went to the quarterdecks of small frigates and the poops of ships of the line."),
 'carronade24': ('24-pounder carronade', '', 1779, 660, 24, C, 'slide', 1.1, .162, 145, .75, W, 16, {'smash': 1}, '1779 – 1850s', "Half a ton, on a slide and a pivot. Four men are enough for it.",
   "Instead of rolling back on trucks a carronade slid back on a bed that turned on a bolt at the port. Four men could work one where a long gun of the same ball wanted eleven. Its weakness was range: an enemy who kept his distance could not be answered."),
 'carronade32': ('32-pounder carronade', '', 1779, 865, 32, C, 'slide', 1.22, .180, 150, .74, W, 16, {'smash': 1}, '1779 – 1860s', "The smasher. At pistol shot nothing afloat stands up to a row of these.",
   "The commonest carronade, at seventeen hundredweight. Brigs of war had sixteen or eighteen and nothing else but a pair of chase guns. In 1782 the Rainbow, armed with carronades for a trial, took a large French frigate after one broadside."),
 'carronade42': ('42-pounder carronade', '', 1779, 1130, 42, C, 'slide', 1.31, .205, 155, .72, W, 12, {'smash': 1}, '1779 – 1850s', "Shorter than a boat's gun, lighter than a twelve-pounder, and it makes a hole for a cat to walk through.",
   "At twenty-two hundredweight it weighed a third as much as the long forty-two. A few British ships tried them on upper decks. They were later the usual quarterdeck guns of several American frigates."),
 'carronade68': ('68-pounder carronade', '', 1780, 1830, 68, C, 'slide', 1.57, .245, 160, .68, W, 4, {'smash': 1, 'takes': ['iron', 'hail', 'fire']}, '1780 – 1860s', "There is one on either side of the Victory's forecastle. One is generally enough.",
   "The Victory had two at Trafalgar. Passing under the stern of the Bucentaure, the one to larboard fired a round shot and a keg of five hundred musket balls through her cabin windows, which did much to put her out of the fight."),
 'obus4': ('4-pounder howitzer', 'obús de a 4', 1790, 90, 4, B, 'swivel_cup', .72, .085, 110, .72, WM, 16, {'hail_first': 1}, 'c. 1790 – 1830s', "A bronze pot on a pin, for the poop and the tops.",
   "The return of the Santísima Trinidad for her last fitting-out lists small howitzers of four pounds besides her great ones. They were light enough to stand on a rail or in a boat and were loaded with grape against boarders."),
 'obus24': ('24-pounder howitzer', 'obús de a 24', 1783, 520, 24, B, 'naval', 1.15, .165, 145, .72, WM, 16, {'smash': 1, 'takes': ['iron', 'fire', 'hail']}, 'c. 1783 – 1840s', "Rovira's howitzer: Spain's answer to the smashers, in bronze.",
   "Francisco Javier Rovira, an officer of the Spanish marine artillery, designed short bronze howitzers that fired both shells and grape. They replaced the small guns on poops and quarterdecks. The Santísima Trinidad had ten or more when she fought at Trafalgar."),
 'obus30': ('30-pounder howitzer', 'obús de a 30', 1793, 680, 30, B, 'naval', 1.25, .180, 150, .71, WM, 14, {'smash': 1, 'takes': ['iron', 'fire', 'hail']}, '1793 – 1840s', "The larger of Rovira's pair, for ships with a strong quarterdeck.",
   "By the last years of the century Spanish seventy-fours carried howitzers of thirty pounds on the quarterdeck, and of twenty-four on the poop. A shell bursting between decks was feared on both sides, for it could set fire to the ship that fired it as well."),
 'obusier36': ('Obusier de vaisseau', 'obusier de 36', 1787, 460, 36, B, 'slide', 1.0, .175, 130, .70, WM, 12, {'smash': 1, 'takes': ['iron', 'hail', 'fire']}, '1787 – 1810s', "French, bronze, and disliked by everyone who has had to fire it.",
   "The French navy's first reply to the carronade, adopted in 1787. It was meant to throw shells of thirty-six pounds, but grape was mostly used. It kicked badly and was not much trusted, and after 1804 iron carronades of the British kind took its place."),
 'unicorn': ('Unicorn', 'yedinorog', 1757, 700, 20, B, 'naval', 1.65, .190, 200, .76, W, 12, {'takes': ['iron', 'fire', 'hail']}, '1757 – 1860s', "Neither gun nor howitzer, with a horned beast for its handles.",
   "Count Shuvalov, master of the ordnance to the Empress Elizabeth, had a unicorn on his arms, and his founders cast it as the handles of a new gun with a cone-shaped chamber that fired ball and shell alike. The Russian navy took it for its upper decks."),
}
METALS = {  # of cast iron: a family of its own
 'coldshort': (0, 'Cold-short iron', 'cold-short', 1, .7, dict(damage=-.05, range=-.05, accuracy=-.06, reload=.08), "Poured from poor ore with too much phosphorus in it. It fills the mould well, and may fly to pieces in a frost.",
   '', "Iron smelted from bog and marsh ores is often rich in phosphorus. It runs thin and fills a mould beautifully, but is brittle when cold. Navies proved every gun with a double charge before they bought it, and a founder who cast from such iron could see half of his guns burst on the proving ground."),
 'castiron': (1, 'Cast iron', '', 1, 1.0, dict(damage=0, range=0, accuracy=0, reload=0), "Poured like bronze, at a quarter of the price, and heavier for the same strength.",
   '', "The first sound cast-iron guns were made in the Weald of Sussex in 1543. A gun of cast iron had to be thicker than one of bronze, and gave no warning before it burst, but it cost about a quarter as much. By 1700 nearly all guns at sea were made of it."),
 'twicemelted': (3, 'Twice-melted iron', 'twice-melted', 2, 1.45, dict(damage=.05, range=.06, accuracy=.06, reload=-.05), "Run into pigs, sorted, and melted again in an air furnace: even and grey all through.",
   '', "Iron straight from the blast furnace varies from hour to hour. Founders of the eighteenth century learned to cast it into pigs first, choose the grey ones, and melt them again in a reverberatory furnace, where the fuel does not touch the metal. Guns so made were tougher and more alike."),
 'solidbored': (4, 'Solid-bored iron', 'solid-bored', 3, 2.3, dict(damage=.12, range=.12, accuracy=.10, reload=-.12), "Cast as a solid block and bored out on a mill. The bore is as true as a ruled line.",
   '', "Guns used to be cast round a clay core, which was apt to shift, so that the bore ran crooked. Jan Verbruggen in The Hague and then at Woolwich bored them from the solid. John Wilkinson took out a patent in 1774 for doing so in iron, and the same mill later bored cylinders for James Watt's steam engines."),
}


def stats(k, v):
    name, native, year, kg, lb, metal, mount, L, r, rng, acc, makers, most, x, when, blurb, text = v; stone = 'stone' in x; sw = mount.startswith(('swivel', 'hoop_swivel')); late = year >= 1690
    ball = 'stone' if stone else ('lead' if lb < 2 else 'iron'); takes = x.get('takes') or ([ball, 'hail'] + (['fire'] if lb >= 3 else []) if stone else ['lead', 'iron', 'hail'] if lb < 3 else ['iron', 'bar', 'hail', 'fire'])
    if x.get('hail_first'): takes = ['lead', 'hail'] if lb < 3 else ['iron', 'hail']
    dmg = 2.09 * max(lb, .8) ** .53 * (1.06 if stone else 1) * (1.32 if 'smash' in x else 1.05 if late else 1); load = (6 + 1.52 * max(lb, .5) ** .665) * (.62 if 'smash' in x else .84 if late else 1) * (1.06 if metal == I and not sw else 1) * (.72 if x.get('load') == 'breech' and sw else 1)
    train = 1 if sw else 1.12 if mount == 'slide' else round(min(1.1, max(.62, 1.14 - .09 * L - .012 * lb ** .75)), 2)
    return {'name': name, 'native': native, 'load': x.get('load', 'muzzle'), 'lb': lb, 'takes': takes, 'range': rng, 'damage': round(dmg, 1), 'reload': round(load * 2) / 2, 'accuracy': acc, 'price': max(50, int(round(kg * (.52 if metal == B else .28 if metal == I else .16) / 5 + 2) * 5)), 'sizes': [2, most], 'makers': makers,
            'tier': x.get('tier', 1), 'blurb': blurb, 'metal': metal, 'train': train, **({'swivel': True} if sw else {}), 'year': year, 'kg': kg}


if __name__ == '__main__':
    p = os.path.join(ROOT, 'godot/data/guns.json'); d = json.load(open(p, encoding='utf-8')); g = d['guns']
    for k, w in KG.items(): g[k].update(year=1500, kg=w)
    for k in [k for k in g if k not in KG and k not in T]: del g[k]
    for k, v in T.items(): g[k] = stats(k, v)
    for k, (rank, name, adj, tier, price, e, blurb, when, text) in METALS.items(): d['metals'][k] = {'family': C, 'rank': rank, 'name': name, 'adj': adj, 'tier': tier, 'price': price, 'effects': e, 'blurb': blurb}
    for s in d['states'].values():
        for q in ('name', 'adj', 'blurb'): s[q][C] = s[q]['iron']
    d['_doc'] = d['_doc'].split(' Stage 2.81:')[0] + " Stage 2.81: year = when it came in, kg = its weight without the carriage (tools/data/guns_table.py, where all guns but the first nineteen are written down; castiron is a third family of metals). What a ship can bear: gun_tons, gun_max and until in ships.json."
    d['founders']['japan'] = []          # (nobody there casts guns in 1502)
    O = d['outfits']
    O['west'] = [["berco", "falconet", "roqueira", "falcon"], ["falcon", "bombard", "saker", "veuglaire"], ["bombard", "camelo", "demiculverin", "falcon", "saker", "lombarda"]]; O['med'] = [["berco", "falconet", "esmeril", "falcon"], ["falcon", "bombard", "saker", "ribadoquin"], ["bombard", "demiculverin", "falcon", "culverin", "pasavolante"]]
    O['islam'] = [["zarbzan", "berco", "prangi"], ["zarbzan", "bombard", "prangi"], ["bombard", "zarbzan", "basilisk", "prangi"]]; O['china'] = [["bowlmouth", "zhankou"], ["bowlmouth", "general", "zhankou"], ["general", "bowlmouth"]]; O['korea'] = [["hwangja", "hyeonja"], ["hwangja", "jija", "hyeonja"], ["jija", "cheonja", "hwangja"]]
    O['own'] = {"_doc": "ships of a later day, as they were armed", "santisimaTrinidad": [["long36", 16], ["long36", 16], ["long24", 16], ["long24", 16], ["long24", 2], ["long12", 16], ["long12", 16], ["long12", 4], ["long8", 16], ["long8", 2], ["obus24", 10], ["obus4", 4]],
                "galleass": [["culverin", 8], ["demicannon", 4], ["aspide", 10], ["saker", 10], ["falconet", 8]]}
    def put(o, ind=0):
        return json.dumps(o, ensure_ascii=False)
    with open(p, 'w', encoding='utf-8') as f:
        f.write('{\n'); ks = list(d)
        for i, k in enumerate(ks):
            v = d[k]
            if k in ('guns', 'metals', 'states', 'shot', 'outfits'): f.write(' %s: {\n' % json.dumps(k) + ',\n'.join('  %s: %s' % (json.dumps(a), put(b)) for a, b in v.items()) + '\n }')
            else: f.write(' %s: %s' % (json.dumps(k), put(v)))
            f.write(',\n' if i < len(ks) - 1 else '\n')
        f.write('}\n')
    q = os.path.join(ROOT, 'tools/encyclopedia/arms.txt'); old = [l for l in open(q, encoding='utf-8').read().rstrip('\n').split('\n') if l.split(' | ')[0] not in ['gun:' + k for k in T] + ['metal:' + k for k in METALS]]
    at = max(i for i, l in enumerate(old) if l.startswith('gun:')) + 1; new = ['gun:%s | %s | %s' % (k, v[14], v[16]) for k, v in T.items()]; old[at:at] = new; at = max(i for i, l in enumerate(old) if l.startswith('metal:')) + 1; old[at:at] = ['metal:%s | %s | %s' % (k, v[7], v[8]) for k, v in METALS.items()]
    open(q, 'w', encoding='utf-8').write('\n'.join(old) + '\n'); print(len(g), 'guns,', sum(1 for v in g.values() if v['year'] <= 1502), 'of them as old as 1502')
    for k, v in g.items(): print('%-17s %4d %5d kg %5s lb  range %3d dmg %4.1f reload %4.1f acc %.2f price %4d %s' % (k, v['year'], v['kg'], v['lb'], v['range'], v['damage'], v['reload'], v['accuracy'], v['price'], v['takes']))
