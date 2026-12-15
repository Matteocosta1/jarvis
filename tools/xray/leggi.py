"""Legge le parti di BodyParts3D dai file di OMF Atlas (omf.bin, facial.bin) e dallo scheletro (skeleton.glb)."""
import json, struct, numpy as np, subprocess, os, tempfile
F = '/home/claude/xray/fonti/OMFAtlas/public/models/'
_omf = None; _fac = None
def omf():
    global _omf
    if _omf is None: _omf = (json.load(open(F + 'atlas.json'))['parts'], open(F + 'omf.bin', 'rb').read())
    return _omf
def facciali():
    global _fac
    if _fac is None: _fac = (json.load(open(F + 'facial/atlas.json'))['parts'], open(F + 'facial/facial.bin', 'rb').read())
    return _fac
def mesh(p, b):
    pos = np.frombuffer(b, np.float32, p['vertexCount'] * 3, p['positions']).reshape(-1, 3).astype(np.float64)
    idx = np.frombuffer(b, np.uint32, p['indexCount'], p['indices']).reshape(-1, 3).astype(np.int64)
    return pos, idx
def semplifica(pos, idx, quota):
    obiettivo = max(60, int(len(idx) * quota))
    if quota >= 1: return pos, idx
    d = tempfile.mkdtemp()
    with open(d + '/i.bin', 'wb') as f:
        f.write(struct.pack('<II', len(pos), len(idx))); f.write(pos.astype(np.float32).tobytes()); f.write(idx.astype(np.uint32).tobytes())
    subprocess.run([os.path.dirname(__file__) + '/semplifica', d + '/i.bin', d + '/o.bin', str(obiettivo)], check=True, stderr=subprocess.DEVNULL)
    b = open(d + '/o.bin', 'rb').read(); nv, nt = struct.unpack('<II', b[:8])
    p = np.frombuffer(b, np.float32, nv * 3, 8).reshape(-1, 3).astype(np.float64)
    i = np.frombuffer(b, np.uint32, nt * 3, 8 + nv * 12).reshape(-1, 3).astype(np.int64)
    return p, i
