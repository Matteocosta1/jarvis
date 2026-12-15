"""STL di BodyParts3D 3.0 (Kevin-Mattheus-Moerman/BodyParts3D) portati nel sistema del 4.0 (metri, Y in su), come OMF Atlas."""
import numpy as np, struct, json
REG = json.load(open('/home/claude/xray/fonti/OMFAtlas/public/models/facial/atlas.json'))['registration']
def leggi_stl(path):
    b = open(path, 'rb').read()
    if b[:5] == b'solid' and b'facet' in b[:400]:
        v = [list(map(float, l.split()[1:4])) for l in b.decode(errors='ignore').splitlines() if l.strip().startswith('vertex')]
        tri = np.array(v, np.float64)
    else:
        n = struct.unpack('<I', b[80:84])[0]
        dt = np.dtype([('n', '<f4', 3), ('v', '<f4', (3, 3)), ('a', '<u2')])
        tri = np.frombuffer(b, dt, n, 84)['v'].reshape(-1, 3).astype(np.float64)
    uni, inv = np.unique(np.round(tri, 5), axis=0, return_inverse=True)
    return uni, inv.reshape(-1, 3)
