"""I modelli degli X-RAY per l'app (15.0 (23)): xray-testa.bin e xray-corpo.bin, DEFLATE grezzo (NSData.decompressed(.zlib)).
Formato: 'XRA1' + uint32 lunghezza dell'intestazione JSON + JSON (allineato a 4) + i blocchi (allineati a 4).
Per ogni strato: posizioni int16 nel riquadro dell'intestazione (v×3), peso uint8 (v: la mandibola nella testa), indici uint16/uint32.
Testa: cranio, cervello, muscoli, occhi, pelle (il contorno) e mano (un pezzo per osso, con i capi per seguire le dita).
Corpo: scheletro, organi, muscoli, vasi, pelle; i triangoli ordinati per segmento (busto, braccia, avambracci, cosce, gambe) per
muovere ogni segmento con lo scheletro di ARKit (fotocamera dietro). Le giunture a riposo sono quelle del modello."""
import runpy, json, struct, zlib, math, gzip, base64, sys, numpy as np
sys.path.insert(0, '/home/claude/xray/strumenti')
from leggi import semplifica

T = runpy.run_path('/home/claude/xray/strumenti/costruisci.py')
C = runpy.run_path('/home/claude/xray/strumenti/corpo.py')
CENTRO = T['CENTRO']


def scrivi(percorso, intest, strati):
    tutti = [s['pos'] for s in strati]
    lo = np.min([p.min(0) for p in tutti], 0) - .001; hi = np.max([p.max(0) for p in tutti], 0) + .001
    intest['riquadro'] = [lo.round(5).tolist(), hi.round(5).tolist()]; intest['strati'] = []
    blocchi, off = [], 0
    def agg(b):
        nonlocal off
        b = b + b'\0' * (-len(b) % 4); blocchi.append(b); o = off; off += len(b); return o
    for s in strati:
        q = np.round((s['pos'] - lo) / (hi - lo) * 65535).astype('<u2')
        big = len(s['pos']) > 65535
        voce = {'nome': s['nome'], 'v': int(len(s['pos'])), 't': int(len(s['idx'])), 'p': agg(q.tobytes()),
                'j': agg(np.asarray(s.get('peso', np.zeros(len(s['pos']))), np.uint8).tobytes()),
                'i': agg(s['idx'].astype('<u4' if big else '<u2').tobytes()), 'i32': big}
        if 'ossa' in s:                           # 16 dic, la mano: per vertice 4 ossa (uint8) e 4 pesi (uint8, somma 255)
            voce['o'] = agg(np.hstack([s['ossa'], s['pesi']]).astype(np.uint8).tobytes())
        voce.update(s.get('extra', {}))
        intest['strati'].append(voce)
    h = json.dumps(intest, separators=(',', ':'), ensure_ascii=False).encode(); h += b' ' * (-len(h) % 4)
    dati = b'XRA1' + struct.pack('<I', len(h)) + h + b''.join(blocchi)
    c = zlib.compressobj(9, zlib.DEFLATED, -15); z = c.compress(dati) + c.flush()
    open(percorso, 'wb').write(z)
    print(percorso.split('/')[-1], len(dati) // 1024, 'KB →', len(z) // 1024, 'KB')
    return dati


def r4(v): return [round(float(x), 4) for x in v]


# ── TESTA ──
S = {s['nome']: s for s in T['STRATI']}
testa_strati = [{'nome': k, 'pos': S[k]['pos'], 'idx': S[k]['idx'], 'peso': np.round(S[k]['jaw'] * 255)} for k in ['cranio', 'cervello', 'muscoli', 'occhi', 'pelle']]
# la mano: un pezzo per osso, i triangoli di ognuno di seguito
ossa = T['ossa']
pos, idx, pezzi, base, t0 = [], [], [], 0, 0
CATENA = {'thumb-proximal-phalanx': ['thumbMP', 'thumbIP'], 'thumb-distal-phalanx': ['thumbIP', 'thumbTip'], 'first-metacarpal': ['thumbCMC', 'thumbMP']}
for dito, nome in [('index', 'index'), ('middle', 'middle'), ('ring', 'ring'), ('little', 'little')]:
    CATENA[f'{dito}-finger-proximal-phalanx'] = [f'{nome}MCP', f'{nome}PIP']
    CATENA[f'{dito}-finger-middle-phalanx'] = [f'{nome}PIP', f'{nome}DIP']
    CATENA[f'{dito}-finger-distal-phalanx'] = [f'{nome}DIP', f'{nome}Tip']
for n, p, i in ossa:
    c = p.mean(0); u, s_, vt = np.linalg.svd(p - c); ax = vt[0]; t = (p - c) @ ax
    a, b = c + ax * t.min(), c + ax * t.max()
    if a[1] > b[1]: a, b = b, a
    corto = n.replace('right-', '')
    catena = next((v for k, v in CATENA.items() if k in corto), None)          # le ossa senza catena seguono il palmo
    pezzi.append({'n': n, 'v0': base, 'nv': int(len(p)), 't0': t0, 'nt': int(len(i)), 'base': r4(a), 'punta': r4(b), 'catena': catena})
    pos.append(p); idx.append(i + base); base += len(p); t0 += len(i)
manoP = np.vstack(pos)
carpo = np.vstack([p for n, p, _ in ossa if not any(k in n for k in ['metacarpal', 'phalanx'])])
mcp = {k: next(x['base'] for x in pezzi if f'{k}-finger-proximal-phalanx' in x['n']) for k in ['index', 'middle', 'little']}
polso = [float(carpo[:, 0].mean()), float(carpo[:, 1].min() + .004), float(carpo[:, 2].mean())]
# 16 dic: la mano della testa (solo le ossa, dal 3.0) non va più nell'app: la mano completa è nel corpo (mano.py)
occhi = {n: p for n, p, _ in T['occhi']}
eye = {'sx': r4(occhi['Left sclera'].mean(0)), 'dx': r4(occhi['Right sclera'].mean(0))}
c7 = next(p for n, p, _ in T['cranio'] if n == 'Seventh cervical vertebra')
intest_t = {'perno': r4(T['PERNO']), 'occhi': eye, 'collo': r4([0, c7[:, 1].mean(), c7[:, 2].mean()]),
            'etichette': [e for e in T['etichette'] if e['s'] != 'mano'], 'fonte': T['testa_j']['fonte'] if 'testa_j' in T else 'BodyParts3D, © DBCLS'}
print('occhi del modello', eye, 'distanza', round(float(np.linalg.norm(np.array(eye['sx']) - np.array(eye['dx']))) * 1000, 1), 'mm')
scrivi('/home/claude/jarvis/Untitled Project/xray-testa.bin', intest_t, testa_strati)

# ── CORPO: le giunture a riposo dalle ossa del modello (metri, spostati di CENTRO come la testa) ──
sch = {n.lower(): p - CENTRO for n, p, _ in C['strati']['scheletro']}
def capo(n, alto):
    p = sch[n]; y = p[:, 1]
    sel = p[y > y.max() - .03] if alto else p[y < y.min() + .02]
    return sel.mean(0)
G = {}
for s, S_ in [('sx', 'left'), ('dx', 'right')]:
    om = sch[f'{S_} humerus']; G[f'spalla_{s}'] = om[om[:, 1] > om[:, 1].max() - .045].mean(0)
    G[f'gomito_{s}'] = capo(f'{S_} humerus', False)
    G[f'polso_{s}'] = capo(f'{S_} radius', False)
    fe = sch[f'{S_} femur']; alto = fe[fe[:, 1] > fe[:, 1].max() - .05]
    G[f'anca_{s}'] = alto[np.abs(alto[:, 0]) < np.median(np.abs(alto[:, 0]))].mean(0)      # la testa del femore: la parte verso il centro
    G[f'ginocchio_{s}'] = capo(f'{S_} femur', False)
    G[f'caviglia_{s}'] = capo(f'{S_} tibia', False)
G['bacino'] = (G['anca_sx'] + G['anca_dx']) / 2
G['collo'] = np.array(intest_t['collo'])
for k, v in G.items(): print(f'  {k:12s}', np.round(v + CENTRO, 3))
SEG = ['busto', 'braccio_dx', 'avambraccio_dx', 'braccio_sx', 'avambraccio_sx', 'coscia_dx', 'gamba_dx', 'coscia_sx', 'gamba_sx']


def segmento_nome(n):
    n = n.lower(); s = 'sx' if n.startswith('left') or ' left ' in f' {n} ' else 'dx' if n.startswith('right') or ' right ' in f' {n} ' else None
    if s is None: return 0
    if any(k in n for k in ['humerus', 'biceps brachii', 'triceps', 'brachialis', 'deltoid', 'brachial artery', 'brachial vein', 'axillary vein']):
        return SEG.index(f'braccio_{s}')
    if any(k in n for k in ['radius', 'ulna', 'carpal', 'metacarpal', 'phalanx', 'scaphoid', 'lunate', 'triquetr', 'pisiform', 'trapezi',
                            'capitate', 'hamate', 'brachioradialis', 'carpi', 'pronator', 'radial artery', 'ulnar artery', 'hand', 'finger', 'thumb', 'pollicis']):
        if 'toe' not in n and 'foot' not in n and 'hallucis' not in n: return SEG.index(f'avambraccio_{s}')
    if any(k in n for k in ['femur', 'patella', 'rectus femoris', 'vastus', 'sartorius', 'gracilis', 'adductor longus', 'biceps femoris',
                            'semitendinosus', 'femoral', 'popliteal', 'saphenous', 'tensor fasciae']):
        return SEG.index(f'coscia_{s}')
    if any(k in n for k in ['tibia', 'fibula', 'talus', 'calcaneus', 'navicular', 'cuboid', 'cuneiform', 'metatarsal', 'toe', 'foot',
                            'gastrocnemius', 'soleus', 'tibialis', 'peroneus', 'fibularis', 'tibial artery', 'hallux', 'sesamoid']):
        return SEG.index(f'gamba_{s}')
    return 0


def segmento_punti(P):
    """la pelle (un pezzo solo): per posizione. Braccio oltre la spalla, sotto l'ascella; gamba sotto l'inguine, dal suo lato"""
    out = np.zeros(len(P), np.int64)
    for s in ('sx', 'dx'):
        sp, go = G[f'spalla_{s}'], G[f'gomito_{s}']; sx = np.sign(sp[0])
        braccio = (np.sign(P[:, 0]) == sx) & (np.abs(P[:, 0]) > abs(sp[0]) - .03) & (P[:, 1] < sp[1] + .02) & (P[:, 1] > G['bacino'][1] - .35)
        out[braccio & (P[:, 1] >= go[1])] = SEG.index(f'braccio_{s}')
        out[braccio & (P[:, 1] < go[1])] = SEG.index(f'avambraccio_{s}')
        an, gi = G[f'anca_{s}'], G[f'ginocchio_{s}']
        gamba = (np.sign(P[:, 0]) == sx) & (P[:, 1] < an[1] - .06) & ~braccio
        out[gamba & (P[:, 1] >= gi[1])] = SEG.index(f'coscia_{s}')
        out[gamba & (P[:, 1] < gi[1])] = SEG.index(f'gamba_{s}')
    return out


def segmento_pelle(P, I):
    """16 dic: la pelle per segmento seguendo la superficie, non solo la posizione. Prima (segmento_punti) la pelle del fianco e
    dell'anca vicina al braccio finiva nel braccio: col braccio alzato (il braccio del SELFIE che segue la mano, le braccia nel CORPO)
    si staccava dal corpo come un mantello. Ora: dai semi sicuri (il centro del busto; la metà esterna di braccio e avambraccio;
    cosce e gambe) ogni vertice va al seme più vicino camminando sulla pelle (la pelle del fianco è vicina al braccio nello spazio
    ma lontana lungo la pelle); poi braccio e avambraccio si dividono al piano del gomito, coscia e gamba a quello del ginocchio."""
    import scipy.sparse as sp, scipy.sparse.csgraph as cg
    e = np.vstack([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]])
    w = np.linalg.norm(P[e[:, 0]] - P[e[:, 1]], axis=1) + 1e-6
    A = sp.coo_matrix((np.r_[w, w], (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(len(P), len(P))).tocsr()
    def vicino(a, b, r, t0, t1, fuori=None):
        d = b - a; t = np.clip((P - a) @ d / (d @ d), 0, 1); q = a + t[:, None] * d
        m = (np.linalg.norm(P - q, axis=1) < r) & (t >= t0) & (t <= t1)
        if fuori is not None: m &= (P[:, 0] - q[:, 0]) * fuori > -.01          # la metà esterna (lontana dal busto)
        return m
    eti = np.full(len(P), -1)
    busto = (np.abs(P[:, 0]) < .07) & (P[:, 1] > G['bacino'][1] - .05) & (P[:, 1] < G['collo'][1] - .03)
    eti[busto] = 0
    for s in ('sx', 'dx'):
        fx = np.sign(G[f'spalla_{s}'][0])
        eti[vicino(G[f'spalla_{s}'], G[f'gomito_{s}'], .065, .35, 1, fx) | vicino(G[f'gomito_{s}'], G[f'polso_{s}'], .06, 0, .95, fx)] = 1 if s == 'dx' else 3
        eti[vicino(G[f'anca_{s}'], G[f'ginocchio_{s}'], .1, .35, 1) | vicino(G[f'ginocchio_{s}'], G[f'caviglia_{s}'], .08, 0, 1)] = 5 if s == 'dx' else 7
    semi = np.where(eti >= 0)[0]
    _, _, sorgente = cg.dijkstra(A, indices=semi, min_only=True, return_predecessors=True)
    reg = np.where(sorgente >= 0, eti[np.maximum(sorgente, 0)], -1)
    # i vertici staccati (pezzi a parte): al seme più vicino nello spazio
    for v in np.where(reg < 0)[0]: reg[v] = eti[semi[np.argmin(np.linalg.norm(P[semi] - P[v], axis=1))]]
    out = np.zeros(len(P), np.int64)
    for s, braccio, coscia in (('dx', 1, 5), ('sx', 3, 7)):
        n = G[f'polso_{s}'] - G[f'spalla_{s}']; n /= np.linalg.norm(n)
        b = reg == braccio
        out[b & ((P - G[f'gomito_{s}']) @ n <= 0)] = SEG.index(f'braccio_{s}'); out[b & ((P - G[f'gomito_{s}']) @ n > 0)] = SEG.index(f'avambraccio_{s}')
        n = G[f'caviglia_{s}'] - G[f'anca_{s}']; n /= np.linalg.norm(n)
        c = reg == coscia
        out[c & ((P - G[f'ginocchio_{s}']) @ n <= 0)] = SEG.index(f'coscia_{s}'); out[c & ((P - G[f'ginocchio_{s}']) @ n > 0)] = SEG.index(f'gamba_{s}')
    return out


corpo_strati = []
for L in C['LISTA']:
    nome = L['nome']; P = L['pos']; I = L['idx']
    if nome == 'pelle':
        segv = segmento_pelle(P, I)
    else:
        segv = np.zeros(len(P), np.int64); b = 0
        for n, p, _ in C['strati'][nome]:
            segv[b:b + len(p)] = segmento_nome(n); b += len(p)
    segt = segv[I[:, 0]]
    ordine = np.argsort(segt, kind='stable'); I2 = I[ordine]; st = segt[ordine]
    gruppi = [[int(k), int(np.searchsorted(st, k)), int(np.sum(st == k))] for k in range(len(SEG)) if np.sum(st == k)]
    corpo_strati.append({'nome': nome, 'pos': P, 'idx': I2, 'peso': np.zeros(len(P)), 'extra': {'segmenti': gruppi}})
    print(f'  {nome:10s}', {SEG[k]: n for k, _, n in gruppi})
# le etichette del corpo col loro segmento
eti_c = []
for e in C['etichette']:
    nome = next((n for n, p, _ in C['strati'][e['s']] if np.min(np.abs(p - (np.array(e['p']) + CENTRO)).max(1)) < 6e-5), '')
    eti_c.append({'s': e['s'], 't': e['t'], 'p': e['p'], 'g': segmento_nome(nome) if nome else 0})
intest_c = {'giunture': {k: r4(v) for k, v in G.items()}, 'segmenti': SEG, 'etichette': eti_c,
            'fonte': 'BodyParts3D, © The Database Center for Life Science: 4.0 CC BY 4.0; 3.0 CC BY-SA 2.1 JP'}
# ── 16 dic: le mani (ossa, muscoli, vasi, pelle) con le ossa per vertice ──
M = runpy.run_path('/home/claude/xray/strumenti/mano.py')
mani = M['costruisci'](C['PELLE_MANO'])
intest_c['mano'] = M['intestazione']()
for m in mani: print(f"  {m['nome']:13s} {len(m['pos']):6d} vertici {len(m['idx']):6d} triangoli")
scrivi('/home/claude/jarvis/Untitled Project/xray-corpo.bin', intest_c, corpo_strati + mani)
print('etichette del corpo', [(e['t'], SEG[e['g']]) for e in eti_c])


# ── 16 dic: le versioni leggere per le altre persone (persone vicine, lontane, in un video): circa un quarto dei triangoli ──
def compatta(P, I):
    u = np.unique(I); m = -np.ones(len(P), np.int64); m[u] = np.arange(len(u)); return P[u], m[I]


def leggero(st, quota):
    out = []
    for s in st:
        P, I = s['pos'], s['idx']
        gruppi = s.get('extra', {}).get('segmenti')
        if not gruppi:
            p, i = semplifica(*compatta(P, I), quota)
            out.append({'nome': s['nome'], 'pos': p, 'idx': i, 'peso': np.zeros(len(p))}); continue
        pp, ii, gg, base, t0 = [], [], [], 0, 0
        for k, a, n in gruppi:
            p, i = semplifica(*compatta(P, I[a:a + n]), quota)
            pp.append(p); ii.append(i + base); base += len(p); gg.append([k, t0, int(len(i))]); t0 += len(i)
        out.append({'nome': s['nome'], 'pos': np.vstack(pp), 'idx': np.vstack(ii), 'peso': np.zeros(base), 'extra': {'segmenti': gg}})
    return out


tl = leggero(testa_strati, .22)
scrivi('/home/claude/jarvis/Untitled Project/xray-testa-leggera.bin', dict(intest_t), tl)
cl = leggero(corpo_strati, .3) + M['costruisci'](C['PELLE_MANO'], .45)
scrivi('/home/claude/jarvis/Untitled Project/xray-corpo-leggero.bin', dict(intest_c), cl)
print('leggeri: testa', sum(len(s['idx']) for s in tl), 'triangoli, corpo', sum(len(s['idx']) for s in cl))

# ── la mano per il mockup (xray/mano.txt, come corpo.txt: 'XRAY', l'intestazione, i blocchi; in gzip e base64) ──
lo = np.min([m['pos'].min(0) for m in mani], 0) - .001; hi = np.max([m['pos'].max(0) for m in mani], 0) + .001
mj = dict(intest_c['mano']); mj['riquadro'] = [lo.round(5).tolist(), hi.round(5).tolist()]; mj['strati'] = []
bl, off = [], 0
def agg_m(b):
    global off
    b = b + b'\0' * (-len(b) % 4); bl.append(b); o = off; off += len(b); return o
for m in mani:
    q = np.round((m['pos'] - lo) / (hi - lo) * 65535).astype('<u2')
    mj['strati'].append({'nome': m['nome'], 'v': int(len(m['pos'])), 't': int(len(m['idx'])), 'p': agg_m(q.tobytes()),
                         'i': agg_m(m['idx'].astype('<u2').tobytes()), 'o': agg_m(np.hstack([m['ossa'], m['pesi']]).astype(np.uint8).tobytes())})
h = json.dumps(mj, separators=(',', ':'), ensure_ascii=False).encode(); h += b' ' * (-len(h) % 4)
z = gzip.compress(b'XRAY' + struct.pack('<I', len(h)) + h + b''.join(bl), 9, mtime=0)
open('/home/claude/xray/mano.txt', 'w').write(base64.b64encode(z).decode())
print('mano.txt', len(z) // 1024, 'KB')

# ── 16 dic: il corpo del mockup come quello dell'app (a segmenti, senza le mani: sono in mano.txt), xray/corpo.txt ──
lo = np.min([s['pos'].min(0) for s in corpo_strati], 0) - .001; hi = np.max([s['pos'].max(0) for s in corpo_strati], 0) + .001
cj = {'riquadro': [lo.round(5).tolist(), hi.round(5).tolist()], 'giunture': intest_c['giunture'], 'segmenti': SEG, 'etichette': eti_c,
      'spalle': {s: (v - CENTRO).round(4).tolist() for s, v in C['SPALLA'].items()}, 'strati': [], 'fonte': intest_c['fonte']}
bl, off = [], 0
for s in corpo_strati:
    q = np.round((s['pos'] - lo) / (hi - lo) * 65535).astype('<u2'); big = len(s['pos']) > 65535
    cj['strati'].append({'nome': s['nome'], 'v': int(len(s['pos'])), 't': int(len(s['idx'])), 'p': agg_m(q.tobytes()),
                         'j': agg_m(np.zeros(len(s['pos']), np.uint8).tobytes()), 'i': agg_m(s['idx'].astype('<u4' if big else '<u2').tobytes()),
                         'i32': big, 'segmenti': s['extra']['segmenti']})
h = json.dumps(cj, separators=(',', ':'), ensure_ascii=False).encode(); h += b' ' * (-len(h) % 4)
z = gzip.compress(b'XRAY' + struct.pack('<I', len(h)) + h + b''.join(bl), 9, mtime=0)
open('/home/claude/xray/corpo.txt', 'w').write(base64.b64encode(z).decode())
print('corpo.txt (mockup, a segmenti)', len(z) // 1024, 'KB')
