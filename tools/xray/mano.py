"""La mano completa degli X-RAY (16 dic 2026, il signore: «la mano con tutti gli strati… un raggi X completo»).
Dalla mano destra di Human Atlas (BodyParts3D 4.0, CC BY 4.0), nello stesso sistema del corpo (metri, Y in su, spostati di CENTRO):
ossa (carpo, metacarpi, falangi), muscoli (lombricali, interossei, eminenze tenar e ipotenar), vasi (arcate palmari, arterie e vene
digitali) e pelle (la pelle del corpo oltre il polso, tagliata dopo la semplificazione: il bordo è lo stesso del braccio).
Ogni vertice ha fino a 4 ossa con il loro peso (17 ossa: palmo, 3 del pollice, 3 per ogni dito, avambraccio): l'app la piega con le
dita viste da Vision. La mano sinistra è questa allo specchio (x → −x) più lo spostamento `sx` (il corpo è quasi simmetrico).
Uso: da corpo.py `taglia_mani(pos, idx)` (la pelle del corpo senza le mani) e da app.py `costruisci(pelle_mano, quota)`."""
import json, gzip, numpy as np, sys
sys.path.insert(0, '/home/claude/xray/strumenti')
from leggi import semplifica

HA = '/home/claude/xray/fonti/human-atlas/'
_J = json.load(open(HA + 'public/models/atlas.json'))['parts']
CENTRO = np.array([0.0, 1.625, 0.0])
_buf = {}


def _mesh(p):
    if p['chunk'] not in _buf:
        _buf[p['chunk']] = gzip.decompress(open(HA + f"public/models/body-{p['chunk']}.bin.gz", 'rb').read())
    b = _buf[p['chunk']]
    pos = np.frombuffer(b, np.float32, p['vertexCount'] * 3, p['positions']).reshape(-1, 3).astype(np.float64)
    idx = np.frombuffer(b, np.uint32, p['indexCount'], p['indices']).reshape(-1, 3).astype(np.int64)
    return pos, idx


def _parte(nome):
    return next(p for p in _J if p['name'] == nome)


_cx = lambda p: (p['bounds'][0][0] + p['bounds'][1][0]) / 2
_cy = lambda p: (p['bounds'][0][1] + p['bounds'][1][1]) / 2
CARPO = ['scaphoid', 'lunate', 'triquetral', 'pisiform', 'trapezium', 'trapezoid', 'capitate', 'hamate']


def osso_della_mano(nome):
    """le ossa della mano (destra o sinistra): carpo, metacarpi, falangi delle dita e del pollice (non dei piedi)"""
    n = nome.lower()
    if 'toe' in n or 'foot' in n: return False
    return any(k in n for k in CARPO) or 'metacarpal' in n or ('phalanx' in n and ('finger' in n or 'thumb' in n))


def _capo(p, asse):
    """il centro del capo di un osso lungo: la fetta di 1,5 cm all'estremo verso `asse`"""
    t = p @ asse
    return p[t > t.max() - .015].mean(0)


def _polso(lato):
    """il polso: il centro dei capi in basso di radio e ulna, e l'asse dell'avambraccio (verso la mano)"""
    L = 'Right' if lato == 'dx' else 'Left'
    r, _ = _mesh(_parte(f'{L} radius')); u, _ = _mesh(_parte(f'{L} ulna'))
    giu = np.array([0, -1.0, 0])
    W = (_capo(r, giu) + _capo(u, giu)) / 2                               # i capi in basso, verso la mano
    alto = (_capo(r, -giu) + _capo(u, -giu)) / 2
    n = W - alto; n /= np.linalg.norm(n)
    return W - CENTRO, n


POLSO = {s: _polso(s) for s in ('dx', 'sx')}
LIBERO = 0.0          # il taglio della pelle è sul polso


def taglia_mani(pos, idx):
    """la pelle del corpo (già semplificata, già spostata di CENTRO) senza le due mani: un triangolo va alla mano se il suo
    centro è oltre il piano del polso (normale lungo l'avambraccio) e dal suo lato. Torna (indici del corpo, indici della mano destra)."""
    c = pos[idx].mean(1)
    corpo = np.ones(len(idx), bool); destra = np.zeros(len(idx), bool)
    for s, (W, n) in POLSO.items():
        lato = np.sign(W[0])
        m = ((c - W) @ n > LIBERO) & (np.sign(c[:, 0]) == lato) & (np.abs(c[:, 0]) > abs(W[0]) - .08) & (c[:, 1] < W[1] + .02)
        corpo &= ~m
        if s == 'dx': destra = m
    return idx[corpo], idx[destra]


# ── le parti della mano destra ──
def _destra(p): return 'right' in p['name'].lower() and _cx(p) < -0.15
MUSCOLI_K = ['lumbrical', 'interosse', 'adductor pollicis', 'digiti minimi', 'flexor pollicis brevis', 'abductor pollicis brevis', 'opponens pollicis']
VASI_K = ['palmar', 'digital', 'princeps pollicis', 'radialis indicis', 'dorsal carpal', 'dorsal venous network', 'metacarpal']
OSSA_P = [p for p in _J if p['system'] == 'skeletal' and _destra(p) and osso_della_mano(p['name'])]
MUSCOLI_P = [p for p in _J if p['system'] == 'muscular' and _destra(p) and _cy(p) < .88 and 'foot' not in p['name'].lower()
             and any(k in p['name'].lower() for k in MUSCOLI_K)]
VASI_P = [p for p in _J if p['system'] in ('arterial', 'venous') and _destra(p) and _cy(p) < .885 and 'foot' not in p['name'].lower()
          and any(k in p['name'].lower() for k in VASI_K)]

# ── le giunture a riposo (i nomi di Vision) dalle ossa ──
_ossa = {p['name']: _mesh(p)[0] - CENTRO for p in OSSA_P}


def _capi(nome):
    """i due capi di un osso lungo lungo il suo asse principale: (prossimale, distale), il prossimale verso il polso"""
    p = _ossa[nome]; c = p.mean(0); _, _, vt = np.linalg.svd(p - c); ax = vt[0]; t = (p - c) @ ax
    a, b = c + ax * t.min(), c + ax * t.max()
    W = POLSO['dx'][0]
    return (a, b) if np.linalg.norm(a - W) < np.linalg.norm(b - W) else (b, a)


DITA = [('index', 'index finger', 'second'), ('middle', 'middle finger', 'third'), ('ring', 'ring finger', 'fourth'), ('little', 'little finger', 'fifth')]
G = {'wrist': POLSO['dx'][0]}
for v, n, m in DITA:
    meta = _capi(f'Right {m} metacarpal bone'); pr = _capi(f'Proximal phalanx of right {n}')
    me = _capi(f'Middle phalanx of right {n}'); di = _capi(f'Distal phalanx of right {n}')
    G[f'{v}MCP'] = (meta[1] + pr[0]) / 2; G[f'{v}PIP'] = (pr[1] + me[0]) / 2; G[f'{v}DIP'] = (me[1] + di[0]) / 2
    d = di[1] - di[0]; G[f'{v}Tip'] = di[1] + d / np.linalg.norm(d) * .004          # la punta del dito (la carne oltre l'osso)
m1 = _capi('Right first metacarpal bone'); pp = _capi('Proximal phalanx of right thumb'); pd = _capi('Distal phalanx of right thumb')
G['thumbCMC'] = m1[0]; G['thumbMP'] = (m1[1] + pp[0]) / 2; G['thumbIP'] = (pp[1] + pd[0]) / 2
d = pd[1] - pd[0]; G['thumbTip'] = pd[1] + d / np.linalg.norm(d) * .004

# le 17 ossa: nome, giunture (da, a), padre, le parti rigide (per lo strato delle ossa)
OSSA = [('palmo', ('wrist', 'middleMCP'), 16), ('pollice1', ('thumbCMC', 'thumbMP'), 0), ('pollice2', ('thumbMP', 'thumbIP'), 1),
        ('pollice3', ('thumbIP', 'thumbTip'), 2)]
for v, _, _ in DITA:
    b = len(OSSA)
    OSSA += [(f'{v}1', (f'{v}MCP', f'{v}PIP'), 0), (f'{v}2', (f'{v}PIP', f'{v}DIP'), b), (f'{v}3', (f'{v}DIP', f'{v}Tip'), b + 1)]
W, N = POLSO['dx']
G['avambraccio'] = W - N * .12
OSSA.append(('avambraccio', ('avambraccio', 'wrist'), -1))
FIGLI = {i: [j for j, o in enumerate(OSSA) if o[2] == i] for i in range(len(OSSA))}


def osso_rigido(nome):
    """l'osso (dei 17) di un pezzo dello strato delle ossa"""
    n = nome.lower()
    if 'first metacarpal' in n: return 1
    if 'thumb' in n: return 2 if 'proximal' in n else 3
    for k, (v, f, _) in enumerate(DITA):
        if f in n:
            return 4 + 3 * k + (0 if 'proximal' in n else 1 if 'middle' in n else 2)
    return 0                                       # carpo e metacarpi 2-5: il palmo


def _dist_segmento(P, a, b):
    d = b - a; L2 = d @ d
    t = np.clip(((P - a) @ d) / L2, 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * d), axis=1)


def _liscio(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def pesi(P, bordo=None):
    """fino a 4 ossa per vertice: l'osso più vicino (tra le 16 della mano), il padre e il figlio sfumati vicino alle giunture
    (1 cm, 0,5 per le falangi distali), e l'avambraccio che tiene il bordo del polso (pieno sul taglio, niente a 4 cm)"""
    nv = len(P); nb = len(OSSA)
    D = np.full((nv, 16), 9.0)
    for i in range(16):
        a, b = G[OSSA[i][1][0]], G[OSSA[i][1][1]]
        D[:, i] = _dist_segmento(P, a, b)
    # il palmo è largo: la distanza da polso→ogni nocca e dalla fila delle nocche
    for v, _, _ in DITA:
        D[:, 0] = np.minimum(D[:, 0], _dist_segmento(P, G['wrist'], G[f'{v}MCP']))
    D[:, 0] = np.minimum(D[:, 0], _dist_segmento(P, G['indexMCP'], G['littleMCP']))
    D[:, 0] = np.minimum(D[:, 0], _dist_segmento(P, G['wrist'], G['thumbCMC']))
    vicino = D.argmin(1)
    w = np.zeros((nv, nb))
    for i in range(16):
        sel = vicino == i
        if not sel.any(): continue
        Q = P[sel]; tot = np.zeros(sel.sum())
        a, b = G[OSSA[i][1][0]], G[OSSA[i][1][1]]; u = (b - a) / np.linalg.norm(b - a)
        h = .005 if OSSA[i][0].endswith('3') else .01
        padre = OSSA[i][2]
        if i != 0 and padre >= 0:                   # verso il padre, vicino alla giuntura di partenza
            s0 = (Q - a) @ u; wp = .5 * (1 - _liscio(-h, h, s0)); w[sel, padre] += wp; tot += wp
        figli = FIGLI[i] if i != 0 else []
        if i == 0:                                  # il palmo: verso il dito più vicino, vicino alla sua nocca
            dit = np.array([1, 4, 7, 10, 13])
            k = dit[D[sel][:, dit].argmin(1)]
            for f in dit:
                ss = k == f
                if not ss.any(): continue
                fa, fb = G[OSSA[f][1][0]], G[OSSA[f][1][1]]; fu = (fb - fa) / np.linalg.norm(fb - fa)
                s1 = (Q[ss] - fa) @ fu; wc = .5 * _liscio(-h, h, s1) * 1.0
                idx = np.where(sel)[0][ss]; w[idx, f] += wc; tot[ss] += wc
        elif figli:
            f = figli[0]; s1 = (b - Q) @ u; wc = .5 * (1 - _liscio(-h, h, s1)); w[sel, f] += wc; tot += wc
        w[sel, i] += np.clip(1 - tot, 0, 1)
    # l'avambraccio: pieno sul taglio del polso, niente a 4 cm (così il bordo della pelle resta attaccato al braccio)
    s = (P - W) @ N
    wf = 1 - _liscio(0, .04, s)
    if bordo is not None: wf[bordo] = 1               # il bordo del taglio: tutto sull'avambraccio, come la pelle del braccio
    w = w * (1 - wf)[:, None]; w[:, 16] += wf
    return _quattro(w)


def bordo_aperto(P, I):
    """i vertici sui lati aperti della pelle della mano vicino al polso (entro 2 cm dal piano): il bordo del taglio"""
    e = np.sort(np.vstack([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]), 1)
    u, c = np.unique(e, axis=0, return_counts=True)
    v = np.unique(u[c == 1])
    W, N = POLSO['dx']
    return v[(P[v] - W) @ N < .02]


def _quattro(w):
    """le 4 ossa più pesanti, i pesi in byte che sommano a 255"""
    o = np.argsort(-w, 1)[:, :4]
    q = np.take_along_axis(w, o, 1)
    q = q / np.maximum(q.sum(1, keepdims=True), 1e-9)
    b = np.floor(q * 255).astype(np.int64)
    b[:, 0] += 255 - b.sum(1)
    o = np.where(b > 0, o, 0)
    return o.astype(np.uint8), b.astype(np.uint8)


def costruisci(pelle_mano, quota=1.0):
    """gli strati della mano (destra, coordinate del corpo − CENTRO): mano_ossa, mano_muscoli, mano_vasi, mano_pelle.
    pelle_mano: (pos, idx) della pelle oltre il polso (da taglia_mani). quota: 1 piena; meno per la versione leggera."""
    strati = []
    def unisci(nome, pezzi, rigido, bordo=False):
        pos, idx, o, wb, base = [], [], [], [], 0
        for n, p, i in pezzi:
            pos.append(p); idx.append(i + base); base += len(p)
            if rigido:
                k = osso_rigido(n); oo = np.zeros((len(p), 4), np.uint8); oo[:, 0] = k; ww = np.zeros((len(p), 4), np.uint8); ww[:, 0] = 255
                o.append(oo); wb.append(ww)
        P = np.vstack(pos); I = np.vstack(idx)
        if not rigido:
            oo, ww = pesi(P, bordo_aperto(P, I) if bordo else None); o, wb = [oo], [ww]
        strati.append({'nome': nome, 'pos': P, 'idx': I, 'ossa': np.vstack(o), 'pesi': np.vstack(wb)})
    pezzi = []
    for p in OSSA_P:
        pos, idx = _mesh(p); pos, idx = semplifica(pos, idx, min(1, .6 * quota)); pezzi.append((p['name'], pos - CENTRO, idx))
    unisci('mano_ossa', pezzi, True)
    pezzi = []
    for p in MUSCOLI_P:
        pos, idx = _mesh(p); pos, idx = semplifica(pos, idx, .35 * quota); pezzi.append((p['name'], pos - CENTRO, idx))
    unisci('mano_muscoli', pezzi, False)
    pezzi = []
    for p in VASI_P:
        pos, idx = _mesh(p); pos, idx = semplifica(pos, idx, min(1, .6 * quota)); pezzi.append((p['name'], pos - CENTRO, idx))
    unisci('mano_vasi', pezzi, False)
    pos, idx = pelle_mano
    usati = np.unique(idx); mappa = -np.ones(len(pos), np.int64); mappa[usati] = np.arange(len(usati))
    P, I = pos[usati], mappa[idx]
    if quota < 1:
        P, I = semplifica(P, I, max(.3, quota))
    unisci('mano_pelle', [('Skin', P, I)], False, bordo=True)
    return strati


def intestazione():
    """per l'app: le ossa (giunture da/a, padre), le giunture a riposo, lo spostamento della sinistra e le etichette"""
    r = lambda v: [round(float(x), 5) for x in v]
    Wsx = POLSO['sx'][0]; sp = Wsx - G['wrist'] * np.array([-1, 1, 1])
    ossa = [{'n': n, 'da': a, 'a': b, 'padre': p} for n, (a, b), p in OSSA]
    eti = []
    for s, nome, it, k in [('mano', 'Right third metacarpal bone', 'Metacarpo', 0), ('mano', 'Proximal phalanx of right index finger', 'Falange', 4),
                           ('mano', 'Right capitate', 'Ossa del carpo', 0)]:
        p = _ossa[nome]; c = p.mean(0); v = p[np.argmin(((p - c) ** 2).sum(1))]
        eti.append({'s': s, 't': it, 'p': r(v), 'o': k})
    for s, nome, it, k in [('muscoli', 'Set of dorsal interossei of right hand', 'Interossei', 0), ('vasi', 'Right superficial palmar arterial arch', 'Arcata palmare', 0)]:
        p = next(_mesh(x)[0] for x in MUSCOLI_P + VASI_P if x['name'] == nome) - CENTRO; c = p.mean(0); v = p[np.argmin(((p - c) ** 2).sum(1))]
        eti.append({'s': s, 't': it, 'p': r(v), 'o': k})
    return {'ossa': ossa, 'giunture': {k: r(v) for k, v in G.items()}, 'sx': r(sp), 'etichette': eti}


if __name__ == '__main__':
    for k, v in G.items(): print(f'{k:12s}', np.round(v + CENTRO, 4))
    print('polso sx', np.round(POLSO['sx'][0] + CENTRO, 4), 'specchio del dx', np.round(POLSO['dx'][0] * [-1, 1, 1] + CENTRO, 4))
    print('ossa', len(OSSA_P), 'muscoli', [p['name'] for p in MUSCOLI_P])
    print('vasi', len(VASI_P), sorted({p['name'] for p in VASI_P}))
    print('lunghezze', {n: round(float(np.linalg.norm(G[b] - G[a])) * 100, 2) for n, (a, b), _ in OSSA})
