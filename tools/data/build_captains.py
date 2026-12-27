"""Stage 2.39: the captains who can be hired for the player's other ships -> godot/data/captains.json (scripts/captains.gd).
One or two of his own for every nation in data/ports.json: nation | name | home port | sailing, trading, fighting (1..5) | a line about him. The first seven are the project's
oldest characters (they were in data/officers.json). The names are invented, after the fashion of each place; none is meant for a person who lived.
    python3 tools/data/build_captains.py"""
import json, os
T = '''
Portugal|Inês Carvalho|lisbon|5,3,2|Daughter of a chart-maker. She can read a coastline the way others read scripture.|lightCaravel|2500
Castile|Rodrigo Salazar|seville|2,2,5|A former artillery sergeant with a burnt sleeve and a quiet smile. Hates waste, loves gunpowder.|caravelaRedonda|4000
Aragon|Lucía Ferrer|valencia|3,5,2|Raised among silk ledgers. She knows the price of everything, and the value of most things.|caravelaRedonda|3000
Morocco|Idris Benali|safi|5,3,3|He has guided ships along this coast since he was twelve. He knows every shoal by its sound.|lightCaravel|2800
Portugal|Beatriz Moniz|funchal|2,2,4|Heir to a sugar estate who preferred a blade to a ledger. Excellent in a boarding action.|lightCaravel|3500
Portugal|Tomás Brito|porto|3,3,2|Big hands, bigger laugh. He patches hulls at sea that other men would scuttle.|caravelaRedonda|2200
Castile|Catalina Ruiz|laspalmas|4,2,3|Has the sharpest eyes in the Canaries. Claims she once spotted a whale from three leagues.|lightCaravel|2600
Aragon|Bernat Rovira|barcelona|3,4,3|A Catalan who has quarrelled with every guild in the city and still owes none of them a penny.
Tlemcen|Zahra bint Harun|algiers|3,3,4|She inherited a galiot and a feud, and has lost neither.
England|Edmund Harrow|bristol|4,3,2|He went west for the fishing and came back with a map nobody will believe.
England|Joan Thackeray|london|2,5,2|A wool-factor's widow. She can tell a short bale from across a harbour.
Scotland|Ranald Muir|edinburgh|4,2,4|Swears by the North Sea, and at it, in three languages.
Netherlands|Lysbeth Verhagen|antwerp|3,5,2|She buys when others weep and sells when they laugh.
Netherlands|Joost van der Mark|middelburg|4,3,2|Knows where every sandbank was last winter, and where it will be next.
France|Yann Kermarrec|brest|4,2,4|A Breton pilot who holds that rocks are only dangerous to the ill-mannered.
France|Aurelio Santacroce|naples|2,3,4|He served the old king and the new one, and got paid by neither.
Hanse|Dietrich Brömse|lubeck|3,5,2|Carries a pair of scales in his coat and a psalter on top of them.
Hanse|Geske Ohlsen|hamburg|4,3,2|Fog is her weather. She steers by smell, they say, and has never denied it.
Norway|Sigrun Aslaksdatter|bergen|5,2,2|Stockfish, storms and silence are what she was brought up on.
Denmark|Mogens Rask|copenhagen|3,3,3|A toll-man of the Sound who grew curious about where all the ships were going.
Genoa|Battista Negrone|genoa|3,4,3|Three generations of his family are owed money by Castile. He keeps the papers aboard.
Genoa|Theodora Maona|chios|3,5,1|Mastic from her island pays for everything she owns, including her opinions.
Florence|Lapo Strozzavolpe|livorno|2,4,3|A banker's clerk who ran away to sea with the bank's second-best instruments.
Papal States|Fra Celso Umani|ancona|3,3,3|A friar with leave of absence and no fixed date of return.
Venice|Chiara Barbarano|venice|3,5,2|She learnt the spice trade under a table, listening to men who thought she was playing.
Venice|Stamatis Kallergis|candia|4,2,4|Cretan, and a galley officer until he told an admiral what he thought.
Ragusa|Nikola Držislav|ragusa|3,5,2|Everyone's friend and nobody's ally, like his city.
Ottoman|Kara Yakup|gallipoli|4,2,5|An azab captain with a scar for every island between Limnos and Rhodes.
Ottoman|Despina of Galata|constantinople|3,5,2|She supplies the palace kitchens, and hears what is said over dinner.
Hospitallers|Guyon de Marsac|rhodes|3,1,5|A knight of the Order, sent on caravan and in no hurry to return.
Mamluk|Shams al-Din Habib|alexandria|3,5,2|He has weighed more pepper than any man alive, and trusts no scale but his own.
Hafsid|Maymuna al-Tunisi|tunis|4,3,3|Granddaughter of a corsair, and an honest trader most days of the week.
Jolof|Samba Ndoye|bezeguiche|4,3,2|He pilots strangers in past Cape Verde, and counts them carefully going out.
Mali|Fatimata Sonko|niumi|4,4,1|Her family has kept the river mouth since before there were caravels in it.
Sapes|Bokari Turay|serra_leoa|4,3,2|An ivory-carver's son who would rather see where the ships go than carve them.
Kru|Nyema Weah|rio_cestos|5,2,2|Nobody takes a boat through surf as he does.
Benin|Osagie Idemudia|gwato|3,4,3|He speaks for the Oba's traders, and drives a bargain as if the Oba were listening.
Kongo|Nzinga a Lukeni|mpinda|4,3,2|She learnt the strangers' tongue in a season and their weights in a day.
Khoikhoi|Hoana Garib|sao_bras|3,3,3|Cattle, weather and distance: he judges all three at a glance.
Kilwa|Mwana Halima|kilwa|3,5,2|Sofala's gold went through her father's hands, and slowed down there.
Swahili|Bwana Kombo|zanzibar|4,4,1|An mtepe man: his ships are sewn, he says, because nails have no patience.
Mombasa|Faraji wa Mvita|mombasa|4,2,4|He has sworn to outsail everyone from Malindi, and mostly has.
Malindi|Saada binti Omari|malindi|5,3,1|She waits for the monsoon as others wait for a friend.
Mogadishu|Abshir Warsame|mogadishu|3,4,3|Cloth out, ivory home, and a poem for every passage.
Adal|Mahfuza Aden|zeila|3,4,3|She has bargained with caravans, emirs and the Red Sea, and found the sea the most reasonable.
Tahirid|Salim ba Haroun|aden|4,4,2|Knows the hour the wind turns in the Bab al-Mandab, and charges for it.
Ethiopia|Tekle Maryam|massawa|3,3,2|A highlander who came down to look at the sea and never climbed back.
Hormuz|Parviz Lari|hormuz|3,5,2|His island has neither water nor grass; he has sold both there.
Kathiri|Umar ba Khashab|shihr|4,3,2|Frankincense is in his clothes, his cargo and, some say, his beard.
Mahra|Suqayna of Qishn|socotra|5,2,2|Born between two monsoons on an island that half the pilots cannot find.
Samma|Jam Dinar|debal|4,3,2|An Indus man, who says that a river which moves its mouth every year is good schooling.
Gujarat|Ratanbai Shah|cambay|3,5,1|She reads a balance sheet as others read a face.
Gujarat|Malik Asghar|diu|4,3,4|Gunner, pilot and gambler, in an order that depends on the week.
Ahmadnagar|Baburao Shirke|chaul|3,3,3|He builds his ships himself, and complains of the builder.
Bijapur|Rukaya Dabholkar|dabhol|3,4,3|Her horses arrive alive. Few others can say so.
Vijayanagara|Venkanna Setti|bhatkal|2,5,2|He supplies an empire with pepper-money and horses, and is always owed for last year.
Kolathiri|Ammini Koyil|cannanore|3,4,3|She grew up among ginger sacks and foreign flags, and is impressed by neither.
Calicut|Kunhali Mooppan|calicut|4,2,5|His paraos come out of the creeks like hornets.
Cochin|Itty Kora|cochin|3,5,2|A St Thomas Christian with cousins at every pepper garden on the backwaters.
Venad|Lakshmi Pillai|quilon|3,4,2|She has sold to Chinese, Arabs and Portuguese, and says they all sigh the same way.
Kotte|Sirimal Banda|colombo|3,4,2|Cinnamon is a bark, he says, but a good one bites.
Jaffna|Thevan Pulle|jaffna|5,2,2|He dives for pearls when becalmed.
Maldives|Dhon Kamana|male|5,3,1|Raised where the land is a day's walk and the sea a year's sail.
Bengal|Nur Jahan Sarkar|chittagong|3,4,2|She has moored in mud that swallowed other people's anchors.
Malacca|Tun Zainab|malacca|3,5,2|The harbour-master's niece: she knows what every ship really carries.
Malacca|Hang Lekir Muda|singapura|4,1,5|A young man with an old kris and no fear of the strait at night.
Mushasha|Abbas al-Basri|basra|3,4,2|He takes dates down river and horses out to sea, and has mixed them up only once.
Jabrid|Ajlan al-Bahrani|bahrain|4,4,2|His divers bring up the pearls, and he brings up the price.
Gajapati|Padmini Behera|puri|3,4,2|She sails when the priests say so, and has very obliging priests.
Arakan|Min Saw Oo|arakan|3,2,4|Rowed in the king's war-boats until he learnt to steer them.
Pegu|Mi Kyaw|martaban|3,5,2|Her jars go everywhere, and come back full of something better.
Ayutthaya|Khun Phrom|ayutthaya|3,4,3|A tax-farmer's son atoning by honest trade.
Aceh|Teungku Meurah|lamuri|4,2,4|He guards the sea-road's western gate, or robs it; accounts vary.
Pedir|Cut Nila|pedir|3,5,2|Pepper vines are patient, she says; buyers are not.
Pasai|Siti Rahimah|pasai|3,4,2|She keeps the accounts in two scripts, so as to be believed twice.
Aru|Panglima Ganda|aru|4,1,4|There is nothing upriver, he will tell you, and smile.
Barus|Ompu Saur|barus|3,4,2|Camphor from the interior, and stories to go with it.
Patani|Che Minah|patani|3,5,2|She has married off three daughters to three kinds of merchant.
Cambodia|Sok Vanna|preynokor|3,3,2|He knows the river with a thousand heads by most of their names.
Champa|Po Klau|panduranga|4,2,4|The last of a line of sea captains, and in no mood to be the last.
DaiViet|Trịnh Thị Liễu|vandon|3,4,3|Silk, bowls and a very level gaze.
Sunda|Ki Wirasuta|kalapa|3,4,2|He weighs out pepper by moonlight, when it is heavier.
Demak|Nyai Sekar|demak|3,4,3|She builds jongs of four planks' thickness and trusts none of them.
Tuban|Raden Panji Laut|tuban|3,2,5|A nobleman's younger son, with cannon to make up for it.
Gresik|Nyai Pinatih Muda|gresik|4,5,1|Every clove that goes west has passed her door.
Majapahit|Arya Wengker|pasuruan|3,3,3|He keeps a dead empire's courtesy aboard a very lively ship.
Palembang|Awang Sembilang|palembang|5,2,3|Orang laut: he was born in a boat and sees no reason to leave it.
Bali|Ni Luh Wulan|gelgel|4,3,3|She knows the currents of the narrow strait by their tempers.
Brunei|Pengiran Damit|brunei|3,4,3|Water-town bred; he walks oddly ashore.
Cebu|Dayang Lumad|cebu|4,3,3|She trades gold by weight and insults by the dozen.
Butuan|Datu Silongan|butuan|4,3,2|His balangay is pegged, not nailed, and older than his quarrels.
Sulu|Tuan Sariman|sulu|4,2,4|Pearls in the calm season; in the other he is not asked.
Ternate|Boki Rawa|ternate|4,3,3|She grew up under a volcano, and nothing at sea alarms her.
Tidore|Kapita Jauhar|tidore|3,2,4|His island and Ternate are a mile apart, and that is too near.
Banda|Orang Kaya Salome|banda|3,5,1|Nutmeg makes everyone polite, she finds.
Hitu|Kakiali Tua|hitu|3,3,3|Spice, sago and long memory.
Ming|Lin Yaoniang|quanzhou|4,5,2|Private trade abroad is forbidden, she agrees, and asks where you would like it delivered.
Ming|Zheng Hai'an|guangzhou|3,4,3|He has a permit for everything, some of them genuine.
Joseon|Pak Sunhŭi|busan|3,3,3|She has argued with the Japanese quarter for twenty years and dines there on feast days.
Ashikaga|Obama no Tosuke|obama|4,3,2|He ships for abbots and gamblers, and says the gamblers pay sooner.
Hosokawa|Sakaiya Okiku|sakai|2,5,2|A tea-merchant's daughter who buys swords and sells silence.
Ouchi|Hakata no Genzō|hakata|3,4,3|He went to Ningbo with the tally ships, and came home richer than the envoy.
Shimazu|Iriki Haruhisa|kagoshima|3,2,5|A Satsuma man: one stroke, he says, and spares himself the second.
So|Tsushima no Yaichi|fuchu|5,3,3|Two countries claim his fish. He sells it to both.
Matsura|Hirado Senkichi|hirado|4,2,4|Not a pirate. He is quite firm about it.
Hojo|Izu no Kamegorō|odawara|3,2,3|A new lord's sailor on an old and bad-tempered coast.
Ryukyu|Mazugani of Tomari|naha|5,4,1|She has been to Malacca, Fuzhou and Hakata, and prefers home.
Muscovy|Mitrofan Kholmogorets|kholmogory|5,3,2|He knows eleven words for ice, and three of them are prayers.
Muscovy|Ustinya Lodeinitsa|ivangorod|3,4,2|She trades furs across a river that two countries are shooting over.
Poland|Kazimierz Wrona|danzig|3,5,2|Grain, more grain, and an exact idea of the price of bread in Lisbon.
Lithuania|Austėja of Palanga|palanga|3,3,2|She gathers amber after storms, and storms are what she looks for.
Teutonic Order|Konrad von Samland|konigsberg|2,3,4|The Order has no more crusades, so he has taken up shipping.
Livonia|Liis Kaljuvee|reval|4,3,2|She winters where others will not summer.
Pomerania|Jochim Stüwe|stralsund|3,4,2|Herring made his fortune, and he will not eat it.
Crimea|Aydar Mirza|gozleve|3,2,4|Better on a horse, he admits, but the horse would not swim to Sinop.
Hungary|Jelena Uskočić|senj|4,1,5|From Senj, where the wind is called bura and the neighbours worse.
Sweden|Märta Nilsdotter|stockholm|4,3,2|She threads the skerries in the dark for the pleasure of it.
Sweden|Pekka Vironlahti|abo|4,3,2|Tar, timber and long pauses.
Tonga|Mele Fakatava|lapaha|5,2,2|She lies down in the canoe to feel which swell is which.
Fiji|Ratu Vakaloloma|verata|4,2,4|His double hull has carried weddings and wars, once on the same day.
Samoa|Tuiloma Sina|leulumoega|5,3,2|Fine mats aboard, and finer manners.
Society Islands|Teraimateata|opoa|5,2,2|He keeps the star paths as others keep a debt.
Hawaii|Kealoha o Waipiʻo|waipio|5,2,3|He reads the clouds that stand over islands not yet in sight.
Maui|Nāʻale o Lele|lahaina|4,2,3|She has crossed the channel in weather her brothers still lie about.
Oahu|Kaʻihe Waikīkī|waikiki|4,3,2|A canoe-builder who tests everything himself.
Maori|Te Rangihuia|tamaki|4,2,4|His waka is carved so that the sea will know who is coming.
Pohnpei|Limwei en Madol|nan_madol|4,3,2|She was born in a town built on the water.
Kosrae|Srue of Leluh|leluh|5,2,1|He navigates by the feel of the swell on the steering paddle.
Chamorro|Taga'lani|hagatna|5,2,3|His proa has no wrong end, and neither, he says, has he.
Motu|Hedu Vagi|hanuabada|4,4,1|Every year out with pots, every year home with sago.
Kiriwina|Bomakata|kiriwina|4,5,1|She remembers who gave which armshell to whom, for four generations.
Dobu|Tomwaya Gusa|dobu|4,3,3|People are civil to him. They say he knows some words.
New Georgia|Hiqava Tie|roviana|4,1,5|His tomoko carries a carved face at the prow that has never been surprised.
Malaita|Ofaʻi Langa|langalanga|3,5,1|He lives on an island his family built, and mints his own money there.
Efate|Leimara of Mele|mele|4,3,2|She crosses to the outer islands when the yams say it is time.
Kanak|Téâ Hyehen|hienghene|3,2,3|He speaks little; the greenstone does it for him.
Kakizaki|Kaminokuni no Seiji|kaminokuni|4,4,2|He trades sake for sea-otter, and has learnt to be ashamed of the rate.
Ainu|Resunotek|yoichi|5,3,2|She knows where the salmon, the seals and the fog come from.
Rarotonga|Tepaeru Ngati|avarua|5,2,2|She followed the long-tailed cuckoo once, and it was right.
Tuamotu|Teahi o Anaa|anaa|5,1,3|Among his atolls the sea is the easy part.
Marquesas|Hinatete|taiohae|4,2,3|She is tattooed with the voyages, and there is not much room left.
Mangareva|Te Akariki Mato|rikitea|5,2,1|Rafts are honest, he says: they never pretend to be dry.
Rapa Nui|Hotu Renga|anakena|5,1,2|He came back from fishing with one question: where does everyone else live?
Haida|Skil Jaad|skidegate|4,3,4|Sixty feet of cedar, forty paddles, and she says when.
Makah|Wihtsaa Pat|ozette|5,2,3|He has been towed by whales, and won.
Chumash|Sulupiʻaut|syuxtun|4,4,1|She ferries shell money across the channel and has never been short a string.
Zapotec|Cosijo Beni|tehuantepec|3,4,2|Salt and cochineal down the lagoons, news back up.
Aztec|Xochiquen|tochpan|3,5,2|A pochteca: her cotton is always for somebody else, and her cacao never for sale.
Cueva|Tubaguara|terarequi|4,4,1|He dives where the pearls are, and will not say where that is.
Manteno|Guaya Coaque|jocay|4,5,1|His raft goes to windward. People from elsewhere ask to see it done twice.
Inca|Quispe Chinchay|chincha|3,5,2|A lord of merchants. The Inca's roads, he remarks, all end at his water.
Xaragua|Anaguara|yaguana|4,3,2|She has seen the strangers' ships, and is taking notes.
Higuey|Guababo|boca_yuma|4,2,3|Mona's passage is a bad neighbour; he has lived beside it all his life.
Boriken|Yuisaca|guaynia|4,3,2|She sends cassava out and gets gossip back, and says it is a fair rate.
Jamaica|Huareo's Ameya|maima|4,3,1|A canoe ninety feet long, one tree, one owner.
Cuba|Baracutey|baracoa|4,2,2|He goes alone if he must, and usually prefers to.
Lucayans|Guanahatabo|guanahani|5,2,1|He knows the shallow blue from the deep blue and the bad blue.
Kalinago|Oubouto Halou|waitukubuli|5,1,5|North with the wind, south with everything else.
Ecab|Ix Kukum|ecab|4,5,1|Honey and salt round the cape, copper bells home.
Cozumel|Ah Tzamal|cuzamil|4,3,1|He carries pilgrims, who are quiet cargo going out and singing cargo coming home.
Chetumal|Ix Balam Nah|chactemal|3,5,2|Cacao is counted, not weighed, and she counts fast.
Campeche|Ah Kin Pech Tun|campeche|3,3,3|He can find deep water off the flattest shore in the world.
Champoton|Moch Uitz|champoton|3,1,5|Strangers have landed at his town. They did not stay.
Chontal|Ix Chel Uaan|potonchan|4,5,1|Born in a trading canoe between two rivers, to parents from three towns.
Coatzacualco|Tecolli|coatzacualco|3,4,2|Rubber, jade and jaguar skins. He asks no questions of any of them.
Totonac|Kiwikolo|cempoala|3,4,2|The tax-gatherers take his vanilla; he is thinking about it.
Huastec|Tsitsin|panuco|3,2,4|He sings when it blows, and only then.
Calusa|Taampa Senk|calos|4,1,4|Two canoes, one deck and a king who dislikes visitors.
Tocobaga|Mocoso Ute|tocobaga|3,3,3|He fishes a bay so rich that he has time to think about the horizon.
Pech|Guanaja Tauli|guanaja|4,4,1|He once met four strange ships, and sold them nothing.
Veragua|Quibia Doré|veragua|3,3,3|There is gold up his river, and he wishes people would stop asking.
Arua|Anajé Marajó|marajo|5,2,2|A sea of fresh water made him; he calls the other one the salty part.
Potiguara|Iraci Potyra|acajutibiro|4,3,3|Shrimp-eaters, the neighbours call her people, and keep their distance.
Caete|Jaguarabi|pernambuco|3,1,5|His jangada goes out over the reef when others say their farewells.
Tupinamba|Cunhãbeba Moema|kirimure|3,2,5|Thirty paddles, and a voice that carries over all of them.
Tupiniquim|Ubiratã|porto_seguro|4,3,3|He was first to paddle out to the strangers, to see whether they were real.
Carijo|Jaciara of Meiembipe|meiembipe|4,3,1|She pilots between island and shore, and feeds whoever arrives.
Iere|Caura Naparima|iere|4,4,1|He lives where the great river pushes the sea away.
Guaiqueri|Isabel Charaima|paraguachoa|4,4,1|She is baptised, she says, but the oysters are not.
Cumanagoto|Maragüey|cumana|4,2,4|His piragua waits behind the point, and it is a good point.
Caquetio|Manaure Yare|coro|3,4,2|Salt from the pans, peace with the neighbours, and a price for both.
Anu|Paragua Toas|maracaibo|4,3,2|His house stands in the lake on legs.
Tairona|Seynekun|gaira|3,5,1|Goldwork from the mountains, fish from the shore, and her in between.
Kalamari|Carex Bohío|calamar|3,2,4|He holds that the best harbour is one with a narrow door.
Beothuk|Demasda|bonavista|4,1,2|She has red ochre on her canoe and no wish to be written about.
Mikmaq|Kluskap's Mali|unamaki|5,3,2|She has sailed a birch canoe where Bristol men would not take a ship.
Innu|Mestokosho|tadoussac|4,4,1|Furs come down the Saguenay to him every summer, with the news.
Stadacona|Taignoa Yawe|stadacona|4,3,2|He can draw the great river in ashes, as far as anyone has been, and further.
Hochelaga|Agohanna's Sateni|hochelaga|3,4,2|Below the rapids she trades corn, above them stories.
Wabanaki|Bashaba's Nolka|pentagoet|4,3,2|He carries his canoe across half the country, and says the rest is easy.
Wampanoag|Weetamoset|sowams|3,4,2|She strings wampum on calm days, and there are few she wastes.
Lenape|Matta Noon|manahatta|3,4,2|Two rivers and a harbour. He thinks that somebody ought to do something with it.
Chesapeake|Winganeo|skicoak|4,3,2|He knows the sandbars at the bay's mouth, and which of them moved.
Roanoke|Ensenor's Granganee|roanoke|4,2,2|She takes a dugout through the inlets when the sea is shutting them.
Guale|Orista Yano|guale|3,3,2|A quiet man from among the oyster creeks.
Timucua|Athore Seloy|saturiwa|3,3,3|Taller than your mast, he claims, and stands beside it to show you.
Tequesta|Buca Chequescha|tequesta|4,2,3|He hunts sea-cows, and lets the big ones go.
Charrua|Abayubá Zapi|uruguay|3,1,4|He came down the river to see how wide it could get.
Guarani|Kuarahy Mirĩ|parana_guazu|4,3,2|She threads the delta, where the islands float and the map does not help.
Querandi|Telomián|querandi|3,2,3|A plainsman; to him the sea is only more of it.
Tehuelche|Kaokelen|aonikenk|3,2,4|Seven feet tall, by the time the story reaches Lisbon.
Selknam|Halimink Tol|karukinka|3,1,3|Wind does not blow, he explains. It lives here.
Yaghan|Lakutaia Yamana|ushuaia|5,2,1|There has been a fire burning in her canoe since her grandmother's day.
Kawesqar|Kyewa Atap|kawesqar|5,2,2|He has never seen the same channel twice, nor lost one.
Chono|Talcapillan|guaitecas|5,2,1|Three planks and some sewing take her through the worst sea in the world.
Huilliche|Millaray Cuyen|chiloe|4,4,1|Potatoes, planks and a harbour in every weather.
Mapuche|Leftrarú Nahuel|penco|3,1,5|The Inca came as far as his river. They speak of it still, in Cuzco, quietly.
Chango|Camanchaca Ayllu|copiapo|5,2,1|He goes to sea on two blown-up sealskins, and thinks your ship excessive.
'''
WOMEN = ('Beatriz Moniz', 'Catalina Ruiz', 'Lucía Ferrer', 'Inês Carvalho', 'Despina of Galata', 'Sigrun Aslaksdatter', 'Mi Kyaw', 'Trịnh Thị Liễu', 'Isabel Charaima', 'Geske Ohlsen', 'Chiara Barbarano', 'Iraci Potyra', 'Suqayna of Qishn', 'Ix Kukum', 'Ix Chel Uaan', "Huareo's Ameya")
MEN = ()
here = os.path.dirname(os.path.abspath(__file__)); data = os.path.join(here, '../../godot/data')
ports = json.load(open(os.path.join(data, 'ports.json'), encoding='utf-8')); ports = ports if isinstance(ports, list) else ports['ports']
by = {p['id']: p for p in ports}
out, seen = [], set()
for line in T.strip().splitlines():
    f = [x.strip() for x in line.split('|')]
    nation, name, port, sk, bio = f[:5]
    assert port in by, line
    assert by[port]['nation'] == nation, (line, by[port]['nation'])
    nav, trade, gun = map(int, sk.split(','))
    words = [w.strip('.,:;!?').lower() for w in bio.split()]; words = [w for w in words if w in ('she', 'her', 'hers', 'he', 'his', 'him', 'daughter', 'widow', 'granddaughter', 'heir')]
    sex = 'f' if name in WOMEN or name not in MEN and any(w in ('she', 'daughter', 'widow', 'granddaughter') or w == 'her' for w in words) and 'he' not in words else 'm'
    cid = 'cap_%s_%d' % (port, sum(1 for o in out if o['port'] == port))
    c = dict(id=cid, name=name, nation=nation, port=port, nav=nav, trade=trade, gun=gun, bio=bio, sex=sex)
    if len(f) > 5: c['ship'], c['fee'] = f[5], int(f[6])
    out.append(c); seen.add(nation)
missing = sorted({p['nation'] for p in ports} - seen)
assert not missing, missing
assert len({c['name'] for c in out}) == len(out)
json.dump({"_doc": "Stage 2.39: captains with a name of their own, one or two to a nation. Written by tools/data/build_captains.py (the table is there): nav, trade, gun 1..5; ship and fee if they are not the usual ones. The rest who can be hired are made up as they are met (scripts/captains.gd).", "captains": out},
          open(os.path.join(data, 'captains.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('women:', ', '.join(c['name'] for c in out if c['sex'] == 'f'))
print(len(out), 'captains,', len(seen), 'nations')
