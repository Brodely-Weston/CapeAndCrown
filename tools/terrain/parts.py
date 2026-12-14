"""
Stage 1.44: big data files are written in parts, so that no single file passes MAX_PART bytes (the repository takes
files of up to 25 MB, and the map keeps growing). The first part keeps the plain name (sea.dat), the others add a
number (sea_1.dat, sea_2.dat, ...); the list goes into the file's JSON, and the game joins the parts in order
(World.read_parts in godot/scripts/world.gd). A file that fits stays a single part, under its plain name.
"""
import os, re

MAX_PART = 20_000_000


def write_parts(out_dir, name, data):
    """Write `data` (bytes or a numpy array) as `name` plus numbered parts; returns the list of file names."""
    if hasattr(data, 'tobytes'):
        data = data.tobytes()
    stem, ext = os.path.splitext(name)
    pat = re.compile(re.escape(stem) + r'_(\d+)' + re.escape(ext) + '$')
    for f in os.listdir(out_dir):                      # the parts of an earlier, bigger build
        if pat.match(f):
            os.remove(os.path.join(out_dir, f))
    step = MAX_PART - MAX_PART % 64                   # parts break on a 64-byte boundary
    names = []
    for k, i in enumerate(range(0, max(len(data), 1), step)):
        nm = name if k == 0 else '%s_%d%s' % (stem, k, ext)
        with open(os.path.join(out_dir, nm), 'wb') as f:
            f.write(data[i:i + step])
        names.append(nm)
    return names
