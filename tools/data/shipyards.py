"""
Stage 1.35: every port's shipyard builds only its own nation's and region's ships. The yards were drawn up stage by
stage (tools/data/med_ports.py, africa_ports.py and the earlier hand lists in tools/terrain/ports_src.json); this
pass takes out the hulls a place would not have built in 1502 -- the Portuguese nau and barinel outside Iberia, the
caravels outside the Iberian and Ragusan yards, the Breton barque and pinnace in the Mediterranean, the Norse knarr in
Hamburg -- so the Ships tab (scripts/port_screen.gd) offers only the local types.

    python tools/data/shipyards.py      (after the port scripts; it edits ports_src.json and godot/data/ports.json)

Idempotent. The rules are by nation, optionally limited to the ports south of a latitude or east of a longitude.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
K = 1500.0     # world units per degree (ports.json positions; Stage 1.44: was 750)

# nation: [(types to drop, where)]; where = None (everywhere) or a test on (lon, lat)
RULES = {
    "Genoa": [(["lightCaravel", "caravelaRedonda", "nau", "galleon"], None)],
    "Venice": [(["caravelaRedonda", "nau"], None)],
    "Ragusa": [(["nau"], None)],
    "Netherlands": [(["caravelaRedonda"], None)],
    "Morocco": [(["lightCaravel", "barinel"], None)],
    "Tlemcen": [(["lightCaravel", "barinel"], None)],
    "Hanse": [(["knarr"], None)],
    # the French Mediterranean (Marseille, Naples) builds galleys and round ships, not the Atlantic barque and pinasse
    "France": [(["barque", "pinasse"], lambda lon, lat: lat < 44.5)],
    # Aragon's Italian islands and Taranto: no Portuguese barinels
    "Aragon": [(["barinel"], lambda lon, lat: lon > 5.0)],
}
# yards that should build a type they lack (nation, kind): [types]
ADD = {
    ("Genoa", "capital"): ["galiot"],
    ("Morocco", "port"): ["fusta"],
}


def apply(ports, lonlat):
    changed = 0
    for p in ports:
        lon, lat = lonlat(p)
        ships = list(p.get("ships", []))
        before = list(ships)
        for drop, where in RULES.get(p["nation"], []):
            if where is None or where(lon, lat):
                ships = [s for s in ships if s not in drop]
        for t in ADD.get((p["nation"], p.get("kind", "port")), []):
            if t not in ships:
                ships.append(t)
        if ships != before:
            p["ships"] = ships
            changed += 1
    return changed


def main():
    src_path = os.path.join(ROOT, "tools/terrain/ports_src.json")
    src = json.load(open(src_path, encoding="utf-8"))
    n1 = apply(src, lambda p: (p["lon"], p["lat"]))
    json.dump(src, open(src_path, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    out_path = os.path.join(ROOT, "godot/data/ports.json")
    out = json.load(open(out_path, encoding="utf-8"))
    n2 = apply(out, lambda p: (p["dock"][0] / K - 20.0, 36.0 - p["dock"][1] / K))
    json.dump(out, open(out_path, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    print("shipyards: %d ports changed in ports_src.json, %d in ports.json" % (n1, n2))


if __name__ == "__main__":
    main()
