extends Node3D
## Builds each port town: a quay along the shore (a wooden pier only where one belongs),
## warehouses, a street grid of houses (style by region), a church or minaret, fort towers with wall
## stretches, windmills on the hills, cargo on the quays, and a glowing line on the water within which one may put in (Stage 2.40).
## Port data gains computed fields: out, pier_end, berth_side, no_pier (used by World.find_berth).

const STYLE := {
	"Portugal": {"houses": ["House_A", "House_B", "House_C", "House_D"], "tints": [Color(1, 1, 1), Color(1, 0.94, 0.82), Color(0.98, 0.86, 0.78), Color(0.92, 0.95, 1.0), Color(1, 0.97, 0.88)]},
	"Castile": {"houses": ["House_A", "House_B", "House_D", "House_Flat_B", "House_C"], "tints": [Color(1, 1, 1), Color(1, 0.93, 0.80), Color(1, 0.97, 0.9), Color(0.97, 0.88, 0.74)]},
	"Aragon": {"houses": ["House_A", "House_D", "House_Flat_A", "House_C"], "tints": [Color(1, 0.95, 0.85), Color(1, 0.9, 0.76), Color(1, 1, 1)]},
	"Morocco": {"houses": ["House_Flat_A", "House_Flat_B"], "tints": [Color(1, 1, 1), Color(1, 0.92, 0.80), Color(0.96, 0.86, 0.72), Color(0.92, 0.95, 1.0)], "minaret": true},
	"Tlemcen": {"houses": ["House_Flat_A", "House_Flat_B", "House_Flat_A"], "tints": [Color(1, 1, 1), Color(0.98, 0.97, 0.94), Color(0.95, 0.9, 0.8)], "minaret": true},
	# the North (Stage 1.23): each nation's own buildings (they carry their own colours, so the tints only vary
	# them a little). "landmark" and "warehouse" replace the Iberian church and warehouse.
	"England": {"houses": ["House_Tudor_A", "House_Tudor_B", "House_Tudor_A", "Cottage_Thatch"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.93, 0.92, 0.9)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Scotland": {"houses": ["House_Scots_A", "House_Scots_B", "Cottage_Thatch"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.93), Color(0.9, 0.9, 0.9)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Netherlands": {"houses": ["House_Dutch_A", "House_Dutch_B", "House_Dutch_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.9, 0.88), Color(1, 0.96, 0.9), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"France": {"houses": ["House_French_A", "House_French_B", "House_French_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.93, 0.93, 0.92)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Hanse": {"houses": ["House_Hanse", "House_Dutch_A", "House_Hanse"], "tints": [Color(1, 1, 1), Color(0.94, 0.9, 0.88), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Denmark": {"houses": ["House_Nordic_A", "House_Nordic_B", "House_Nordic_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(0.9, 0.92, 0.95)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Norway": {"houses": ["House_Nordic_A", "House_Nordic_B", "House_Nordic_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(0.9, 0.92, 0.95)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	# Stage 1.47: the Baltic's towns are brick and gabled like the Hanse's (Danzig, Konigsberg, Riga, Reval, Stettin);
	# Muscovy's are of logs, with a log church under an onion dome
	"Poland": {"houses": ["House_Hanse", "House_Dutch_A", "House_Hanse", "House_Dutch_B"], "tints": [Color(1, 1, 1), Color(0.95, 0.91, 0.88), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Teutonic Order": {"houses": ["House_Hanse", "House_Dutch_B", "House_Hanse"], "tints": [Color(1, 1, 1), Color(0.93, 0.9, 0.88), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Livonia": {"houses": ["House_Hanse", "House_Dutch_A", "House_Nordic_B"], "tints": [Color(1, 1, 1), Color(0.95, 0.93, 0.9), Color(0.9, 0.88, 0.86)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},
	"Pomerania": {"houses": ["House_Hanse", "House_Dutch_A", "House_Hanse"], "tints": [Color(1, 1, 1), Color(0.94, 0.9, 0.88), Color(0.9, 0.86, 0.84)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Lithuania": {"houses": ["House_Russia_A", "House_Nordic_A", "House_Russia_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.93, 0.9)],
		"landmark": "Church_Gothic", "warehouse": "Warehouse_North"},     # (Catholic Samogitia: no onion domes)
	# Stage 1.48: Swedish and Finnish towns of painted timber round a brick or stone church (Stockholm's gabled brick)
	"Sweden": {"houses": ["House_Nordic_B", "House_Nordic_A", "House_Hanse", "House_Nordic_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.95, 0.95), Color(0.92, 0.9, 0.88)],
		"landmark": "Church_Brick", "warehouse": "Warehouse_North"},
	"Muscovy": {"houses": ["House_Russia_A", "House_Russia_B", "House_Russia_A"], "tints": [Color(1, 1, 1), Color(0.96, 0.94, 0.9), Color(0.9, 0.88, 0.85)],
		"landmark": "Church_Wooden", "warehouse": "Warehouse_North"},
}
## The Mediterranean east (Stage 1.32): Italian, Dalmatian and Greek towns of tiled roofs and campaniles; the
## Ottoman, Mamluk and Hafsid towns of flat roofs (the Ottomans' own tiled) and minarets.
const STYLE_EAST := {
	"Venice": {"houses": ["House_A", "House_C", "House_D", "House_B"], "tints": [Color(1, 0.9, 0.82), Color(1, 0.84, 0.74), Color(1, 0.95, 0.88), Color(0.96, 0.8, 0.72)]},
	"Genoa": {"houses": ["House_B", "House_D", "House_A", "House_C"], "tints": [Color(1, 0.93, 0.78), Color(1, 0.86, 0.72), Color(0.98, 0.9, 0.86), Color(1, 1, 0.95)]},
	"Florence": {"houses": ["House_A", "House_C", "House_D"], "tints": [Color(1, 0.94, 0.84), Color(0.98, 0.88, 0.76), Color(1, 0.97, 0.9)]},
	"Papal States": {"houses": ["House_A", "House_D", "House_C"], "tints": [Color(1, 0.92, 0.8), Color(0.98, 0.86, 0.72), Color(1, 0.97, 0.9)]},
	"Ragusa": {"houses": ["House_A", "House_D", "House_B"], "tints": [Color(1, 0.98, 0.94), Color(0.98, 0.95, 0.9), Color(1, 0.94, 0.86)]},
	"Hospitallers": {"houses": ["House_D", "House_A", "House_Flat_B"], "tints": [Color(1, 0.94, 0.8), Color(0.98, 0.9, 0.74), Color(1, 0.97, 0.9)]},
	"Ottoman": {"houses": ["House_C", "House_D", "House_Flat_A", "House_B"], "tints": [Color(1, 1, 1), Color(0.98, 0.92, 0.84), Color(0.95, 0.88, 0.78), Color(0.93, 0.95, 1.0)], "minaret": true},
	"Mamluk": {"houses": ["House_Flat_A", "House_Flat_B"], "tints": [Color(1, 0.95, 0.84), Color(0.97, 0.88, 0.72), Color(1, 1, 0.96), Color(0.92, 0.84, 0.7)], "minaret": true},
	"Hafsid": {"houses": ["House_Flat_A", "House_Flat_B", "House_Flat_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.97, 1.0), Color(0.96, 0.92, 0.84)], "minaret": true},
	# Provence and Naples: French by allegiance, Mediterranean by build
	"France_South": {"houses": ["House_A", "House_C", "House_D", "House_B"], "tints": [Color(1, 0.93, 0.8), Color(1, 0.87, 0.74), Color(1, 0.97, 0.9)]},
	# Stage 1.47: Senj, a Croatian town like the Dalmatian ones; the Crimean Tatars' towns flat-roofed with their mosques
	"Hungary": {"houses": ["House_A", "House_D", "House_B"], "tints": [Color(1, 0.97, 0.92), Color(0.97, 0.94, 0.88), Color(1, 0.92, 0.84)]},
	"Crimea": {"houses": ["House_Flat_A", "House_C", "House_Flat_B"], "tints": [Color(1, 1, 1), Color(0.97, 0.93, 0.86), Color(0.94, 0.9, 0.82)], "minaret": true},
}
## Africa (Stage 1.34): the Swahili and Arab towns of coral stone, whitewashed and flat-roofed, with their mosques;
## Ethiopian Massawa flat-roofed without; the landings of the West African kingdoms and peoples are thatched villages
## (placeholders until they have buildings of their own) with no church or mosque.
const SWAHILI := {"houses": ["House_Flat_A", "House_Flat_B", "House_Flat_A"], "tints": [Color(1, 1, 0.97), Color(0.97, 0.94, 0.88), Color(0.94, 0.9, 0.82), Color(1, 0.97, 0.92)], "minaret": true}
const AFRICA_WEST := {"houses": ["Cottage_Thatch", "Cottage_Thatch", "House_Flat_B"], "tints": [Color(0.86, 0.62, 0.46), Color(0.8, 0.58, 0.42), Color(0.9, 0.7, 0.52)], "landmark": ""}
## The Indian Ocean (Stage 1.36): the Muslim ports (Hormuz, Arabia, Sind, Gujarat, the Deccan, Bengal, the Maldives)
## whitewashed and flat-roofed with their mosques; the Hindu and Buddhist kingdoms (Vijayanagara, Malabar, Ceylon) in
## warm plaster and tile, with no temple yet (a placeholder until they have their own buildings).
const SOUTH_INDIA := {"houses": ["House_Flat_A", "House_C", "House_Flat_B", "House_D"], "tints": [Color(1, 0.9, 0.74), Color(0.96, 0.82, 0.62), Color(1, 0.96, 0.88), Color(0.9, 0.76, 0.6)], "landmark": ""}
## Malacca (Stage 1.37): timber and thatch houses on the shore; no minaret (the Malay mosques had tiered roofs,
## not modelled yet)
const MALAY := {"houses": ["Cottage_Thatch", "Cottage_Thatch", "House_D"], "tints": [Color(0.78, 0.6, 0.42), Color(0.7, 0.52, 0.36), Color(0.86, 0.7, 0.5)], "landmark": ""}
## East Asia (Stage 1.46): Chinese towns of whitewash, red lacquer and grey tile with up-swept eaves; Korean hanok and
## thatched choga; Japanese timber houses under tile or thatch; a five-storeyed pagoda in place of a church
const CHINA := {"houses": ["House_China_A", "House_China_B", "House_China_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.94, 0.93, 0.9)], "landmark": "Pagoda"}
const JAPAN := {"houses": ["House_Japan_B", "House_Japan_A", "House_Japan_B"], "tints": [Color(1, 1, 1), Color(0.96, 0.94, 0.9), Color(0.92, 0.9, 0.86)], "landmark": "Pagoda"}
const KOREA := {"houses": ["House_Korea_A", "House_Korea_B", "House_Korea_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.96, 0.94), Color(0.93, 0.92, 0.9)], "landmark": "Pagoda"}
const RYUKYU := {"houses": ["House_China_A", "House_Japan_A", "House_China_A"], "tints": [Color(1, 0.96, 0.9), Color(0.96, 0.92, 0.86)], "landmark": ""}
## Oceania (Stage 1.50): open-sided fale on stone platforms in Tonga, Samoa and Fiji; the steep-thatched hale of
## Hawai'i and whare of the Maori; stone-and-thatch Micronesian and Papuan houses; a marae in place of a church
const POLYNESIA := {"houses": ["House_Fale_A", "House_Fale_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.92, 0.86), Color(0.9, 0.86, 0.8)], "landmark": "Marae"}
const HAWAII := {"houses": ["House_Hale_A", "House_Hale_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.92, 0.86), Color(0.9, 0.86, 0.8)], "landmark": "Marae"}
const MICRONESIA := {"houses": ["House_Hale_A", "House_Fale_B", "House_Hale_B"], "tints": [Color(0.95, 0.92, 0.88), Color(0.9, 0.86, 0.8)], "landmark": ""}
const PACIFIC := ["Tonga", "Fiji", "Samoa", "Society Islands", "Hawaii", "Maui", "Oahu", "Maori", "Pohnpei", "Kosrae", "Chamorro", "Motu",
	"Kiriwina", "Dobu", "New Georgia", "Malaita", "Efate", "Kanak", "Ainu",
	"Rarotonga", "Marquesas", "Tuamotu", "Mangareva", "Rapa Nui", "Haida", "Makah", "Chumash", "Zapotec", "Aztec", "Cueva", "Manteno", "Inca",
	"Xaragua", "Higuey", "Boriken", "Cuba", "Jamaica", "Lucayans", "Kalinago",
	"Ecab", "Cozumel", "Chetumal", "Champoton", "Campeche", "Chontal", "Coatzacualco", "Totonac", "Huastec", "Calusa", "Tocobaga", "Pech", "Veragua",
	"Potiguara", "Caete", "Tupinamba", "Tupiniquim", "Carijo", "Arua", "Guaiqueri", "Cumanagoto", "Iere", "Caquetio", "Anu", "Tairona", "Kalamari",
	"Beothuk", "Mikmaq", "Innu", "Stadacona", "Hochelaga", "Wabanaki", "Wampanoag", "Lenape", "Chesapeake", "Roanoke", "Guale", "Timucua", "Tequesta",
	"Charrua", "Guarani", "Querandi", "Tehuelche", "Selknam", "Yaghan", "Kawesqar", "Chono", "Huilliche", "Mapuche", "Chango"]
const MESOAMERICA := {"houses": ["House_Flat_A", "House_Hale_A", "House_Flat_A"], "tints": [Color(1, 0.95, 0.86), Color(0.95, 0.88, 0.76), Color(1, 0.98, 0.92)], "landmark": "Pyramid_Step"}
const ANDES := {"houses": ["House_Flat_A", "House_Flat_A", "House_Flat_A"], "tints": [Color(0.86, 0.74, 0.58), Color(0.8, 0.68, 0.52), Color(0.9, 0.8, 0.64)], "landmark": "Pyramid_Step"}
## Stage 1.56: Maya and Gulf towns -- whitewashed houses of stone and of wattle under steep thatch, round a stepped temple
const MAYA := {"houses": ["House_Hale_A", "House_Flat_A", "House_Hale_B", "House_Flat_A"], "tints": [Color(1, 1, 1), Color(0.97, 0.95, 0.9), Color(0.94, 0.9, 0.82)], "landmark": "Pyramid_Step"}
## Stage 1.57: a Tupi village -- a few great longhouses of palm thatch (oca) round the plaza, a smaller house or two
const TUPI := {"houses": ["Longhouse", "Longhouse", "House_Hale_B"], "tints": [Color(1, 1, 1), Color(0.95, 0.92, 0.84)], "landmark": ""}
## ...and the round houses of the Caribbean coast of South America (the Tairona's on stone foundations)
const TIERRA_FIRME := {"houses": ["House_Dome_A", "House_Dome_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.94, 0.9, 0.82)], "landmark": ""}
## Stage 1.58: North America's Atlantic coast -- the north-east's conical bark lodges (wigwams, the Beothuk's mamateeks);
## the St Lawrence Iroquoians' bark longhouses; the Algonquian coast's longhouses and round wigwams of bark and mats; the
## south-east's round thatched houses
const NORTHEAST := {"houses": ["House_Cone_A", "House_Cone_B", "House_Cone_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.88, 0.82)], "landmark": ""}
const IROQUOIAN := {"houses": ["Longhouse_Bark", "Longhouse_Bark", "House_Cone_B"], "tints": [Color(1, 1, 1), Color(0.9, 0.86, 0.8)], "landmark": ""}
const ALGONQUIAN := {"houses": ["Longhouse_Bark", "House_Dome_A", "House_Dome_B", "House_Cone_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.88, 0.82)], "landmark": ""}
const SOUTHEAST := {"houses": ["House_Dome_A", "House_Hale_A", "House_Dome_B"], "tints": [Color(1, 1, 1), Color(0.94, 0.9, 0.82)], "landmark": ""}
## Stage 1.68: the far south -- hide tents and branch huts (the cone lodge stands in) of the Patagonian and Fuegian peoples;
## the great thatched houses of the Guarani and the Mapuche's rukas; the Chango's huts of sealskin and whalebone
const TOLDO := {"houses": ["House_Cone_B", "House_Cone_A", "House_Cone_B"], "tints": [Color(0.86, 0.74, 0.6), Color(0.8, 0.68, 0.55)], "landmark": ""}
const RUKA := {"houses": ["Longhouse", "House_Hale_B", "House_Hale_A"], "tints": [Color(0.95, 0.92, 0.86), Color(0.9, 0.86, 0.8)], "landmark": ""}
const TAINO := {"houses": ["House_Dome_A", "House_Dome_B", "House_Dome_A", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.95, 0.92, 0.84), Color(0.9, 0.86, 0.78)], "landmark": "Batey"}
const STYLE_AFRICA := {
	"Tonga": POLYNESIA, "Fiji": POLYNESIA, "Samoa": POLYNESIA, "Society Islands": POLYNESIA, "Hawaii": HAWAII, "Maui": HAWAII, "Oahu": HAWAII,
	"Maori": {"houses": ["House_Hale_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.88, 0.82)], "landmark": ""},
	"Pohnpei": MICRONESIA, "Kosrae": MICRONESIA, "Chamorro": MICRONESIA, "Motu": MICRONESIA,
	# Stage 1.51: Melanesia's thatched houses (Efate and the Kanak with a marae-like dancing ground); the Ainu's chise of
	# reed thatch; the Kakizaki's Japanese post
	"Kiriwina": MICRONESIA, "Dobu": MICRONESIA, "New Georgia": MICRONESIA, "Malaita": MICRONESIA, "Efate": POLYNESIA, "Kanak": HAWAII,
	"Ainu": {"houses": ["House_Hale_B", "House_Hale_A"], "tints": [Color(0.95, 0.92, 0.86), Color(0.88, 0.84, 0.78)], "landmark": ""},
	"Kakizaki": JAPAN,
	# Stage 1.52: eastern Polynesia (Rapa Nui's ahu as its marae); the North-West Coast's plank houses and poles; the Chumash
	# and the Isthmus's round thatched houses; adobe towns round a stepped temple platform in Mesoamerica and the Andes
	"Rarotonga": POLYNESIA, "Marquesas": POLYNESIA, "Tuamotu": HAWAII, "Mangareva": HAWAII, "Rapa Nui": HAWAII,
	"Haida": {"houses": ["House_Plank_A", "House_Plank_B", "House_Plank_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.88, 0.84)], "landmark": "Totem_Pole"},
	"Makah": {"houses": ["House_Plank_A", "House_Plank_B"], "tints": [Color(1, 1, 1), Color(0.92, 0.88, 0.84)], "landmark": ""},
	"Chumash": {"houses": ["House_Dome_A", "House_Dome_B", "House_Dome_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	"Cueva": {"houses": ["House_Dome_A", "House_Dome_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	"Zapotec": MESOAMERICA, "Aztec": MESOAMERICA, "Manteno": ANDES, "Inca": ANDES,
	# Stage 1.53: the Taino's round bohios round the cacique's caney and the batey; the Kalinago's carbets
	"Xaragua": TAINO, "Higuey": TAINO, "Boriken": TAINO, "Cuba": TAINO, "Jamaica": TAINO,
	"Lucayans": {"houses": ["House_Dome_B", "House_Dome_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	"Kalinago": {"houses": ["House_Hale_B", "House_Dome_A", "House_Dome_B"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	# Stage 1.56: the Maya provinces, the Chontal, Coatzacualco and the Totonac (Cempoala's plaster shining white); the
	# Huastec's round houses and temples; the Calusa's and Tocobaga's thatched houses on their shell and earth mounds;
	# the Pech's and Guaymi's round houses
	"Ecab": MAYA, "Cozumel": MAYA, "Chetumal": MAYA, "Champoton": MAYA, "Campeche": MAYA, "Chontal": MAYA,
	"Coatzacualco": MAYA, "Totonac": MAYA,
	"Huastec": {"houses": ["House_Dome_A", "House_Hale_A", "House_Dome_B"], "tints": [Color(1, 1, 1), Color(0.95, 0.92, 0.84)], "landmark": "Pyramid_Step"},
	"Calusa": {"houses": ["House_Hale_A", "House_Hale_B"], "tints": [Color(0.95, 0.92, 0.86), Color(0.9, 0.86, 0.8)], "landmark": ""},
	"Tocobaga": {"houses": ["House_Hale_A", "House_Hale_B", "House_Dome_A"], "tints": [Color(0.95, 0.92, 0.86), Color(0.9, 0.86, 0.8)], "landmark": ""},
	"Pech": {"houses": ["House_Dome_A", "House_Dome_B", "House_Hale_A"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	"Veragua": {"houses": ["House_Dome_A", "House_Dome_B", "House_Hale_B"], "tints": [Color(1, 1, 1), Color(0.92, 0.9, 0.82)], "landmark": ""},
	# Stage 1.57: Brazil's Tupi villages of longhouses (the Arua of Marajo's too), and Tierra Firme's round houses
	"Potiguara": TUPI, "Caete": TUPI, "Tupinamba": TUPI, "Tupiniquim": TUPI, "Carijo": TUPI, "Arua": TUPI,
	"Guaiqueri": TIERRA_FIRME, "Cumanagoto": TIERRA_FIRME, "Iere": TIERRA_FIRME, "Caquetio": TIERRA_FIRME, "Anu": TIERRA_FIRME,
	"Tairona": TIERRA_FIRME, "Kalamari": TIERRA_FIRME,
	# Stage 1.58
	"Beothuk": NORTHEAST, "Mikmaq": NORTHEAST, "Innu": NORTHEAST, "Wabanaki": NORTHEAST,
	"Stadacona": IROQUOIAN, "Hochelaga": IROQUOIAN,
	"Wampanoag": ALGONQUIAN, "Lenape": ALGONQUIAN, "Chesapeake": ALGONQUIAN, "Roanoke": ALGONQUIAN,
	"Guale": SOUTHEAST, "Timucua": SOUTHEAST, "Tequesta": SOUTHEAST,
	# Stage 1.68
	"Charrua": TOLDO, "Querandi": TOLDO, "Tehuelche": TOLDO, "Selknam": TOLDO, "Yaghan": TOLDO, "Kawesqar": TOLDO, "Chono": TOLDO,
	"Chango": TOLDO, "Guarani": TUPI, "Huilliche": RUKA, "Mapuche": RUKA,
	"Hormuz": SWAHILI, "Kathiri": SWAHILI, "Mahra": SWAHILI, "Samma": SWAHILI, "Gujarat": SWAHILI, "Ahmadnagar": SWAHILI, "Bijapur": SWAHILI,
	"Bengal": SWAHILI, "Maldives": SWAHILI,
	"Vijayanagara": SOUTH_INDIA, "Kolathiri": SOUTH_INDIA, "Calicut": SOUTH_INDIA, "Cochin": SOUTH_INDIA, "Venad": SOUTH_INDIA,
	"Kotte": SOUTH_INDIA, "Jaffna": SOUTH_INDIA,
	"Malacca": MALAY,
	# Stage 1.41
	"Mushasha": SWAHILI, "Jabrid": SWAHILI, "Gajapati": SOUTH_INDIA, "Arakan": MALAY, "Pegu": MALAY, "Ayutthaya": MALAY,
	"Aceh": MALAY, "Pedir": MALAY, "Pasai": MALAY, "Aru": MALAY, "Barus": MALAY,
	"Patani": MALAY, "Cambodia": MALAY, "Champa": SOUTH_INDIA, "DaiViet": MALAY,
	"Demak": MALAY, "Tuban": MALAY, "Gresik": MALAY, "Majapahit": SOUTH_INDIA, "Sunda": MALAY, "Palembang": MALAY, "Bali": SOUTH_INDIA,
	"Brunei": MALAY, "Sulu": MALAY, "Cebu": MALAY, "Butuan": MALAY, "Ternate": MALAY, "Tidore": MALAY, "Banda": MALAY, "Hitu": MALAY,
	"Ming": CHINA, "Ryukyu": RYUKYU, "Joseon": KOREA, "Ashikaga": JAPAN, "Hosokawa": JAPAN, "Ouchi": JAPAN, "Shimazu": JAPAN, "So": JAPAN,
	"Matsura": JAPAN, "Hojo": JAPAN,
	"Kilwa": SWAHILI, "Mombasa": SWAHILI, "Malindi": SWAHILI, "Swahili": SWAHILI, "Mogadishu": SWAHILI, "Adal": SWAHILI, "Tahirid": SWAHILI,
	"Ethiopia": {"houses": ["House_Flat_A", "House_Flat_B"], "tints": [Color(0.95, 0.88, 0.76), Color(0.9, 0.82, 0.7), Color(1, 0.95, 0.86)]},
	"Jolof": AFRICA_WEST, "Mali": AFRICA_WEST, "Benin": AFRICA_WEST, "Kongo": AFRICA_WEST, "Sapes": AFRICA_WEST, "Kru": AFRICA_WEST, "Khoikhoi": AFRICA_WEST,
}
const MUSLIM := ["Morocco", "Tlemcen", "Ottoman", "Mamluk", "Hafsid", "Kilwa", "Mombasa", "Malindi", "Swahili", "Mogadishu", "Adal", "Tahirid",
	"Hormuz", "Kathiri", "Mahra", "Samma", "Gujarat", "Ahmadnagar", "Bijapur", "Bengal", "Maldives", "Malacca",
	"Mushasha", "Jabrid", "Aceh", "Pedir", "Pasai", "Aru", "Patani",
	"Demak", "Tuban", "Gresik", "Brunei", "Sulu", "Ternate", "Tidore", "Banda", "Hitu", "Crimea"]


static func style_for(p: Dictionary) -> Dictionary:
	if p.nation == "France" and World.latitude(float(p.dock[1])) < 44.5:
		return STYLE_EAST.France_South
	if STYLE_EAST.has(p.nation):
		return STYLE_EAST[p.nation]
	if STYLE_AFRICA.has(p.nation):
		return STYLE_AFRICA[p.nation]
	return STYLE.get(p.nation, STYLE.Portugal)


## Town size by the port's kind (data/ports.json): capitals, ordinary ports, fishing villages. "radius" overrides.
const RADIUS := {"capital": 190.0, "port": 120.0, "village": 60.0}

## Quay length either side of the pier (m) by kind (Portugal's smaller towns choose their own; villages have none).
const QUAY_SPAN := {"capital": 105.0, "port": 45.0, "village": 0.0}

## The capitals' harbours (Stage 1.29), drawn from what each looked like around 1500 (not to scale with the
## walkable towns). Positions are metres along the shore from the pier (t), and lengths in metres.
##   quay      [t0, t1, deck width, "stone" | "timber"]
##   jetties   [[t, length, width, "stone" | "timber", bend], ...]   moles and landing stages
##   cranes    [t, ...]          treadwheel cranes on the quay
##   sheds     [t, count]        a row of shipyard or warehouse sheds behind the shore
##   keep      [t, inland, scale]  a castle on the waterfront;  tower: [t, inland, scale, tint]
##   islets    [[t, offshore, radius], ...]
##   moored    [[type, nation, t], ...]   ships lying alongside the quay
const HARBOURS := {
	# the Ribeira: a long stone river quay before the palace, small stone landing piers, the royal shipyard sheds
	"lisbon": {"quay": [-160.0, 160.0, 10.0, "stone"], "jetties": [[-80.0, 20.0, 7.0, "stone", 0.0], [70.0, 20.0, 7.0, "stone", 0.0]],
		"sheds": [125.0, 3], "piers": [[-20.0, 7.5]], "moored": [["nau", "Portugal", -55.0], ["caravelaRedonda", "Portugal", 52.0], ["barinel", "Portugal", -120.0], ["nau", "Portugal", 105.0]]},
	# the Arenal: an open sand riverbank with timber landing stages, ships tied up along it; the Torre del Oro
	"seville": {"quay": [-30.0, 30.0, 6.0, "timber"], "jetties": [[-125.0, 14.0, 4.0, "timber", 0.0], [-80.0, 14.0, 4.0, "timber", 0.0], [55.0, 14.0, 4.0, "timber", 0.0], [100.0, 14.0, 4.0, "timber", 0.0]],
		"tower": [-150.0, 4.0, 1.5, Color(1.0, 0.84, 0.5)], "moored": [["nau", "Castile", -55.0], ["caravelaRedonda", "Castile", 78.0], ["nau", "Castile", 125.0]]},
	# the Grau: an open beach, the long wooden pier of 1483, the shipyard sheds behind
	"valencia": {"quay": [0.0, 0.0, 6.0, "stone"], "sheds": [70.0, 3], "pier": true, "pier_extra": 5},
	# an open beach where the new stone mole (begun 1477) reaches out to shelter shipping; the Drassanes yard
	"barcelona": {"quay": [-45.0, 45.0, 8.0, "stone"], "jetties": [[-75.0, 110.0, 11.0, "stone", 0.55]], "sheds": [85.0, 4],
		"moored": [["nau", "Aragon", -30.0]]},
	"lagos": {"quay": [-55.0, 55.0, 7.0, "stone"]},
	# ships sheltered behind the little islands off the town (the mole joining them came in 1529)
	"algiers": {"quay": [-55.0, 55.0, 7.0, "stone"], "jetties": [[-45.0, 32.0, 8.0, "stone", 0.25]],
		"islets": [[-70.0, 95.0, 16.0], [-10.0, 120.0, 13.0], [55.0, 105.0, 18.0]], "moored": [["naveLatina", "Tlemcen", 34.0]]},
	# the legal quays below London Bridge: timber wharves with stairs and cranes; the Tower downstream
	"london": {"quay": [-175.0, 175.0, 8.0, "timber"], "jetties": [[-135.0, 11.0, 5.0, "timber", 0.0], [-95.0, 11.0, 5.0, "timber", 0.0], [-55.0, 11.0, 5.0, "timber", 0.0], [95.0, 11.0, 5.0, "timber", 0.0]],
		"cranes": [-115.0, 20.0, 125.0], "keep": [160.0, 30.0, 1.5], "moored": [["crayer", "England", -75.0], ["bark", "England", 55.0], ["barque", "England", 150.0]]},
	# Leith: the stone Shore along the river mouth, two short piers at the entrance
	"edinburgh": {"quay": [-70.0, 70.0, 8.0, "stone"], "jetties": [[-75.0, 42.0, 8.0, "stone", 0.3], [75.0, 42.0, 8.0, "stone", -0.3]],
		"moored": [["bark", "Scotland", -35.0]]},
	# the Werf on the Scheldt: a stone river quay, the Steen castle at the water, the great crane
	"antwerp": {"quay": [-160.0, 160.0, 10.0, "stone"], "cranes": [-55.0, 85.0], "keep": [-125.0, 10.0, 1.4],
		"moored": [["nau", "Portugal", 35.0], ["hulk", "Hanse", -85.0], ["carraque", "Netherlands", 130.0]]},
	# the Elbe front: timber quays, the harbour crane, hulks and cogs alongside
	"hamburg": {"quay": [-125.0, 125.0, 8.0, "timber"], "cranes": [-40.0, 75.0], "jetties": [[105.0, 16.0, 5.0, "timber", 0.0]],
		"moored": [["hulk", "Hanse", -85.0], ["cog", "Hanse", 25.0], ["hulk", "Hanse", 62.0]]},
}

var rings: Array = []
var _occ: Occ                    # the town being built: what ground is taken (Stage 1.31: real footprints)
var _pier_a := Vector2.ZERO
var _pier_b := Vector2.ZERO
var _g := {}                     # the town being built: its lanes, squares and mills, for the ground (Stage 1.30)
## Towns whose main streets and squares were (partly) cobbled by 1500; elsewhere beaten earth.
## Ports without a town wall c.1500 (the rest of the ports and capitals were walled; villages never).
const UNWALLED := ["santo_domingo", "puerto_plata", "aberdeen", "bergen", "milford", "stavanger", "kirkwall", "plymouth", "falmouth",
	# Stage 1.36: the Malabar and Coromandel towns, Ceylon and the Maldives (Calicut famously had no wall)
	"calicut", "cochin", "cannanore", "quilon", "bhatkal", "pulicat", "colombo", "male",
	"malacca", "kedah", "singapura",
	# Stage 1.41
	"masulipatnam", "puri", "arakan", "cosmin", "pegu", "martaban", "tenasserim", "lamuri", "pedir", "pasai", "aru", "barus", "qatif", "julfar",
	"chanthaburi", "ligor", "patani", "kelantan", "pahang", "kampot", "preynokor", "panduranga", "kauthara", "thuanhoa", "vandon",
	"kalapa", "banten", "japara", "gresik", "pasuruan", "palembang", "gelgel", "brunei", "manila", "cebu", "butuan", "sulu", "ternate", "tidore",
	"banda", "hitu",
	"yuegang", "shanghai", "qiongzhou", "jepo", "yeompo", "jeju", "obama", "hyogo", "bonotsu", "fuchu", "hirado", "naha", "sakai", "hakata",
	"akamagaseki",
	"kholmogory", "trondheim", "abo", "oslo"]   # Stage 1.37: Malacca's palisade isn't modelled
const PAVED := ["lisbon", "seville", "barcelona", "valencia", "antwerp", "hamburg", "london"]
var _grounds: Array = []         # each town's ground, waiting to be built: {at, args, node}
var _moored: Array = []          # ships lying at the capitals' quays: {type, nation, pos, heading, node}
var _moored_t := 0.0
## Ships at the quays are drawn as far off as any other ship (Stage 1.71: they had been put there only within 1500 m,
## two every half second: in plain sight, from a height)
var model_source := Callable()   # NpcShips._model: a hull's model, or null while it loads in the background
var _sails: Array = []


## Towns further than the view-distance setting (Settings.view("towns")) aren't drawn (fading out over 300 m).


## Stage 1.54: towns are built as the camera nears them and freed again once it is well away. At the start only
## each port's harbour is laid out (its pier, quays and harbour works, as obstacles for shipping, and the berth
## and docking ring worked out from them); the whole town is built from the same seed when it is first wanted,
## so it comes out the same every time.
const TOWN_PAST := 300.0          # towns are built this far beyond what may be seen (the towns' view distance, or
                                  # where the shipping off them comes into the full simulation, whichever is further)
const TOWN_KEEP := 1500.0         # ...and freed only this much further out
var _towns := {}                  # port id -> {p, at, node, building}
var _holder: Node3D               # the town being built: its nodes go here (see _put)
var _cur_pid := ""
var _stream_t := 0.0
var build_ms := {}                # port id -> ms its last build took (for the tests)
var lod_tris := {}                # port id -> [its buildings' triangles in full, in its far version]


## Stage 1.71: the harbours, a port a call (for the loading screen); returns the share done. Once a session: what this
## lays out -- the obstacles ships steer round and each port's docking ring -- is kept by World, and comes out the same
## every time. (Every new game, and every return from ashore, had done it again.)
var _laid := 0


func lay_harbours() -> float:
	if World.harbours_laid:
		return 1.0
	if _laid < World.ports.size():
		var p: Dictionary = World.ports[_laid]
		var h := Node3D.new()
		_holder = h
		_cur_pid = p.id
		# (Stage 1.69: what an earlier game laid here goes first -- the World outlives the sea scene, and each new game
		# had laid every harbour's obstacles again on top of the old: some 4 MB more every time, and slower look-outs)
		World.remove_obstacles(p.id)
		World.obstacle_tag = p.id
		_build_port(p, false)
		World.obstacle_tag = ""
		_cur_pid = ""
		_holder = null
		_drop_entries(p.id)
		h.free()
		_laid += 1
		return 0.99 * _laid / World.ports.size()
	World.harbours_laid = true
	return 1.0


func build() -> void:
	while lay_harbours() < 1.0:
		pass
	for p in World.ports:
		_towns[p.id] = {"p": p, "at": Vector2(p.town[0], p.town[1]), "node": null, "building": false}
	World.berth_hook = ensure_town
	Settings.changed.connect(apply_view)


func _put(n: Node) -> void:
	_holder.add_child(n)


## Build a port's town now if it isn't standing (a berth is about to be found there).
func ensure_town(pid: String) -> void:
	var t: Dictionary = _towns.get(pid, {})
	if t.is_empty() or t.node != null or t.building:
		return
	_load(pid)


func is_built(pid: String) -> bool:
	return _towns.has(pid) and _towns[pid].node != null


func built_count() -> int:
	var n := 0
	for k in _towns:
		if _towns[k].node != null: n += 1
	return n


func _load(pid: String) -> void:
	var t0 := Time.get_ticks_usec()
	var t: Dictionary = _towns[pid]
	t.building = true
	World.remove_obstacles(pid)           # laid again just as before
	var h := Node3D.new()
	h.name = "Town_" + pid
	_holder = h
	_cur_pid = pid
	World.obstacle_tag = pid
	_build_port(t.p, true)
	_make_room(pid)
	World.obstacle_tag = ""
	_cur_pid = ""
	_holder = null
	# Stage 1.55: its far version (the buildings as blocks, past a kilometre) and its small things' range
	if not OS.has_environment("TW_NOLOD"):
		lod_tris[pid] = TownLod.dress(h, Vector3(t.at.x, 0.0, t.at.y))
	add_child(h)
	# only the near ones are drawn (fading out over 300 m)
	var d := Settings.view("towns")
	for gi: GeometryInstance3D in h.find_children("*", "GeometryInstance3D", true, false):
		if gi.visibility_range_end <= 0.0:
			_view_ranged.append(gi)
			gi.visibility_range_end_margin = 300.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			gi.visibility_range_end = d
	if pid in _film:
		TownLod.hold_full(h, true)
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye: TownLod.swap(h, eye.global_position)
	t.node = h
	t.building = false
	build_ms[pid] = (Time.get_ticks_usec() - t0) / 1000.0


## Stage 1.78: a port's town as a blueprint for walking in (scripts/town_plan.gd): built just as it is for the sea, from
## the same seed, with everything laid out noted: {node (all of it, in world coordinates), items ([prop, transforms,
## tints]), g (lanes, squares, quay, walls), ground (what _build_ground worked out), moored}.
func blueprint(pid: String) -> Dictionary:
	var p := World.port_by_id(pid)
	World.remove_obstacles(pid)
	var h := Node3D.new()
	h.name = "Town_" + pid
	_holder = h
	_cur_pid = pid
	World.obstacle_tag = pid
	Props.record = []
	_build_port(p, true)
	var items: Array = Props.record
	Props.record = null
	World.obstacle_tag = ""
	_cur_pid = ""
	_holder = null
	for r in rings: r.queue_free()       # (the sea's docking ring isn't seen from ashore)
	rings.clear()
	return {"port": p, "node": h, "items": items, "g": _g.duplicate(), "ground": _grounds[-1].args, "moored": _moored.duplicate(), "sails": _sails.duplicate()}


func _unload(pid: String) -> void:
	var t: Dictionary = _towns[pid]
	var h: Node3D = t.node
	var mine := func(r): return is_instance_valid(r) and not h.is_ancestor_of(r)
	rings = rings.filter(mine)
	_sails = _sails.filter(mine)
	_view_ranged = _view_ranged.filter(mine)
	h.queue_free()
	t.node = null
	_give_back(pid)
	_drop_entries(pid)


## Forget a town's ground and moored ships (freeing any that were drawn).
func _drop_entries(pid: String) -> void:
	for arr: Array in [_grounds, _moored]:
		for k in range(arr.size() - 1, -1, -1):
			if arr[k].get("pid", "") == pid:
				if arr[k].node != null:
					(arr[k].node as Node).queue_free()
				arr.remove_at(k)


## Build the nearest town wanted and not yet standing (all of them at once if one could already be seen -- after
## a long jump), and free those left far behind.
func _stream(cam: Vector2) -> void:
	var want := maxf(Settings.view("towns"), Settings.view("ships") + Merchants.ABSTRACT_MARGIN) + TOWN_PAST
	var seen := Settings.view("towns") + 300.0
	var best := ""
	var bd := INF
	for pid in _towns:
		var t: Dictionary = _towns[pid]
		var d := cam.distance_to(t.at)
		if t.node == null:
			if d < seen:
				_load(pid)
			elif d < want and d < bd:
				bd = d
				best = pid
		elif d > want + TOWN_KEEP and not _pins.has(pid):
			_unload(pid)
	if best != "":
		_load(best)


var _view_ranged: Array = []
func apply_view() -> void:
	var d := Settings.view("towns")
	for gi in _view_ranged:
		if is_instance_valid(gi):
			(gi as GeometryInstance3D).visibility_range_end = d


func _process(delta: float) -> void:
	_stream_t -= delta
	if _stream_t <= 0.0 and not _towns.is_empty():
		_stream_t = 0.25
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:
			_stream(Vector2(cam.global_position.x, cam.global_position.z))
			for pid in _towns: if _towns[pid].node != null: TownLod.swap(_towns[pid].node, cam.global_position)
	_moored_t -= delta
	if _moored_t <= 0.0:
		_moored_t = 0.5
		_update_moored()
	var a := 0.35 + 0.25 * sin(World.time * 3.0)
	for r in rings:
		(r.material_override as StandardMaterial3D).albedo_color.a = a
	for s in _sails:
		s.rotate_object_local(Vector3(0, 0, 1), delta * 0.6)


func moored_range() -> float:
	return maxf(Settings.view("ships"), 5000.0 if not _film.is_empty() else 0.0)


# ------------------------------------------------------------------ ready before it is seen (Stage 1.71)
var _pins := {}                  # towns kept standing wherever the view goes
var _film: Array = []            # ...and those of them held at full detail (seen from close by in the prologue)
var _prime_todo: Array = []
var _prime_total := -1


## The prologue's places: the towns near them stay built, those on camera in full detail. film([]) ends it.
func film(places: Array) -> void:
	for pid in _film:
		if is_built(pid): TownLod.hold_full(_towns[pid].node, false)
	for r: Node3D in rings: if is_instance_valid(r): r.visible = places.is_empty()          # (Stage 2.42: no lines drawn on the sea in a film)
	_film = []
	_pins = {}
	for q: Vector2 in places:
		for pid in _towns:
			var d: float = q.distance_to(_towns[pid].at)
			if d < _want(): _pins[pid] = true
			if d < 2500.0 and not (pid in _film): _film.append(pid)
	for pid in _film:
		if is_built(pid): TownLod.hold_full(_towns[pid].node, true)


func _want() -> float:
	return maxf(Settings.view("towns"), Settings.view("ships") + Merchants.ABSTRACT_MARGIN) + TOWN_PAST


## Build the towns wanted round these places, their ground and the ships at their quays, one thing a call; the share done.
func prime(places: Array, moored := true) -> float:
	if _prime_total < 0:
		_prime_todo = []
		for pid in _towns:
			var t: Dictionary = _towns[pid]
			if t.node == null and _near_any(t.at, places, _want()):
				_prime_todo.append(pid)
		_prime_total = _prime_todo.size()
	if not _prime_todo.is_empty():
		_load(_prime_todo.pop_back())
		return 0.7 * (1.0 - float(_prime_todo.size()) / maxf(1.0, _prime_total))
	for gr in _grounds:
		if gr.node == null and _near_any(gr.at, places, Settings.view("towns") + 400.0):
			_make_ground(gr)
			return 0.8
	for m in _moored:
		if moored and m.node == null and _near_any(m.pos, places, moored_range()):
			_make_moored(m)
			return 0.9
	_prime_total = -1
	return 1.0


## Everything the camera could see from here, at once (behind a black screen).
func settle(c: Vector2) -> void:
	while prime([c]) < 1.0:
		pass


## The hull types lying at quays near these places: [[distance, type], ...] (their towns must be standing).
func moored_types(places: Array) -> Array:
	var out: Array = []
	for m in _moored:
		var d := INF
		for q: Vector2 in places: d = minf(d, q.distance_to(m.pos))
		if d < moored_range(): out.append([d, m.type])
	return out


static func _near_any(at: Vector2, places: Array, r: float) -> bool:
	for q: Vector2 in places:
		if q.distance_to(at) < r: return true
	return false


func _make_ground(gr: Dictionary) -> void:
	var a: Array = gr.args
	gr.node = TownGround.build(a[0], a[1], a[2], a[3])
	add_child(gr.node)


func _make_moored(m: Dictionary) -> void:
	m.node = Harbours.moored(m.type, m.nation, m.pos, m.heading, false)
	add_child(m.node)


func _update_moored() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null: return
	var c := Vector2(cam.global_position.x, cam.global_position.z)
	var view := Settings.view("towns") + 400.0
	var made := 0
	for gr in _grounds:
		if gr.node == null and made < 2 and c.distance_to(gr.at) < view:
			_make_ground(gr)
			made += 1
	var built := 0
	var far := moored_range()
	for m in _moored:
		var d := c.distance_to(m.pos)
		if d < far and m.node == null and built < 1:
			if model_source.is_valid() and model_source.call(m.type) == null:
				continue                         # (still loading in the background: next time)
			_make_moored(m)
			built += 1
		elif m.node != null and d > far + 200.0 and not _pins.has(m.pid):
			(m.node as Node3D).queue_free()
			m.node = null


func _flat_ok(pos: Vector2, r: float, hmin := 1.4, hmax := 60.0) -> bool:
	var h := World.height_at(pos.x, pos.y)
	if h < hmin or h > hmax:
		return false
	var mx := h
	var mn := h
	for o: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var hh := World.height_at(pos.x + o.x, pos.y + o.y)
		mx = maxf(mx, hh)
		mn = minf(mn, hh)
	return mn > 0.6 and mx - mn < r * 0.55


func _build_port(p: Dictionary, full := true) -> void:
	var town := Vector2(p.town[0], p.town[1])
	var dock := Vector2(p.dock[0], p.dock[1])
	var out := (dock - town).normalized()
	var side := Vector2(-out.y, out.x)
	var face := atan2(out.x, out.y)          # rotation.y that turns a prop's front (+Z) toward the sea
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.id)
	var style: Dictionary = style_for(p)
	var big: bool = p.big
	var kind: String = p.get("kind", "capital" if big else "port")
	var village := kind == "village"
	_g = {"lanes": [], "squares": [], "mills": [], "front": [], "jetties": []}
	_as_was = p.id == "lisbon"
	_plinths = {"stone": [], "earth": []}
	_drawn = DrawnGround.new()
	_under_at = []
	var from_plan: bool = Props.record == null and SeaTown.has(p.id)       # (Stage 2.29: Lisbon is seen as it is walked)

	# shoreline point between town and dock
	var shore := town
	for k in 200:
		var q := town + out * k * 2.0
		if World.height_at(q.x, q.y) < 0.3:
			shore = q
			break

	# a wooden pier only where one belongs (Stage 1.29b: Valencia's long pier of 1483); elsewhere ships berth on
	# the open water just off the quay, and "pier_end" marks the quay front the berth is measured from
	var has_pier: bool = HARBOURS.get(p.id, {}).get("pier", false)
	var pier_end := shore
	if has_pier:
		var seg := 6.0
		var n_seg := clampi(int(ceil(shore.distance_to(dock) * 0.85 / seg)), 3 if village else 4, 12)
		n_seg += int(HARBOURS.get(p.id, {}).get("pier_extra", 0))
		var pier_len := n_seg * seg
		var pier_xf := []
		for k in n_seg:
			var c := shore + out * (k * seg + seg * 0.5 - 3.0)
			pier_xf.append(Transform3D(Basis().rotated(Vector3.UP, face), Vector3(c.x, 0.0, c.y)))
		_put(Props.multimesh("Pier", pier_xf))
		pier_end = shore + out * (pier_len - 3.0)
		World.add_obstacle(shore + out * (pier_len * 0.5 - 3.0), out, pier_len * 0.5 + 0.5, 3.2)
	else:
		var front := Harbours._to_contour(shore, -1.5)
		if front != Vector2.INF and front.distance_to(shore) < 40.0:
			pier_end = front
		p["no_pier"] = true

	# berth side: whichever side of the pier has more open water
	var open_l := 0
	var open_r := 0
	for k in range(1, 6):
		for s: float in [1.0, -1.0]:
			var q := pier_end - out * k * 6.0 + side * s * 10.0
			if not World.is_blocked(q.x, q.y):
				if s > 0: open_l += 1
				else: open_r += 1
	p["out"] = [out.x, out.y]
	p["pier_end"] = [pier_end.x, pier_end.y]
	p["berth_side"] = 1 if open_l >= open_r else -1

	# the quay (Stage 1.29): one continuous wall traced along the shore itself, stone or timber by the town
	var cargo_xf := []
	var kind0: String = p.get("kind", "capital" if p.big else "port")
	var hb: Dictionary = HARBOURS.get(p.id, {})
	var span: float = QUAY_SPAN.get(kind0, 40.0) if p.nation != "Portugal" or p.id == "lisbon" or kind0 == "capital" else (0.0 if kind0 == "village" else 30.0 + rng.randf() * 15.0)
	if p.nation in PACIFIC:
		span = 0.0              # (Stage 1.50: canoes are drawn up on the beach)
	var qspec: Array = hb.get("quay", [-span, span, 7.0, "stone"])
	var runs: Array = []
	if float(qspec[1]) > float(qspec[0]):
		if has_pier:
			# the quay stops either side of the pier, which runs out from the beach between them
			runs = Harbours.shore_runs(shore, side, float(qspec[0]), -6.0, 5.0) + Harbours.shore_runs(shore, side, 6.0, float(qspec[1]), 5.0)
		else:
			runs = Harbours.shore_runs(shore, side, float(qspec[0]), float(qspec[1]), 5.0)
	var wood: bool = String(qspec[3]) == "timber" or QuayWorks.timber(p)          # (Stage 2.65)
	var qstyle: Dictionary = Harbours.TIMBER if wood else Harbours.STONE
	if not _laid_before(p.id): runs = runs.map(func(r: Array) -> Array: return QuayBrush.even(r))
	var quay_pts: Array = []
	var flat: Array = []
	for run: Array in runs: flat.append_array(run)
	var dips := QuayWorks.dips(p, flat, hb)
	for run in runs:
		_put(Harbours.quay(run, float(qspec[2]), qstyle, wood, dips))
		for i in run.size():
			var q: Vector2 = run[i][0]
			var nr: Vector2 = run[i][1]
			quay_pts.append([q, nr, run[i][2]])
			if i % 3 == 1 and rng.randf() < 0.35:
				var cc := q - nr * rng.randf_range(2.5, float(qspec[2]) - 1.5)
				cargo_xf.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU), Vector3(cc.x, Harbours.TOP - QuayWorks.dip_at(dips, float(run[i][2]), (q - cc).dot(nr)), cc.y)))
	var piers := QuayWorks.piers(p, quay_pts, hb)
	for d: Dictionary in piers:
		_put(QuayWorks.build(d))
		cargo_xf = cargo_xf.filter(func(x: Transform3D) -> bool: return Vector2(x.origin.x, x.origin.z).distance_to(d.c) > 6.5)
	_g["piers"] = piers
	_g["dips"] = dips
	_g["wooden"] = wood and not quay_pts.is_empty()
	if has_pier:
		var pc := pier_end - out * 4.0 + side * 1.2
		cargo_xf.append(Transform3D(Basis().rotated(Vector3.UP, face + 0.3), Vector3(pc.x, 1.6, pc.y)))
	if not cargo_xf.is_empty() and not from_plan:
		_put(Props.multimesh("Cargo", cargo_xf))

	_water_front(p, runs, shore, pier_end if has_pier else shore, side)
	_g["shore"] = shore
	_g["out"] = out
	_g["side"] = side
	_g["quay"] = [quay_pts, float(qspec[2])]
	# what ground is already taken (rotated footprints in 16 m buckets); `place` claims a small round site
	_occ = Occ.new()
	_occ.kind = "open"
	_pier_a = shore - out * 4.0
	_pier_b = pier_end
	var place := func(pos: Vector2, rad: float) -> bool:
		return _claim(pos, Vector2(1, 0), Vector2(rad, rad) * 0.8)
	for qp in quay_pts:
		var nq: Vector2 = qp[1]
		_occ.add((qp[0] as Vector2) - nq * float(qspec[2]) * 0.5, Vector2(-nq.y, nq.x), Vector2(3.2, float(qspec[2]) * 0.5 + 1.0))
	if not _as_was:                                  # (Stage 2.29: an islet: one lane and a small square, or there is no room left for the houses)
		var wet := 0
		var mid := shore - out * 35.0
		for k in 8:
			if not _on_foot(shore - out * 8.0, mid + Vector2.from_angle(k * TAU / 8.0) * 75.0, 0.6): wet += 1
		if wet >= 7: _g["islet"] = true
	# the market square behind the quay is kept open (stalls go up on it later)
	var mkind: String = p.get("kind", "port")
	if not quay_pts.is_empty() or mkind != "village":
		var mr := 22.0 if mkind == "capital" else (13.0 if mkind != "village" else 9.0)
		var mc := shore - out * (float(qspec[2]) + mr + 2.0)
		if _g.has("islet"):
			mr = minf(mr, 6.5)
			mc = shore - out * (float(qspec[2]) + mr + 2.0)
		_g["market"] = [mc, mr]
		_occ.add(mc, Vector2(1, 0), Vector2(mr, mr) * 0.82)
	if p.id == "lisbon":
		var tc := shore - out * (float(qspec[2]) + 30.0) + side * 45.0      # the Terreiro by the palace
		_g["terreiro"] = [tc, 30.0]
		_occ.add(tc, Vector2(1, 0), Vector2(26.0, 26.0))
		_palace_site(tc, out, side, not from_plan)
	_occ.kind = "bldg"
	if not hb.is_empty():
		_harbour_works(p, hb, shore, out, side, pier_end, quay_pts, rng, place, style)
	if not full:
		# Stage 1.54: the harbour only (everything ships steer round is laid by now): its berth ring, no town
		var b0: Dictionary = World.find_berth(p, 18.0, 5.0)
		p["ring"] = [b0.pos.x, b0.pos.y]
		return

	if from_plan:
		_sails.append_array(SeaTown.raise(p.id, _holder, ground_material))
		_grounds.append({"at": shore, "args": [SeaTown.data(p.id).lanes, [], [shore, 0.0], World.latitude(shore.y) > 46.5], "node": null, "pid": _cur_pid})
		_berth_ring(p)
		return
	if p.nation == "Portugal" and p.id != "lisbon":
		_portuguese_town(p, shore, out, side, face, rng, place, style, pier_end)
	else:
		# warehouses behind the quay
		var wh_xf := []
		# (Stage 2.29: a people of the Pacific or the Americas has a storehouse only if it is of its own building, not one with a tiled roof)
		for s: float in ([] if p.nation in PACIFIC and not style.has("warehouse") else ([1.0] if village else [-1.0, 1.0])):
			var c := shore - out * 16.0 + side * s * 20.0
			var wn := String(style.get("warehouse", "Warehouse"))
			if _flat_ok(c, 9.0, 1.0, 20.0) and _level(wn, c, face, 1.0, 3.0) and _fits(wn, c, face, 1.0, 1.0):
				wh_xf.append(_stand(wn, c, face, 1.0, 0.3))
		if not wh_xf.is_empty():
			_put(Props.multimesh(String(style.get("warehouse", "Warehouse")), wh_xf, [], true))

		# church (or minaret) a little inland
		var landmark: String = style.get("landmark", "Minaret" if style.get("minaret", false) else "Church")
		for t in ((12 if _as_was else 40) if landmark != "" else 0):
			var c := shore - out * ((55.0 if not _g.has("islet") else 30.0) + (t % 12) * 8.0) + side * rng.randf_range(-20, 20) * (1.0 + t / 12)
			if _flat_ok(c, 12.0) and _level(landmark, c, face, 1.0, 2.6 if t < 24 else 3.6) and _fits(landmark, c, face, 1.0, 2.0):
				_put(Props.multimesh(landmark, [_stand(landmark, c, face, 1.0, 0.4)]))
				if not _g.has("islet"): _church_square(landmark, c, face, out, 10.0 if not big else 13.0)
				break

		# fort towers flanking the harbour (the town wall itself is drawn round the town once the houses are up)
		var tower_xf := []
		for s: float in ([] if village or p.nation in PACIFIC else [-1.0, 1.0]):      # villages have no fort (nor the Pacific's towns)
			for t in 10:
				var c := shore + side * s * (70.0 + t * 6.0) - out * 9.0
				if World.height_at(c.x, c.y) > 1.2 and (_as_was or _on_foot(shore - out * 9.0, c)) and _level("Tower", c, 0.0, 1.0, 3.4) and _fits("Tower", c, 0.0, 1.0, 1.0):
					tower_xf.append(_stand("Tower", c, 0.0, 1.0, 0.5))
					break
		if not tower_xf.is_empty():
			_put(Props.multimesh("Tower", tower_xf))

		# houses along lanes (Stage 1.29): a street along the waterfront that follows the shore, lanes winding
		# inland from it, and a ring street or two round the town, with houses fronting each, so no grid shows
		var radius: float = p.get("radius", RADIUS.get(kind, 120.0))
		var origin := shore - out * 26.0
		var houses := _lane_town(p, shore, out, side, radius, rng, place, style)
		if not village and not (p.id in UNWALLED) and not (p.nation in PACIFIC):
			_town_wall(shore, out, houses, rng)
		_yards(p, houses, rng)

		# windmills on high ground behind the town
		var mills := 0
		# Stage 1.36: no European windmills south of 30 N (Africa, Arabia, the Gulf, India)
		# (Stage 1.51: nor in East Asia, Ezo or the Pacific -- windmills were Europe's)
		for t in (40 if World.latitude(shore.y) > 30.0 and not STYLE_AFRICA.has(p.nation) else 0):
			if mills >= (3 if big else (1 if village else 2)):
				break
			var c := origin - out * rng.randf_range(radius * 0.8, radius * 1.6) + side * rng.randf_range(-radius, radius)
			if World.height_at(c.x, c.y) > 14.0 and _flat_ok(c, 5.0, 10.0, 120.0) and _level("Windmill", c, face, 1.0, 2.4) and place.call(c, 9.0):
				var xf := _stand("Windmill", c, face + rng.randf_range(-0.6, 0.6), 1.0, 0.4)
				_put(Props.multimesh("Windmill", [xf]))
				var sails := MeshInstance3D.new()
				sails.mesh = Props.mesh("Windmill_Sails")
				sails.transform = xf * Props.local_transform("Windmill_Sails")
				_put(sails)
				_sails.append(sails)
				_g.mills.append(c)
				mills += 1

	_build_ground(p, shore, out, side, village, rng, quay_pts, float(qspec[2]))
	_lay_plinths()
	_berth_ring(p)


## Stage 2.40: what a ship can come alongside of (World.port_alongside): p.quay, the runs of the quay's edge -- or, where there is none, as much of the strand as the boats use --
## and p.front, those and the pier.
const STRAND := {"capital": 60.0, "port": 45.0, "village": 35.0}
func _water_front(p: Dictionary, runs: Array, shore: Vector2, pier_end: Vector2, side: Vector2) -> void:
	var quay: Array = []
	if runs.is_empty():
		var r: float = STRAND.get(p.get("kind", "capital" if p.big else "port"), 40.0)
		runs = Harbours.shore_runs(shore, side, -r, r, 5.0)
	for run: Array in runs:
		var line := PackedVector2Array()
		for i in run.size(): if i % 2 == 0 or i == run.size() - 1: line.append(run[i][0])
		if line.size() >= 2: quay.append(line)
	p["quay"] = quay
	var front := quay.duplicate()
	if pier_end.distance_to(shore) > 1.0 or front.is_empty(): front.append(PackedVector2Array([shore, pier_end]))
	p["front"] = front


## Where the reach of the water front ends out on the water: a line of dashes to come within. [[place, along], ...]
static func dock_line(p: Dictionary) -> Array:
	var D := World.DOCK_REACH
	var out: Array = []
	var put := func(q: Vector2, along: Vector2) -> void:
		if World.height_at(q.x, q.y) > -0.8 or World.quay_distance(p, q) < D - 1.0: return
		for o: Array in out: if (o[0] as Vector2).distance_squared_to(q) < 42.0: return
		out.append([q, along])
	for run: PackedVector2Array in p.front:
		for i in run.size() - 1:
			var ab := run[i + 1] - run[i]
			if ab.length() < 0.1: continue
			var t := ab.normalized()
			var n := Vector2(-t.y, t.x)
			for s: float in [1.0, -1.0]:
				var k := 0.0
				while k < ab.length():
					put.call(run[i] + t * k + n * s * D, t)
					k += 9.0
		for a in 52:                                       # round the ends and the bends
			var u := Vector2.from_angle(a * TAU / 52.0)
			put.call(run[0] + u * D, Vector2(-u.y, u.x))
			put.call(run[run.size() - 1] + u * D, Vector2(-u.y, u.x))
		for i in range(1, run.size() - 1):
			var a0 := (run[i] - run[i - 1]).angle()
			var turn := wrapf((run[i + 1] - run[i]).angle() - a0, -PI, PI)
			if absf(turn) < 0.12: continue
			for j in range(1, int(absf(turn) / 0.12) + 1):
				var u := Vector2.from_angle(a0 + turn * j * 0.12 / absf(turn) - signf(turn) * PI / 2.0)
				put.call(run[i] + u * D, Vector2(-u.y, u.x))
	return out


func _berth_ring(p: Dictionary) -> void:
	# berth ring (where to press F)
	var berth: Dictionary = World.find_berth(p, 18.0, 5.0)
	p["ring"] = [berth.pos.x, berth.pos.y]
	var ring := MultiMeshInstance3D.new()          # (Stage 2.40: along the whole water front; it was a ring about the one berth)
	var dash := BoxMesh.new()
	dash.size = Vector3(1.6, 0.1, 5.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash
	var line := dock_line(p)
	mm.instance_count = line.size()
	for i in line.size():
		var q: Vector2 = line[i][0] - Vector2(berth.pos.x, berth.pos.y)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(line[i][1].x, line[i][1].y)), Vector3(q.x, 0.0, q.y)))
	ring.multimesh = mm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.88, 0.45, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rm
	ring.position = Vector3(berth.pos.x, 1.2, berth.pos.y)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(ring)
	rings.append(ring)


# ------------------------------------------------------------------ Portugal's smaller towns and villages
## Each Portuguese town besides Lisbon has its own size and character: houses strung along lanes that follow
## the ground (climbing the hill at Porto and Funchal, along the beach at Nazaré), its own landmarks (a castle
## keep on the height at Tavira and Sines, town walls at Lagos and Asilah, a sea wall across the isthmus at
## Ceuta, a chapel on Nazaré's headland), and local trades (salt pans, boats hauled up the beach, sugar terraces).
const PT_LAYOUTS := {
	"porto": {"houses": 34, "lanes": 3, "uphill": true, "spread": 95.0, "kinds": ["House_Tall", "House_Tall", "House_C", "House_A", "House_D", "Cottage_B"],
		"top": "Church", "warehouses": 2, "walls": "arc", "towers": 3, "mills": 1, "drop": 3.6},
	"lagos": {"houses": 30, "lanes": 4, "spread": 72.0, "kinds": ["House_A", "House_B", "House_C", "Cottage_A", "House_Flat_A"],
		"church": true, "warehouses": 1, "walls": "ring", "towers": 5, "harbour_fort": true, "mills": 2},
	"tavira": {"houses": 22, "lanes": 3, "spread": 64.0, "kinds": ["House_B", "Cottage_A", "Cottage_B", "House_A", "House_Flat_A"],
		"top": "Castle_Keep", "church": true, "saltpans": 6, "mills": 1},
	"ceuta": {"houses": 15, "lanes": 2, "spread": 52.0, "kinds": ["House_A", "House_Flat_A", "House_Flat_B", "House_B"],
		"church": true, "walls": "across", "towers": 3, "top": "Castle_Keep", "warehouses": 1},
	"asilah": {"houses": 11, "lanes": 2, "spread": 40.0, "kinds": ["House_Flat_A", "House_Flat_B", "Cottage_A"],
		"walls": "square", "towers": 4, "church": true, "keep": true},
	"funchal": {"houses": 24, "lanes": 3, "uphill": true, "spread": 78.0, "kinds": ["House_A", "House_C", "House_B", "Cottage_A", "Cottage_B"],
		"church": true, "terraces": 14, "harbour_fort": true, "palms": 7, "drop": 3.4},
	"nazare": {"houses": 9, "lanes": 0, "strip": true, "spread": 48.0, "kinds": ["Cottage_A", "Cottage_B", "Cottage_A", "House_B"],
		"headland_chapel": true, "boats": 7, "mills": 1},
	"sines": {"houses": 10, "lanes": 2, "spread": 40.0, "kinds": ["Cottage_A", "Cottage_B", "House_B"],
		"top": "Castle_Keep", "boats": 3, "chapel": true},
}


## Ground at a site: its lowest corner height, or -INF if it is too steep or not dry land.
func _site(pos: Vector2, r: float, max_drop := 2.4, hmin := 1.1, hmax := 90.0) -> float:
	var mn := INF
	var mx := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		var h := World.height_at(pos.x + o.x, pos.y + o.y)
		mn = minf(mn, h)
		mx = maxf(mx, h)
	if mn < hmin or mx > hmax or mx - mn > max_drop:
		return -INF
	return mn


func _xf(pos: Vector2, y: float, rot: float, sc := 1.0) -> Transform3D:
	return Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(sc, sc, sc)), Vector3(pos.x, y, pos.y))


func _portuguese_town(p: Dictionary, shore: Vector2, out: Vector2, side: Vector2, face: float, rng: RandomNumberGenerator,
		place: Callable, style: Dictionary, pier_end: Vector2) -> void:
	var L: Dictionary = PT_LAYOUTS.get(p.id, {"houses": 14, "lanes": 2, "spread": 50.0, "kinds": ["Cottage_A", "House_B", "House_A"], "church": true})
	var spread: float = L.spread
	var inland := -out
	var origin := shore - out * 14.0
	var groups := {}        # prop name -> [transforms]
	var tints := {}
	var add := func(name: String, xf: Transform3D, tint := Color(1, 1, 1)) -> void:
		if not groups.has(name):
			groups[name] = []
			tints[name] = []
		groups[name].append(xf)
		tints[name].append(tint.srgb_to_linear())
	# lanes that wander inland, picking their way along (or up) the ground
	var lanes: Array = []
	if L.get("strip", false):
		var pts: Array = []
		var t := -spread
		while t <= spread:
			var q := shore + side * t - out * 11.0
			for k in 6:
				if World.height_at(q.x, q.y) >= 1.3: break
				q -= out * 3.0
			pts.append(q)
			t += 7.0
		lanes.append(pts)
	for k in int(L.lanes):
		var start := shore - out * rng.randf_range(9.0, 16.0) + side * rng.randf_range(-spread * 0.45, spread * 0.45)
		var dir := inland.rotated(rng.randf_range(-0.7, 0.7))
		var pts: Array = [start]
		for step in 16:
			var prev: Vector2 = pts[-1]
			var hp := World.height_at(prev.x, prev.y)
			var best := Vector2.INF
			var best_score := -INF
			for turn: float in [-0.5, 0.0, 0.5]:
				var d2 := dir.rotated(turn + rng.randf_range(-0.12, 0.12))
				var q := prev + d2 * 9.0
				var h := World.height_at(q.x, q.y)
				if h < 1.0 or h > 85.0 or q.distance_to(origin) > spread * 1.25:
					continue
				var score := (h - hp) if L.get("uphill", false) else -absf(h - hp) * 2.0
				score += rng.randf() * 1.5 - absf(turn) * 0.8
				if score > best_score:
					best_score = score
					best = q
			if best == Vector2.INF:
				break
			dir = (best - prev).normalized()
			pts.append(best)
		lanes.append(pts)
	for pts in lanes:
		if (pts as Array).size() > 1:
			_g.lanes.append([pts, 3.6 if L.get("strip", false) else 3.4, "lane"])
			for i in (pts as Array).size() - 1:
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[i + 1]
				if a.distance_to(b) > 0.1:
					_occ.kind = "lane"
				_occ.add((a + b) * 0.5, b - a, Vector2(a.distance_to(b) * 0.5 + 0.5, 1.8))
				_occ.kind = "bldg"
	# provisional centre of the town: the middle of its lanes (landmarks are sited first, houses fill in after)
	var centre := origin
	var lane_n := 0
	var lane_sum := Vector2.ZERO
	for pts in lanes:
		for q in pts:
			lane_sum += q
			lane_n += 1
	if lane_n > 0:
		centre = lane_sum / lane_n
	var town_r := spread * 0.6
	var drop: float = L.get("drop", 2.4)
	# landmarks
	var site_near := func(c0: Vector2, r_search: float, r_site: float, highest: bool, what := "", turn := 0.0) -> Vector2:
		var best := Vector2.INF
		var best_h := -INF
		for k in 70:
			var c := c0 + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r_search
			if (c - shore).dot(inland) < 12.0: continue
			var y := _site(c, r_site, maxf(3.2, drop * 1.8))
			if y == -INF or (what != "" and not _level(what, c, turn, 1.0, 4.0 if L.get("uphill", false) else 3.2)): continue
			var sc := y if highest else -c.distance_to(c0)
			if sc > best_h:
				best_h = sc
				best = c
		return best
	if L.has("top"):
		var rt := face + rng.randf_range(-0.3, 0.3)
		var c := site_near.call(centre - out * spread * 0.3, spread * 0.9, 7.0, true, String(L.top), rt) as Vector2
		if c != Vector2.INF and _fits(String(L.top), c, rt, 1.0, 1.0):
			add.call(L.top, _stand(L.top, c, rt, 1.0, 0.6))
	if L.get("church", false):
		var rc := face + rng.randf_range(-0.4, 0.4)
		var c := site_near.call(centre, spread * 0.5, 9.0, false, "Church", rc) as Vector2
		if c != Vector2.INF and _fits("Church", c, rc, 1.0, 1.5):
			add.call("Church", _stand("Church", c, rc, 1.0, 0.5))
			_church_square("Church", c, rc, out, 9.0)
	if L.get("chapel", false):
		var c := site_near.call(centre - out * 20.0, spread * 0.7, 4.0, false) as Vector2
		var rch := face + rng.randf_range(-0.6, 0.6)
		if c != Vector2.INF and _fits("Chapel", c, rch, 1.0, 1.0):
			add.call("Chapel", _stand("Chapel", c, rch, 1.0, 0.3))
	if L.get("headland_chapel", false):
		# the highest ground close to the sea on either side: Nazaré's chapel on its cliff
		var best := Vector2.INF
		var best_h := -INF
		for k in 120:
			var c := shore + side * rng.randf_range(-spread * 3.0, spread * 3.0) - out * rng.randf_range(5.0, 45.0)
			var y := _site(c, 4.0, 3.0, 3.0)
			if y > best_h:
				best_h = y
				best = c
		if best != Vector2.INF and _fits("Chapel", best, face + PI, 1.0, 1.0):
			add.call("Chapel", _stand("Chapel", best, face + PI, 1.0, 0.3))
	if L.get("keep", false):
		var c := site_near.call(centre, town_r, 6.0, false, "Castle_Keep", face) as Vector2
		if c != Vector2.INF and _fits("Castle_Keep", c, face, 1.0, 1.0):
			add.call("Castle_Keep", _stand("Castle_Keep", c, face, 1.0, 0.6))
	# houses along the lanes, fronts turned to the lane, set into the slope
	var kinds: Array = L.kinds
	var target: int = L.houses
	var placed: Array = []
	var pt_houses: Array = []
	var guard := 0
	while placed.size() < target and guard < 14:
		guard += 1
		for pts in lanes:
			for i in pts.size():
				if placed.size() >= target: break
				var q: Vector2 = pts[i]
				var d: Vector2 = ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - (pts[maxi(i - 1, 0)] as Vector2)).normalized()
				if d == Vector2.ZERO: d = inland
				var perp := Vector2(-d.y, d.x)
				for sgn: float in [1.0, -1.0]:
					if rng.randf() < 0.35 or (perp * sgn).dot(out) > 0.5: continue     # never on the seaward side of a beach lane
					var name: String = kinds[rng.randi() % kinds.size()]
					var sc := rng.randf_range(0.92, 1.06)
					var fp := Props.footprint(name)
					var c := q + perp * sgn * (2.2 + (fp.position.y + fp.size.y) * sc) + d * rng.randf_range(-2.0, 2.0)
					var y := _site(c, 4.2, drop)
					var to_lane := q - c
					var rot := atan2(to_lane.x, to_lane.y) + rng.randf_range(-0.06, 0.06)
					if y == -INF or not _level(name, c, rot, sc, drop) or not _fits(name, c, rot, sc, GAP): continue
					add.call(name, _stand(name, c, rot, sc), style.tints[rng.randi() % style.tints.size()])
					placed.append(c)
					pt_houses.append([c, rot, name, sc])
	# fill in: where the lanes ran out of good ground, houses gather in small clusters around the ones placed
	var tries := 0
	while placed.size() < target and tries < 600:
		tries += 1
		var c: Vector2
		if L.get("strip", false):
			c = shore - out * rng.randf_range(8.0, 34.0) + side * rng.randf_range(-spread, spread)
		elif not placed.is_empty() and rng.randf() < 0.7:
			c = (placed[rng.randi() % placed.size()] as Vector2) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(10.0, 15.0)
		else:
			c = centre + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * spread * 0.7
		if (c - shore).dot(inland) < 7.0 or c.distance_to(centre) > spread * 1.1: continue
		var y := _site(c, 4.2, drop)
		var look := (centre - c) if not L.get("strip", false) else out
		var rot := atan2(look.x, look.y) + (PI if rng.randf() < 0.2 else 0.0) + rng.randf_range(-0.25, 0.25)
		var name: String = kinds[rng.randi() % kinds.size()]
		var sc := rng.randf_range(0.92, 1.06)
		if y == -INF or not _level(name, c, rot, sc, drop) or not _fits(name, c, rot, sc, GAP): continue
		add.call(name, _stand(name, c, rot, sc), style.tints[rng.randi() % style.tints.size()])
		placed.append(c)
		pt_houses.append([c, rot, name, sc])
	if not placed.is_empty():
		centre = Vector2.ZERO
		for c in placed: centre += c
		centre /= placed.size()
	town_r = 12.0
	for c in placed: town_r = maxf(town_r, (c as Vector2).distance_to(centre) + 9.0)
	town_r = minf(town_r, spread * 0.95)
	# walls: a ring, a square enclosure, an arc on the landward side, or a line across the isthmus
	var walls: String = L.get("walls", "")
	var tower_name := "Tower_Square" if walls == "square" else "Tower"
	var wall_pts: Array = []        # [pos, tangent]
	if walls == "ring" or walls == "arc":
		var R := town_r + 6.0
		var n := int(TAU * R / 12.0)
		for k in n:
			var a := float(k) / n * TAU
			var dvec := Vector2(cos(a), sin(a))
			if walls == "arc" and dvec.dot(inland) < 0.1: continue
			wall_pts.append([centre + dvec * R, Vector2(-dvec.y, dvec.x)])
	elif walls == "square":
		var R := town_r + 4.0
		for e in 4:
			var nrm: Vector2 = [inland, -inland, side, -side][e]
			var tan := Vector2(-nrm.y, nrm.x)
			var k := -R + 6.0
			while k <= R - 6.0:
				wall_pts.append([centre + nrm * R + tan * k, tan])
				k += 12.0
	elif walls == "across":
		var base := centre - out * (town_r + 6.0)
		var k := -town_r - 18.0
		while k <= town_r + 18.0:
			wall_pts.append([base + side * k, side])
			k += 12.0
	var tower_every := maxi(2, int(wall_pts.size() / maxf(1.0, float(L.get("towers", 3)))))
	var ok: Array = []
	for i in wall_pts.size():
		var c: Vector2 = wall_pts[i][0]
		var h := World.height_at(c.x, c.y)
		ok.append(h >= 1.0 and _dist_to_segment(c, shore - out * 6.0, pier_end) >= 14.0)
	for i in wall_pts.size():
		if not ok[i]: continue
		var c: Vector2 = wall_pts[i][0]
		var tan: Vector2 = wall_pts[i][1]
		var h := World.height_at(c.x, c.y)
		var tower_here: bool = (i + 1) % tower_every == 0
		if not tower_here and (i == 0 or not ok[i - 1]) and (i == wall_pts.size() - 1 or not ok[i + 1]):
			continue                     # a lone stretch of wall: leave it out
		var rot := 0.0 if tower_here else atan2(-tan.y, tan.x)
		var nm := tower_name if tower_here else "Wall"
		if not _level(nm, c, rot, 1.0, WALL_DROP) or not _fits_wall(nm, c, rot):
			ok[i] = false
			continue
		if tower_here:
			add.call(tower_name, _stand(tower_name, c, rot, 1.0, 0.6))
		else:
			add.call("Wall", _stand("Wall", c, rot, 1.0, 1.2))
	# harbour fort, warehouses, windmills
	if L.get("harbour_fort", false):
		for sgn: float in [1.0, -1.0]:
			var c := shore + side * sgn * (spread * 0.8) - out * 4.0
			var tn := "Tower_Square" if p.id == "funchal" else "Tower"
			if World.height_at(c.x, c.y) > 1.0 and _level(tn, c, face, 1.0, 3.4) and _fits(tn, c, face, 1.0, 0.8):
				add.call(tn, _stand(tn, c, face, 1.0, 0.5))
				break
	for k in int(L.get("warehouses", 0)):
		var c := shore - out * 15.0 + side * (k * 2 - 1) * rng.randf_range(18.0, 26.0)
		var y := _site(c, 8.0, 2.5, 1.0, 20.0)
		if y != -INF and _level("Warehouse", c, face, 1.0, 3.0) and _fits("Warehouse", c, face, 1.0, 1.0):
			add.call("Warehouse", _stand("Warehouse", c, face, 1.0, 0.3))
	# windmills on the highest open ground behind the town (low rises will do on flat coasts)
	var mill_sites: Array = []
	for t in 160:
		var c := centre - out * rng.randf_range(spread * 0.5, spread * 2.0) + side * rng.randf_range(-spread * 1.3, spread * 1.3)
		var h := World.height_at(c.x, c.y)
		if h > 3.0 and _flat_ok(c, 5.0, 2.5, 140.0):
			mill_sites.append([h + rng.randf() * 2.0, c])
	mill_sites.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var mills := 0
	for ms in mill_sites:
		if mills >= int(L.get("mills", 0)): break
		var c: Vector2 = ms[1]
		if not _level("Windmill", c, face, 1.0, 2.4) or not place.call(c, 14.0): continue
		var xf := _stand("Windmill", c, face + rng.randf_range(-0.6, 0.6), 1.0, 0.4)
		_put(Props.multimesh("Windmill", [xf]))
		var sails := MeshInstance3D.new()
		sails.mesh = Props.mesh("Windmill_Sails")
		sails.transform = xf * Props.local_transform("Windmill_Sails")
		_put(sails)
		_sails.append(sails)
		_g.mills.append(c)
		mills += 1
	# local trades: salt pans on the flats, boats hauled up the beach, terraced fields on the slopes, palms
	var pans := 0
	for t in 80:
		if pans >= int(L.get("saltpans", 0)): break
		var sgn := -1.0 if t % 2 else 1.0
		var c := shore + side * sgn * rng.randf_range(spread + 15.0, spread + 110.0) - out * rng.randf_range(4.0, 40.0)
		var y := _site(c, 8.0, 1.2, 0.5, 4.0)
		var rp := face + rng.randf_range(-0.05, 0.05)
		if y != -INF and _fits("SaltPan", c, rp, 1.0, 0.5):
			add.call("SaltPan", _xf(c, y + 0.05, rp))
			pans += 1
	var boats := 0
	for t in 120:
		if boats >= int(L.get("boats", 0)): break
		var c := shore + side * rng.randf_range(-spread * 1.3, spread * 1.3) - out * rng.randf_range(1.0, 9.0)
		var h := World.height_at(c.x, c.y)
		if h < 0.35 or h > 2.2 or _dist_to_segment(c, shore - out * 6.0, pier_end) < 8.0: continue
		if place.call(c, 3.0):
			add.call("Boat_Beach", _xf(c, h - 0.15, face + rng.randf_range(-0.25, 0.25)), Color(1, 1, 1))
			boats += 1
	# terraced fields stepping up the slopes around the town, each turned to face downhill
	var fields := 0
	if int(L.get("terraces", 0)) > 0:
		# every suitable spot on a 6 m grid round the town, then a random pick of them
		var spots: Array = []
		var gx := -150.0
		while gx <= 150.0:
			var gz := -150.0
			while gz <= 150.0:
				var c := centre + Vector2(gx, gz) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
				gz += 6.0
				if (c - shore).dot(inland) < 10.0: continue
				var h := World.height_at(c.x, c.y)
				if h < 3.0 or h > 95.0: continue
				var g := Vector2(World.height_at(c.x + 2, c.y) - World.height_at(c.x - 2, c.y), World.height_at(c.x, c.y + 2) - World.height_at(c.x, c.y - 2)) / 4.0
				if g.length() < 0.08 or g.length() > 1.6: continue
				if _site(c, 6.0, 13.0, 2.0, 98.0) == -INF: continue
				spots.append([c, h, g])
			gx += 6.0
		for i in range(spots.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var tmp = spots[i]
			spots[i] = spots[j]
			spots[j] = tmp
		for sp in spots:
			if fields >= int(L.terraces): break
			var c: Vector2 = sp[0]
			var down := -(sp[2] as Vector2).normalized()
			if _fits("Terrace", c, atan2(down.x, down.y), 1.0, 0.3):
				add.call("Terrace", _xf(c, float(sp[1]) - 1.0, atan2(down.x, down.y)))
				fields += 1
	var palms := 0
	for t in 60:
		if palms >= int(L.get("palms", 0)): break
		var c := shore - out * rng.randf_range(6.0, 30.0) + side * rng.randf_range(-spread, spread)
		if World.height_at(c.x, c.y) > 1.0 and place.call(c, 2.5):
			add.call("Tree_Palm", _xf(c, World.height_at(c.x, c.y) - 0.2, rng.randf() * TAU, rng.randf_range(0.8, 1.15)))
			palms += 1
	if OS.get_cmdline_user_args().has("--townlog"):
		var counts := {}
		for name in groups: counts[name] = (groups[name] as Array).size()
		print("TOWN %s mills=%d %s" % [p.id, mills, counts])
	for name in groups:
		var house_like := String(name).begins_with("House") or String(name).begins_with("Cottage")
		_put(Props.multimesh(name, groups[name], tints[name] if house_like else []))
	_yards(p, pt_houses, rng)


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ------------------------------------------------------------------ streets (Stage 1.29)
## A town laid out along lanes rather than on a grid: a waterfront street that follows the shore, lanes winding
## inland from it (bending with the ground), and ring streets round the town. Houses front the lanes, so they
## turn with them; they thin out toward the edge of town.
func _lane_town(p: Dictionary, shore: Vector2, out: Vector2, side: Vector2, radius: float, rng: RandomNumberGenerator,
		place: Callable, style: Dictionary) -> Array:
	var inland := -out
	var centre := shore - out * radius * 0.35
	var lanes: Array = []
	# the waterfront street: the contour some way inland of the shoreline
	var front: Array = []
	for run in Harbours.shore_runs(shore, side, -radius, radius, 9.0, 20.0 if _as_was else 25.0):
		var pts: Array = []
		for e in run: pts.append(e[0])
		for part in _round_buildings(pts, 3.2):
			lanes.append(part)
			front.append_array(part)
	if front.is_empty():
		for t in range(-int(radius / 9.0), int(radius / 9.0) + 1):
			front.append(shore + side * t * 9.0 - out * 20.0)
		lanes.append_array(_round_buildings(front, 3.2))
	if _g.has("islet"): lanes.clear()                  # (an islet hasn't the room for a street along the water as well)
	_g.front = lanes.duplicate()
	# lanes winding inland from the waterfront, some branching off to the side
	var n_lanes := 3 + int(radius / 30.0) if not _g.has("islet") else 1
	var trunks: Array = []
	for k in n_lanes:
		var start: Vector2 = front[clampi(int((float(k) + rng.randf_range(0.2, 0.8)) / n_lanes * front.size()), 0, front.size() - 1)]
		var dir := inland.rotated(rng.randf_range(-0.3, 0.3) + (start - centre).dot(side) / radius * 0.45)
		var pts := _walk(start, dir, shore, radius * rng.randf_range(0.75, 1.1), rng)
		if pts.size() > 2:
			lanes.append(pts)
			trunks.append(pts)
			_g.lanes.append([pts, 4.4, "main"])
	for pts0 in trunks:
		for b in (rng.randi_range(1, 2) if not _g.has("islet") else 0):
			var at_i := rng.randi_range(1, maxi(1, (pts0 as Array).size() - 2))
			var q0: Vector2 = pts0[at_i]
			var d0: Vector2 = ((pts0[mini(at_i + 1, pts0.size() - 1)] as Vector2) - (pts0[at_i - 1] as Vector2)).normalized()
			var sgn := 1.0 if rng.randf() < 0.5 else -1.0
			var br := _walk(q0, d0.rotated(sgn * rng.randf_range(0.9, 1.5)), shore, radius, rng, rng.randi_range(4, 9))
			if br.size() > 2:
				lanes.append(br)
				_g.lanes.append([br, 3.2, "lane"])
	# the lanes themselves are kept clear, so no house stands in a street
	_occ.kind = "lane"
	for pts in lanes:
		for i in (pts as Array).size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			if a.distance_to(b) > 0.1:
				_occ.add((a + b) * 0.5, b - a, Vector2(a.distance_to(b) * 0.5 + 0.5, 2.0))
	_occ.kind = "bldg"
	# houses along both sides of every lane, fronts to the lane, each on its own footprint
	var groups := {}
	var tints := {}
	var placed: Array = []          # [centre, rotation, name, scale]
	# each side of each lane is measured off house by house: a frontage, then a gap (an alley, a yard, an empty lot)
	for li in lanes.size():
		var pts: Array = lanes[li]
		var total := 0.0
		for i in pts.size() - 1: total += (pts[i] as Vector2).distance_to(pts[i + 1])
		for sgn: float in [1.0, -1.0]:
			var sdist := rng.randf_range(0.0, 4.0)
			while sdist < total:
				var name: String = style.houses[rng.randi() % style.houses.size()]
				var sc := rng.randf_range(0.92, 1.06)
				var fp := Props.footprint(name)
				var width := fp.size.x * sc
				var at := _along(pts, sdist + width * 0.5)
				var q: Vector2 = at[0]
				var d: Vector2 = at[1]
				var perp := Vector2(-d.y, d.x)
				var dd := q.distance_to(shore) / radius
				if rng.randf() < 0.06 + dd * dd * 0.55 or ((perp * sgn).dot(out) > 0.6 and li < _g.front.size()):
					sdist += width + rng.randf_range(2.0, 6.0)     # an empty lot (and never on the water side of the front street)
					continue
				var c := q + perp * sgn * (3.3 + (fp.position.y + fp.size.y) * sc)
				var to_lane := q - c
				var rot := atan2(to_lane.x, to_lane.y) + rng.randf_range(-0.04, 0.04)
				_dbg["cand"] = _dbg.get("cand", 0) + 1
				if not _buildable(c, 5.0) or not _level(name, c, rot, sc, _steepest(name)):
					_dbg["flat"] = _dbg.get("flat", 0) + 1
					sdist += 4.0
					continue
				if not _fits(name, c, rot, sc, 0.3 if _as_was else GAP):
					_dbg["fit"] = _dbg.get("fit", 0) + 1
					_dbg["hit_" + _occ.last_kind] = _dbg.get("hit_" + _occ.last_kind, 0) + 1
					sdist += 3.0
					continue
				_add_house(groups, tints, style, rng, c, rot, name, sc)
				placed.append([c, rot, name, sc])
				sdist += width + (rng.randf_range(0.7, 1.5) + (0.0 if _as_was else 0.5) if rng.randf() < 0.7 else rng.randf_range(3.0, 6.0))
	# a few more in the backs, turned like their neighbours
	var extra := int(placed.size() * 0.3)
	for t in extra * 6:
		if extra <= 0 or placed.is_empty(): break
		var nb: Array = placed[rng.randi() % placed.size()]
		var c := (nb[0] as Vector2) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(13.0, 18.0)
		if c.distance_to(shore) > radius or (c - shore).dot(inland) < 24.0: continue
		if not _as_was and not _on_foot(nb[0], c): continue
		var name: String = style.houses[rng.randi() % style.houses.size()]
		var sc := rng.randf_range(0.92, 1.06)
		var rot := float(nb[1]) + (PI * 0.5 if rng.randf() < 0.3 else 0.0) + rng.randf_range(-0.08, 0.08)
		if not _buildable(c, 5.0) or not _level(name, c, rot, sc, _steepest(name)) or not _fits(name, c, rot, sc, GAP): continue
		_add_house(groups, tints, style, rng, c, rot, name, sc)
		placed.append([c, rot, name, sc])
		extra -= 1
	if not _as_was: _fill_out(p, shore, inland, radius, rng, style, groups, tints, placed, lanes)
	if _g.has("palace"): _clear_palace(groups, tints, placed)
	for name in groups:
		_put(Props.multimesh(name, groups[name], tints[name]))
	if not _as_was: _road_out(lanes, shore, radius, rng)
	if OS.get_cmdline_user_args().has("--townlog"): print("LANES %s lanes=%d houses=%d %s" % [p.id, lanes.size(), placed.size(), _dbg])
	_dbg = {}
	return placed


## The point and direction `dist` metres along a polyline.
static func _along(pts: Array, dist: float) -> Array:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		if dist <= L or i == pts.size() - 2:
			var dir := (b - a).normalized() if L > 0.001 else Vector2(1, 0)
			return [a + dir * clampf(dist, 0.0, L), dir]
		dist -= L
	return [pts[-1], Vector2(1, 0)]


## Ground a house can stand on: fairly level dry land (houses on hillsides are set into the slope, a little steeper
## than _flat_ok allows; Palma and Las Palmas climb their hills).
func _buildable(c: Vector2, r: float) -> bool:
	return _flat_ok(c, r) or _site(c, r * 0.8, 6.0, 1.1, 140.0) != -INF


## A lane wandering from `start`, bending with the ground, up to `reach` from the shore (or `steps` steps).
func _walk(start: Vector2, dir: Vector2, shore: Vector2, reach: float, rng: RandomNumberGenerator, steps := 30) -> Array:
	var pts: Array = [start]
	for step in steps:
		var prev: Vector2 = pts[-1]
		var best := Vector2.INF
		var best_s := -INF
		for turn: float in [-0.32, 0.0, 0.32]:
			var d2 := dir.rotated(turn + rng.randf_range(-0.12, 0.12))
			var q := prev + d2 * 10.0
			var h := World.height_at(q.x, q.y)
			if h < 1.2 or h > 70.0: continue
			if not _as_was and (_in_building(q, 2.4) or _in_building((q + prev) * 0.5, 2.4)): continue       # (a lane doesn't run through a church)
			var sc := -absf(h - World.height_at(prev.x, prev.y)) * 0.6 - absf(turn) * 0.4 + rng.randf()
			if sc > best_s:
				best_s = sc
				best = q
		if best == Vector2.INF and not _as_was:                    # round what stands in the way
			for turn: float in [-0.7, 0.7, -1.1, 1.1]:
				var q := prev + dir.rotated(turn) * 10.0
				var h := World.height_at(q.x, q.y)
				if h > 1.2 and h < 70.0 and not _in_building(q, 2.4) and not _in_building((q + prev) * 0.5, 2.4):
					best = q
					break
		if best == Vector2.INF or best.distance_to(shore) > reach: break
		dir = (best - prev).normalized()
		pts.append(best)
	return pts


## The stretches of a line that keep clear of the buildings standing already.
func _round_buildings(pts: Array, half: float, what := "bldg") -> Array:
	if _as_was: return [pts]
	var out: Array = []
	var run: Array = []
	for i in pts.size():
		var q: Vector2 = pts[i]
		var bad := _in_building(q, half, what) or (not run.is_empty() and _in_building((q + (run[-1] as Vector2)) * 0.5, half, what))
		if bad:
			if run.size() > 1: out.append(run)
			run = [] if _in_building(q, half, what) else [q]
		else: run.append(q)
	if run.size() > 1: out.append(run)
	return out


func _in_building(q: Vector2, half: float, what := "bldg") -> bool:
	return _occ.hits(q, Vector2(1, 0), Vector2(half, half), "bldg") or (what == "solid" and _occ.hits(q, Vector2(1, 0), Vector2(half, half), "wall"))


# ---- Stage 2.29: the country round a town makes room for it
var land: Node3D                 # the sea's terrain (main.gd): it is lowered under a town with ground of its own, and no tree stands in a town


## May one of the country's trees stand here? Not in a house, a lane or a square of any town that is up.
func tree_ok(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	for pid: String in _taken:
		var t: Array = _taken[pid]
		if q.distance_squared_to(t[0]) > t[1]: continue
		if t[2] == null:
			if SeaTown.inside(pid, q): return false
		elif (t[2] as Occ).hits(q, Vector2(1, 0), Vector2(2.6, 2.6)): return false
	return true


var _taken := {}                 # town -> [middle, reach squared, what stands where (null: SeaTown knows)]


func _make_room(pid: String) -> void:
	var own := SeaTown.has(pid)
	var at: Vector2 = _g.shore
	_taken[pid] = [at, 420.0 * 420.0, null if own else _occ]
	if land == null: return
	if own: land.set_pit(pid, SeaTown.pit(pid))
	else: land.replant(Rect2(at, Vector2.ZERO).grow(300.0))


func _give_back(pid: String) -> void:
	_taken.erase(pid)
	if land != null and SeaTown.has(pid): land.set_pit(pid, [])


func _add_house(groups: Dictionary, tints: Dictionary, style: Dictionary, rng: RandomNumberGenerator, c: Vector2, rot: float, name: String, sc: float) -> void:
	if not groups.has(name):
		groups[name] = []
		tints[name] = []
	var x := _stand(name, c, rot, sc, 0.35)
	groups[name].append(Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(sc, rng.randf_range(0.95, 1.08), sc)), x.origin))
	tints[name].append((style.tints[rng.randi() % style.tints.size()] as Color).srgb_to_linear())


# ------------------------------------------------------------------ the capitals' harbours (Stage 1.29)
## Stage 2.52: the towns of Iberia had their streets laid to the quay as it was traced: theirs stays where it is.
func _laid_before(pid: String) -> bool:
	return TownLayout.has(pid) and String(TownLayout._all[pid].get("plan", "iberia")) == "iberia"


func _harbour_works(p: Dictionary, hb: Dictionary, shore: Vector2, out: Vector2, side: Vector2, pier_end: Vector2,
		quay_pts: Array, rng: RandomNumberGenerator, place: Callable, style: Dictionary) -> void:
	# a point on the shoreline (and its seaward normal) t metres along from the pier
	var trace: Array = []
	var at := func(t: float) -> Array:
		var best: Array = []
		var bd := INF
		for qp in quay_pts:
			var d := absf(float(qp[2]) - t)
			if d < bd:
				bd = d
				best = qp
		if bd < 8.0:
			return best
		# beyond the quay: the shore traced out once, far enough for every feature
		if trace.is_empty():
			for run in Harbours.shore_runs(shore, side, -200.0, 200.0, 5.0):
				trace.append_array(run)
		for e in trace:
			if absf(float(e[2]) - t) < 4.0: return e
		return []                     # no shore there (the coast turns away): the feature is left out
	var clear_of_pier := func(c: Vector2, r: float) -> bool:
		return _dist_to_segment(c, shore - out * 6.0, pier_end) > r
	if OS.get_cmdline_user_args().has("--townlog"):
		print("HARBOUR %s quay_pts=%d jetties=%d moored=%d" % [p.id, quay_pts.size(), hb.get("jetties", []).size(), hb.get("moored", []).size()])
	# is the quay built at t? (a jetty then starts at its front edge, level with the edge stones)
	var quay_at := func(t: float) -> bool:
		for qp in quay_pts:
			if absf(float(qp[2]) - t) < 4.0: return true
		return false
	for j in hb.get("jetties", []):
		var e: Array = at.call(float(j[0]))
		if e.is_empty(): continue
		var st: Dictionary = Harbours.TIMBER if String(j[3]) == "timber" else Harbours.STONE
		var nr: Vector2 = e[1]
		var on_quay: bool = quay_at.call(float(j[0]))
		var start: Vector2 = (e[0] as Vector2) + nr * 1.0 if on_quay else (e[0] as Vector2) - nr * 2.5
		var length := float(j[1]) + (0.0 if on_quay else 3.5)
		var res: Array = Harbours.jetty(start, nr, length, float(j[2]), st, float(j[4]) * signf(float(j[0])) * -1.0, String(j[3]) == "timber",
			Harbours.TOP + 0.18 if on_quay else Harbours.TOP)
		_g.jetties.append([start, nr, length, float(j[2]), float(j[4]) * signf(float(j[0])) * -1.0, float(j[0])])
		_put(res[0])
	for t in hb.get("cranes", []):
		var e: Array = at.call(float(t))
		if e.is_empty(): continue
		var c: Vector2 = (e[0] as Vector2) - (e[1] as Vector2) * 2.6
		if clear_of_pier.call(c, 8.0):
			_put(Harbours.crane(c, e[1]))
	if hb.has("sheds"):
		var sh: Array = hb.sheds
		var xfs: Array = []
		for k in int(sh[1]):
			var e: Array = at.call(float(sh[0]) + k * 22.0)
			if e.is_empty(): continue
			var nr: Vector2 = e[1]
			var c: Vector2 = (e[0] as Vector2) - nr * 20.0
			var wn := String(style.get("warehouse", "Warehouse"))
			if _flat_ok(c, 8.0, 0.8, 24.0) and _level(wn, c, atan2(nr.x, nr.y), 1.0, 3.0) and _fits(wn, c, atan2(nr.x, nr.y), 1.0, 1.0):
				xfs.append(_stand(wn, c, atan2(nr.x, nr.y), 1.0, 0.3))
		if not xfs.is_empty() and (Props.record != null or not SeaTown.has(p.id)):
			_put(Props.multimesh(String(style.get("warehouse", "Warehouse")), xfs, [], true))
	if hb.has("keep"):
		var k: Array = hb.keep
		var e: Array = at.call(float(k[0]))
		var c: Vector2 = (e[0] as Vector2) - (e[1] as Vector2) * float(k[1]) if not e.is_empty() else Vector2.INF
		if c != Vector2.INF and _fits("Castle_Keep", c, atan2((e[1] as Vector2).x, (e[1] as Vector2).y), float(k[2]), 1.0):
			var s := float(k[2])
			_put(Props.multimesh("Castle_Keep", [Transform3D(Basis().rotated(Vector3.UP, atan2((e[1] as Vector2).x, (e[1] as Vector2).y)).scaled(Vector3(s, s, s)), Vector3(c.x, maxf(World.height_at(c.x, c.y), 1.0) - 0.6, c.y))]))
	if hb.has("tower"):
		var k: Array = hb.tower
		var e: Array = at.call(float(k[0]))
		var c: Vector2 = (e[0] as Vector2) - (e[1] as Vector2) * float(k[1]) if not e.is_empty() else Vector2.INF
		if c != Vector2.INF and _fits("Tower", c, 0.0, float(k[2]), 1.0):
			var s := float(k[2])
			_put(Props.multimesh("Tower", [Transform3D(Basis().scaled(Vector3(s, s * 1.3, s)), Vector3(c.x, maxf(World.height_at(c.x, c.y), 1.0) - 0.6, c.y))], [(k[3] as Color).srgb_to_linear()]))
	if hb.has("islets"):
		var xfs: Array = []
		for il in hb.islets:
			var e: Array = at.call(float(il[0]))
			if e.is_empty(): continue
			var c: Vector2 = (e[0] as Vector2) + (e[1] as Vector2) * float(il[1])
			xfs.append_array(Harbours.islet(c, float(il[2]), rng))
		if not xfs.is_empty():
			_put(Props.multimesh("Rock_B", xfs, [], true))
	for m in hb.get("moored", []):
		var e: Array = at.call(float(m[2]))
		if e.is_empty(): continue
		var clash := false
		for j in hb.get("jetties", []):
			if absf(float(j[0]) - float(m[2])) < float(World.ships[m[0]].length) * 0.5 + float(j[2]) * 0.5 + 4.0:
				clash = true            # she'd lie across a jetty
		if clash: continue
		var nr: Vector2 = e[1]
		var stt: Dictionary = World.ships[m[0]]
		var c: Vector2 = (e[0] as Vector2) + nr * (3.0 + float(stt.beam) * 0.75)
		if OS.get_cmdline_user_args().has("--townlog"):
			print("  moored %s at t=%s h=%.1f pier_clear=%s" % [m[0], m[2], World.height_at(c.x, c.y), clear_of_pier.call(c, float(stt.length) * 0.5 + 10.0)])
		if not clear_of_pier.call(c, float(stt.length) * 0.5 + 10.0): continue
		if World.height_at(c.x, c.y) > -0.5: continue
		var tan := Vector2(-nr.y, nr.x)
		var hdg := atan2(-tan.x, -tan.y)
		# where the quay curves round (a cove), ease her out until no part of the hull touches stone or timber
		var clear := false
		for push in 8:
			clear = true
			for hp in World.hull_points(c, hdg, float(stt.length) + 2.0, float(stt.beam) + 1.0):
				if World.obstacle_at(hp.x, hp.y):
					clear = false
					break
			if clear: break
			c += nr * 2.0
		if not clear: continue
		# built only when the camera comes near (a ship model is costly); the berth is kept clear meanwhile
		World.add_obstacle(c, Vector2(-sin(hdg), -cos(hdg)), float(stt.length) * 0.5, float(stt.beam) * 0.5 + 0.5)
		_moored.append({"type": m[0], "nation": m[1], "pos": c, "heading": hdg, "node": null, "pid": _cur_pid})


# ------------------------------------------------------------------ the town's ground (Stage 1.30)
## Worn earth under the town, its lanes and streets (cobbled where the town paved them), a market square by the
## harbour, church squares, a road out into the country and tracks to the windmills.
func _build_ground(p: Dictionary, shore: Vector2, out: Vector2, side: Vector2, village: bool, rng: RandomNumberGenerator,
		quay_pts: Array, quay_w: float) -> void:
	var kind: String = p.get("kind", "port")
	var radius: float = p.get("radius", RADIUS.get(kind, 120.0))
	if p.nation == "Portugal" and p.id != "lisbon":
		radius = float(PT_LAYOUTS.get(p.id, {"spread": 50.0}).spread) * 1.1
	var paved: bool = p.id in PAVED
	var pave_main := 1.0 if paved else 0.0
	var lanes: Array = []
	for f in _g.front:
		if (f as Array).size() > 1:
			lanes.append([f, 6.0 if kind == "capital" else 4.8, pave_main])
	for ln in _g.lanes:
		lanes.append([ln[0], ln[1], pave_main if ln[2] == "main" else (0.6 if paved and kind == "capital" and ln[2] != "road" else 0.0)])
	var squares: Array = []
	# the market square behind the quay, at the heart of the waterfront
	if _g.has("market"):
		squares.append([_g.market[0], _g.market[1], 1.0 if paved else 0.0])
		_square_decor(p, _g.market[0], float(_g.market[1]), true, rng)
	if _g.has("terreiro"):
		squares.append([_g.terreiro[0], _g.terreiro[1], 1.0])
	for sq in _g.squares:
		squares.append([sq[0], sq[1], 1.0 if paved else 0.0])
		_square_decor(p, sq[0], float(sq[1]), false, rng)
	# a road out into the country, from the far end of the longest lane
	var longest: Array = []
	for ln in lanes:
		if (ln[0] as Array).size() > longest.size(): longest = ln[0]
	if longest.size() > 2 and not _g.has("road"):
		var a: Vector2 = longest[-1]
		var d: Vector2 = (a - (longest[-2] as Vector2)).normalized()
		var road := _walk(a, d, shore, radius + rng.randf_range(160.0, 280.0), rng, 34)
		if road.size() > 2: lanes.append([road, 3.0, 0.0])
	# tracks to the windmills from the nearest lane
	for m in _g.mills:
		var best := Vector2.INF
		var bd := INF
		for ln in lanes:
			for q in ln[0]:
				var dd := (q as Vector2).distance_to(m)
				if dd < bd:
					bd = dd
					best = q
		if best != Vector2.INF and bd < 320.0:
			var pts: Array = []
			var n := maxi(2, int(bd / 8.0))
			for k in n + 1:
				var q := best.lerp(m, float(k) / n)
				q += Vector2(-(m - best).y, (m - best).x).normalized() * sin(float(k) / n * PI) * bd * 0.08
				pts.append(q)
			for part in _round_buildings(pts, 1.4, "solid"): lanes.append([part, 2.2, 0.0])
	var north := World.latitude(shore.y) > 46.5
	# built when the camera first comes near (a few hundred ms for all 53 towns at once otherwise)
	_grounds.append({"at": shore, "args": [lanes, squares, [shore - out * radius * 0.45, radius * (0.75 if village else 0.95)], north], "node": null, "pid": _cur_pid})


# ------------------------------------------------------------------ footprints (Stage 1.31)
## Rotated boxes on the ground, bucketed for quick overlap tests.
class Occ:
	const C := 16.0
	var cells := {}
	var kind := "bldg"           # what the next add() is (for diagnostics)
	var last_kind := ""

	func _keys(c: Vector2, r: float) -> Array:
		var out: Array = []
		for i in range(floori((c.x - r) / C), floori((c.x + r) / C) + 1):
			for j in range(floori((c.y - r) / C), floori((c.y + r) / C) + 1):
				out.append(Vector2i(i, j))
		return out

	func add(c: Vector2, ax: Vector2, he: Vector2) -> void:
		var b := [c, ax.normalized(), he, kind]
		for k in _keys(c, he.length()):
			if not cells.has(k): cells[k] = []
			cells[k].append(b)

	func hits(c: Vector2, ax: Vector2, he: Vector2, only := "") -> bool:
		ax = ax.normalized()
		var ay := Vector2(-ax.y, ax.x)
		for k in _keys(c, he.length()):
			for b in cells.get(k, []):
				if only != "" and b[3] != only: continue
				var bx: Vector2 = b[1]
				var by := Vector2(-bx.y, bx.x)
				var bh: Vector2 = b[2]
				var d: Vector2 = (b[0] as Vector2) - c
				var apart := false
				for L: Vector2 in [ax, ay, bx, by]:
					var ra := he.x * absf(ax.dot(L)) + he.y * absf(ay.dot(L))
					var rb := bh.x * absf(bx.dot(L)) + bh.y * absf(by.dot(L))
					if absf(d.dot(L)) > ra + rb:
						apart = true
						break
				if not apart:
					last_kind = b[3]
					return true
		return false


## A prop's footprint in the world: [centre, x axis, half extents] at a position, rotation and scale.
static func _box(name: String, pos: Vector2, rot: float, sc: float, margin: float) -> Array:
	var fp := Props.footprint(name)
	var ax := Vector2(cos(rot), -sin(rot))
	var az := Vector2(sin(rot), cos(rot))
	var lc := fp.get_center() * sc
	return [pos + ax * lc.x + az * lc.y, ax, fp.size * 0.5 * sc + Vector2(margin, margin)]


# ---- Stage 2.29: how buildings stand on sloping ground
const GAP := 0.6                 # clear ground kept round a house (so more than a metre from wall to wall)
const WALL_DROP := 5.0           # a town wall goes down a slope this far in one length, no further
const DEEP_SET := 1.2            # how far a building is let into the slope behind it, at most
const FLOATS := ["House_Plank", "House_Dome", "House_Cone", "House_Hale", "House_Fale"]

var _as_was := false             # a town laid out by hand (Lisbon): the walls and towers its plan was drawn between stay where they are
var _plinths := {}
var _drawn := DrawnGround.new()
## What the terrain is drawn with, for the ground under a town that has its own (main.gd sets it).
var ground_material: Material


## The lowest and highest ground under a prop's walls, and at its front.
func _under(name: String, pos: Vector2, rot: float, sc: float) -> Vector3:
	var same := [name, pos, rot, sc]                     # (asked again as soon as it is found level enough)
	if same == _under_at: return _under_was
	_under_at = same
	var b := _box(name, pos, rot, sc, 0.0)
	var ax: Vector2 = (b[1] as Vector2) * (b[2] as Vector2).x
	var az: Vector2 = Vector2(-(b[1] as Vector2).y, (b[1] as Vector2).x) * b[2].y
	var lo := INF
	var hi := -INF
	for u: float in [-1.0, 0.0, 1.0]:
		for v: float in [-1.0, 0.0, 1.0]:
			var q: Vector2 = b[0] + ax * u + az * v
			var h := _drawn.at(q)
			var h2 := World.height_at(q.x, q.y)            # (as it is drawn from further off)
			lo = minf(lo, minf(h, h2))
			hi = maxf(hi, maxf(h, h2))
	_under_was = Vector3(lo, hi, _drawn.at(b[0] + az))
	return _under_was


var _under_at: Array = []
var _under_was := Vector3.ZERO


## May this stand here: does the ground fall no more than `most` metres from one of its walls to another?
func _level(name: String, pos: Vector2, rot: float, sc: float, most: float) -> bool:
	if _as_was: return true
	var g := _under(name, pos, rot, sc)
	return g.y - g.x <= most and g.x > 0.4          # (and none of it in the water)


## ... for a house: less where it has no deep footing of its own.
func _steepest(name: String) -> float:
	for f: String in FLOATS:
		if name.begins_with(f): return 1.9
	return 2.4


## Where it stands: its door level with the ground before it, or let into the slope as far as DEEP_SET; its footing reaches the ground on
## the low side, and where the model has none deep enough a plinth is built up under it (_lay_plinths). `sunk`: how deep it had stood.
func _stand(name: String, pos: Vector2, rot: float, sc := 1.0, sunk := 0.2) -> Transform3D:
	if _as_was: return _xf(pos, World.height_at(pos.x, pos.y) - sunk, rot, sc)
	var g := _under(name, pos, rot, sc)
	var y := clampf(g.z - 0.12, g.y - DEEP_SET, g.y - 0.05)
	if name == "Wall": y = minf((g.x + g.y) * 0.5 - 0.9, g.x + 2.8)
	elif name.begins_with("Tower"): y = minf((g.x + g.y) * 0.5 - 0.4, g.x + 2.8)
	var foot := y + Props.bottom(name) * sc
	if foot > g.x - 0.12:
		var b := _box(name, pos, rot, sc, 0.45)
		var stone := y - g.x > 0.7
		_plinths["stone" if stone else "earth"].append(Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(b[2].x * 2.0, y - g.x + 0.5, b[2].y * 2.0)), Vector3(b[0].x, y + 0.04, b[0].y)))
	return _xf(pos, y, rot, sc)


## The platforms houses without a footing were built on: a low bank of beaten earth, or on a slope a terrace of dry stone.
func _lay_plinths() -> void:
	for k: String in _plinths:
		if not _plinths[k].is_empty():
			var n := Decor.multimesh("plinth_" + k, _plinths[k])
			n.set_meta("detail", false)
			_put(n)


## Where the lanes' first choice of ground was too steep for most of it, the town fills up on what level ground there is within its reach,
## the nearest to the harbour first; and only then on steeper, terraced.
const LEAST := {"capital": 84, "port": 42, "village": 11}
func _fill_out(p: Dictionary, shore: Vector2, inland: Vector2, radius: float, rng: RandomNumberGenerator, style: Dictionary, groups: Dictionary, tints: Dictionary, placed: Array, lanes: Array) -> void:
	var least := mini(int(LEAST.get(p.get("kind", "port"), 30)), int(radius * 0.52))
	if placed.size() >= least: return
	var sites: Array = []
	var side := Vector2(-inland.y, inland.x)
	var u := 14.0
	while u < radius * 1.2:
		var t := -radius * 1.2
		while t <= radius * 1.2:
			var c := shore + inland * (u + rng.randf_range(-2, 2)) + side * (t + rng.randf_range(-2, 2))
			t += 9.0 if not _g.has("islet") else 5.0
			if c.distance_to(shore) < radius * 1.3 and _site(c, 5.0, 3.4, 0.9, 60.0) != -INF and _on_foot(shore + inland * 12.0, c): sites.append([c.distance_to(shore) + rng.randf() * 25.0 + World.height_at(c.x, c.y) * 1.5, c])
		u += 9.0
	sites.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for steeper: float in [0.0, 0.9]:
		for st in sites:
			if placed.size() >= least: return
			var c: Vector2 = st[1]
			var look := -inland
			var bd := 40.0
			for ln in lanes:                          # facing the nearest lane, or else the water
				for q: Vector2 in ln:
					if q.distance_to(c) < bd:
						bd = q.distance_to(c)
						look = q - c
			var rot := atan2(look.x, look.y) + rng.randf_range(-0.12, 0.12)
			var name: String = style.houses[rng.randi() % style.houses.size()]
			var sc := rng.randf_range(0.92, 1.0)
			if not _level(name, c, rot, sc, _steepest(name) + steeper) or not _fits(name, c, rot, sc, GAP + (0.4 if not _g.has("islet") else 0.0)): continue
			_add_house(groups, tints, style, rng, c, rot, name, sc)
			placed.append([c, rot, name, sc])


## Dry ground all the way? (Not across a creek, nor on the next island.)
func _on_foot(a: Vector2, b: Vector2, least := 0.3) -> bool:
	var n := maxi(1, int(a.distance_to(b) / 8.0))
	for k in range(1, n + 1):
		var q := a.lerp(b, float(k) / n)
		if World.height_at(q.x, q.y) < least: return false
	return true


## A road out into the country from the end of the longest lane (known before the wall is built, which leaves a gate for it).
func _road_out(lanes: Array, shore: Vector2, radius: float, rng: RandomNumberGenerator) -> void:
	_g["road"] = true
	var longest: Array = []
	for ln in lanes:
		if (ln as Array).size() > longest.size() and not (ln in _g.front): longest = ln
	if longest.size() < 3: return
	var a: Vector2 = longest[-1]
	var road := _walk(a, (a - (longest[-2] as Vector2)).normalized(), shore, radius + rng.randf_range(160.0, 280.0), rng, 34)
	if road.size() < 3: return
	_g.lanes.append([road, 3.0, "road"])
	_occ.kind = "lane"
	for i in road.size() - 1:
		_occ.add((road[i] + road[i + 1]) * 0.5, road[i + 1] - road[i], Vector2((road[i] as Vector2).distance_to(road[i + 1]) * 0.5 + 0.5, 1.6))
	_occ.kind = "bldg"


## Claim the ground for a prop if it's free (not on another building, the pier, a lane or a square).
func _fits(name: String, pos: Vector2, rot: float, sc := 1.0, margin := 0.4) -> bool:
	var b := _box(name, pos, rot, sc, margin)
	return _claim(b[0], b[1], b[2])


## Wall stretches and their towers join end to end: their footprints are trimmed a little along the wall.
func _fits_wall(name: String, pos: Vector2, rot: float, sc := 1.0) -> bool:
	var b := _box(name, pos, rot, sc, 0.0)
	var he: Vector2 = b[2]
	if not _as_was and _occ.hits(b[0], b[1], he + Vector2(0.4, 0.8), "bldg"): return false      # (against a house, its full length counts)
	_occ.kind = "wall"
	var yes := _claim(b[0], b[1], Vector2(maxf(0.5, he.x - 1.2), he.y))
	_occ.kind = "bldg"
	return yes


func _claim(c: Vector2, ax: Vector2, he: Vector2) -> bool:
	if _occ.hits(c, ax, he):
		return false
	if _dist_to_segment(c, _pier_a, _pier_b) < minf(he.x, he.y) + 5.0:
		return false
	_occ.add(c, ax, he)
	return true


## Stage 1.79: the Paço da Ribeira, on the west side of the Terreiro: its loggia faces the square and its tower the river.
func _palace_site(square: Vector2, out: Vector2, side: Vector2, build_ := true) -> void:
	var c := square + side * 20.5 + out * 11.0
	var rot := atan2(-side.x, -side.y)
	# it stands level: its floor a little under the highest ground beneath it, its footing bare toward the water
	var b := _box("Palace", c, rot, 1.0, 0.0)
	var ay := Vector2(-(b[1] as Vector2).y, (b[1] as Vector2).x)
	var top := -INF
	for i in [-1.0, 0.0, 1.0]:
		for j in [-1.0, 0.0, 1.0]:
			var q: Vector2 = b[0] + (b[1] as Vector2) * (b[2] as Vector2).x * i + ay * (b[2] as Vector2).y * j
			top = maxf(top, World.height_at(q.x, q.y))
	var y := lerpf(World.height_at(c.x, c.y), top, 0.5)
	_g["palace"] = _box("Palace", c, rot, 1.0, 1.2)
	if build_: _put(Props.multimesh("Palace", [Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(c.x, y, c.y))]))


## Houses laid out where the palace stands give way to it (taken away afterwards, so the rest of the town stays as it was).
func _clear_palace(groups: Dictionary, tints: Dictionary, placed: Array) -> void:
	var site := Occ.new()
	site.add(_g.palace[0], _g.palace[1], _g.palace[2])
	for i in range(placed.size() - 1, -1, -1):
		var h: Array = placed[i]
		var b := _box(h[2], h[0], h[1], h[3], 0.0)
		if not site.hits(b[0], b[1], b[2]): continue
		placed.remove_at(i)
		for k in range((groups[h[2]] as Array).size() - 1, -1, -1):
			var o: Vector3 = (groups[h[2]][k] as Transform3D).origin
			if Vector2(o.x, o.z).distance_to(h[0]) < 0.01:
				groups[h[2]].remove_at(k)
				tints[h[2]].remove_at(k)
	_occ.add(_g.palace[0], _g.palace[1], _g.palace[2])


## The square in front of a church (kept clear of houses).
func _church_square(landmark: String, c: Vector2, face: float, out: Vector2, r: float) -> void:
	var fp := Props.footprint(landmark)
	var front := fp.position.y + fp.size.y
	var sq := c + Vector2(sin(face), cos(face)) * (front + r * 0.85)
	_g.squares.append([sq, r, "church"])
	_occ.kind = "open"
	_occ.add(sq, Vector2(1, 0), Vector2(r, r) * 0.75)
	_occ.kind = "bldg"


# ------------------------------------------------------------------ town walls (Stage 1.31)
## A wall round the landward side of the town, following its outline a little outside the last houses, with
## towers along it and gates where the lanes go out. Stretches that would cut through a building are left out,
## and so is any stretch left standing on its own.
func _town_wall(shore: Vector2, out: Vector2, houses: Array, rng: RandomNumberGenerator) -> void:
	if houses.size() < 8: return
	var inland := -out
	var n := 36
	var reach: Array = []
	for k in n + 1:
		var a := lerpf(-1.5, 1.5, float(k) / n)
		var dir := inland.rotated(a)
		var best := -1.0
		for h in houses:
			var v: Vector2 = (h[0] as Vector2) - shore
			if absf(angle_difference(v.angle(), dir.angle())) < 0.16:
				best = maxf(best, v.length())
		reach.append(best)
	# fill sectors without houses from their neighbours, then smooth the outline
	for k in reach.size():
		if float(reach[k]) < 0.0:
			var l := k - 1
			while l >= 0 and float(reach[l]) < 0.0: l -= 1
			var r := k + 1
			while r < reach.size() and float(reach[r]) < 0.0: r += 1
			reach[k] = float(reach[l]) if l >= 0 else (float(reach[r]) if r < reach.size() else 40.0)
	var sm: Array = []
	for k in reach.size():
		var t := 0.0
		var w := 0.0
		for o in range(-3, 4):
			var i := clampi(k + o, 0, reach.size() - 1)
			t += maxf(float(reach[i]), float(reach[k]) * 0.85); w += 1.0
		sm.append(t / w + 17.0)
	var line: Array = []
	for k in n + 1:
		line.append(shore + inland.rotated(lerpf(-1.5, 1.5, float(k) / n)) * float(sm[k]))
	_g["wall_line"] = line
	# walk the outline in 12 m stretches
	var segs: Array = []         # [centre, tangent]
	var carry := 0.0
	for k in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var L := a.distance_to(b)
		var t := carry
		while t + 12.0 <= L + 0.01:
			var mid := a.lerp(b, (t + 6.0) / L)
			segs.append([mid, (b - a).normalized()])
			t += 12.0
		carry = t - L
	var ok: Array = []
	for i in segs.size():
		var c: Vector2 = segs[i][0]
		var tan: Vector2 = segs[i][1]
		var h := World.height_at(c.x, c.y)
		var good := h > 1.2 and h < 60.0
		# a gate where a lane runs out through the wall
		if good:
			var w0 := c - tan * 7.0
			var w1 := c + tan * 7.0
			for ln in _g.lanes + ([] if _as_was else _g.front.map(func(f: Array) -> Array: return [f])):
				var lp: Array = ln[0]
				for j in lp.size() - 1:
					if Geometry2D.segment_intersects_segment(w0, w1, lp[j], lp[j + 1]) != null:
						good = false
						break
				if not good: break
		ok.append([good, c, tan])
	var walls: Array = []
	var towers: Array = []
	for i in ok.size():
		if not ok[i][0]: continue
		var lone: bool = (i == 0 or not ok[i - 1][0]) and (i == ok.size() - 1 or not ok[i + 1][0])
		if lone: continue
		var c: Vector2 = ok[i][1]
		var tan: Vector2 = ok[i][2]
		var h := World.height_at(c.x, c.y)
		var tower_here: bool = i % 5 == 0 or (i > 0 and not ok[i - 1][0]) or (i < ok.size() - 1 and not ok[i + 1][0])
		if tower_here:
			if _level("Tower_Square", c, atan2(-tan.y, tan.x), 0.9, WALL_DROP) and _fits_wall("Tower_Square", c, atan2(-tan.y, tan.x), 0.9):
				towers.append(_stand("Tower_Square", c, atan2(-tan.y, tan.x), 0.9, 0.6))
				continue
		var rot := atan2(-tan.y, tan.x)
		if _level("Wall", c, rot, 1.0, WALL_DROP) and _fits_wall("Wall", c, rot):
			walls.append(_stand("Wall", c, rot, 1.0, 1.2))
	if not walls.is_empty(): _put(Props.multimesh("Wall", walls))
	if not towers.is_empty(): _put(Props.multimesh("Tower_Square", towers))


# ------------------------------------------------------------------ yards and decor (Stage 1.31)
## Behind some houses, a yard: a garden wall or fence round it and what a household kept there — in the south a
## fruit tree, water jars, a well; in the North a kitchen garden, a woodpile, a haystack on the edge of town.
func _yards(p: Dictionary, houses: Array, rng: RandomNumberGenerator) -> void:
	var north := World.latitude(float(p.dock[1])) > 46.5
	var muslim: bool = p.nation in MUSLIM
	# Stage 1.58: the peoples of the Pacific and the Americas keep a garden plot (maize, taro, manioc) or a woodpile
	# behind the house -- no plastered garden walls, olive trees, wells, carts or haystacks
	var native: bool = p.nation in PACIFIC
	var bits := {}
	var add := func(name: String, xf: Transform3D) -> void:
		if not bits.has(name): bits[name] = []
		bits[name].append(xf)
	var trees: Array = []
	for h in houses:
		if rng.randf() > 0.42: continue
		var c: Vector2 = h[0]
		var rot: float = h[1]
		var fp := Props.footprint(String(h[2]))
		var sc: float = h[3]
		var ax := Vector2(cos(rot), -sin(rot))
		var az := Vector2(sin(rot), cos(rot))
		var back := absf(fp.position.y) * sc
		var w := fp.size.x * sc * 0.5 + 0.5
		var depth := rng.randf_range(5.0, 7.5)
		var yc := c - az * (back + depth * 0.5 + 0.4)
		if not _flat_ok(yc, depth * 0.5, 0.9, 70.0): continue
		if not _claim(yc, ax, Vector2(w, depth * 0.5)): continue
		var y := World.height_at(yc.x, yc.y)
		var wall_kind := "fence" if north else ("wall_white" if rng.randf() < 0.75 else "wall_stone")
		if native:
			var sp := yc + ax * rng.randf_range(-w * 0.3, w * 0.3)
			var sh := World.height_at(sp.x, sp.y)
			if north and rng.randf() < 0.35:
				add.call("woodpile", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(sp.x, sh, sp.y)))
			else:
				add.call("plot", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(sp.x, sh - 0.05, sp.y)))
			_yard_count += 1
			continue
		# the back and both sides, in 4 m lengths
		var rear := yc - az * depth * 0.5
		var nw := maxi(1, int(round(w * 2.0 / 4.0)))
		var seg := 2.0 * w / nw
		for k in nw:
			var q := rear + ax * (-w + seg * (k + 0.5))
			add.call(wall_kind, Transform3D(Basis().rotated(Vector3.UP, rot).scaled(Vector3(seg / 4.0, 1, 1)), Vector3(q.x, World.height_at(q.x, q.y) - 0.05, q.y)))
		for sgn: float in [-1.0, 1.0]:
			var q := yc + ax * w * sgn
			add.call(wall_kind, Transform3D(Basis().rotated(Vector3.UP, rot + PI * 0.5).scaled(Vector3(depth / 4.0, 1, 1)), Vector3(q.x, World.height_at(q.x, q.y) - 0.05, q.y)))
		# what's in the yard
		var r := rng.randf()
		var spot := yc + ax * rng.randf_range(-w * 0.4, w * 0.4)
		var sy := World.height_at(spot.x, spot.y)
		if north:
			if r < 0.4: add.call("plot", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(spot.x, sy - 0.05, spot.y)))
			elif r < 0.65: add.call("woodpile", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(spot.x, sy, spot.y) - Vector3(az.x, 0, az.y) * (depth * 0.3)))
			elif r < 0.85: trees.append(["Tree_Oak", Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 0.65)), Vector3(spot.x, sy - 0.1, spot.y))])
			else: add.call("barrels", Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU), Vector3(spot.x, sy, spot.y)))
		else:
			if r < 0.4: trees.append(["Tree_Palm" if muslim and rng.randf() < 0.4 else "Tree_Olive", Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 0.8)), Vector3(spot.x, sy - 0.1, spot.y))])
			elif r < 0.65: add.call("jars", Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU), Vector3(spot.x, sy, spot.y)))
			elif r < 0.8: add.call("well", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(spot.x, sy - 0.1, spot.y)))
			else: add.call("plot", Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(spot.x, sy - 0.05, spot.y)))
		_yard_count += 1
	# on the edge of a northern town, haystacks and carts by the outermost houses
	if north and not native and not houses.is_empty():
		var c0 := Vector2(p.dock[0], p.dock[1])
		var far := houses.duplicate()
		far.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).distance_to(c0) > (b[0] as Vector2).distance_to(c0))
		for k in mini(4, far.size()):
			var c: Vector2 = far[k][0]
			var q := c + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 11.0
			var nm := "haystack" if k % 2 == 0 else "cart"
			if _flat_ok(q, 2.0) and _claim(q, Vector2(1, 0), Decor.SIZE[nm] + Vector2(0.3, 0.3)):
				add.call(nm, Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU), Vector3(q.x, World.height_at(q.x, q.y) - 0.1, q.y)))
	for name in bits:
		_put(Decor.multimesh(name, bits[name]))
	var tg := {}
	for t in trees:
		if not tg.has(t[0]): tg[t[0]] = []
		tg[t[0]].append(t[1])
	for name in tg:
		_put(Props.multimesh(name, tg[name]))

var _yard_count := 0
var _dbg := {}


## Stage 1.46: a cross only stands in a Christian town's square -- one whose landmark is a church (not the Muslim,
## Hindu, Buddhist and East Asian ports, which before this had crosses in their squares too)
func _christian(p: Dictionary) -> bool:
	if p.nation in MUSLIM:
		return false
	var style := style_for(p)
	return String(style.get("landmark", "Minaret" if style.get("minaret", false) else "Church")).begins_with("Church")


## A square's furniture: market stalls round the edge, and at its heart a well — or in Portugal the town's
## pelourinho, in England and Scotland a market cross. Church squares get a cross or just stay open.
func _square_decor(p: Dictionary, c: Vector2, r: float, market: bool, rng: RandomNumberGenerator) -> void:
	var bits := {}
	var put := func(name: String, q: Vector2, rot: float) -> void:
		if World.height_at(q.x, q.y) < 1.0: return
		if not bits.has(name): bits[name] = []
		bits[name].append(Transform3D(Basis().rotated(Vector3.UP, rot), Vector3(q.x, World.height_at(q.x, q.y) - 0.05, q.y)))
	var centre_piece := "well"
	if p.nation == "Portugal": centre_piece = "pelourinho"
	elif p.nation in ["England", "Scotland"]: centre_piece = "cross"
	if market:
		put.call(centre_piece, c, rng.randf() * TAU)
		var n := clampi(int(r / 3.0), 3, 9)
		var a0 := rng.randf() * TAU
		for k in n:
			var a := a0 + TAU * k / n + rng.randf_range(-0.12, 0.12)
			var q := c + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.55, 0.72)
			var face := atan2(c.x - q.x, c.y - q.y)
			put.call(["stall_red", "stall_ochre", "stall_blue"][rng.randi() % 3], q, face)
		for k in 2:
			var a := a0 + rng.randf() * TAU
			var q := c + Vector2(cos(a), sin(a)) * r * 0.35
			put.call(["cart", "barrels", "jars"][rng.randi() % 3], q, rng.randf() * TAU)
	elif rng.randf() < 0.5 and _christian(p):
		put.call("cross" if p.nation != "Portugal" else "pelourinho", c, rng.randf() * TAU)
	for name in bits:
		_put(Decor.multimesh(name, bits[name]))
