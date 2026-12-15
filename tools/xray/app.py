"""I modelli degli X-RAY per l'app (15.0 (23)): xray-testa.bin e xray-corpo.bin, DEFLATE grezzo (NSData.decompressed(.zlib)).
Formato: 'XRA1' + uint32 lunghezza dell'intestazione JSON + JSON (allineato a 4) + i blocchi (allineati a 4).
Per ogni strato: posizioni int16 nel riquadro dell'intestazione (v×3), peso uint8 (v: la mandibola nella testa), indici uint16/uint32.
Testa: cranio, cervello, muscoli, occhi, pelle (il contorno) e mano (un pezzo per osso, con i capi per seguire le dita).
Corpo: scheletro, organi, muscoli, vasi, pelle; i triangoli ordinati per segmento (busto, braccia, avambracci, cosce, gambe) per
muovere ogni segmento con lo scheletro di ARKit (fotocamera dietro). Le giunture a riposo sono quelle del modello."""
import runpy, json, struct, zlib, math, numpy as np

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
                'j': agg(np.asarray(s['peso'], np.uint8).tobytes()), 'i': agg(s['idx'].astype('<u4' if big else '<u2').tobytes()), 'i32': big}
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
testa_strati.append({'nome': 'mano', 'pos': manoP, 'idx': np.vstack(idx), 'peso': np.zeros(len(manoP)),
                     'extra': {'pezzi': pezzi, 'polso': r4(polso), 'mcp': {k: v for k, v in mcp.items()}}})
occhi = {n: p for n, p, _ in T['occhi']}
eye = {'sx': r4(occhi['Left sclera'].mean(0)), 'dx': r4(occhi['Right sclera'].mean(0))}
c7 = next(p for n, p, _ in T['cranio'] if n == 'Seventh cervical vertebra')
intest_t = {'perno': r4(T['PERNO']), 'occhi': eye, 'collo': r4([0, c7[:, 1].mean(), c7[:, 2].mean()]),
            'etichette': [e for e in T['etichette']], 'fonte': T['testa_j']['fonte'] if 'testa_j' in T else 'BodyParts3D, © DBCLS'}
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


corpo_strati = []
for L in C['LISTA']:
    nome = L['nome']; P = L['pos']; I = L['idx']
    if nome == 'pelle':
        segv = segmento_punti(P)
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
scrivi('/home/claude/jarvis/Untitled Project/xray-corpo.bin', intest_c, corpo_strati)
print('etichette del corpo', [(e['t'], SEG[e['g']]) for e in eti_c])
