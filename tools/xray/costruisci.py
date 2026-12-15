"""Costruisce xray/testa.bin per gli X-RAY del mockup JARVIS (15 dic 2026).
Dati: BodyParts3D, © The Database Center for Life Science: 4.0 (CC BY 4.0) da OMF Atlas per testa, cervello, occhi, pelle;
3.0 (CC BY-SA 2.1 JP) per i muscoli del viso (OMF Atlas, registrati sul 4.0) e le ossa della mano (OrganUI skeleton-3d).
Formato: 'XRAY' + uint32 lunghezza dell'intestazione JSON + JSON + i blocchi (ognuno allineato a 4 byte), tutto in gzip.
Per ogni strato: posizioni int16 (nel riquadro dell'intestazione), peso della mandibola uint8, indici uint16 o uint32."""
import sys, json, struct, gzip, math, numpy as np
sys.path.insert(0, '/home/claude/xray/strumenti')
from leggi import omf, facciali, mesh, semplifica

P, B = omf()
PF, BF = facciali()
CENTRO = np.array([0.0, 1.625, 0.0])          # il centro della testa: tutto è spostato qui (metri)


def parti(filtro, quota=1.0, fonte=None):
    lista, buf = fonte or (P, B)
    out = []
    for p in lista:
        if filtro(p):
            pos, idx = mesh(p, buf)
            pos, idx = semplifica(pos, idx, quota)
            out.append((p['name'], pos - CENTRO, idx))
    return out


# ── la mandibola: il perno (i condili) e il peso di ogni vertice ──
mand = [x for x in P if x['name'] == 'Mandible'][0]
mp, _ = mesh(mand, B); mp = mp - CENTRO
dietro = mp[mp[:, 2] < mp[:, 2].min() + 0.025]
cond = dietro[dietro[:, 1] > np.percentile(dietro[:, 1], 92)]
PERNO = np.array([0.0, cond[:, 1].mean(), cond[:, 2].mean()])
LABBRA = [x for x in P if x['name'] == 'Lip'][0]
lp, _ = mesh(LABBRA, B); lp = lp - CENTRO
# la linea della bocca: dal perno all'angolo delle labbra (il punto medio delle labbra in altezza)
BOCCA = np.array([0.0, (lp[:, 1].min() + lp[:, 1].max()) / 2, lp[:, 2].max()])
ANG_BOCCA = math.atan2(BOCCA[1] - PERNO[1], BOCCA[2] - PERNO[2])
print('perno', PERNO.round(4), 'bocca', BOCCA.round(4), 'angolo', round(math.degrees(ANG_BOCCA), 1))


def liscio(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def peso_molle(pos):
    """quanto un vertice dei tessuti molli segue la mandibola: sotto la linea della bocca e davanti al perno, non il collo"""
    d = pos - PERNO
    ang = np.arctan2(d[:, 1], d[:, 2])
    sotto = 1 - liscio(ANG_BOCCA - math.radians(7), ANG_BOCCA + math.radians(3), ang)
    collo = liscio(math.radians(-100), math.radians(-62), ang)          # sotto il mento, verso la gola: meno
    avanti = liscio(-0.012, 0.012, d[:, 2])
    largo = 1 - liscio(0.055, 0.075, np.abs(pos[:, 0]))
    return np.clip(sotto * collo * avanti * largo, 0, 1)


def strato(nome, pezzi, pesi=None):
    """unisce i pezzi in una geometria; pesi: funzione(nome_pezzo, pos) -> pesi 0..1"""
    pos, idx, jaw, nomi, base = [], [], [], [], 0
    for n, p, i in pezzi:
        pos.append(p); idx.append(i + base); base += len(p)
        jaw.append(pesi(n, p) if pesi else np.zeros(len(p)))
        nomi.append(n)
    return {'nome': nome, 'pos': np.vstack(pos), 'idx': np.vstack(idx), 'jaw': np.concatenate(jaw), 'pezzi': nomi,
            'conta': [len(p) for _, p, _ in pezzi]}


def pesi_ossa(n, p):
    if n == 'Mandible' or (n.endswith('tooth') and ' lower ' in f' {n} '): return np.ones(len(p))
    return np.zeros(len(p))


DENTI_SOTTO = lambda x: x['group'] == 'teeth'
cranio = parti(lambda x: x['group'] == 'bones' and x['name'] != 'Hyoid bone')
cranio += parti(DENTI_SOTTO, 0.45)
cranio += parti(lambda x: x['group'] == 'neck' and 'disk' not in x['name'].lower(), 0.55)

CERVELLO = ['gyrus', 'lobule', 'lobe', 'Cerebellum', 'Pons', 'Medulla oblongata', 'Midbrain', 'Corpus callosum', 'Insula',
            'Thalamus', 'Hippocampus', 'Caudate nucleus', 'Putamen', 'Lateral ventricle']
cervello = parti(lambda x: x['group'] == 'brain' and any(k.lower() in x['name'].lower() for k in CERVELLO), 0.45)

OCCHI = ['sclera', 'cornea', 'iris', 'lens', 'vitreous']
occhi = parti(lambda x: x['group'] == 'eyes' and any(k in x['name'].lower() for k in OCCHI) and 'suspensory' not in x['name'].lower(), 0.55)

muscoli = parti(lambda x: True, 0.085, (PF, BF))
muscoli += parti(lambda x: x['group'] == 'muscles' and any(k in x['name'].lower() for k in ['sternocleidomastoid', 'rectus', 'oblique', 'levator palpebrae']) and 'capitis' not in x['name'].lower(), 0.5)

pelle = parti(lambda x: x['name'] == 'Skin')
capelli = parti(lambda x: x['name'] == 'Hair of head', 0.7)
sopracciglia = parti(lambda x: x['name'] == 'Eyebrow', 0.25)
labbra = parti(lambda x: x['name'] == 'Lip', 0.7)
sclere = parti(lambda x: x['group'] == 'eyes' and 'sclera' in x['name'].lower(), 0.5)
iridi = parti(lambda x: x['group'] == 'eyes' and 'iris' in x['name'].lower(), 0.8)

STRATI = [strato('cranio', cranio, pesi_ossa), strato('cervello', cervello), strato('occhi', occhi),
          strato('muscoli', muscoli, lambda n, p: peso_molle(p)), strato('pelle', pelle, lambda n, p: peso_molle(p)),
          strato('capelli', capelli), strato('sopracciglia', sopracciglia), strato('labbra', labbra, lambda n, p: peso_molle(p)),
          strato('sclere', sclere), strato('iridi', iridi)]

# ── la mano destra (scheletro OrganUI, BodyParts3D 3.0): rimessa in piedi, dita in su, palmo verso la fotocamera ──
g = open('/home/claude/xray/fonti/skeleton-3d/public/models/skeleton.glb', 'rb').read()
L = struct.unpack('<I', g[12:16])[0]; J = json.loads(g[20:20 + L]); BIN = g[20 + L + 8:]
MANO = ['scaphoid', 'lunate', 'triquetral', 'pisiform', 'trapezium', 'trapezoid', 'capitate', 'hamate', 'metacarpal', 'phalanx']
ossa = []
for nd in J['nodes']:
    n = nd.get('name', '')
    if not n.startswith('right-') or not any(k in n for k in MANO) or 'toe' in n: continue
    pr = J['meshes'][nd['mesh']]['primitives'][0]
    a = J['accessors'][pr['attributes']['POSITION']]; bv = J['bufferViews'][a['bufferView']]
    st = bv.get('byteStride', 12); off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    raw = np.frombuffer(BIN, np.uint8, a['count'] * st, off).reshape(a['count'], st)
    pos = raw[:, :12].copy().view(np.float32).reshape(-1, 3).astype(np.float64)
    ai = J['accessors'][pr['indices']]; bi = J['bufferViews'][ai['bufferView']]
    dt = {5123: np.uint16, 5125: np.uint32}[ai['componentType']]
    idx = np.frombuffer(BIN, dt, ai['count'], bi.get('byteOffset', 0) + ai.get('byteOffset', 0)).reshape(-1, 3).astype(np.int64)
    if 'translation' in nd or 'rotation' in nd or 'scale' in nd: print('ATTENZIONE: nodo con trasformazione', n, nd)
    ossa.append((n, pos, idx))
allp = np.vstack([p for _, p, _ in ossa])
carpo = np.vstack([p for n, p, _ in ossa if not any(k in n for k in ['metacarpal', 'phalanx'])]).mean(0)
punta_medio = [p for n, p, _ in ossa if n == 'right-middle-finger-distal-phalanx'][0].mean(0)
pollice = [p for n, p, _ in ossa if n == 'right-thumb-distal-phalanx'][0].mean(0)
mignolo = [p for n, p, _ in ossa if n == 'right-little-finger-proximal-phalanx'][0].mean(0)
su = punta_medio - carpo; su /= np.linalg.norm(su)
lato = pollice - mignolo; lato -= su * lato.dot(su); lato /= np.linalg.norm(lato)
fuori = np.cross(lato, su)                      # la normale del palmo (o del dorso: si controlla sotto)
Rm = np.vstack([lato, su, fuori])               # righe: x, y, z nuovi
ossa = [(n, (p - carpo) @ Rm.T, i) for n, p, i in ossa]
lungh = (punta_medio - carpo).dot(su)
K = 0.150 / lungh                               # lo scheletro di OrganUI non è in metri: la mano vera, dal carpo alla punta del medio ~15 cm
ossa = [(n, p * K, i) for n, p, i in ossa]
print('mano: lunghezza carpo→punta', round(lungh * 100, 1), '→ 15 cm (×', round(K, 3), '), ossa', len(ossa))
# le capsule della carne: per ogni osso lungo l'asse principale, i due capi e il raggio
capsule = []
for n, p, _ in ossa:
    if not any(k in n for k in ['metacarpal', 'phalanx']): continue
    c = p.mean(0); u, s, vt = np.linalg.svd(p - c); ax = vt[0]; t = (p - c) @ ax
    a, b = c + ax * t.min(), c + ax * t.max()
    if a[1] > b[1]: a, b = b, a
    r = {'metacarpal': 0.0125, 'proximal': 0.0098, 'middle': 0.0088, 'distal': 0.0080}
    rad = next(v for k, v in r.items() if k in n)
    if 'thumb' in n: rad *= 1.12
    capsule.append([*a.round(4), *b.round(4), rad])
mano = strato('mano', [(n, p, i) for n, p, i in ossa])

# ── le etichette: dove si ancora la riga (il vertice del pezzo più vicino al suo centro) ──
ETICHETTE = [  # strato, pezzo, nome in italiano
    ('cranio', 'Frontal bone', 'Osso frontale'), ('cranio', 'Left parietal bone', 'Osso parietale'),
    ('cranio', 'Right temporal bone', 'Osso temporale'), ('cranio', 'Left zygomatic bone', 'Osso zigomatico'),
    ('cranio', 'Right maxilla', 'Mascella'), ('cranio', 'Mandible', 'Mandibola'), 
    ('cervello', 'Left superior frontal gyrus', 'Lobo frontale'), 
    ('cervello', 'Cerebellum', 'Cervelletto'), ('cervello', 'Left middle temporal gyrus', 'Lobo temporale'),
    ('muscoli', 'Right temporalis', 'Muscolo temporale'), ('muscoli', 'Superficial part of left masseter', 'Massetere'),
    ('muscoli', 'Orbicularis oris', 'Orbicolare della bocca'), ('muscoli', 'Right frontalis', 'Muscolo frontale'),
    ('muscoli', 'Left zygomaticus major', 'Zigomatico maggiore'), ('occhi', 'Right sclera', 'Bulbo oculare'),
    ('mano', 'right-third-metacarpal-bone', 'Metacarpo'), ('mano', 'right-index-finger-proximal-phalanx', 'Falange'),
    ('mano', 'right-capitate', 'Ossa del carpo')]
tutti = {'cranio': cranio, 'cervello': cervello, 'muscoli': muscoli, 'occhi': occhi, 'mano': ossa}
etichette = []
for s, n, it in ETICHETTE:
    trov = [(nn, p) for nn, p, _ in tutti[s] if nn == n]
    if not trov: print('MANCA', s, n); continue
    p = trov[0][1]; c = p.mean(0); v = p[np.argmin(((p - c) ** 2).sum(1))]
    etichette.append({'s': s, 't': it, 'p': [round(float(x), 4) for x in v],
                      'j': 1 if n == 'Mandible' else 0})

# ── scrive ──
tutti_strati = STRATI + [mano]
lo = np.min([s['pos'].min(0) for s in tutti_strati], 0) - 0.001
hi = np.max([s['pos'].max(0) for s in tutti_strati], 0) + 0.001
blocchi, testa = [], {'riquadro': [lo.round(5).tolist(), hi.round(5).tolist()], 'perno': PERNO.round(5).tolist(),
                      'capsule': capsule, 'etichette': etichette, 'strati': [], 'fonte':
                      'BodyParts3D, © The Database Center for Life Science: 4.0 CC BY 4.0; 3.0 CC BY-SA 2.1 JP (muscoli del viso, mano)'}
off = 0
def aggiungi(b):
    global off
    b = b + b'\0' * (-len(b) % 4); blocchi.append(b); o = off; off += len(b); return o
tot_v = tot_t = 0
for s in tutti_strati:
    q = np.round((s['pos'] - lo) / (hi - lo) * 65535).astype(np.uint16)
    o_p = aggiungi(q.tobytes())
    o_j = aggiungi(np.round(s['jaw'] * 255).astype(np.uint8).tobytes())
    big = len(s['pos']) > 65535
    o_i = aggiungi(s['idx'].astype(np.uint32 if big else np.uint16).tobytes())
    testa['strati'].append({'nome': s['nome'], 'v': len(s['pos']), 't': len(s['idx']), 'p': o_p, 'j': o_j, 'i': o_i, 'i32': big})
    tot_v += len(s['pos']); tot_t += len(s['idx'])
    print(f"{s['nome']:13s} {len(s['pos']):7d} vertici {len(s['idx']):7d} triangoli")
h = json.dumps(testa, separators=(',', ':')).encode()
h = h + b' ' * (-len(h) % 4)
dati = b'XRAY' + struct.pack('<I', len(h)) + h + b''.join(blocchi)
z = gzip.compress(dati, 9, mtime=0)
open('/home/claude/xray/testa.bin', 'wb').write(z)
import base64; open('/home/claude/xray/testa.txt', 'w').write(base64.b64encode(z).decode())
print('totale', tot_v, 'vertici', tot_t, 'triangoli;', len(dati) // 1024, 'KB, compresso', len(z) // 1024, 'KB')
