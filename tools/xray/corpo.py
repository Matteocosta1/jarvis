"""Costruisce xray/corpo.txt per gli X-RAY del corpo (mockup JARVIS, 15 dic 2026): pelle, scheletro, organi, muscoli e vasi sotto il
collo, nello stesso sistema della testa (BodyParts3D 4.0, metri, Y in su, spostati di CENTRO come testa.txt).
Fonti: Human Atlas (github.com/ashemag/human-atlas, BodyParts3D 4.0, CC BY 4.0); polmoni, fegato e intestino tenue dal 3.0
(Kevin-Mattheus-Moerman/BodyParts3D, CC BY-SA 2.1 JP), portati nel 4.0 con la registrazione di OMF Atlas.
Ogni vertice ha il peso del braccio (uint8: 0 niente, 1-127 braccio destro, 129-255 sinistro), per far oscillare le braccia."""
import sys, json, gzip, re, struct, subprocess, base64, math, numpy as np
sys.path.insert(0, '/home/claude/xray/strumenti')
from leggi import semplifica
from stl import leggi_stl, REG
from mano import taglia_mani, osso_della_mano

HA = '/home/claude/xray/fonti/human-atlas/'
J = json.load(open(HA + 'public/models/atlas.json')); PARTI = J['parts']
CENTRO = np.array([0.0, 1.625, 0.0])
COLLO = 1.445                                    # sotto questa quota c'è il corpo; sopra, la testa (testa.txt)
cy = lambda p: (p['bounds'][0][1] + p['bounds'][1][1]) / 2
nome = lambda p: p['name'].lower()

SCHELETRO = lambda p: p['system'] == 'skeletal' and cy(p) < 1.43 and 'tooth' not in nome(p) and 'hyoid' not in nome(p) and not osso_della_mano(p['name'])
# 16 dic: le mani (ossa, muscoli, vasi, pelle) sono a parte, in mano.py: si piegano con le dita
ORGANI_N = ['wall of ventricle', 'wall of right atrium', 'wall of left atrium', 'stomach', 'duodenum', 'ascending colon', 'descending colon',
            'transverse colon', 'sigmoid colon', 'rectum', 'gallbladder', 'pancreas', 'esophagus', 'left kidney', 'right kidney', 'urinary bladder',
            'spleen', 'trachea', 'main bronchus', 'segmental bronchial tree', 'ureter']
ORGANI = lambda p: cy(p) < 1.45 and any(k in nome(p) for k in ORGANI_N) and 'artery' not in nome(p) and 'vein' not in nome(p) and 'parenchyma' not in nome(p)
MUSCOLI_N = ['pectoralis major', 'deltoid', 'trapezius', 'latissimus dorsi', 'serratus anterior', 'external oblique', 'rectus abdominis',
             'biceps brachii', 'triceps brachii', 'brachialis', 'brachioradialis', 'extensor carpi radialis longus', 'flexor carpi radialis',
             'gluteus maximus', 'gluteus medius', 'tensor fasciae latae', 'sartorius', 'rectus femoris', 'vastus lateralis', 'vastus medialis',
             'adductor longus', 'gracilis', 'biceps femoris', 'semitendinosus', 'gastrocnemius', 'soleus', 'tibialis anterior', 'infraspinatus',
             'teres major', 'pronator teres', 'peroneus longus', 'fibularis longus']
MUSCOLI = lambda p: p['system'] == 'muscular' and cy(p) < 1.43 and any(k in nome(p) for k in MUSCOLI_N)
VASI_N = ['aorta', 'common carotid', 'subclavian artery', 'axillary artery', 'brachial artery', 'radial artery', 'ulnar artery',
          'common iliac artery', 'external iliac artery', 'femoral artery', 'popliteal artery', 'anterior tibial artery', 'posterior tibial artery',
          'pulmonary trunk', 'renal artery', 'vena cava', 'internal jugular vein', 'brachiocephalic vein', 'subclavian vein', 'axillary vein',
          'common iliac vein', 'external iliac vein', 'femoral vein', 'great saphenous vein', 'renal vein', 'brachiocephalic artery']
VASI = lambda p: p['system'] in ('arterial', 'venous') and cy(p) < 1.45 and any(k in nome(p) for k in VASI_N)
PELLE = lambda p: p['name'] == 'Skin'

scelte = {'pelle': [p for p in PARTI if PELLE(p)], 'scheletro': [p for p in PARTI if SCHELETRO(p)],
          'organi': [p for p in PARTI if ORGANI(p)], 'muscoli': [p for p in PARTI if MUSCOLI(p)], 'vasi': [p for p in PARTI if VASI(p)]}
blocchi = sorted({p['chunk'] for v in scelte.values() for p in v})
print('blocchi da leggere', blocchi)
subprocess.run(['git', '-C', HA, 'checkout', '-q', 'HEAD', '--'] + [f'public/models/body-{c}.bin.gz' for c in blocchi], check=True)
BUF = {c: gzip.decompress(open(HA + f'public/models/body-{c}.bin.gz', 'rb').read()) for c in blocchi}


def mesh(p):
    b = BUF[p['chunk']]
    pos = np.frombuffer(b, np.float32, p['vertexCount'] * 3, p['positions']).reshape(-1, 3).astype(np.float64)
    idx = np.frombuffer(b, np.uint32, p['indexCount'], p['indices']).reshape(-1, 3).astype(np.int64)
    return pos, idx


def da3(fma):
    """un pezzo del 3.0 (STL) nel 4.0: la registrazione di OMF Atlas, poi mm/Z su → m/Y su (verificata sull'orbicolare della bocca: 0,3 mm)"""
    src, idx = leggi_stl(f'/home/claude/xray/fonti/stl/{fma}.stl')
    a = (REG['scale'] * (np.array(REG['rotation']) @ src.T)).T + np.array(REG['translationMm'])
    return a[:, [0, 2, 1]] * np.array([1, 1, -1]) / 1000 + np.array([-0.00018348, 0.07791094, -0.10023904]), idx


QUOTE = {'pelle': .6, 'scheletro': .3, 'organi': .5, 'muscoli': .18, 'vasi': .5}
strati = {}
for k, lista in scelte.items():
    pezzi = []
    for p in lista:
        pos, idx = mesh(p)
        if k == 'pelle':                          # la pelle del corpo si ferma al collo: sopra c'è quella della testa
            idx = idx[pos[idx].mean(1)[:, 1] < COLLO]
        if k == 'pelle':                          # 16 dic: la pelle delle mani, piena (le dita si piegano), va a mano.py
            PELLE_MANO = (pos - CENTRO, taglia_mani(pos - CENTRO, idx)[1])
        pos, idx = semplifica(pos, idx, QUOTE[k])
        if k == 'pelle':                          # e il corpo senza le mani (lo stesso piano del polso)
            idx, _ = taglia_mani(pos - CENTRO, idx)
            usati = np.unique(idx); mappa = -np.ones(len(pos), np.int64); mappa[usati] = np.arange(len(usati))
            pos, idx = pos[usati], mappa[idx]
        pezzi.append((p['name'], pos, idx))
    strati[k] = pezzi
for fma, n in [('FMA7197', 'Liver'), ('FMA7333', 'Upper lobe of right lung'), ('FMA7337', 'Lower lobe of right lung'), ('FMA7383', 'Middle lobe of right lung'),
               ('FMA7370', 'Upper lobe of left lung'), ('FMA7371', 'Lower lobe of left lung'), ('FMA7207', 'Jejunum'), ('FMA7208', 'Ileum')]:
    pos, idx = da3(fma); pos, idx = semplifica(pos, idx, .12 if 'lung' in n else .15); strati['organi'].append((n, pos, idx))
for fma, n in [('FMA13377', 'Right rectus abdominis'), ('FMA13378', 'Left rectus abdominis'), ('FMA13358', 'Right latissimus dorsi'), ('FMA13359', 'Left latissimus dorsi')]:
    pos, idx = da3(fma); pos, idx = semplifica(pos, idx, .02); strati['muscoli'].append((n, pos, idx))   # dal 3.0: il 4.0 non li ha

# ── le braccia: il perno della spalla dalla testa dell'omero, il peso per oscillare (anche la pelle e i muscoli del braccio) ──
def centro_di(n):
    for _, lista in strati.items():
        for nn, p, _ in lista:
            if nn == n: return p
omero = {s: centro_di(f'{s.capitalize()} humerus') for s in ('right', 'left')}
SPALLA = {s: np.array([o[:, 0].mean(), o[:, 1].max() - .025, o[:, 2].mean()]) for s, o in omero.items() if o is not None}
print('spalle', {s: v.round(3) for s, v in SPALLA.items()})
# il fianco del torace all'altezza delle ascelle: x dove finisce il busto (pelle tra 1,15 e 1,30 m, fuori dalle braccia)


def liscio(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def peso_braccio(pos):
    """0 il busto, 1 il braccio (oltre la spalla, sotto l'ascella); segno: destro positivo sull'asse x negativo del modello"""
    w = np.zeros(len(pos)); lato = np.zeros(len(pos))
    for s, sp in SPALLA.items():
        sx = np.sign(sp[0]); dx = (pos[:, 0] - sp[0]) * sx           # >0 verso fuori
        rx = np.abs(pos[:, 0]); base = abs(sp[0])
        fuori = liscio(base - .045, base - .01, rx) * (np.sign(pos[:, 0]) == sx)
        sotto = liscio(sp[1] + .06, sp[1] - .02, pos[:, 1])
        ww = fuori * sotto * (pos[:, 1] > .7)                           # sotto il bacino niente (le gambe)
        m = ww > w; w[m] = ww[m]; lato[m] = sx
    return w, lato


def strato(nome, pezzi, braccia=True):
    pos, idx, br, base = [], [], [], 0
    for n, p, i in pezzi:
        pos.append(p); idx.append(i + base); base += len(p)
    P = np.vstack(pos)
    if braccia:
        w, lato = peso_braccio(P); q = np.where(lato > 0, 128 + np.round(w * 127), np.round(w * 127))   # lato>0: x positivo
    else:
        q = np.zeros(len(P))
    return {'nome': nome, 'pos': P - CENTRO, 'idx': np.vstack(idx), 'br': q.astype(np.uint8), 'pezzi': [n for n, _, _ in pezzi]}


LISTA = [strato(k, strati[k]) for k in ['pelle', 'scheletro', 'organi', 'muscoli', 'vasi']]

# ── le etichette ──
ETI = [('scheletro', 'Body of sternum', 'Sterno'), ('scheletro', 'Right clavicle', 'Clavicola'), ('scheletro', 'Left scapula', 'Scapola'),
       ('scheletro', 'Right fifth rib', 'Costole'), ('scheletro', 'Third lumbar vertebra', 'Colonna vertebrale'), ('scheletro', 'Left hip bone', 'Bacino'),
       ('scheletro', 'Right femur', 'Femore'), ('scheletro', 'Left humerus', 'Omero'), ('scheletro', 'Right tibia', 'Tibia'),
       ('organi', 'Wall of ventricle', 'Cuore'), ('organi', 'Upper lobe of left lung', 'Polmone'), ('organi', 'Liver', 'Fegato'),
       ('organi', 'Stomach', 'Stomaco'), ('organi', 'Left kidney', 'Rene'), ('organi', 'Jejunum', 'Intestino'), ('organi', 'Trachea', 'Trachea'),
       ('muscoli', 'Sternocostal part of right pectoralis major', 'Pettorale'), ('muscoli', 'Clavicular part of left deltoid', 'Deltoide'),
       ('muscoli', 'Right rectus abdominis', 'Addominali'), ('muscoli', 'Left rectus femoris', 'Quadricipite'), ('muscoli', 'Short head of right biceps brachii', 'Bicipite'),
       ('vasi', 'Arch of aorta', 'Aorta'), ('vasi', 'Superior vena cava', 'Vena cava'), ('vasi', 'Right common carotid artery', 'Carotide'),
       ('vasi', 'Left femoral artery', 'Arteria femorale')]
etichette = []
for s, n, it in ETI:
    st = [x for x in LISTA if x['nome'] == s][0]
    trovati = [(nn, p) for nn, p, _ in strati[s] if nn.lower() == n.lower()]
    if not trovati: trovati = [(nn, p) for nn, p, _ in strati[s] if n.lower() in nn.lower()]
    if not trovati: print('MANCA', s, n); continue
    p = trovati[0][1] - CENTRO; c = p.mean(0); v = p[np.argmin(((p - c) ** 2).sum(1))]
    w, lato = peso_braccio(v[None] + CENTRO)
    etichette.append({'s': s, 't': it, 'p': [round(float(x), 4) for x in v], 'b': int(round(w[0] * 127) + (128 if lato[0] > 0 else 0))})

lo = np.min([s['pos'].min(0) for s in LISTA], 0) - .001; hi = np.max([s['pos'].max(0) for s in LISTA], 0) + .001
testa_j = {'riquadro': [lo.round(5).tolist(), hi.round(5).tolist()], 'spalle': {s: (v - CENTRO).round(4).tolist() for s, v in SPALLA.items()},
           'etichette': etichette, 'strati': [], 'fonte': 'BodyParts3D, © The Database Center for Life Science: 4.0 CC BY 4.0; 3.0 CC BY-SA 2.1 JP (polmoni, fegato, intestino tenue)'}
dati, off = [], 0
def agg(b):
    global off
    b = b + b'\0' * (-len(b) % 4); dati.append(b); o = off; off += len(b); return o
tv = tt = 0
for s in LISTA:
    q = np.round((s['pos'] - lo) / (hi - lo) * 65535).astype(np.uint16)
    big = len(s['pos']) > 65535
    testa_j['strati'].append({'nome': s['nome'], 'v': len(s['pos']), 't': len(s['idx']), 'p': agg(q.tobytes()), 'j': agg(s['br'].tobytes()),
                              'i': agg(s['idx'].astype(np.uint32 if big else np.uint16).tobytes()), 'i32': big})
    tv += len(s['pos']); tt += len(s['idx'])
    print(f"{s['nome']:10s} {len(s['pezzi']):4d} pezzi {len(s['pos']):7d} vertici {len(s['idx']):7d} triangoli")
h = json.dumps(testa_j, separators=(',', ':')).encode(); h += b' ' * (-len(h) % 4)
tutto = b'XRAY' + struct.pack('<I', len(h)) + h + b''.join(dati)
z = gzip.compress(tutto, 9, mtime=0)
open('/home/claude/xray/corpo.txt', 'w').write(base64.b64encode(z).decode())
print('totale', tv, 'vertici', tt, 'triangoli;', len(tutto) // 1024, 'KB, compresso', len(z) // 1024, 'KB, base64', len(z) * 4 // 3 // 1024, 'KB')
