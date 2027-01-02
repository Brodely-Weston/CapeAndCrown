"""Stage 2.86: the moneys of 1502 (godot/data/currencies.json): what each is, what it is worth, where it passes, and how its model is made.
Worth is in Venetian ducats (about 3.5 g of fine gold; silver is reckoned at roughly a tenth of gold's worth, 38 g to the ducat).
    python tools/data/build_currencies.py          then tools/items/build_coins.py for the models
"""
import json, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
C = {}


def c(id, name, plural, worth, nations, text, shape, ports=(), metal='gold'):
    C[id] = {'name': name, 'plural': plural, 'worth': worth, 'metal': metal, 'nations': nations.split(', ') if nations else [], 'ports': list(ports), 'text': text, 'shape': shape}


def coin(front, back, legend='', legend2='', d=24, **k): return dict(kind='coin', front=front, back=back, legend=legend, legend2=legend2, d=d, **k)


# ---- the one everybody knows
c('ducat', 'ducat', 'ducats', 1.0, 'Venice', "Struck in Venice since 1284 and never once debased, which is why a merchant in Cairo or Calicut will take it without biting it. Every other money is reckoned against it.",
  coin('figures', 'mandorla', 'S M VENETI DVX', 'SIT T XPE DAT', 21))
# ---- Iberia and the western sea
c('cruzado', 'cruzado', 'cruzados', 1.0, 'Portugal', "Gold of Guinea, struck in Lisbon with the crusader's cross on it: good metal, and worth a ducat all but a hair. It goes wherever the caravels do.",
  coin('shield5', 'cross_plain', 'EMANVEL R PORTVGALIE', 'ADIVTORIVM NOSTRVM', 22))
c('excelente', 'excelente', 'excelentes', 1.0, 'Castile', "The gold of Granada: the two sovereigns face to face under one crown, and an eagle over their arms. Made since 1497 to the ducat's own weight.",
  coin('faces', 'shield4', 'FERNANDVS ET ELISABET', 'SVB VMBRA ALARVM', 23))
c('croat', 'croat', 'croats', 0.085, 'Aragon', "The silver of Barcelona, with the king in profile and the long cross that gave it its name. Twelve or so to the ducat.",
  coin('head', 'cross_long', 'FERDINANDVS D G R', 'CIVITAS BARCINONA', 24), metal='silver')
c('tari', 'tarì', 'tarì', 0.077, '', "Sicily's silver. The name is older than any of the island's last five masters, and came with the Arabs. Thirteen make a ducat.",
  coin('eagle', 'shield4', 'FERDINANDVS SICILIE', 'REX ARAGONVM', 24), ['palermo', 'messina', 'syracuse', 'malta'], 'silver')
# ---- the Maghreb
c('square_dirham', 'square dirham', 'square dirhams', 0.045, 'Morocco, Tlemcen', "Silver cut square, as the Almohads cut it three hundred years ago, and the Maghreb has seen no reason to change. Three lines of writing, and not a picture on it.",
  dict(kind='square', lines=['ضرب', 'فاس', 'درهم'], lines2=['سكة', 'المغرب', 'فضة'], d=16), metal='silver')
c('dobla', 'Hafsid dobla', 'Hafsid doblas', 1.3, 'Hafsid', "A broad gold dinar of Tunis, with a square drawn in a circle and every corner of both filled with writing. Heavier than a ducat. The Christians call it a dobla.",
  coin('arabic_square', 'arabic_square', d=29, lines=['ضرب', 'تونس'], lines2=['دينار', 'الحفصي']))
# ---- Italy and the Adriatic
c('genovino', 'genovino', 'genovini', 1.0, 'Genoa', "Genoa's gold, with the city gate on it. It was first in the field, the same year as Florence's, and the Genoese will tell you by how many months.",
  coin('castle', 'cross_plain', 'DVX IANVENSIVM', 'CONRADVS REX', 21))
c('florin', 'florin', 'florins', 1.0, 'Florence', "The lily on one face, Saint John on the other, and no king anywhere. Half the gold coins of Europe are copies of it.",
  coin('lily', 'saint', 'FLORENTIA', 'S IOHANNES B', 21))
c('grosso', 'papal grosso', 'papal grossi', 0.1, 'Papal States', "Silver with the crossed keys of Saint Peter. Ten to the ducat, and the moneychangers by the Ponte know to the grain what each pope took out.",
  coin('keys', 'shield_tiara', 'ALEXANDER VI PONT', 'ALMA ROMA', 25), metal='silver')
c('carlino', 'carlino', 'carlini', 0.1, 'Naples', "Naples reckons everything by it: ten carlini to a ducat, by law. The crowns on it have changed hands a good deal faster than the coins.",
  coin('cross_potent', 'shield4', 'REX SICILIE IERV', 'HONOR REGIS', 26), ['naples', 'taranto'], 'silver')
c('grossetto', 'grossetto', 'grossetti', 0.025, 'Ragusa', "Ragusa's small silver, with Saint Blaise on it holding the town in his hand. Forty to the ducat, and welcome in every Turkish market up-country.",
  coin('saint', 'figures', 'S BLASIVS RAGVSII', 'TVTA SALVS', 20), metal='silver')
c('rhodian', 'Rhodian zecchino', 'Rhodian zecchini', 0.97, 'Hospitallers', "The Knights strike their gold as like to Venice's as they dare: a grand master kneels where the doge should. Changers in Alexandria take off a hair for it.",
  coin('figures', 'mandorla', 'MAGISTER RODI', 'SIT T XPE DATVS', 21))
c('forint', 'Hungarian forint', 'Hungarian forints', 1.02, 'Hungary', "Gold from the mines at Kremnica, and the finest in Christendom. Saint Ladislas stands on one side with his axe, and Our Lady sits on the other.",
  coin('saint', 'madonna', 'S LADISLAVS REX', 'WLADISLAI R VNGARIE', 21))
# ---- the North
c('angel', 'angel', 'angels', 1.45, 'England', "Saint Michael with his foot on the dragon, and a ship on the back with a cross for a mast. Six and eightpence: a lawyer's fee, and the king touches the sick with one.",
  coin('angel', 'ship', 'HENRIC DI GRA REX', 'PER CRVCEM TVA', 28))
c('unicorn', 'unicorn', 'unicorns', 0.95, 'Scotland', "A unicorn lying down with a crown about its neck, which the English say is the only way the Scots have ever caught one. Good gold.",
  coin('unicorn', 'sun', 'IACOBVS DEI GRACIA', 'EXVRGAT DEVS', 25))
c('philippus', 'Philippus guilder', 'Philippus guilders', 0.68, 'Netherlands', "Saint Philip, for the archduke's name, over the arms of Burgundy and Austria. Paler gold than a ducat, and every counting house in Antwerp has a chest of them.",
  coin('saint', 'shield4', 'SCE PHILIPPE INTERCEDE', 'PHS DEI GRA', 25))
c('ecu', 'écu au soleil', 'écus au soleil', 0.96, 'France', "The lilies of France under a crown, and a small sun above it. It was old King Louis who put the sun there. Nobody at court can now say why.",
  coin('shield_lily', 'cross_fleury', 'LVDOVICVS FRANCORVM', 'XPS VINCIT', 26))
c('gulden', 'Rhenish gulden', 'Rhenish gulden', 0.75, 'Hanse, Pomerania', "The electors on the Rhine agreed on this one between them, and agreed a little less gold in it each time they met. Still, every Hansa town reckons by it.",
  coin('saint', 'shields3', 'MON NOVA AVREA', 'RENENSIS', 23))
c('skilling', 'skilling', 'skillings', 0.025, 'Denmark, Norway', "King Hans's small silver, with his crowned initial. Forty or so to the ducat, in Copenhagen and in Bergen both.",
  coin('letter_h', 'cross_long', 'IOHANNES D G R DACIE', 'MONETA HAFNIENSIS', 22), metal='silver')
c('ortug', 'örtug', 'örtugar', 0.022, 'Sweden', "Three crowns on thin silver, struck in Stockholm, and some forty-five to the ducat. In the country they would as soon have the butter.",
  coin('crowns3', 'letter_s', 'MONETA STOCKHOLM', 'SCS ERICVS REX', 20), metal='silver')
c('hochmeister', 'Prussian groschen', 'Prussian groschen', 0.033, 'Teutonic Order', "The Order's silver: the grand master's arms on his long cross. Thirty to the ducat, if the changer is feeling honest.",
  coin('shield_cross', 'shield_cross', 'MAGISTER GENERALIS', 'HONOR MAGISTRI', 24), metal='silver')
c('livonian', 'Livonian schilling', 'Livonian schillings', 0.018, 'Livonia', "Riga's silver, with a good deal of something else in it. A cross on one side and the city's keys on the other.",
  coin('cross_plain', 'keys', 'MONETA RIGENSIS', 'MAGISTRI LIVONIE', 19), metal='silver')
c('half_groat', 'half-groat', 'half-groats', 0.016, 'Poland, Lithuania', "The crown on one side and the eagle on the other, and sixty to the ducat. Alexander is king in Cracow and grand duke in Vilnius, and his small change goes from the one to the other.",
  coin('crown', 'eagle', 'ALEXANDER', 'REGIS POLONIE', 19), metal='silver')
c('denga', 'denga', 'dengas', 0.0105, 'Muscovy', "A chip of silver the size of a fingernail, struck on flattened wire, so that none is round and half the writing is always off the edge. The horseman has a sword.",
  coin('horseman', 'russian', d=12, oval=0.78, lines=['КНЯЗЬ', 'ВЕЛИКИ', 'ИВАНЪ'], thick=1.3), metal='silver')
# ---- the Levant and the Red Sea
c('akce', 'akçe', 'akçes', 0.019, 'Ottoman, Crimea', "Small, thin, and very white. The sultan's armies are paid in it, a few a day to each man, and it takes some fifty to make a ducat.",
  coin('arabic', 'arabic', d=12, lines=['بايزيد'], lines2=['ضرب', 'قسطنطينية'], thick=0.9), metal='silver')
c('ashrafi', 'ashrafi', 'ashrafis', 0.96, 'Mamluk', "Sultan Barsbay made it to drive the ducat out of Egypt, and to do so made it the ducat's own weight. Both are still here.",
  coin('arabic', 'arabic', d=20, lines=['السلطان', 'ضرب القاهرة'], lines2=['الاشرف'], ropes=True))
c('amole', 'amole', 'amoles', 0.05, 'Ethiopia', "A bar of salt cut from the plain below the mountains and bound with a strip of reed. It is money here, and dearer with every day's march from the sea. Keep it dry.",
  dict(kind='salt'), metal='salt')
c('tahirid', 'dirham of Aden', 'dirhams of Aden', 0.03, 'Tahirid, Adal, Kathiri, Mahra', "The sultan's silver, thin enough to bend between the fingers. It passes on both shores of the gulf.",
  coin('arabic_circle', 'arabic_circle', d=23, lines=['ضرب', 'عدن'], lines2=['الملك', 'الظافر'], thick=0.8), metal='silver')
c('larin', 'larin', 'larins', 0.125, 'Hormuz, Jabrid, Mushasha', "Not a coin at all, by the look of it, but a length of silver wire bent double and stamped at the end. Nobody has ever clipped one without its showing.",
  dict(kind='larin'), metal='silver')
# ---- Africa
c('gold_dust', 'mithqal of gold dust', 'mithqals of gold dust', 1.25, 'Mali', "Gold out of the rivers inland, weighed against seeds and kept in the quill of a feather. It was never struck by anybody, and every king on earth would like to.",
  dict(kind='quill'), ['sofala'])
c('manilla', 'manilla', 'manillas', 0.03, 'Benin', "A bracelet of brass or copper, open at one side, with flared ends. The smiths of Benin melt it down for the oba's work, and until they do it is money.",
  dict(kind='manilla'), metal='copper')
c('nzimbu', 'kofu of nzimbu', 'kofus of nzimbu', 0.4, 'Kongo', "A basket of small grey shells from the island off Luanda, where only the king's women may dive for them. He owns the mint, one might say, and it is the sea.",
  dict(kind='shells', shell='olive', holder='basket'), metal='shell')
c('kilwa', 'purse of Kilwa coppers', 'purses of Kilwa coppers', 0.35, 'Kilwa, Swahili, Mombasa, Malindi, Mogadishu', "A hundred little copper coins of the sultans of Kilwa. Each has a rhyme on it: the line on the one side finishes on the other.",
  dict(kind='purse', lines=['ضرب', 'كلوة']), metal='copper')
# ---- India
c('mahmudi', 'mahmudi', 'mahmudis', 0.145, 'Gujarat, Samma', "The silver of Sultan Mahmud, and everybody's silver from Diu to Cambay. Thick, small and heavy, like most good things.",
  coin('arabic', 'arabic', d=16, lines=['محمود', 'شاه'], lines2=['السلطان'], thick=3.2), metal='silver')
c('tanka', 'Bahmani tanka', 'Bahmani tankas', 0.29, 'Ahmadnagar, Bijapur', "A broad silver piece of the Bahmani sultans. There is hardly a sultan left to speak of: his governors have shared the kingdom out. But the silver is still good.",
  coin('arabic_circle', 'arabic_square', d=27, lines=['محمود شاه', 'البهمني'], lines2=['ضرب', 'بيدر'], thick=2.4), metal='silver')
c('pagoda', 'pagoda', 'pagodas', 0.92, 'Vijayanagara, Kolathiri', "A bead of gold no wider than a fingertip, with a god and his consort sitting on it. They call it varaha here. The Portuguese say pardao, and give three hundred and sixty reais.",
  coin('seated', 'nagari', d=13, lines=['श्री', 'प्रताप'], thick=3.4))
c('fanam', 'fanam', 'fanams', 0.052, 'Calicut, Cochin, Venad', "The smallest gold there is: one could lose a week's wages under a thumbnail. Changers count them by spilling them over a board with a hundred little holes in it.",
  coin('dots_boar', 'dots_lines', d=8, thick=1.0))
c('massa', 'massa', 'massas', 0.02, 'Kotte, Jaffna', "Ceylon's copper: a king standing who might be any king, and a bull or a seated king on the back. No one has troubled to change the pattern in three hundred years.",
  coin('stick_king', 'bull', d=20, thick=2.6), metal='copper')
c('cowries', 'kotta of cowries', 'kottas of cowries', 0.45, 'Maldives, Gajapati', "Twelve thousand little shells sewn up in a bundle of coconut leaf. They grow in the sea at Male and nowhere else so well, and half of Bengal does its shopping with them.",
  dict(kind='shells', shell='cowrie', holder='leaf'), metal='shell')
c('bengal_tanka', 'Bengal tanka', 'Bengal tankas', 0.28, 'Bengal, Arakan', "Sultan Husain Shah's silver, full of chop marks: every banker it has passed through has put his own little punch in it, to say he was satisfied.",
  coin('arabic', 'arabic', d=29, lines=['حسين شاه', 'السلطان'], lines2=['ضرب', 'فتح اباد'], chops=6, thick=2.2), metal='silver')
c('ganza', 'viss of ganza', 'viss of ganza', 0.09, 'Pegu', "A cake of lead and copper run together in the sand. Anybody in Pegu may cast it who pleases, so the buyer brings a man along who understands it.",
  dict(kind='ganza'), metal='lead')
# ---- the East
c('pod_duang', 'pod duang', 'pod duang', 0.38, 'Ayutthaya, Cambodia', "A bar of silver hammered round on itself until it is nearly a ball, with the king's mark punched on top. It rolls. That is the one thing to be said against it.",
  dict(kind='bullet'), metal='silver')
c('pitis', 'string of tin pitis', 'strings of tin pitis', 0.28, 'Malacca, Patani', "A thousand little coins cast in tin from up the river, on a rattan string. The sultan's name is on each. So soft that they break if one drops them.",
  dict(kind='string', lines=['سلطان'], hole='none', n=46, col='tin'), metal='tin')
c('mas', 'mas of Pasai', 'mas of Pasai', 0.12, 'Pasai, Aceh, Pedir, Aru, Barus', "Gold as thin as a leaf and as small as a lentil, with a sultan's name in letters one wants a glass to read. A purse of pepper buys a purse of these.",
  coin('arabic', 'arabic', d=10, lines=['السلطان'], lines2=['العادل'], thick=0.7))
c('picis', 'string of picis', 'strings of picis', 1.0, 'Demak, Tuban, Gresik, Majapahit, Palembang, Sunda, Bali, Brunei, Champa', "Chinese cash, a thousand to the string. Ming keeps it at home by law, which is why there is so much of it here. All Java pays its taxes in them.",
  dict(kind='string', cast='永樂通寶', n=60, col='bronze'), metal='copper')
c('hong_duc', 'string of Hồng Đức cash', 'strings of Hồng Đức cash', 0.62, 'DaiViet', "Six hundred to the string, cast under the old emperor and very well cast: one may tell them from the Chinese by their being better.",
  dict(kind='string', cast='洪德通寶', n=44, col='brass'), metal='copper')
c('piloncito', 'gold barter ring', 'gold barter rings', 1.4, 'Butuan, Cebu, Sulu', "A hollow ring of island gold, as thick as a finger. They wear them in the ears and weigh them in the scales, and the one is as good a purse as the other.",
  dict(kind='ring'))
c('tael', 'tael of silver', 'taels of silver', 0.98, 'Ming', "An ounce and a third of fine silver cast in a little boat, and cut up with shears when one needs change. The emperor's paper is worth nothing and his copper is short. This is what people take.",
  dict(kind='sycee'), metal='silver')
c('seko', 'string of Ryukyu cash', 'strings of Ryukyu cash', 0.45, 'Ryukyu', "Cast at Naha in the name of the king's own reign, for a kingdom that lives by other men's goods. Small and rather rough.",
  dict(kind='string', cast='世高通寶', n=36, col='brown'), metal='copper')
c('eiraku', 'string of eiraku-sen', 'strings of eiraku-sen', 0.1, 'Ashikaga, Hosokawa, Ouchi, Shimazu, So, Matsura, Hojo, Kakizaki', "A hundred to the string, and ninety-six by custom. Ming made them for Japan, and Japan, having tried making her own, prefers to buy her money ready-made.",
  dict(kind='string', cast='永樂通寶', n=30, col='bronze'), metal='copper')
c('cotton_bolt', 'bolt of five-seung cotton', 'bolts of five-seung cotton', 0.3, 'Joseon', "Thirty-five feet of plain cotton, woven to the government's own count. The court has tried coin and it has tried paper. The people thank it kindly, and go on paying in cloth.",
  dict(kind='bolt'), metal='cloth')
# ---- the New World and the islands
c('cacao', 'zontle of cacao beans', 'zontles of cacao beans', 0.25, 'Aztec, Totonac, Huastec, Coatzacualco, Chontal, Champoton, Campeche, Ecab, Cozumel, Chetumal', "Four hundred beans, counted by twenties. A rabbit is ten of them, in some markets. There are men who make false ones out of wax and dough, so look at them closely. It can also be drunk.",
  dict(kind='beans'), metal='beans')
c('tajadera', 'copper axe-money', 'copper axe-monies', 0.11, 'Zapotec', "Beaten copper in the shape of an axe with a wide, curling blade, and far too thin to cut anything. In Oaxaca it is money, and buys what money does.",
  dict(kind='tajadera'), metal='copper')
c('axe_packet', 'packet of axe-monies', 'packets of axe-monies', 0.16, 'Manteno', "A bundle of copper leaves cut like axe heads, tied up by tens. The balsa traders carry them up and down the coast with their red shell.",
  dict(kind='axes'), metal='copper')
c('olivella', 'string of olivella beads', 'strings of olivella beads', 0.06, 'Chumash', "Little discs ground from the shell of the purple olive, measured by winding the string about the hand. The island people do nothing else all winter.",
  dict(kind='beads', cols=['e9e2d2', 'd8cfc0', 'cdbfc6'], n=90, size=0.75), metal='shell')
c('tafuliae', "tafuli'ae", "tafuli'ae", 0.6, 'Malaita', "Ten strings of red, white and black shell, each bead drilled and ground by hand on the islands the Langalanga people built for themselves in the lagoon. So many of them, and one has a wife.",
  dict(kind='strands', cols=['a8442e', 'ece4d2', '2c2624', 'c77d52']), metal='shell')
c('poata', 'poata', 'poatas', 0.5, 'New Georgia', "A ring sawn out of the shell of a giant clam with a cord and wet sand. The yellower the stain at the edge, the older the shell, and the more it will fetch.",
  dict(kind='clamring'), metal='shell')

BARTER = {
 'nations': 'Jolof, Sapes, Kru, Khoikhoi, Ternate, Tidore, Banda, Hitu, Ainu, Tonga, Fiji, Samoa, Society Islands, Hawaii, Maui, Oahu, Maori, Pohnpei, Kosrae, Chamorro, Motu, Kiriwina, Dobu, Efate, Kanak, Rarotonga, Tuamotu, Marquesas, Mangareva, Rapa Nui, Haida, Makah, Cueva, Inca, Xaragua, Higuey, Boriken, Jamaica, Cuba, Lucayans, Kalinago, Calusa, Tocobaga, Pech, Veragua, Arua, Potiguara, Caete, Tupinamba, Tupiniquim, Carijo, Iere, Guaiqueri, Cumanagoto, Caquetio, Anu, Tairona, Kalamari, Beothuk, Mikmaq, Innu, Stadacona, Hochelaga, Wabanaki, Wampanoag, Lenape, Chesapeake, Roanoke, Guale, Timucua, Tequesta, Charrua, Guarani, Querandi, Tehuelche, Selknam, Yaghan, Kawesqar, Chono, Huilliche, Mapuche, Chango'.split(', '),
 'ports': ['torshavn', 'hafnarfjordur', 'vardo'],
}
P = json.load(open(os.path.join(ROOT, 'godot/data/ports.json')))
seen = {}
for k, v in C.items():
    for n in v['nations']:
        assert n not in seen, (n, k); seen[n] = k
for n in BARTER['nations']:
    assert n not in seen, n; seen[n] = 'barter'
missing = {p['nation'] for p in P} - set(seen); assert not missing, missing
print('not a nation with ports:', set(seen) - {p['nation'] for p in P})
for i in BARTER['ports'] + [q for v in C.values() for q in v['ports']]: assert any(p['id'] == i for p in P), i
D = {
 '_doc': "Stage 2.86: the moneys of 1502 (scripts/money.gd; written by tools/data/build_currencies.py, which is the place to change the list). worth: in ducats, before the day's rate. nations, ports: where it is the money of the place (a port goes before its nation). barter: where there is none, and goods go for goods. shape: for tools/items/build_coins.py (models in assets/coins).",
 'currencies': C, 'barter': BARTER,
}
json.dump(D, open(os.path.join(ROOT, 'godot/data/currencies.json'), 'w'), ensure_ascii=False, indent=1)
print(len(C), 'moneys;', sum(1 for p in P if p['id'] in BARTER['ports'] or p['nation'] in BARTER['nations']), 'of', len(P), 'ports barter')
