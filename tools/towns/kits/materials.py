"""Stage 2.32: what the culture kits are made of. One table for all of them, so that a town of any culture draws from the same few
pictures (godot/assets/towns/cultures/textures/, painted by textures.py).
  c     colour (sRGB, 0..1) of what has no picture      tex  its picture      n  how deep its relief is
  m     metres one repeat of the picture covers         grain  the picture's grain follows the longer side of a board
  tint  a town may colour it house by house (walls of plaster and wash)"""


def T(tex, m, n=0.0, **k): return dict({'tex': tex, 'm': m, 'c': (1, 1, 1)}, **({'n': n} if n else {}), **k)
def C(r, g, b, **k): return dict({'c': (r, g, b), 'm': 1.0}, **k)


MATS = {
    # ---- walls
    'Plaster': T('plaster', 4.0, 0.2, tint=1), 'Limewash': T('limewash', 4.0, 0.2), 'Ochre': T('ochre', 4.0, 0.2), 'PinkWash': T('pinkwash', 4.0, 0.2), 'BlueWash': T('bluewash', 4.0, 0.2), 'GreyWash': T('greywash', 4.0, 0.2), 'RedWash': T('redwash', 4.0, 0.2),
    'Mud': T('mud', 4.0, 0.8), 'RedClay': T('redclay', 4.0, 0.8), 'MudBrick': T('mudbrick', 2.4, 0.8), 'Daub': T('daub', 3.0, 0.8),
    'Rubble': T('rubble', 3.0, 1.0), 'Fieldstone': T('fieldstone', 3.0, 1.0), 'Ashlar': T('ashlar', 3.2, 0.8), 'Sandstone': T('sandstone', 3.2, 0.8), 'Ablaq': T('ablaq', 3.2, 0.8), 'AblaqRed': T('ablaqred', 3.2, 0.8), 'WhiteStone': T('whitestone', 3.2, 0.7), 'Granite': T('granite', 3.6, 1.0),
    'CoralRag': T('coralrag', 3.0, 0.9), 'IncaStone': T('incastone', 3.6, 1.0), 'Basalt': T('basalt', 3.0, 1.0), 'Laterite': T('laterite', 2.6, 0.8), 'Brick': T('brick', 1.9, 0.7), 'BrickDark': T('brickdark', 1.9, 0.7), 'BrickYellow': T('brickyellow', 1.9, 0.7), 'BrickPink': T('brickpink', 1.9, 0.7), 'BrickGrey': T('brickgrey', 1.9, 0.6),
    # ---- timber
    'Wood': T('wood', 1.6, 0.6, grain=1), 'WoodDark': T('wooddark', 1.6, 0.6, grain=1), 'WoodGrey': T('woodgrey', 1.6, 0.6, grain=1), 'WoodPale': T('woodpale', 1.6, 0.6, grain=1), 'WoodRed': T('woodred', 1.6, 0.6, grain=1), 'Tarred': T('tarred', 1.6, 0.6, grain=1), 'Lacquer': C(0.60, 0.13, 0.10, rough=0.5), 'LacquerDark': C(0.33, 0.09, 0.08, rough=0.5), 'LacquerGreen': C(0.16, 0.36, 0.30, rough=0.5),
    'Carved': T('carved', 1.2, 1.0), 'CarvedTeak': T('carvedteak', 1.2, 1.0), 'Boards': T('boards', 2.0, 0.6), 'Floorboards': T('boards', 2.0, 0.5), 'Log': T('wood', 1.6, 0.6, grain=1), 'Door': T('door', 1.0, 0.7), 'Bark': T('bark', 1.6, 0.9), 'Birchbark': T('birchbark', 2.0, 0.5), 'ElmBark': T('elmbark', 2.2, 0.9),
    'LogWall': T('logwall', 1.8, 1.0), 'BoardsV': T('boardsv', 1.6, 0.7), 'BoardsRed': T('boardsred', 1.6, 0.7), 'WoodRedWall': T('boardsfalu', 1.6, 0.7), 'OchreBoards': T('boardsochre', 1.6, 0.7), 'WoodTar': T('boardstar', 1.6, 0.7), 'WoodGreyWall': T('boardsgrey', 1.6, 0.7), 'CarvedWall': T('carvedteak', 1.6, 0.9), 'LacquerWall': C(0.58, 0.15, 0.11, rough=0.55), 'OchreWash': T('ochre', 4.0, 0.2), 'Ablaqtr': T('ablaqtr', 2.4, 0.9), 'Sandal': C(0.45, 0.28, 0.17),
    # ---- reed, cane and leaf
    'Bamboo': T('bamboo', 1.4, 0.8), 'BambooPole': C(0.74, 0.64, 0.36), 'Weave': T('weave', 1.0, 0.8), 'WeaveDark': T('weavedark', 1.0, 0.8), 'ReedMat': T('reedmat', 1.6, 0.8), 'Reeds': T('reeds', 1.6, 0.9), 'PalmWall': T('palmwall', 1.6, 0.9), 'Wattle': T('wattle', 1.2, 1.0), 'Hide': T('hide', 2.4, 0.4),
    'Thatch': T('thatch', 2.4, 1.0), 'ThatchDark': T('thatchdark', 2.4, 1.0), 'ThatchGold': T('thatchgold', 2.4, 1.0), 'PalmThatch': T('palmthatch', 2.2, 1.0), 'GrassThatch': T('grassthatch', 2.2, 1.0), 'GrassWall': T('grassthatch', 1.6, 1.0), 'Leafy': T('leafy', 1.6, 1.0), 'Turf': T('turf', 3.0, 0.8), 'CypressBark': T('cypressbark', 1.6, 0.8),
    # ---- roofs
    'RoofTile': T('rooftile', 2.4, 1.0), 'RoofTileOld': T('rooftileold', 2.4, 1.0), 'PanTile': T('pantile', 2.4, 0.9), 'FlatTile': T('flattile', 1.8, 0.8), 'Slate': T('slate', 1.8, 0.7), 'StoneSlate': T('stoneslate', 2.2, 0.9), 'Shingle': T('shingle', 1.8, 0.8), 'TileGrey': T('tilegrey', 2.2, 1.0), 'TileGreen': T('tilegreen', 2.2, 1.0), 'TileYellow': T('tileyellow', 2.2, 1.0),
    'Lead': T('lead', 2.4, 0.4, rough=0.6), 'Copper': C(0.36, 0.56, 0.48, rough=0.6), 'Bronze': C(0.55, 0.40, 0.22, rough=0.45, metal=0.5), 'Gold': C(0.90, 0.68, 0.22, rough=0.35, metal=0.6), 'Terracotta': C(0.72, 0.39, 0.25), 'RidgeGrey': C(0.36, 0.37, 0.38), 'Mortar': C(0.86, 0.84, 0.78),
    # ---- floors
    'Slab': T('slab', 2.4, 0.6), 'TileFloor': T('tilefloor', 1.6, 0.4), 'Earth': T('earth', 3.0, 0.5), 'Tatami': T('tatami', 1.8, 0.4), 'Pebbles': T('pebbles', 1.6, 1.0), 'CoralGravel': T('coralgravel', 2.0, 0.7), 'Stucco': T('stucco', 4.0, 0.4), 'StuccoRed': T('stuccored', 4.0, 0.4), 'Grass': T('turf', 3.0, 0.5),
    # ---- the rest
    'Statue': C(0.52, 0.50, 0.44), 'Dark': C(0.10, 0.09, 0.09), 'Window': C(0.93, 0.88, 0.72), 'Paper': C(0.90, 0.87, 0.78), 'Iron': C(0.20, 0.20, 0.21, rough=0.6), 'Rope': C(0.62, 0.52, 0.36), 'Shell': C(0.90, 0.87, 0.80), 'Glaze': T('glaze', 1.0, 0.2, rough=0.3), 'BlueTile': T('bluetile', 1.2, 0.2, rough=0.35), 'Trim': T('trimstone', 2.0, 0.5), 'TrimWhite': C(0.90, 0.88, 0.82), 'Marble': C(0.88, 0.86, 0.80, rough=0.5),
    'White': C(0.92, 0.90, 0.85), 'Black': C(0.12, 0.11, 0.11), 'Red': C(0.66, 0.16, 0.13), 'Blue': C(0.20, 0.34, 0.54), 'Green': C(0.24, 0.42, 0.28), 'Yellow': C(0.86, 0.68, 0.26), 'Indigo': C(0.16, 0.20, 0.36), 'Purple': C(0.42, 0.18, 0.36), 'Teal': C(0.18, 0.46, 0.46), 'Linen': C(0.88, 0.84, 0.74), 'Bone': C(0.88, 0.85, 0.76), 'Leaves': C(0.32, 0.44, 0.20), 'Straw': C(0.80, 0.68, 0.38), 'Feather': C(0.80, 0.24, 0.18), 'Ember': C(0.95, 0.45, 0.15), 'Ash': C(0.36, 0.34, 0.32), 'Soil': C(0.36, 0.26, 0.18),
}
