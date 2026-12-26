"""Stage 2.33: which things each culture has, and what they are for. A(cultures, name, how it is made, uses, its measures...): the same thing listed for several
cultures is built once and shared. uses, by a space, the first the main one:
  inside   sit table bed store shelf hearth cook water food light wall rug drink altar worship honour goods arms music play craft:<trade>
  outside  what the street plans ask for (stall mat_goods tree pots garden well fountain bench fire firewood goods timber planks fish_baskets fish_rack net_rack boat pitch_pot)
           and more: cart lamp_post animal sign shrine yard quay banner square fence grave
Everything here is of about 1502 or older where it stands: nothing of the Americas in the Old World or the other way round, no wheel, loom, metal or pottery among those who had none."""
import importlib
REG = {'europe': 'iberia venetia italy aegean france britain scotland lowlands hanse nordic rus', 'islam': 'ottoman maghreb mashriq arabia swahili', 'africa': 'guinea benin kongo khoikhoi', 'india': 'gujarat malabar maldives coromandel bengal burma siam malay java eastisles', 'east': 'vietnam ming joseon japan ryukyu ainu',
       'pacific': 'tonga fiji polynesia rapanui hawaii maori melanesia micronesia', 'latin': 'mexico maya andes manteno chango taino tierrafirme brazil patagonia mapuche', 'north': 'nwcoast chumash iroquois algonquian florida'}
REG = {k: v.split() for k, v in REG.items()}; REGION = {c: r for r, v in REG.items() for c in v}
KIND = {'wallcross': 'hang', 'chest': 'wall', 'shelf': 'wall', 'cupboard': 'wall', 'bed': 'wall', 'divan': 'wall', 'rackarms': 'wall', 'oven': 'wall', 'throne': 'wall', 'strings': 'wall', 'oars': 'wall', 'waterjar': 'wall', 'loom': 'wall', 'minbar': 'wall', 'mihrab': 'wall', 'iconostas': 'wall', 'smith': 'wall', 'regalia': 'wall', 'hanging': 'hang', 'picture': 'hang', 'pegs': 'hang', 'lantern': 'hang', 'sign': 'hang', 'spread': 'rug', 'pelt': 'rug', 'boards': 'wall', 'chandelier': 'lamp', 'jars': 'wall', 'sacks': 'wall', 'baskets': 'wall', 'hearth': {'wall': 'wall', 'tile': 'wall', 'russian': 'wall', 'stove': 'wall'}, 'fountain': {'wall': 'wall', 'spout': 'wall'}, 'bench': 'free', 'altar': {'side': 'wall', 'table': 'wall', 'rack': 'wall', 'latin': 'wall', 'shrine': 'wall'}, 'hamper': 'wall'}
L = []


def load():
    if not L:
        for r in REG:
            m = importlib.import_module('catalog.' + r)
            for cs, name, fn, uses, p in m.THINGS:
                w = cs.split(); inc = [c for c in w if c[0] != '-']; C = REG[r] if cs == 'all' or not inc else inc; C = [c for c in C if '-' + c not in w]
                for c in C: assert c in REG[r], (r, c, name)
                p = dict(p); k = p.pop('at', None) or KIND.get(fn, 'free')
                if isinstance(k, dict): k = k.get(p.get('kind', next(iter(k))), 'free')
                L.append((r, C, name, fn, uses.split(), k, p))
    return L


def maker():
    T = []
    def A(cs, name, fn, uses, **p): T.append((cs, name, fn, uses, p))
    return T, A
