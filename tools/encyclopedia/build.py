"""Stage 2.19: the texts of the encyclopedia (tools/encyclopedia/*.txt: one entry to a line, fields split by |) -> godot/data/encyclopedia.json.
    python tools/encyclopedia/build.py
Checks that everything in the game has its entry and every entry its picture. What the game itself says of a thing (its blurb, its figures) is not copied here: scripts/ui/encyclopedia.gd reads that from the
game's own data. An entry: [id, kind, name, group, when, text, picture].
"""
import json, os, re, sys
H = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(H, '../../godot'); J = lambda f: json.load(open(os.path.join(G, 'data', f), encoding='utf-8'))
ships, guns, goods, items, ports, mats = J('ships.json'), J('guns.json'), J('goods.json'), J('items.json'), J('ports.json'), J('materials.json'); bad = []


def lines(f):
    for l in open(os.path.join(H, f), encoding='utf-8'):
        if l.strip() and not l.startswith('#'): yield [x.strip() for x in l.split('|')]


REG = {'iberia': 'Iberia', 'italy': 'Italy and the Adriatic', 'north': 'Western Europe', 'isles': 'Western Europe', 'baltic': 'Scandinavia and the Baltic', 'russia': 'Russia', 'levant': 'Ottoman lands and Egypt', 'maghreb': 'North Africa', 'arabia': 'Arabia, the Gulf and the Horn',
       'guinea': 'West Africa', 'kongo': 'West Africa', 'cape': 'East and southern Africa', 'swahili': 'East and southern Africa', 'gujarat': 'India and Ceylon', 'india': 'India and Ceylon', 'siam': 'Mainland South-East Asia', 'java': 'Malaya, Sumatra and Java', 'spice': 'Borneo, the Philippines and the Moluccas',
       'china': 'China and Dai Viet', 'japan': 'Japan, Korea and Ryukyu', 'korea': 'Japan, Korea and Ryukyu', 'ryukyu': 'Japan, Korea and Ryukyu', 'ainu': 'Japan, Korea and Ryukyu', 'polynesia': 'Polynesia and Micronesia', 'aotearoa': 'Polynesia and Micronesia', 'melanesia': 'Melanesia',
       'northwest': 'Pacific North America', 'mexico': 'Mexico and the Maya lands', 'andes': 'The Andes', 'antilles': 'The Caribbean', 'main': 'Brazil and Tierra Firme', 'woodlands': 'Eastern North America', 'south': 'Patagonia and the far South'}
src = open(os.path.join(G, 'scripts/regions.gd'), encoding='utf-8').read(); src = src[src.index('const NATIONS'):src.index('const TUNES')]; OF = {}
for m in re.finditer(r'"(\w+)": \[(.*?)\]', src, re.S):
    for n in re.findall(r'"([^"]+)"', m.group(2)): OF[n] = m.group(1)
SHIPS = {'Portugal and Spain': 'barca bergantim lightCaravel barinel caravelaRedonda fusta nau galleon galley santisimaTrinidad', 'England, Scotland and France': 'crayer balinger bark greatShip birlinn nef barque pinasse carraque', 'The Baltic and the North': 'cog hulk buss knarr skuta femboring koch lodya ushkuy shnyaka',
         'The Mediterranean': 'fragata galiot galeaGrossa bastarda tarida naveLatina marciliana caramoussal feluca djerm caique galleass', 'The Indian Ocean': 'sambuk mtepe parao dhoni', 'South-East Asia': 'lancaran jong wangkang ghe korakora karakoa balangay', 'China, Korea and Japan': 'fuchuan shachuan kenminsen sekibune kobaya maengseon jounseon itaomachip',
         'The Pacific': 'tongiaki kaulua proa lakatoi wakataua masawa tomoko', 'The Americas': 'balsa tomol tluu acalli canoa chem twincanoe igara birchbark mishoon barkcanoe dalca wampo piragua', 'Boats': 'rowboat tubeboat'}
GOODS = {'Food, drink and supplies': 'food water wheat salt fish wine oil beer stockfish fruit dates caviar butter sago cassava cacao rice kelp sugar kava', 'Raw materials': 'timber tar wool leather coal furs wax cork cotton hemp rubber coir soap', 'Metals and minerals': 'iron tin lead copper silver gold sulfur alum',
         'Cloth and dyes': 'silk cloth linen calico tapa orchil kermes woad saffron indigo lac sappanwood cochineal brazilwood', 'Spices, drugs and scents': 'pepper spices cinnamon ginger malagueta mastic incense gum ambergris camphor ginseng aloeswood vanilla tobacco',
         'Luxuries and crafts': 'coral glass carpets ivory pearls gems porcelain lacquerware swords amber walrus tortoiseshell', 'Valuables of the oceans': 'cowries feathers pounamu shellmoney pots hawks horses'}
out = []; PICS = json.load(open(os.path.join(G, 'data/encyclopedia_pictures.json')))      # (made by pack.py)
def add(id, kind, name, group, when, text, pic):
    if pic.startswith('res:'):
        if not os.path.exists(os.path.join(G, pic[4:])): bad.append('no picture: %s %s' % (id, pic))
        pic = 'res://' + pic[4:]
    elif not pic.startswith('gun:'):
        if pic not in PICS: bad.append('no picture: %s %s' % (id, pic))
        pic = 'pic:' + pic
    if len(text) < 90: bad.append('short: ' + id)
    out.append([id, kind, name, group, when, text, pic])


def grouped(table, what):
    g = {}
    for k, v in table.items():
        for i in v.split():
            if i in g: bad.append('twice: ' + i)
            g[i] = k
    if set(g) != set(what): bad.append('groups and game differ: %s' % (set(g) ^ set(what)))
    return g


T = {a: (b, c) for a, b, c in lines('ships.txt')}; g = grouped(SHIPS, [k for k in ships if k != '_doc'])
for k in g: add('ship:' + k, 'ships', ships[k]['name'], g[k], T[k][0], T[k][1], 'res:assets/ships/%s.webp' % k)
A = {a: (b, c) for a, b, c in lines('arms.txt')}
for k in guns['guns']: add('gun:' + k, 'arms', guns['guns'][k]['name'], 'Guns', *A['gun:' + k], 'gun:' + k)
for k in guns['shot']: add('shot:' + k, 'arms', guns['shot'][k]['name'], 'Shot', *A['shot:' + k], 'res:assets/items/shot_%s.png' % k)
for k, m in guns['metals'].items(): add('metal:' + k, 'arms', m['name'], 'What guns are made of', *A['metal:' + k], 'gun:' + {'bronze': 'saker', 'iron': 'bombard', 'castiron': 'long12'}[m['family']] + ('' if m['rank'] == 1 else ':' + k))
for k, n in (('sword', 'Sword'), ('pike', 'Boarding pike'), ('axe', 'Boarding axe'), ('crossbow', 'Crossbow')): add('arm:' + k, 'arms', n, 'Side arms', *A['arm:' + k], 'arm_' + k)
W = {a: b for a, b in lines('goods.txt')}; g = grouped(GOODS, [k for k in goods if k != '_doc' and goods[k]['kind'] != 'trophy'])
for k in g: add('good:' + k, 'goods', goods[k]['name'], g[k], '', W[k], 'good_' + k)
X = {a: (b, c) for a, b, c in lines('misc.txt')}; CAT = {'food': 'Food', 'drink': 'Drink', 'medicine': 'Physic', 'chart': 'Charts'}
for k, v in items['items'].items():
    if v['cat'] in CAT: add('item:' + k, 'stores', v['name'], CAT[v['cat']], *X['item:' + k], 'res:assets/items/%s.png' % v.get('icon', k))
MAT = {'wood': 'Planking', 'sail': 'Sailcloth', 'rope': 'Rope', 'bottom': 'The bottom'}
for p, v in mats['parts'].items():
    for k, o in v['options'].items():
        q = k if (p, k) != ('rope', 'hemp') else 'tarred'           # (hemp is both a cloth and a rope)
        add('mat:%s:%s' % (p, k), 'building', o['name'], MAT[p], *X['mat:' + q], 'mat_' + (q if q != 'tarred' else 'riga'))
for k, n in (('captain', 'The captain'), ('novice', 'Novice sailors'), ('experienced', 'Experienced sailors'), ('veteran', 'Veteran sailors'), ('corsair', 'Corsairs'), ('slave', 'The enslaved')): add('crew:' + k, 'life', n, 'The people aboard', *X['crew:' + k], 'crew_' + k)
for k, p in (('scurvy', 'lemons'), ('fever', 'willow_bark'), ('flux', 'rhubarb'), ('wound', 'bandage')): add('ill:' + k, 'life', items['ills'][k]['name'], 'Ills and wounds', *X['ill:' + k], 'res:assets/items/%s.png' % p)
for r, n, t in lines('dress.txt'): add('dress:' + r, 'dress', n, 'Dress by region', 'c. 1500', t, 'dress_' + r)
PN = {}
for k, n, w, t in lines('peoples.txt'): PN[k] = n; add('people:' + k, 'peoples', n, REG[OF[k]], w, t, 'people_' + re.sub(r'\W', '_', k.lower()))
C = {a: b for f in ('ports_a.txt', 'ports_b.txt') for a, b in lines(f)}
HERE = {'The Atlantic islands': 'funchal laspalmas santacruz angra vila_franca santa_helena ribeira_grande', 'North Africa': 'ceuta asilah', 'West Africa': 'arguim elmina sao_tome', 'The Caribbean': 'santo_domingo puerto_plata',
        'Italy and the Adriatic': 'naples cagliari palermo messina syracuse malta taranto', 'Greece and the Levant': 'chios corfu zante nauplia monemvasia candia chania famagusta rhodes', 'Arabia, the Gulf and the Horn': 'suakin jeddah suez'}      # where a town stands, when that isn't where its rulers sit
WHERE = {i: k for k, v in HERE.items() for i in v.split()}; assert set(WHERE) <= set(C), set(WHERE) - set(C); PLACE = {'Ottoman lands and Egypt': 'Greece and the Levant'}
for p in ports: r = REG[OF[p['nation']]]; add('port:' + p['id'], 'places', p['name'], WHERE.get(p['id'], PLACE.get(r, r)), '', C[p['id']], 'port_' + p['id'])
TOPICS = [('carta', 'King Manuel and his Lisbon', 'Portugal and the sea', 'port_lisbon'), ('casa', 'The Casa da Índia', 'Portugal and the sea', 'good_pepper'), ('india_run', 'The India run', 'Portugal and the sea', 'res:assets/items/map_india.png'), ('volta', 'The volta do mar', 'Portugal and the sea', 'res:assets/ships/lightCaravel.webp'), ('tordesillas', 'The Treaty of Tordesillas', 'Portugal and the sea', 'res:assets/items/map_west.png'),
          ('navigation', 'Finding the way', 'Trade and knowledge', 'topic_astrolabe'), ('monsoon', 'The monsoon', 'Trade and knowledge', 'res:assets/ships/sambuk.webp'), ('ducat', 'The ducat', 'Trade and knowledge', 'topic_ducat'), ('hanse', 'The Hanse', 'Trade and knowledge', 'res:assets/ships/cog.webp'), ('printing', 'The printed book', 'Trade and knowledge', 'topic_book'), ('music', 'Music aboard and ashore', 'Trade and knowledge', 'topic_lute'),
          ('reconquest', 'Granada and the exiles', 'A changing world', 'port_malaga'), ('contact', 'The meeting of two worlds', 'A changing world', 'good_cassava'), ('slavery', 'Slavery and sugar', 'A changing world', 'port_elmina'),
          ('sea_ban', 'The Ming sea ban', 'Asia and the oceans', 'res:assets/ships/fuchuan.webp'), ('tribute', 'Tribute and tally', 'Asia and the oceans', 'res:assets/ships/kenminsen.webp'), ('wokou', 'The wakō', 'Asia and the oceans', 'res:assets/ships/kobaya.webp'), ('swahili', 'The Swahili towns', 'Asia and the oceans', 'port_kilwa'), ('polynesia', 'The settling of the Pacific', 'Asia and the oceans', 'res:assets/ships/kaulua.webp'), ('kula', 'The kula ring', 'Asia and the oceans', 'res:assets/ships/masawa.webp'), ('hiri', 'The hiri', 'Asia and the oceans', 'res:assets/ships/lakatoi.webp')]
M = J('currencies.json')['currencies']                        # (Stage 2.86: what is said of each there is its entry; where: the region of whoever strikes it)
for k, v in M.items(): add('coin:' + k, 'money', v['name'][0].upper() + v['name'][1:], REG[OF[v['nations'][0]]] if v['nations'] and v['nations'][0] in OF else 'Italy and the Adriatic', 'c. 1500', v['text'], 'res:assets/items/coin_%s.png' % k)
for k, n, g_, pic in TOPICS: add('topic:' + k, 'world', n, g_, *X['topic:' + k], pic)
used = {e[0] for e in out}; left = [k for k in X if k not in used and not k.startswith('mat:')]
if left: bad.append('unused: %s' % left)
CATS = [['ships', 'Ships'], ['arms', 'Weapons'], ['places', 'Places'], ['peoples', 'Peoples and states'], ['goods', 'Trade goods'], ['money', 'Moneys'], ['stores', 'Provisions, physic and charts'], ['building', 'Shipbuilding'], ['dress', 'Dress'], ['life', 'Life at sea'], ['world', 'The world of 1502']]
json.dump({'_doc': 'Stage 2.19: made by tools/encyclopedia/build.py from the texts beside it; change those. entries: [id, category, name, group, when, text, picture].', 'categories': CATS, 'entries': out}, open(os.path.join(G, 'data/encyclopedia.json'), 'w', encoding='utf-8', newline='\n'), ensure_ascii=False, separators=(',', ':'), indent=0)
print(len(out), 'entries,', sum(len(e[5].split()) for e in out), 'words;', {c[0]: sum(e[1] == c[0] for e in out) for c in CATS}); print('\n'.join(bad[:40]) if bad else 'all there'); print(len(bad), 'missing'); sys.exit(1 if bad else 0)
