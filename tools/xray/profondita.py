"""15.0 (33): la profondità del selfie (TrueDepth) — il gemello in numpy di ProfonditaX / LetturaProfonditaX / TaraturaProfonditaX /
manoSulViso di RaggiX.swift, con una scena finta (testa, naso, collo, spalle, muro, mano) vista dalla fotocamera del selfie."""
import numpy as np

IW, IH, FX = 1440, 1080, 1100.0          # l'immagine grezza (sensore, in orizzontale) e la focale in pixel
DW, DH = 640, 480                         # la mappa del sensore
PASSO = 4                                 # ProfonditaX: un punto ogni 4 → 160×120

# ── la scena: la fotocamera nell'origine, guarda verso +z; y in giù (come l'immagine) ──
def rot_y(a):
    c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])

def rot_x(a):
    c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])

def ellissoidi(C, R):
    """La testa (ellissoide), il naso, il collo, le spalle: (centro, rotazione, raggi)."""
    return [(C, R, np.array([.075, .11, .095]), 'testa'),
            (C + R @ np.array([0, .01, -.1]), R, np.array([.012, .025, .02]), 'naso'),
            (C + np.array([0, .17, .02]), np.eye(3), np.array([.055, .08, .055]), 'collo'),
            (C + np.array([0, .29, .04]), np.eye(3), np.array([.2, .08, .12]), 'spalle')]

def raggi(u, v):
    """La direzione (non normalizzata, dz = 1) del raggio del punto grezzo normalizzato (u, v)."""
    return np.stack([(u * IW - IW / 2) / FX, (v * IH - IH / 2) / FX, np.ones_like(u)], -1)

def colpo_ellissoide(D, C, R, r):
    """t (lungo D con dz = 1) dell'ingresso nell'ellissoide e il coseno tra raggio e normale; inf se manca."""
    Dl = (D @ R) / r; Ol = (-(C) @ R) / r            # nel sistema dell'ellissoide (origine della fotocamera = 0)
    a = (Dl * Dl).sum(-1); b = 2 * (Dl * Ol).sum(-1); c = (Ol * Ol).sum() - 1
    disc = b * b - 4 * a * c
    t = np.full(D.shape[:-1], np.inf); cosn = np.zeros(D.shape[:-1])
    ok = disc > 0
    t1 = (-b[ok] - np.sqrt(disc[ok])) / (2 * a[ok])
    t[ok] = np.where(t1 > 0, t1, np.inf)
    P = D[ok] * t1[:, None]
    n_ = ((P - C) @ R) / (r * r); n_ = n_ @ R.T; n_ /= np.linalg.norm(n_, axis=-1, keepdims=True)
    d_ = D[ok] / np.linalg.norm(D[ok], axis=-1, keepdims=True)
    cosn[ok] = np.abs((n_ * d_).sum(-1))
    return t, cosn

def colpo_scatola(D, C, R, mezza):
    """La mano: una scatola (centro, rotazione, mezze misure); t d'ingresso, inf se manca."""
    Dl = D @ R; Ol = (-C) @ R
    with np.errstate(divide='ignore', invalid='ignore'):
        t1 = (-mezza - Ol) / Dl; t2 = (mezza - Ol) / Dl
    tmin = np.nanmax(np.minimum(t1, t2), -1); tmax = np.nanmin(np.maximum(t1, t2), -1)
    return np.where((tmax >= tmin) & (tmax > 0), np.maximum(tmin, 0), np.inf)

def mappa_vera(C, R, muro=1.6, mano=None, occhiali=False, sole=False, radiale=False, specchioU=False, specchioV=False,
               rumore=.002, seme=0):
    """La mappa del sensore (640×480, metri, 0 = niente misura) della scena; le letture specchiate per provare la taratura."""
    rng = np.random.default_rng(seme)
    i = (np.arange(DW) + .5) / DW; j = (np.arange(DH) + .5) / DH
    U, V = np.meshgrid(i, j)
    if specchioU: U = 1 - U
    if specchioV: V = 1 - V
    D = raggi(U, V)
    best = np.full(U.shape, muro); valido = np.ones(U.shape, bool); quale = np.full(U.shape, '', object)
    for (Ce, Re, re, nome) in ellissoidi(C, R):
        t, cs = colpo_ellissoide(D, Ce, Re, re)
        m = t < best
        best[m] = t[m]; valido[m] = cs[m] > .2; quale[m] = nome
    if mano is not None:
        Cm, Rm, mz = mano
        t = colpo_scatola(D, Cm, Rm, mz); m = t < best
        best[m] = t[m]; valido[m] = True; quale[m] = 'mano'
    Z = best.copy()
    if occhiali:                                        # i riflessi delle lenti: niente misura sugli occhi
        P = D * best[..., None]; L = (P - C) @ R
        lente = (quale == 'testa') & (np.abs(np.abs(L[..., 0]) - .032) < .02) & (np.abs(L[..., 1] + .005) < .016)
        valido &= ~lente
    Z = Z * (np.linalg.norm(D, axis=-1) if radiale else 1)
    Z = Z + rng.normal(0, rumore, Z.shape)
    if sole: valido &= rng.random(Z.shape) > .85
    Z[~valido] = 0
    Z[(Z <= .05) | (Z >= 5)] = 0
    return Z

def piccola(Z):
    """ProfonditaX: un punto ogni 4 (il centro di ogni quadretto 4×4)."""
    return Z[PASSO // 2::PASSO, PASSO // 2::PASSO][:DH // PASSO, :DW // PASSO]

def viso_arkit(C, R, passo=11):
    """I vertici del viso (come ARFaceGeometry: la parte davanti della testa col naso), uno ogni `passo`: nel mondo."""
    xs = np.linspace(-.065, .065, 35); ys = np.linspace(-.075, .105, 35)
    out = []
    for y in ys:
        for x in xs:
            h = 1 - (x / .075) ** 2 - (y / .11) ** 2
            if h <= 0: continue
            z = -.095 * np.sqrt(h)
            hn = 1 - (x / .012) ** 2 - ((y - .01) / .025) ** 2
            if hn > 0: z = min(z, -.1 - .02 * np.sqrt(hn))
            out.append([x, y, z])
    L = np.array(out)[::passo]
    return C + L @ R.T

def punti_viso(W):
    """PuntoVisoX: dove cade sull'immagine grezza (0…1), la distanza lungo l'asse e in linea retta."""
    q = np.stack([(FX * W[:, 0] / W[:, 2] + IW / 2) / IW, (FX * W[:, 1] / W[:, 2] + IH / 2) / IH], -1)
    return q, W[:, 2].copy(), np.linalg.norm(W, axis=-1)

# ── l'app (RaggiX.swift) ──
def distanze(M, Q):
    """ProfonditaX.distanza per tanti punti: la mediana dei valori buoni nel 3×3 (almeno 3), nan se no."""
    h, w = M.shape
    Q = np.asarray(Q, float)
    fuori = (Q[:, 0] < 0) | (Q[:, 0] > 1) | (Q[:, 1] < 0) | (Q[:, 1] > 1)
    cx = np.minimum(w - 1, (np.clip(Q[:, 0], 0, 1) * w).astype(int)); cy = np.minimum(h - 1, (np.clip(Q[:, 1], 0, 1) * h).astype(int))
    vals = []
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            x = cx + dx; y = cy + dy
            ok = (x >= 0) & (x < w) & (y >= 0) & (y < h)
            v = np.where(ok, M[np.clip(y, 0, h - 1), np.clip(x, 0, w - 1)], 0)
            vals.append(v)
    V = np.stack(vals, -1)
    V = np.where(V > 0, V, np.inf)
    n = np.isfinite(V).sum(-1)
    S = np.sort(V, -1)
    med = np.take_along_axis(S, np.minimum(8, n // 2)[:, None], -1)[:, 0]
    return np.where((n >= 3) & ~fuori, med, np.nan)

class Lettura:
    def __init__(s, su, sv, kx=1., ky=1., radiale=False): s.su, s.sv, s.kx, s.ky, s.radiale = su, sv, kx, ky, radiale
    def punto(s, p):
        p = np.asarray(p, float); u = 1 - p[..., 0] if s.su else p[..., 0]; v = 1 - p[..., 1] if s.sv else p[..., 1]
        return np.stack([.5 + (u - .5) * s.kx, .5 + (v - .5) * s.ky], -1)
    def stessa_mappa(s, o): return (s.su, s.sv, s.kx, s.ky) == (o.su, o.sv, o.kx, o.ky)
    def __repr__(s): return f"{'U' if s.su else '-'}{'V' if s.sv else '-'}{'r' if s.radiale else 'z'}"

def candidate(immagine=(IW, IH), mappa=(DW // PASSO, DH // PASSO)):
    ri = immagine[1] / immagine[0]; rm = mappa[1] / mappa[0]
    ritagli = [(1., 1.)]
    if abs(ri - rm) > .01 * rm: ritagli.append((1., ri / rm) if ri < rm else (rm / ri, 1.))
    return [Lettura(su, sv, k[0], k[1], r) for k in ritagli for su in (False, True) for sv in (False, True) for r in (False, True)]

TOLL, LONTANO, SCARTO_MAX = .015, .10, .10

def esame(q, z, r, M, L, passo, ampiezza):
    """EsameVisoX: l'accordo del viso di ARKit con la mappa (al suo posto e spostato su una griglia di `passo` larghezze del viso)."""
    dentro = (q[:, 0] >= 0) & (q[:, 0] <= 1) & (q[:, 1] >= 0) & (q[:, 1] <= 1)
    q, z, r = q[dentro], z[dentro], r[dentro]
    n0 = len(q)
    if n0 < 15: return None
    lx, ly = q[:, 0].max() - q[:, 0].min(), q[:, 1].max() - q[:, 1].min()
    if lx < .01 or ly < .01: return None
    e = r if L.radiale else z
    def prova_(s):
        qs = q + s
        d = distanze(M, L.punto(qs))
        ok = ~np.isnan(d) & (qs[:, 0] >= 0) & (qs[:, 0] <= 1) & (qs[:, 1] >= 0) & (qs[:, 1] <= 1)
        diff = d[ok] - e[ok]
        lont = int((diff > LONTANO).sum())
        if len(diff) < 3: return 0., 0., len(diff), lont
        delta = float(np.clip(np.sort(diff)[len(diff) // 2], -SCARTO_MAX, SCARTO_MAX))
        return float((np.abs(diff - delta) < TOLL).sum()) / n0, delta, len(diff), lont
    a0, d0, v0, l0 = prova_(np.zeros(2))
    best, bs = a0, 0.
    for i in range(-ampiezza, ampiezza + 1):
        for j in range(-ampiezza, ampiezza + 1):
            if i == 0 and j == 0: continue
            a, _, _, _ = prova_(np.array([i * passo * lx, j * passo * ly]))
            if a > best: best, bs = a, float(np.hypot(i, j) * passo)
    return dict(punti=n0, accordo=a0, migliore=best, spostamento=bs, lontani=l0 / n0, validi=v0 / n0, scarto=d0)

# le soglie (le stesse dell'app)
MIGLIORE_MIN, SALTO_MIN, SPOST_MIN, VALIDI_MIN, LONTANI_MIN, BENE_MIN = .6, .25, .15, .5, .5, .5

def fuori_posto(e):
    return (e['migliore'] >= MIGLIORE_MIN and e['migliore'] - e['accordo'] >= SALTO_MIN and e['spostamento'] >= SPOST_MIN) or \
           (e['validi'] >= VALIDI_MIN and e['lontani'] >= LONTANI_MIN)

def bene(e): return e['accordo'] >= BENE_MIN and not fuori_posto(e)

class Taratura:
    """TaraturaProfonditaX: sceglie la lettura (dopo 6 mappe, ≥ 0,6, 0,2 sopra le letture diverse), poi l'esame del viso."""
    def __init__(s):
        s.lettura = None; s.cand = None; s.punt = None; s.mappe = 0; s.storto = False; s.di_fila = 0; s.ultimo = None; s.cambi = 0
    def punteggio(s, e):
        if e is None: return 0.
        return e['accordo'] - 2 * max(0., e['migliore'] - e['accordo'] - .05)
    def esamina(s, q, z, r, M):
        if s.cand is None: s.cand = candidate(); s.punt = np.zeros(len(s.cand))
        s.mappe += 1
        if s.lettura is None or s.mappe % 4 == 0:              # prima della taratura a ogni mappa, poi una volta su 4
            for k, c in enumerate(s.cand):
                sc = s.punteggio(esame(q, z, r, M, c, .15, 2))
                s.punt[k] = sc if s.mappe == 1 else s.punt[k] * .7 + sc * .3
            b = int(np.argmax(s.punt))
            sec = max([s.punt[k] for k, c in enumerate(s.cand) if not c.stessa_mappa(s.cand[b])], default=0.)
            if s.lettura is None:
                if s.mappe >= 6 and s.punt[b] >= .6 and s.punt[b] - sec >= .2: s.lettura = s.cand[b]
            elif not s.cand[b].stessa_mappa(s.lettura):
                cur = max(s.punt[k] for k, c in enumerate(s.cand) if c.stessa_mappa(s.lettura))
                if s.punt[b] >= .6 and s.punt[b] - cur >= .3: s.lettura = s.cand[b]; s.cambi += 1
        if s.lettura is None: s.ultimo = None; return False
        e = esame(q, z, r, M, s.lettura, .1, 6)
        s.ultimo = e
        if e is None: s.di_fila = 0; return s.storto
        if fuori_posto(e):
            s.di_fila += 1
            if s.di_fila >= 2: s.storto = True
        else:
            s.di_fila = 0
            if bene(e): s.storto = False
        return s.storto

PALMO = ['wrist', 'thumbCMC', 'indexMCP', 'middleMCP', 'ringMCP', 'littleMCP']

def mano_sul_viso(palmo_q, viso_q, viso_e, M, L, scarto):
    """manoSulViso: i punti del palmo sopra il viso dove il sensore vede il viso (o più lontano), non una mano davanti.
    Torna (con la misura, dietro). Si scarta se dietro ≥ 3 e ≥ 60% di quelli con la misura."""
    lato = np.array([IW, IH], float)
    fq = viso_q * lato
    larg = fq[:, 0].max() - fq[:, 0].min()
    if larg < 10: return 0, 0
    rho = .15 * larg
    misurati = dietro = 0
    for p in palmo_q:
        pq = np.asarray(p) * lato
        dd = np.linalg.norm(fq - pq, axis=-1)
        idx = np.argsort(dd)[:3]
        idx = idx[dd[idx] <= rho]
        if len(idx) == 0: continue
        w = 1 / np.maximum(dd[idx], 1.)
        e = float((viso_e[idx] * w).sum() / w.sum())
        d = distanze(M, L.punto(np.asarray(p)[None]))[0]
        if np.isnan(d): continue
        misurati += 1
        if d >= e + scarto - .015: dietro += 1
    return misurati, dietro

def scartata(misurati, dietro): return dietro >= 3 and dietro >= .6 * misurati
