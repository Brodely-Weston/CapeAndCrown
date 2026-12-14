"""
Stage 1.46: East Asia as it stood early in 1502 -- Ming China, Joseon Korea, the Japan of the Ashikaga shoguns and the
great clans, and the kingdom of Ryukyu. (Russia and the north stay off the map's peoples for now.)

    python tools/data/east_asia_ports.py   (then tools/data/shipyards.py, build_trade.py and tools/terrain/build_terrain.py)

Adds them to tools/terrain/ports_src.json (idempotent). What each makes and wants is in tools/data/build_trade.py.

East Asia early in 1502, briefly. Ming China under the Hongzhi Emperor kept the sea ban (haijin): private trade abroad
was forbidden, and foreign trade came only as tribute, each partner to its own port -- Ningbo for Japan, Fuzhou for
Ryukyu (since 1472), Guangzhou for the South Seas -- while the smugglers of Zhangzhou's Moon Harbour (Yuegang) and the
coasts of Fujian traded anyway. Beijing was the capital; Nanjing, up the Yangtze, kept its own ministries as the southern
capital. Joseon Korea was ruled by King Yeonsangun from Hanseong on the Han; Japanese ships were admitted only at the
three ports of Busanpo, Jepo and Yeompo, a trade the Sō of Tsushima held in their hands. Japan was at the start of
the Warring States: the Ashikaga shogun (Yoshizumi) sat in Kyoto with little power beyond it; the Hosokawa held the
capital's region and the port of Sakai, the Ōuchi the western end of the Inland Sea, Hakata and the Ming tally trade;
the Shimazu ruled Satsuma, the Matsura the islands off Hizen (and many a pirate), and in the east Ise Sōzui -- Hōjō
Sōun -- had taken Odawara in 1495. Ryukyu under King Shō Shin, at its height, was the middleman of all of them, its
ships at Fuzhou, Hakata, Malacca and Ayutthaya.

Flags (tools/flags/build_flags.py): the Japanese houses fly their kamon -- Ashikaga's two bars in a ring, Hosokawa's
nine stars, the Ōuchi lozenge, Shimazu's cross in a ring, Sō's four eyes, the Matsura three stars, the Hōjō three
scales; Ryukyu the Shō family's mitsudomoe on yellow (the colour of Ryukyu's ship banners); Ming the character 明 on
yellow; Joseon a command banner (令). The Chinese and Korean ones are reconstructions: neither state had a flag in the
modern sense.
"""
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'tools/terrain/ports_src.json')

CHINA = {"capital": ["rowboat", "shachuan", "wangkang", "fuchuan"], "port": ["rowboat", "shachuan", "wangkang", "fuchuan"],
         "village": ["rowboat", "wangkang"]}
KOREA = {"capital": ["rowboat", "jounseon", "maengseon"], "port": ["rowboat", "jounseon", "maengseon"], "village": ["rowboat", "jounseon"]}
JAPAN = {"capital": ["rowboat", "kenminsen", "sekibune", "kobaya"], "port": ["rowboat", "kenminsen", "kobaya", "sekibune"],
         "village": ["rowboat", "kobaya"]}
RYUKYU = {"capital": ["rowboat", "wangkang", "shachuan"]}
YARDS = {"Ming": CHINA, "Joseon": KOREA, "Ryukyu": RYUKYU}
for n in ("Ashikaga", "Hosokawa", "Ouchi", "Shimazu", "So", "Matsura", "Hojo"):
    YARDS[n] = JAPAN

# id: (name, nation, lon, lat, kind, blurb)
PORTS = {
    # ---- Ming China
    "nanjing": ("Nanjing", "Ming", 118.75, 32.08, "capital",
        "The southern capital, up the Yangtze: the Ming founder's walled city, its shipyards at Longjiang where Zheng He's "
        "fleets were built. Silk, porcelain, and the court's wants."),
    "guangzhou": ("Guangzhou", "Ming", 113.27, 23.12, "port",
        "Canton, up the Pearl River: the port where the South Seas' tribute missions land -- and where pepper and "
        "sappanwood come in."),
    "quanzhou": ("Quanzhou", "Ming", 118.6, 24.88, "port",
        "Zaitun of Marco Polo and Ibn Battuta, the great port of the Song and Yuan, quieter under the sea ban."),
    "yuegang": ("Yuegang", "Ming", 117.85, 24.42, "village",
        "Zhangzhou's Moon Harbour: smugglers' junks slip out of here to Luzon, Malacca and Japan whatever the ban says."),
    "fuzhou": ("Fuzhou", "Ming", 119.3, 26.06, "port",
        "Fujian's capital on the Min: since 1472 the port of the Ryukyu tribute ships."),
    "ningbo": ("Ningbo", "Ming", 121.55, 29.87, "port",
        "Up the Yong: the one port the Japanese tally ships may enter."),
    "hangzhou": ("Hangzhou", "Ming", 120.2, 30.25, "port",
        "Lin'an of the Southern Song, at the head of the Qiantang and the Grand Canal: silk and rice."),
    "shanghai": ("Shanghai", "Ming", 121.49, 31.24, "village",
        "A county town on the Huangpu, rich on the cotton cloth of Songjiang."),
    "dengzhou": ("Dengzhou", "Ming", 120.75, 37.82, "port",
        "Shandong's naval base on the strait to Liaodong."),
    "tianjin": ("Tianjin", "Ming", 117.2, 39.13, "port",
        "The garrison port on the Hai River, where the Grand Canal's grain barges meet the sea, below Beijing."),
    "qiongzhou": ("Qiongzhou", "Ming", 110.33, 20.04, "village",
        "Hainan's prefecture: aloeswood and pearls."),
    # ---- Joseon Korea
    "hanseong": ("Hanseong", "Joseon", 126.94, 37.54, "capital",
        "King Yeonsangun's capital on the Han, behind its walls and gates: ginseng, cotton cloth and the court's trade "
        "with Ming."),
    "busan": ("Busanpo", "Joseon", 129.04, 35.1, "port",
        "The largest of the three harbours open to the Japanese, with its Japan House (waegwan)."),
    "jepo": ("Jepo", "Joseon", 128.7, 35.13, "village",
        "Naeipo, the second of the three ports open to Japanese ships, crowded with Tsushima men."),
    "yeompo": ("Yeompo", "Joseon", 129.38, 35.52, "village",
        "The third port open to the Japanese, by Ulsan."),
    "jeju": ("Jeju", "Joseon", 126.52, 33.52, "village",
        "The island of horses and fishermen under Hallasan."),
    # ---- Japan
    "kyoto": ("Kyoto", "Ashikaga", 135.76, 34.95, "capital",
        "The emperor's and the shogun's city, still half in ruins from the Ōnin War, reached up the Yodo River: swords, "
        "lacquer, and the court's hunger for Chinese silk and books."),
    "obama": ("Obama", "Ashikaga", 135.75, 35.5, "village",
        "Wakasa's harbour on the Sea of Japan, Kyoto's back door."),
    "sakai": ("Sakai", "Hosokawa", 135.47, 34.57, "port",
        "The free merchant city behind its moat, run by its council of rich men, Hosokawa's port for the Ming trade."),
    "hyogo": ("Hyogo", "Hosokawa", 135.18, 34.68, "port",
        "The old port of the capital at the head of the Inland Sea."),
    "akamagaseki": ("Akamagaseki", "Ouchi", 130.94, 33.95, "capital",
        "The Ōuchi's port on the Kanmon strait, below their capital at Yamaguchi -- the richest house in the west."),
    "hakata": ("Hakata", "Ouchi", 130.4, 33.6, "port",
        "Japan's oldest gate to China and Korea, its merchants partners in the Ōuchi's tally ships."),
    "kagoshima": ("Kagoshima", "Shimazu", 130.56, 31.6, "capital",
        "The Shimazu's seat on its bay under the smoking Sakurajima."),
    "bonotsu": ("Bonotsu", "Shimazu", 130.23, 31.27, "port",
        "Satsuma's port for Ryukyu and the China coast."),
    "fuchu": ("Fuchu", "So", 129.29, 34.2, "capital",
        "Tsushima's harbour, the Sō lords' seat: all trade with Korea passes through their hands."),
    "hirado": ("Hirado", "Matsura", 129.55, 33.37, "capital",
        "The Matsura's island harbour off Hizen, home of sea-lords who were sometimes merchants and sometimes wakō."),
    "odawara": ("Odawara", "Hojo", 139.16, 35.25, "capital",
        "The castle town Ise Sōzui took in 1495, now the Hōjō's seat on Sagami Bay."),
    # ---- Ryukyu
    "naha": ("Naha", "Ryukyu", 127.67, 26.21, "capital",
        "King Shō Shin's harbour below Shuri castle, the crossroads of the eastern seas: Chinese silk and porcelain, "
        "Japanese swords, sulphur, and the pepper and sappanwood of Malacca and Siam."),
}

TERRAIN = {
    "nanjing": [{"op": "ramp", "r": 400, "slope": 0.01}],
    "guangzhou": [{"op": "ramp", "r": 350, "slope": 0.01}],
    "hanseong": [{"op": "ramp", "r": 300, "slope": 0.015}],
    "kyoto": [{"op": "ramp", "r": 300, "slope": 0.015}],
    "tianjin": [{"op": "ramp", "r": 300, "slope": 0.01}],
    "shanghai": [{"op": "ramp", "r": 250, "slope": 0.01}],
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
    print('ports_src.json: %d ports (%d in East Asia)' % (len(keep), len(PORTS)))


if __name__ == '__main__':
    main()
