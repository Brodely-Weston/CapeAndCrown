"""
Stage 1.48: Sweden and Finland as they stood early in 1502 -- and the Danish towns round them (Copenhagen and Malmö on
the Sound, Visby on Gotland), which the Baltic's routes pass.

    python tools/data/nordic_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

The North early in 1502, briefly. The Kalmar Union had broken again: in 1501 the Swedish council rose against King Hans
of Denmark, and the old regent Sten Sture took power once more in Stockholm (the queen held out in Stockholm castle
until 1502). Finland was simply the eastern half of the Swedish realm, governed from the castles of Åbo, Tavastehus and
Viborg; it had six towns, of which Åbo and Viborg were the great ones (the others Borgå, Rauma, Ulvsby and Nådendal).
Sweden's wealth was the iron and copper of Bergslagen, sold at Stockholm to Lübeck's and Danzig's merchants, with
butter, hides and furs; the Finnish and Swedish peasants sailed their own boats across to Stockholm and Reval. Denmark
held both shores of the Sound -- Scania with Malmö was Danish -- and took the Sound dues at Helsingør; Gotland and
Visby, long fallen from their Hanseatic greatness, were Danish too.

Flag (tools/flags/build_flags.py): Sweden's three gold crowns on blue -- the realm's banner (riksbaner) since Albrecht of
Mecklenburg's day, used by the Sture regents; the blue flag with the gold cross came only with Gustav Vasa after 1521.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

SWEDEN = {"capital": ["rowboat", "skuta", "cog", "hulk"], "port": ["rowboat", "skuta", "cog", "hulk"], "village": ["rowboat", "skuta"]}
DANISH_BALTIC = {"capital": ["rowboat", "skuta", "cog", "hulk"], "port": ["rowboat", "cog", "hulk"]}
YARDS = {"Sweden": SWEDEN, "Denmark": DANISH_BALTIC}

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- Sweden
    "stockholm": ("Stockholm", "Sweden", 18.07, 59.33, "capital",
        "The town on its island where Lake Mälaren meets the sea, under the castle of the Three Crowns: the regent Sten "
        "Sture's seat. Bergslagen's iron and copper, butter and hides go out to Lübeck and Danzig."),
    "kalmar": ("Kalmar", "Sweden", 16.37, 56.66, "port",
        "The key of the realm, its castle facing Danish Öland across the sound; the Union was sealed here in 1397."),
    "soderkoping": ("Söderköping", "Sweden", 16.32, 58.49, "village",
        "An old trading town of Östergötland at the head of Slätbaken."),
    "lodose": ("Nya Lödöse", "Sweden", 11.97, 57.72, "village",
        "Sweden's one window on the western sea, on the Göta älv between Danish Halland and Norwegian Bohuslän, "
        "founded in 1473."),
    "gavle": ("Gävle", "Sweden", 17.15, 60.67, "village",
        "The northern iron and salmon town at the Gavleån's mouth, the last port of Norrland."),
    # ---- Finland (the eastern half of the Swedish realm)
    "abo": ("Åbo", "Sweden", 22.27, 60.45, "port",
        "Turku, Finland's oldest and greatest town, with its cathedral and the castle at the Aura's mouth: butter, "
        "fish, furs and timber across to Stockholm and Reval."),
    "viborg": ("Viborg", "Sweden", 28.75, 60.71, "port",
        "Viipuri, the walled town under the castle at the head of its bay, the realm's bulwark against Muscovy, "
        "trading furs and wax with the Russians."),
    "borga": ("Borgå", "Sweden", 25.66, 60.38, "village",
        "Porvoo, one of Finland's six medieval towns, on its river by the old castle hill."),
    "rauma": ("Rauma", "Sweden", 21.51, 61.13, "village",
        "A small town of the Bothnian coast, chartered in 1442, round its Franciscan friary."),
    # ---- Denmark's Sound and Gotland
    "copenhagen": ("Copenhagen", "Denmark", 12.57, 55.68, "capital",
        "King Hans's town on the Sound: herring, oxen and horses out, salt, wine and cloth in; the Sound dues are "
        "taken at Helsingør up the strait."),
    "malmo": ("Malmö", "Denmark", 13.0, 55.6, "port",
        "Danish Scania's town across the Sound, beside the great herring markets of Skanör and Falsterbo."),
    "visby": ("Visby", "Denmark", 18.29, 57.64, "port",
        "Gotland's walled town of churches and warehouses, once the Hanse's queen of the Baltic, Danish since 1408."),
}

TERRAIN = {
    "stockholm": [{"op": "ramp", "r": 260, "slope": 0.015}],
    "copenhagen": [{"op": "ramp", "r": 300, "slope": 0.01}],
}


def main():
    src = json.load(open(SRC))
    keep = [p for p in src if p['id'] not in PORTS]
    for pid, (name, nation, lon, lat, kind, blurb) in PORTS.items():
        yard = YARDS[nation]
        ships = yard.get(kind) or yard.get("port") or yard.get("capital")
        q = {"id": pid, "name": name, "nation": nation, "lon": lon, "lat": lat, "blurb": blurb, "sells": [], "demand": {},
             "ships": ships, "big": kind == "capital", "kind": kind}
        if pid in TERRAIN:
            q["terrain"] = TERRAIN[pid]
        keep.append(q)
    json.dump(keep, open(SRC, 'w'), indent=1, ensure_ascii=False)
    print('ports_src.json: %d ports (%d in Sweden, Finland and the Sound)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
