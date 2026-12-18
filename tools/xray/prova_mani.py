"""Prova gratis (numpy) delle formule nuove degli X-RAY (16 dic 2026), le stesse di RaggiX.swift:
1. la mano: le dita viste da Vision (2D) → le giunture in 3D (palmo piatto alla sua distanza, ogni osso sul raggio del suo punto,
   lungo quanto a riposo, piegato verso il palmo) → le 17 ossa (cornici) → la pelle piegata (SCNSkinner: somma pesata delle matrici).
   Mani destre e sinistre (allo specchio), palmo verso la fotocamera e di dorso, dita dritte, piegate, pugno.
2. il gomito (due ossa) tra spalla e polso, dalla parte del polo.
3. un'altra persona vista da Vision (anche in un video): la distanza dalla misura del busto, i punti sul piano, i segmenti in posa:
   i punti del modello in posa devono cadere sui punti di Vision; di fronte e di spalle (fotocamera dietro).
4. 15.0 (27): la proiezione coi conti di ARKit (ProiezioneX: dallo schermo al mondo e ritorno, anche allo specchio) e il filtro della
   mano (One Euro più la previsione di al massimo 50 ms, solo se si muove) contro il vecchio 55%: la mano che si muove resta più
   vicina al vero (almeno il 40% in meno di scarto), quella ferma non trema di più.
5. 15.0 (28): i punti di Vision tornano nel mondo con la fotocamera della foto (SELFIE col telefono che gira) e la mano del CORPO si
   attacca al polso della stessa foto (persona che cammina).
6. 15.0 (29): il CORPO coi punti di Vision: la testa ferma sugli occhi, la giuntura corretta sul punto di Vision alla distanza di
   ARKit, destra e sinistra scelte bene, le gambe nascoste quando non si vedono.
7. 15.0 (30): la fluidità: i corpi da Vision (TracciaX: One Euro + previsione 100 ms + molla 35) e la mano del SELFIE (molla 80,
   previsione 80 ms) scattano meno di prima senza perdere precisione oltre la tolleranza scritta; la taratura col telefono che gira.
8. 15.0 (30): una giuntura che Vision perde per un'analisi resta (0,3 s; le gambe del CORPO 0,5 s): niente lampeggi.
10. 15.0 (31), 17 dic: il CORPO dallo scheletro 2D di ARKit (la persona in foto non viene più gigante), la similitudine dal 3D
    al 2D, il filtro sullo schermo, la sola testa.
9. 15.0 (30): la grafica sopra la figura: il busto dal centro delle anche a quello delle spalle (le spalle del modello su quelle vere),
   braccia e gambe sui raggi dei punti visti e lunghe come il modello (SollevaX: anche puntate verso il telefono), senza salti
   avanti-indietro, la testa attaccata al collo del busto, sugli occhi veri e grande come il corpo.
11. 15.0 (32), 17 dic: solo quello che si vede (arti senza i loro punti nascosti, il busto senza le anche tagliato poco sotto la
    giuntura vista più in basso; la persona intera come prima), il velo da un lato (la pelle è un guscio chiuso: metà delle passate,
    lo stesso scuro), Vision per le persone 15 volte al secondo col tempo, la persona di ARKit solo col suo 2D.
12. 15.0 (33), 18 dic: la profondità vera del selfie (TrueDepth, con profondita.py: scena finta di testa, naso, collo, spalle, muro,
    mani): la taratura della mappa, la testa nascosta solo quando ARKit la mette fuori posto, la mano sul viso che non c'è o sta
    dietro la testa scartata (quella vera no), le persone che spariscono col telefono fermo, Vision a vuoto, le immagini accodate.
Uso: python3 tools/xray/prova_mani.py (legge Untitled Project/xray-corpo.bin). Esce con 1 se una prova non passa."""
import zlib, json, struct, sys, os, numpy as np

QUI = os.path.dirname(os.path.abspath(__file__))
BIN = os.path.join(QUI, '..', '..', 'Untitled Project', 'xray-corpo.bin')
rng = np.random.default_rng(16122026)
esiti = []


def prova(ok, testo):
    esiti.append(bool(ok)); print(('✓ ' if ok else '✗ ') + testo)


def leggi(percorso):
    d = zlib.decompress(open(percorso, 'rb').read(), -15)
    L = struct.unpack('<I', d[4:8])[0]; h = json.loads(d[8:8 + L]); base = 8 + L
    lo, hi = np.array(h['riquadro'][0]), np.array(h['riquadro'][1]); S = {}
    for s in h['strati']:
        q = np.frombuffer(d, '<u2', s['v'] * 3, base + s['p']).reshape(-1, 3).astype(float)
        I = np.frombuffer(d, '<u4' if s['i32'] else '<u2', s['t'] * 3, base + s['i']).reshape(-1, 3).astype(int)
        o = None
        if 'o' in s:
            b = np.frombuffer(d, np.uint8, s['v'] * 8, base + s['o']).reshape(-1, 8); o = (b[:, :4].astype(int), b[:, 4:].astype(float) / 255)
        S[s['nome']] = (lo + q / 65535 * (hi - lo), I, o)
    return h, S


# ── le formule dell'app (PoseRaggiX, ManoRaggiX) ──
def cornice(a, b, lat=None, avanti=None, verso=-1.0):
    d = (b - a) * verso
    if np.linalg.norm(d) <= 1e-3: return None
    y = d / np.linalg.norm(d)
    if lat is not None: x = lat - y * (lat @ y)
    else:
        x = np.cross(y, avanti if avanti is not None else np.array([0, 0, 1.0]))
        if np.linalg.norm(x) < .05: x = np.cross(y, np.array([0, 1.0, 0]))
    if np.linalg.norm(x) <= 1e-4: return None
    x = x / np.linalg.norm(x); return (a, x, y, np.cross(x, y))


def matrice(c, s=1.0):
    o, x, y, z = c; M = np.eye(4); M[:3, 0] = x * s; M[:3, 1] = y * s; M[:3, 2] = z * s; M[:3, 3] = o; return M


def punto(M, p): return (M @ np.append(p, 1))[:3]


def gomito(S, W, lu, lf, polo):
    d = W - S; D0 = np.linalg.norm(d); u = d / D0 if D0 > 1e-5 else np.array([0, -1.0, 0])
    D = min(max(D0, abs(lu - lf) + .001), lu + lf - .001)
    a = (lu * lu - lf * lf + D * D) / (2 * D); h = np.sqrt(max(0, lu * lu - a * a))
    p = polo - u * (polo @ u)
    if np.linalg.norm(p) < 1e-4: p = np.cross(u, [1, 0, 0])
    return S + u * a + p / np.linalg.norm(p) * h


def sul_raggio(C, u, P, L, vicino):
    oc = P - C; b = u @ oc; disc = b * b - (oc @ oc - L * L)
    t = b if disc < 0 else (b - np.sqrt(disc) if vicino else b + np.sqrt(disc))
    return C + u * max(.01, t)


class Mano:
    def __init__(self, info, destra):
        self.info = info; self.destra = destra
        sp = np.array(info['sx'])
        self.specchio = np.eye(4) if destra else (np.block([[np.eye(3), sp[:, None]], [np.zeros((1, 3)), np.ones((1, 1))]]) @ np.diag([-1, 1, 1, 1.0]))
        self.riposo = {k: (np.array(v) if destra else np.array(v) * [-1, 1, 1] + sp) for k, v in info['giunture'].items()}
        lat = self.riposo['indexMCP'] - self.riposo['littleMCP']
        self.cornici = [cornice(self.riposo[o['da']], self.riposo[o['a']], lat, verso=1) for o in info['ossa']]

    def posa(self, L, A=None):
        r = self.riposo; W, MM, MI, ML = L['wrist'], L['middleMCP'], L['indexMCP'], L['littleMCP']
        lat = MI - ML; v0 = cornice(W, MM, lat, verso=1)
        sP = min(1.8, max(.5, np.linalg.norm(MM - W) / max(.001, np.linalg.norm(r['middleMCP'] - r['wrist']))))
        M = [np.eye(4)] * len(self.info['ossa'])
        M[0] = matrice(v0, sP) @ np.linalg.inv(matrice(self.cornici[0])) @ self.specchio
        for i, o in enumerate(self.info['ossa']):
            if i == 0: continue
            if o['padre'] < 0: M[i] = (A @ self.specchio) if A is not None else M[0]; continue
            v = cornice(L[o['da']], L[o['a']], lat, verso=1) if o['da'] in L and o['a'] in L else None
            if v is not None and self.cornici[i] is not None:
                a, b = L[o['da']], L[o['a']]
                s = min(1.8, max(.5, np.linalg.norm(b - a) / max(.001, np.linalg.norm(r[o['a']] - r[o['da']]))))
                M[i] = matrice(v, s) @ np.linalg.inv(matrice(self.cornici[i])) @ self.specchio
            else:
                M[i] = M[o['padre']] if o['padre'] < i else M[0]
        return np.array(M)


def skin(P, o, M):
    idx, w = o; Ph = np.hstack([P, np.ones((len(P), 1))]); out = np.zeros((len(P), 3))
    for k in range(4): out += w[:, k, None] * np.einsum('nij,nj->ni', M[idx[:, k]], Ph)[:, :3]
    return out


# ── la fotocamera: in 0, guarda verso −z (come SceneKit); 1920×1440, fx 1450 px ──
F, LARGO, ALTO = 1450.0, 1440.0, 1920.0


def proietta(P): return np.array([LARGO / 2 + F * P[0] / -P[2], ALTO / 2 - F * P[1] / -P[2]])


def nel_mondo(s, d): return np.array([(s[0] - LARGO / 2) / F * d, -(s[1] - ALTO / 2) / F * d, -d])


def rot(asse, ang):
    a = np.asarray(asse, float); a /= np.linalg.norm(a)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]]); return np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K


h, S = leggi(BIN)
info = h['mano']
CATENE = [['thumbCMC', 'thumbMP', 'thumbIP', 'thumbTip']] + [[f'{d}MCP', f'{d}PIP', f'{d}DIP', f'{d}Tip'] for d in ['index', 'middle', 'ring', 'little']]


def mano_vera(mano, curl, R, T):
    """le giunture vere: a riposo, dita piegate di `curl` verso il palmo a ogni giuntura, poi girate (R) e spostate (T)"""
    r = mano.riposo; L = {k: v.copy() for k, v in r.items()}
    lat = r['indexMCP'] - r['littleMCP']; dita = r['middleMCP'] - r['wrist']
    palmo = np.cross(lat, dita) * (1 if mano.destra else -1); palmo /= np.linalg.norm(palmo)
    asse = np.cross(dita, palmo); asse /= np.linalg.norm(asse)          # ruotare di +curl porta le dita verso il palmo
    for cat in CATENE:
        for i in range(len(cat) - 1):
            Q = rot(asse, curl if 'thumb' not in cat[0] else curl * .6)
            for j in cat[i + 1:]: L[j] = L[cat[i]] + Q @ (L[j] - L[cat[i]])
    c = r['wrist']
    return {k: R @ (v - c) + T for k, v in L.items() if k != 'avambraccio'}, palmo


def piatta(mano, punti2d, k=1.0):
    """il metodo di prima (15.0 (25)): tutte le giunture sul piano del palmo, ogni osso accorciato quanto sullo schermo"""
    r = mano.riposo
    d = F * np.linalg.norm(r['wrist'] - r['middleMCP']) * k / np.linalg.norm(punti2d['wrist'] - punti2d['middleMCP'])
    return {q: nel_mondo(p, d) for q, p in punti2d.items()}


def ricostruisci(mano, punti2d, k=1.0):
    """come l'app: la distanza dalla misura del palmo, il palmo piatto, ogni osso sul raggio del suo punto"""
    r = mano.riposo
    pixel = np.linalg.norm(punti2d['wrist'] - punti2d['middleMCP'])
    d = F * np.linalg.norm(r['wrist'] - r['middleMCP']) * k / pixel
    C = np.zeros(3)
    piano = {q: nel_mondo(p, d) for q, p in punti2d.items()}
    raggio = {q: nel_mondo(p, 1) / np.linalg.norm(nel_mondo(p, 1)) for q, p in punti2d.items()}
    L = {q: piano[q] for q in ['wrist', 'thumbCMC', 'indexMCP', 'middleMCP', 'ringMCP', 'littleMCP']}
    np_ = np.cross(piano['indexMCP'] - piano['littleMCP'], piano['middleMCP'] - piano['wrist'])
    if not mano.destra: np_ = -np_
    verso = np_ @ (C - piano['wrist']) > 0
    for cat in CATENE:
        for i in range(1, len(cat)):
            L[cat[i]] = sul_raggio(C, raggio[cat[i]], L[cat[i - 1]], np.linalg.norm(r[cat[i]] - r[cat[i - 1]]) * k, verso)
    return L


print('\n== 1. la mano: dalle dita di Vision alle ossa e alla pelle ==')
for destra in (True, False):
    mano = Mano(info, destra)
    nome = 'destra' if destra else 'sinistra'
    pelle_o = S['mano_pelle']
    for curl, titolo in [(0.0, 'dita dritte'), (.45, 'dita piegate (26°)'), (1.1, 'pugno (63°)')]:
        for verso_palmo, ang in [('palmo verso la fotocamera', 0.0), ('dorso verso la fotocamera', np.pi)]:
            # la mano davanti al viso a 40 cm, dita in su, girata come richiesto
            r = mano.riposo; dita = r['middleMCP'] - r['wrist']; lat = r['indexMCP'] - r['littleMCP']
            palmo = np.cross(lat, dita) * (1 if destra else -1)
            # R0 porta le dita in su (+y) e il palmo verso la fotocamera (+z)
            y0 = dita / np.linalg.norm(dita); z0 = palmo - y0 * (palmo @ y0); z0 /= np.linalg.norm(z0); x0 = np.cross(y0, z0)
            R0 = np.vstack([x0, y0, z0])
            R = rot([0, 1, 0], ang) @ rot([1, 0, 0], .15) @ R0
            vere, _ = mano_vera(mano, curl, R, np.array([.03, -.05, -.40]))
            p2 = {q: proietta(p) + rng.normal(0, .6, 2) for q, p in vere.items()}
            L = ricostruisci(mano, p2)
            e3 = np.mean([np.linalg.norm(L[q] - vere[q]) for q in vere]) * 1000
            e2 = np.max([np.linalg.norm(proietta(L[q]) - p2[q]) for q in vere])
            # la pelle: con le ossa ricostruite e con quelle vere
            Mv = mano.posa(vere); Mr = mano.posa(L); Mp = mano.posa(piatta(mano, p2))
            Pv = skin(pelle_o[0], pelle_o[2], Mv); Pr = skin(pelle_o[0], pelle_o[2], Mr); Pp = skin(pelle_o[0], pelle_o[2], Mp)
            e2p = np.median([np.linalg.norm(proietta(a) - proietta(b)) for a, b in zip(Pv[::7], Pr[::7])])
            e2v = np.median([np.linalg.norm(proietta(a) - proietta(b)) for a, b in zip(Pv[::7], Pp[::7])])
            # lunghezze delle ossa ricostruite (devono restare quelle vere)
            lun = max(abs(np.linalg.norm(L[c[i]] - L[c[i - 1]]) - np.linalg.norm(r[c[i]] - r[c[i - 1]])) for c in CATENE for i in range(1, 4)) * 1000
            # quello che si vede: le giunture sui punti di Vision, la pelle sullo schermo vicina a quella vera (meglio del metodo
            # di prima, o uguale a dita dritte), le ossa lunghe quanto sono; la profondità (3D) si riporta soltanto
            ok = e2 < 2.5 and e2p < 7 and lun < 2 and (e2p <= e2v + .3)
            prova(ok, f'{nome}, {titolo}, {verso_palmo}: giunture sui punti di Vision (max {e2:.1f} px), pelle sullo schermo '
                      f'{e2p:.1f} px (prima {e2v:.1f}), ossa lunghe giuste (±{lun:.1f} mm), profondità media {e3:.0f} mm')

# la pelle resta attaccata al braccio: col polso piegato il bordo del polso (pesato sull'avambraccio) non si muove
mano = Mano(info, True)
P, I, o = S['mano_pelle']
idx, w = o
bordo = (w[:, 0] == 1) & (idx[:, 0] == 16)
vere, _ = mano_vera(mano, .6, rot([1, 0, 0], .5), np.zeros(3))
A = np.eye(4)
M = mano.posa(vere, A)
spost = np.linalg.norm(skin(P, o, M)[bordo] - P[bordo], axis=1).max() * 1000
prova(bordo.sum() > 20 and spost < .01, f'il bordo del polso ({bordo.sum()} vertici) resta sul braccio col polso e le dita piegati (spostamento {spost:.3f} mm)')
# pesi: somma 1, ossa valide
tutti_ok = all(abs(S[n][2][1].sum(1) - 1).max() < .01 and S[n][2][0].max() < len(info['ossa']) for n in ['mano_ossa', 'mano_muscoli', 'mano_vasi', 'mano_pelle'])
prova(tutti_ok, 'i pesi di ogni vertice sommano 1 e le ossa sono tra le 17')
# la sinistra: allo specchio, attaccata al polso sinistro del corpo (a riposo la matrice dell'avambraccio è l'identità)
G = {k: np.array(v) for k, v in h['giunture'].items()}
ms = Mano(info, False)
off = np.linalg.norm(ms.riposo['wrist'] - (G['polso_sx'] if 'polso_sx' in G else ms.riposo['wrist']))
Ps = skin(P, o, np.array([ms.specchio] * 17))
prova(Ps[:, 0].mean() > 0 and np.linalg.norm(Ps.mean(0)[[1, 2]] - P.mean(0)[[1, 2]]) < .005,
      f'la mano sinistra (specchio) sta dal lato sinistro del corpo (x medio {Ps[:, 0].mean():+.3f} m), alla stessa altezza della destra')

print('\n== 2. il gomito tra spalla e polso ==')
peggio = 0; lato_ok = True
for _ in range(400):
    S_ = rng.normal(0, .3, 3); lu, lf = rng.uniform(.25, .33), rng.uniform(.22, .3)
    W_ = S_ + rng.normal(0, 1, 3) * rng.uniform(.05, lu + lf - .02) / np.sqrt(3)
    polo = rng.normal(0, 1, 3)
    E = gomito(S_, W_, lu, lf, polo)
    D = np.linalg.norm(W_ - S_)
    if abs(lu - lf) + .002 < D < lu + lf - .002:
        peggio = max(peggio, abs(np.linalg.norm(E - S_) - lu), abs(np.linalg.norm(W_ - E) - lf))
        u = (W_ - S_) / D; p = polo - u * (polo @ u)
        if np.linalg.norm(p) > .05 and (E - S_ - u * ((E - S_) @ u)) @ p < 0: lato_ok = False
prova(peggio < 1e-5 and lato_ok, f'braccio e avambraccio lunghi giusti (scarto {peggio * 1000:.4f} mm), il gomito dalla parte del polo')

print('\n== 3. un\'altra persona (accanto o in un video): dai punti di Vision alla posa ==')
r = lambda k: G[k]
busto_r, spalle_r = np.linalg.norm(r('collo') - r('bacino')), np.linalg.norm(r('spalla_sx') - r('spalla_dx'))
ARTI = [('braccio_dx', 'spalla_dx', 'gomito_dx'), ('avambraccio_dx', 'gomito_dx', 'polso_dx'), ('braccio_sx', 'spalla_sx', 'gomito_sx'),
        ('avambraccio_sx', 'gomito_sx', 'polso_sx'), ('coscia_dx', 'anca_dx', 'ginocchio_dx'), ('gamba_dx', 'ginocchio_dx', 'caviglia_dx'),
        ('coscia_sx', 'anca_sx', 'ginocchio_sx'), ('gamba_sx', 'ginocchio_sx', 'caviglia_sx')]


def persona_vista(R, T, dimezzata=False):
    """i punti di Vision di una persona vera (il modello a riposo girato e spostato): collo = tra le spalle, bacino = tra le anche"""
    nomi = ['spalla_sx', 'spalla_dx', 'gomito_sx', 'gomito_dx', 'polso_sx', 'polso_dx', 'anca_sx', 'anca_dx', 'ginocchio_sx', 'ginocchio_dx', 'caviglia_sx', 'caviglia_dx']
    V = {k: R @ r(k) + T for k in nomi}
    V['collo'] = (V['spalla_sx'] + V['spalla_dx']) / 2; V['bacino'] = (V['anca_sx'] + V['anca_dx']) / 2
    if dimezzata:
        for k in ['anca_sx', 'anca_dx', 'ginocchio_sx', 'ginocchio_dx', 'caviglia_sx', 'caviglia_dx', 'bacino']: V.pop(k)
    return V


def posa_altra(P, camera, selfie):
    """come posaAltra nell'app (15.0 (30): il busto dal centro delle anche a quello delle spalle): torna (busto, segmenti, scambia, dietro)"""
    sS, sD = P['spalla_sx'], P['spalla_dx']; col = (sS + sD) / 2
    rAn, rSp = (r('anca_sx') + r('anca_dx')) / 2, (r('spalla_sx') + r('spalla_dx')) / 2; busto31_r = np.linalg.norm(rSp - rAn)
    rLat = (r('anca_sx') - r('anca_dx')) + (r('spalla_sx') - r('spalla_dx'))
    sc_sp = np.linalg.norm(sS - sD) / spalle_r
    if 'anca_sx' in P and 'anca_dx' in P: bac = (P['anca_sx'] + P['anca_dx']) / 2; visto = True
    elif 'bacino' in P: bac = P['bacino']; visto = True
    else:
        giu = np.cross(sS - sD, col - camera); giu /= np.linalg.norm(giu)
        if giu[1] > 0: giu = -giu
        bac = col + giu * busto31_r * min(1.3, max(.75, sc_sp)); visto = False
    rB = cornice(rAn, rSp, rLat, verso=1); vB = cornice(bac, col, None, camera - bac, verso=1)
    lati = (sS - sD) @ vB[1]
    scambia = selfie and lati < -.04; dietro = (not selfie) and lati < -.04
    if dietro: vB = cornice(bac, col, None, bac - camera, verso=1)
    g = lambda k: P.get(k[:-3] + ('_dx' if k.endswith('_sx') else '_sx')) if scambia and k[-3:] in ('_sx', '_dx') else P.get(k)
    sB = min(1.3, max(.75, np.linalg.norm(bac - col) / busto31_r)) if visto else min(1.3, max(.75, sc_sp))
    busto = matrice(vB, sB) @ np.linalg.inv(matrice(rB))
    seg = {'busto': busto}
    padri = {'avambraccio_dx': 'braccio_dx', 'avambraccio_sx': 'braccio_sx', 'gamba_dx': 'coscia_dx', 'gamba_sx': 'coscia_sx'}
    for nome, x, z in ARTI:
        va, vz = g(x), g(z)
        if va is None or vz is None: seg[nome] = seg.get(padri.get(nome, ''), busto); continue
        cr = cornice(r(x), r(z), None, rB[3]); cv = cornice(va, vz, None, vB[3])
        s = min(1.3, max(.75, np.linalg.norm(vz - va) / np.linalg.norm(r(z) - r(x))))
        seg[nome] = matrice(cv, s) @ np.linalg.inv(matrice(cr))
    return seg, scambia, dietro


for titolo, R, T, dimezzata, selfie in [
        ('di fronte a 3 m (fotocamera dietro)', rot([0, 1, 0], .2), np.array([.3, -.2, -3.0]), False, False),
        ('di spalle a 4 m (fotocamera dietro)', rot([0, 1, 0], np.pi + .1), np.array([-.4, 0, -4.0]), False, False),
        ('in un video: dalla vita in su, grande come in TV a 2,5 m', rot([0, 1, 0], -.15) * .18, np.array([0, .05, -2.5]), True, False),
        ('accanto al selfie (immagine a specchio: lati di Vision scambiati)', rot([0, 1, 0], .1), np.array([.5, -.3, -1.8]), False, True)]:
    V = persona_vista(R[:3, :3] if R.shape == (3, 3) else R, T, dimezzata)
    if selfie:   # col selfie Vision guarda l'immagine a specchio: la sua «sinistra» è la destra della persona
        V = {(k[:-3] + ('_dx' if k.endswith('_sx') else '_sx')) if k[-3:] in ('_sx', '_dx') else k: v for k, v in V.items()}
    p2 = {k: proietta(v) for k, v in V.items()}
    # la distanza dalla misura (come l'app): la più piccola tra quella delle spalle e quella del busto
    d = F * spalle_r / np.linalg.norm(p2['spalla_sx'] - p2['spalla_dx'])
    busto31_r = np.linalg.norm((r('spalla_sx') + r('spalla_dx')) / 2 - (r('anca_sx') + r('anca_dx')) / 2)   # 15.0 (30): come candidato()
    if 'bacino' in p2: d = min(d, F * busto31_r / np.linalg.norm(p2['collo'] - p2['bacino']))
    P = {k: nel_mondo(v, d) for k, v in p2.items()}
    seg, scambia, dietro = posa_altra(P, np.zeros(3), selfie)
    # i punti del modello in posa (le giunture di ogni segmento) devono cadere sui punti di Vision
    err = []
    gs = (lambda k: (k[:-3] + ('_dx' if k.endswith('_sx') else '_sx')) if k[-3:] in ('_sx', '_dx') else k) if scambia else (lambda k: k)
    for nome, x, z in ARTI:
        if gs(x) in p2 and gs(z) in p2:
            err.append(np.linalg.norm(proietta(punto(seg[nome], r(z))) - p2[gs(z)]))
            err.append(np.linalg.norm(proietta(punto(seg[nome], r(x))) - p2[gs(x)]))
    e = max(err)
    atteso_dietro = 'spalle' in titolo
    prova(e < 1.5 and dietro == atteso_dietro and scambia == selfie,
          f'{titolo}: le giunture del modello sui punti di Vision (max {e:.2f} px), di spalle {dietro}, lati scambiati {scambia}, a {d:.1f} m')

print('\n== 4. 15.0 (27): la proiezione coi conti di ARKit e il filtro della mano ==')
# ProiezioneX: la proiezione di ARKit (in colonne, come simd: P[:, 2] è columns.2) e la vista; schermo() e nel_mondo() come in RaggiX.swift
def proiezione_arkit(W, H, fx, fy, ox, oy, n=0.001, f=1000.0):
    P = np.zeros((4, 4)); P[0, 0] = 2 * fx / W; P[1, 1] = 2 * fy / H; P[0, 2] = ox; P[1, 2] = oy
    P[2, 2] = -(f + n) / (f - n); P[3, 2] = -1; P[2, 3] = -2 * f * n / (f - n); return P
def px_schermo(P, V, W, H, p, specchio=False):
    c = P @ (V @ np.append(p, 1))
    if c[3] <= 1e-6: return np.array([0, 0, 2.0])
    x = (c[0] / c[3] + 1) / 2 * W
    return np.array([W - x if specchio else x, (1 - c[1] / c[3]) / 2 * H, 0.5])
def px_nel_mondo(P, Vinv, W, H, s, d, specchio=False):
    x = W - s[0] if specchio else s[0]
    nx, ny = x / W * 2 - 1, 1 - s[1] / H * 2
    xc, yc = (nx + P[0, 2]) / P[0, 0], (ny + P[1, 2]) / P[1, 1]
    return (Vinv @ np.array([xc * d, yc * d, -d, 1]))[:3]
peggio = 0.0
for prova_n in range(200):
    W, H = 390.0, 844.0
    P = proiezione_arkit(W, H, rng.uniform(300, 900), rng.uniform(300, 900), rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05))
    R = rot(rng.normal(size=3), rng.uniform(0, np.pi)); T = rng.normal(size=3)
    Vinv = np.eye(4); Vinv[:3, :3] = R; Vinv[:3, 3] = T; V = np.linalg.inv(Vinv)
    sp = bool(prova_n % 2)
    s = np.array([rng.uniform(0, W), rng.uniform(0, H)]); d = rng.uniform(0.1, 5)
    w = px_nel_mondo(P, Vinv, W, H, s, d, sp)
    back = px_schermo(P, V, W, H, w, sp)
    zc = (V @ np.append(w, 1))[2]
    peggio = max(peggio, np.linalg.norm(back[:2] - s), abs(zc + d))
prova(peggio < 1e-6, f'dallo schermo al mondo e ritorno (200 fotocamere a caso, metà allo specchio): scarto massimo {peggio:.1e}')

# il filtro One Euro e la previsione (ManoRaggiX.filtra e .adesso), contro il vecchio 55% verso il punto nuovo
class Mano:
    def __init__(s): s.f = {}; s.punti = None; s.vel = None; s.vista = 0.0
    def filtra(s, x, t):
        if s.vista == 0 or t - s.vista > 0.35: s.f = {}
        dt = max(0.004, t - s.vista)
        alfa = lambda taglio: 1 / (1 + 1 / (2 * np.pi * taglio * dt))
        if 'x' not in s.f: s.f = {'x': x.copy(), 'dx': np.zeros(3)}
        else:
            dx = s.f['dx'] + ((x - s.f['x']) / dt - s.f['dx']) * alfa(1)
            s.f = {'x': s.f['x'] + (x - s.f['x']) * alfa(1.2 + 12 * np.linalg.norm(dx)), 'dx': dx}
        s.punti, s.vel, s.vista = s.f['x'], s.f['dx'], t
    def adesso(s, t):
        a = min(0.05, max(0, t - s.vista)); quanto = min(1, max(0, (np.linalg.norm(s.vel) - 0.05) / 0.10))
        return s.punti + s.vel * (a * quanto)
def simula(vera, rumore, nuovo):
    m = Mano(); vecchio = None; vista_v = 0.0; err = []; arrivi = []
    for k in range(1, 240):                       # Vision: una foto ogni 1/30 s, il risultato 40 ms dopo
        q = k / 30; arrivi.append((q + 0.040, q, vera(q) + rng.normal(scale=rumore, size=3)))
    i = 0
    for j in range(60 * 2, 60 * 7):               # lo schermo a 60 Hz, dal secondo 2 al 7
        t = j / 60
        while i < len(arrivi) and arrivi[i][0] <= t:
            _, q, x = arrivi[i]; i += 1
            if nuovo: m.filtra(x, q)
            else:
                vecchio = x if vecchio is None or q - vista_v >= 0.35 else vecchio + (x - vecchio) * 0.55; vista_v = q
        disegno = m.adesso(t) if nuovo else vecchio
        err.append(np.linalg.norm(disegno - vera(t)))
    return np.sqrt(np.mean(np.square(err)))
muove = lambda t: np.array([0.25 * np.sin(2 * np.pi * 0.6 * t), 0.08 * np.cos(2 * np.pi * 0.6 * t), -0.4])   # ~0,95 m/s al massimo
ferma = lambda t: np.array([0.05, -0.02, -0.4])
mv_v, mv_n = simula(muove, 0.002, False), simula(muove, 0.002, True)
fe_v, fe_n = simula(ferma, 0.002, False), simula(ferma, 0.002, True)
prova(mv_n < mv_v * 0.6, f'la mano che si muove: scarto dal vero {mv_v * 1000:.1f} mm (prima) → {mv_n * 1000:.1f} mm (27)')
prova(fe_n <= fe_v, f'la mano ferma (tremolio di Vision 2 mm): {fe_v * 1000:.2f} mm (prima) → {fe_n * 1000:.2f} mm (27)')

print('\n== 5. 15.0 (28): i punti di Vision con la fotocamera e il corpo della stessa foto ==')
# SELFIE col telefono in mano che gira (0,5 rad/s): la mano ferma nel mondo, la foto arriva 50 ms dopo. Prima tornava nel mondo con la
# fotocamera di adesso (spostata), ora con quella della foto (ProiezioneX salvata con lo scatto).
W, H = 390.0, 844.0
P = proiezione_arkit(W, H, 731.0, 731.0, 0.0, 0.0)
def vista_cam(ang):
    Vinv = np.eye(4); Vinv[:3, :3] = rot(np.array([0.0, 1.0, 0.0]), ang); return np.linalg.inv(Vinv), Vinv
mano_mondo = np.array([0.08, -0.05, -0.40])
peggio_prima = peggio_ora = 0.0
for k in range(50):
    a0 = rng.uniform(-0.3, 0.3); a1 = a0 + 0.5 * 0.050                 # 50 ms dopo
    V0, Vi0 = vista_cam(a0); V1, Vi1 = vista_cam(a1)
    s = px_schermo(P, V0, W, H, mano_mondo)[:2]                         # dove Vision la vede nella foto
    d0 = -(V0 @ np.append(mano_mondo, 1))[2]
    prima = px_nel_mondo(P, Vi1, W, H, s, d0)                           # fotocamera di adesso
    ora = px_nel_mondo(P, Vi0, W, H, s, d0)                             # fotocamera della foto
    peggio_prima = max(peggio_prima, np.linalg.norm(prima - mano_mondo)); peggio_ora = max(peggio_ora, np.linalg.norm(ora - mano_mondo))
prova(peggio_ora < 1e-9 and peggio_prima > 0.005,
      f'SELFIE, telefono che gira a 0,5 rad/s: la mano nel mondo sbaglia di {peggio_prima * 1000:.1f} mm (prima) → {peggio_ora * 1000:.4f} mm (28)')
# CORPO: la persona cammina a 1 m/s, la mano ferma rispetto al polso; la foto arriva 60 ms dopo. Prima la mano si attaccava al polso
# di adesso con lo scarto di quel che la persona aveva fatto nel frattempo; ora al polso della stessa foto.
vel = np.array([1.0, 0.0, 0.0]); polso0 = np.array([0.2, 1.0, -2.0]); r_mano = np.array([0.0, -0.08, 0.02])
polso = lambda t: polso0 + vel * t
t0, t1, t2 = 1.0, 1.06, 1.08                                            # foto, arrivo, disegno
rel_prima = (polso(t0) + r_mano) - polso(t1)
rel_ora = (polso(t0) + r_mano) - polso(t0)
e_prima = np.linalg.norm((polso(t2) + rel_prima) - (polso(t2) + r_mano)); e_ora = np.linalg.norm((polso(t2) + rel_ora) - (polso(t2) + r_mano))
prova(e_ora < 1e-9 and e_prima > 0.05, f'CORPO, persona a 1 m/s: la mano staccata dal polso di {e_prima * 1000:.0f} mm (prima) → {e_ora * 1000:.0f} mm (28)')

print('\n== 6. 15.0 (29): il CORPO corretto coi punti di Vision ==')
# la testa ferma sugli occhi (testaSugliOcchi) contro quella ferma sul collo: i numeri veri del modello (xray-testa.bin)
oS = np.array([0.0298, -0.0287, 0.0519]); oD = np.array([-0.0299, -0.0288, 0.0519]); colloR = np.array([0.0, -0.1685, -0.0356])
def cornice_o(c, o): return (np.array(o, dtype=float), c[1], c[2], c[3])   # la stessa cornice con un'altra origine
def testa_collo(col, eS, eD):
    rT = cornice(colloR, (oS + oD) / 2, lat=oS - oD, verso=1.0); vT = cornice(col, (eS + eD) / 2, lat=eS - eD, verso=1.0)
    sT = min(1.3, max(0.75, np.linalg.norm(col - (eS + eD) / 2) / np.linalg.norm(colloR - (oS + oD) / 2)))
    return matrice(vT, sT) @ np.linalg.inv(matrice(rT, 1.0))
def testa_occhi(col, eS, eD):
    occhiR = (oS + oD) / 2; occhiP = (eS + eD) / 2
    rT = cornice(colloR, occhiR, lat=oS - oD, verso=1.0); vT = cornice(col, occhiP, lat=eS - eD, verso=1.0)
    sT = min(1.3, max(0.75, np.linalg.norm(col - occhiP) / np.linalg.norm(colloR - occhiR)))
    return matrice(cornice_o(vT, occhiP), sT) @ np.linalg.inv(matrice(cornice_o(rT, occhiR), 1.0))
peggio_c = peggio_o = 0.0; uguale = 0.0
for k in range(100):
    R = rot(rng.normal(size=3), rng.uniform(0, 0.6)); T = rng.normal(size=3)
    allunga = rng.uniform(1.5, 2.0)                                     # il collo di ARKit/Vision più basso: fuori dal limite 1,3
    col = R @ colloR + T; occhi = R @ ((oS + oD) / 2 - colloR) * allunga + col
    lat = R @ (oS - oD); eS = occhi + lat / 2; eD = occhi - lat / 2
    occhiR = (oS + oD) / 2
    peggio_c = max(peggio_c, np.linalg.norm(punto(testa_collo(col, eS, eD), occhiR) - occhi))
    peggio_o = max(peggio_o, np.linalg.norm(punto(testa_occhi(col, eS, eD), occhiR) - occhi))
    # dentro il limite le due danno la stessa testa
    occhi2 = R @ ((oS + oD) / 2 - colloR) * 1.1 + col
    uguale = max(uguale, np.abs(testa_collo(col, occhi2 + lat / 2, occhi2 - lat / 2) - testa_occhi(col, occhi2 + lat / 2, occhi2 - lat / 2)).max())
prova(peggio_o < 1e-9 and peggio_c > 0.02,
      f'la testa sugli occhi: occhi del modello lontani da quelli veri {peggio_c * 1000:.0f} mm (prima, collo basso) → {peggio_o * 1000:.4f} mm (29)')
prova(uguale < 1e-9, f'dentro il limite di grandezza la testa non cambia (scarto {uguale:.1e})')

# la correzione: il punto di Vision alla distanza della giuntura di ARKit cade sul punto di Vision e resta alla distanza di ARKit
W, H = 390.0, 844.0
peggio_s = peggio_d = 0.0
for k in range(200):
    P = proiezione_arkit(W, H, rng.uniform(300, 900), rng.uniform(300, 900), 0.0, 0.0)
    Rv = rot(rng.normal(size=3), rng.uniform(0, np.pi)); Vinv = np.eye(4); Vinv[:3, :3] = Rv; Vinv[:3, 3] = rng.normal(size=3)
    V = np.linalg.inv(Vinv); C = Vinv[:3, 3]; avanti = -Vinv[:3, 2]
    a = C + avanti * rng.uniform(0.5, 4) + Rv[:, 0] * rng.uniform(-0.5, 0.5)     # la giuntura di ARKit
    s = px_schermo(P, V, W, H, a)[:2] + rng.uniform(-80, 80, size=2)              # dove la vede Vision
    d = float(np.dot(a - C, avanti))
    w = px_nel_mondo(P, Vinv, W, H, s, d)
    peggio_s = max(peggio_s, np.linalg.norm(px_schermo(P, V, W, H, w)[:2] - s)); peggio_d = max(peggio_d, abs(np.dot(w - C, avanti) - d))
prova(peggio_s < 1e-6 and peggio_d < 1e-9, f'la giuntura corretta cade sul punto di Vision ({peggio_s:.1e} punti) alla distanza di ARKit ({peggio_d:.1e} m)')

# destra e sinistra: Vision le scambia → si sceglie il verso più vicino ad ARKit (soglia 0,7 come nell'app)
def sceglie_scambio(vis, ark):
    diretto = scambiato = 0.0
    for b in ['spalla', 'gomito', 'polso']:
        diretto += np.linalg.norm(vis[b + '_sx'] - ark[b + '_sx']) + np.linalg.norm(vis[b + '_dx'] - ark[b + '_dx'])
        scambiato += np.linalg.norm(vis[b + '_sx'] - ark[b + '_dx']) + np.linalg.norm(vis[b + '_dx'] - ark[b + '_sx'])
    return scambiato < diretto * 0.7
ark = {'spalla_sx': np.array([230.0, 300]), 'spalla_dx': np.array([160.0, 300]), 'gomito_sx': np.array([250.0, 380]),
       'gomito_dx': np.array([140.0, 380]), 'polso_sx': np.array([255.0, 450]), 'polso_dx': np.array([135.0, 450])}
giusti = {k: v + rng.normal(scale=6, size=2) for k, v in ark.items()}
scambiati = {k[:-3] + ('_dx' if k.endswith('_sx') else '_sx'): v for k, v in giusti.items()}
prova(not sceglie_scambio(giusti, ark) and sceglie_scambio(scambiati, ark), 'destra e sinistra: tenute quando sono giuste, girate quando Vision le scambia')

# le gambe nascoste: la coscia col ginocchio (o la caviglia), la gamba con la caviglia. 15.0 (32): artiNascosti, anche le braccia
# (il braccio col gomito o il polso, l'avambraccio col polso)
def arti_nascosti(viste):
    via = set()
    for l in ['sx', 'dx']:
        for sopra, sotto, medio, fondo in [('coscia_', 'gamba_', 'ginocchio_', 'caviglia_'), ('braccio_', 'avambraccio_', 'gomito_', 'polso_')]:
            m_, f_ = (medio + l) in viste, (fondo + l) in viste
            if not m_ and not f_: via.add(sopra + l)
            if not f_: via.add(sotto + l)
    return via
BRACCIA = {'gomito_sx', 'polso_sx', 'gomito_dx', 'polso_dx'}
casi = [(set() | BRACCIA, {'coscia_sx', 'gamba_sx', 'coscia_dx', 'gamba_dx'}),
        ({'ginocchio_sx', 'ginocchio_dx'} | BRACCIA, {'gamba_sx', 'gamba_dx'}),
        ({'ginocchio_sx', 'caviglia_sx', 'ginocchio_dx', 'caviglia_dx'} | BRACCIA, set()),
        ({'ginocchio_dx'} | BRACCIA, {'coscia_sx', 'gamba_sx', 'gamba_dx'})]
prova(all(arti_nascosti(v) == atteso for v, atteso in casi), 'le gambe: seduto o tagliato nascoste, in piedi intere, a metà solo la coscia')

print('\n== 7. 15.0 (30): la fluidità (molla + One Euro + previsione) e la taratura col telefono che si muove ==')
def molla(g, gv, meta, w, h):                                           # MollaX.verso: la molla critica, passo esatto
    e = g - meta; ex = np.exp(-w * h)
    return meta + (e + (gv + w * e) * h) * ex, (gv - (gv + w * e) * w * h) * ex
def euro(f, x, q, beta=12.0, vista_max=0.6):                            # il filtro One Euro (TracciaX.aggiorna, ManoRaggiX.filtra)
    if f is None or not (q > f[2] and q - f[2] < vista_max): return (x.copy(), np.zeros(3), q)
    dt = max(0.004, q - f[2]); al = lambda c: 1 / (1 + 1 / (2 * np.pi * c * dt))
    dx = f[1] + ((x - f[0]) / dt - f[1]) * al(1.0)
    return (f[0] + (x - f[0]) * al(1.2 + beta * np.linalg.norm(dx)), dx, q)
def meta_di(f, t, cap):
    a = min(cap, max(0, t - f[2])); quanto = min(1, max(0, (np.linalg.norm(f[1]) - 0.05) / 0.10)); return f[0] + f[1] * a * quanto
def scorri(vera, passo, lat, rumore, metodo, seme):
    r = np.random.default_rng(seme); arrivi = []; q = 0.5
    while q < 8:
        q += passo(r) / 60; arrivi.append((q + r.uniform(*lat), q, vera(q) + r.normal(scale=rumore, size=3)))
    arrivi.sort(); i = 0; f = None; ultimo = None; g = None; gv = np.zeros(3); D = []; E = []
    for j in range(120, 420):
        t = j / 60
        while i < len(arrivi) and arrivi[i][0] <= t:
            _, q, x = arrivi[i]; i += 1; ultimo = x; f = euro(f, x, q, vista_max=metodo[3])
        if f is None: continue
        nome, cap, w = metodo[:3]
        if nome == 'vecchio_35': g = ultimo.copy() if g is None else g + (ultimo - g) * 0.35
        elif nome == 'vecchio_mano': g = meta_di(f, t, 0.05)
        else:
            mt = meta_di(f, t, cap)
            if g is None: g = mt.copy()
            else: g, gv = molla(g, gv, mt, w, 1 / 60)
        D.append(g.copy()); E.append(np.linalg.norm(g - vera(t)))
    D = np.array(D); return np.sqrt(np.mean(np.square(E))) * 1000, np.sqrt(np.mean(np.linalg.norm(np.diff(D, n=2, axis=0), axis=1) ** 2)) * 1000
def media(vera, passo, lat, rumore, metodo):
    return np.array([scorri(vera, passo, lat, rumore, metodo, s) for s in range(10)]).mean(axis=0)
cammina = lambda t: np.array([0.6 * t, 0.03 * np.sin(2 * np.pi * 1.8 * t), 0.0])
gesti = lambda t: np.array([0.25 * np.sin(2 * np.pi * 0.7 * t), 0.15 * np.sin(2 * np.pi * 0.45 * t + 1), 0.0])
fermo = lambda t: np.array([0.1, 0.2, 0.0])
corpo = dict(passo=lambda r: 4 + r.integers(0, 2), lat=(0.09, 0.14), rumore=0.008)
for nome, vera in [('cammina', cammina), ('gesti', gesti), ('fermo', fermo)]:
    pv = media(vera, metodo=('vecchio_35', 0, 0, 0.6), **corpo); nv = media(vera, metodo=('traccia', 0.1, 35, 0.6), **corpo)
    prova(nv[1] < pv[1] / 2 and nv[0] < pv[0] * 1.06,
          f'corpo da Vision, {nome}: scatti {pv[1]:.2f} → {nv[1]:.2f}, scarto dal vero {pv[0]:.0f} → {nv[0]:.0f} mm (TracciaX)')
mano = dict(passo=lambda r: 1 + r.integers(0, 2), lat=(0.06, 0.11), rumore=0.002)
muove = lambda t: np.array([0.25 * np.sin(2 * np.pi * 0.6 * t), 0.08 * np.cos(2 * np.pi * 0.6 * t), -0.4])
lenta = lambda t: np.array([0.05 * np.sin(2 * np.pi * 0.3 * t), 0.02 * np.cos(2 * np.pi * 0.3 * t), -0.4])
ferma = lambda t: np.array([0.05, -0.02, -0.4])
for nome, vera, tolleranza in [('si muove (1 m/s)', muove, 1.2), ('lenta', lenta, 1.3), ('ferma', ferma, 1.0)]:
    pv = media(vera, metodo=('vecchio_mano', 0, 0, 0.35), **mano); nv = media(vera, metodo=('molla', 0.08, 80, 0.35), **mano)
    prova(nv[1] < pv[1] / 2.5 and nv[0] < pv[0] * tolleranza,
          f'mano col SELFIE, {nome}: scatti {pv[1]:.2f} → {nv[1]:.2f}, scarto {pv[0]:.1f} → {nv[0]:.1f} mm (molla 80, previsione 80 ms)')

# la taratura: il telefono gira, SceneKit ha la fotocamera di un'immagine prima. Prima: solo i conti di questa immagine (le tarature
# non tornano e si chiede a SceneKit); ora anche quelli delle due prima
W, H = 390.0, 844.0
P = proiezione_arkit(W, H, 731.0, 731.0, 0.0, 0.0)
for velocita in [0.2, 0.5, 1.0, 2.0]:
    prima_ok = ora_ok = 0
    for n in range(200):
        a1 = n / 60 * velocita; a0 = (n - 1) / 60 * velocita
        V1, Vi1 = vista_cam(a1); V0, _ = vista_cam(a0)
        prova_p = Vi1[:3, 3] + (-Vi1[:3, 2]) * 0.5 + Vi1[:3, 0] * 0.12 + Vi1[:3, 1] * 0.07
        scena = px_schermo(P, V0, W, H, prova_p)[:2]                     # SceneKit: la fotocamera di prima
        qui = px_schermo(P, V1, W, H, prova_p)[:2]
        prima_ok += np.linalg.norm(qui - scena) < 3
        ora_ok += np.linalg.norm(qui - scena) < 3 or np.linalg.norm(px_schermo(P, V0, W, H, prova_p)[:2] - scena) < 3
    if velocita == 1.0:
        prova(ora_ok == 200 and prima_ok < 200, f'taratura col telefono che gira a 1 rad/s: torna {prima_ok}/200 (prima) → {ora_ok}/200 (30)')
    else:
        print(f'    a {velocita} rad/s: torna {prima_ok}/200 (prima) → {ora_ok}/200 (30)')

print('\n== 8. 15.0 (30): niente lampeggi quando Vision perde un punto per un\'analisi ==')
# un ginocchio visto 2 analisi su 3 (al limite della fiducia 0,3), 15 analisi al secondo, lo schermo a 60 Hz
r8 = np.random.default_rng(8)
analisi = [(k / 15, r8.random() > 0.33) for k in range(1, 120)]
def cambi(tenuta):
    visto_a = None; prima = None; n = 0; i = 0
    for j in range(60, 60 * 8):
        t = j / 60
        while i < len(analisi) and analisi[i][0] <= t:
            if analisi[i][1]: visto_a = analisi[i][0]
            elif tenuta == 0: visto_a = None
            i += 1
        ora = visto_a is not None and t - visto_a < max(tenuta, 1 / 15 + 1e-9)
        if prima is not None and ora != prima: n += 1
        prima = ora
    return n
prima_n, ora_n = cambi(0), cambi(0.3)
prova(ora_n <= 2 and prima_n > 20, f'giuntura vista 2 analisi su 3: il pezzo appare e sparisce {prima_n} volte in 7 s (prima) → {ora_n} (30, tenuta 0,3 s)')
prima_g, ora_g = cambi(0), cambi(0.5)
prova(ora_g <= 2, f'le gambe nel CORPO (tenuta 0,5 s): {prima_g} → {ora_g} cambi in 7 s')

print('\n== 9. 15.0 (30): la grafica sopra la figura (busto dalle spalle, braccia e gambe sui raggi, testa sul collo del busto) ==')
OSSA31 = [('spalla_sx', 'gomito_sx'), ('gomito_sx', 'polso_sx'), ('spalla_dx', 'gomito_dx'), ('gomito_dx', 'polso_dx'),
          ('anca_sx', 'ginocchio_sx'), ('ginocchio_sx', 'caviglia_sx'), ('anca_dx', 'ginocchio_dx'), ('ginocchio_dx', 'caviglia_dx')]
CAMBIO_DOPO = 6
def sr31(C, u, A, L, vicino, prima, davanti, contro):                  # SollevaX.sulRaggio: torna (t, contro)
    w = A - C; b = u @ w; disc = b * b - (w @ w - L * L)
    if disc <= 0: return b, 0
    rr = np.sqrt(disc); t1, t2 = b - rr, b + rr
    if t1 <= .05: return t2, 0
    p1, p2 = C + u * t1, C + u * t2
    if prima is None:
        if vicino is not None: return (t1 if np.linalg.norm(p1 - vicino) <= np.linalg.norm(p2 - vicino) else t2), 0
        return (t1 if davanti else t2), 0
    tieni = t1 if np.linalg.norm(p1 - prima) <= np.linalg.norm(p2 - prima) else t2
    altra = t2 if tieni == t1 else t1
    if vicino is None: return tieni, 0
    contro = contro + 1 if np.linalg.norm(C + u * altra - vicino) + .04 < np.linalg.norm(C + u * tieni - vicino) else 0
    if contro < CAMBIO_DOPO: return tieni, contro
    return altra, 0
def solleva31(P, C, sB, vicino, prima, davanti, contro=None):          # SollevaX.solleva
    Q = dict(P); contro = {} if contro is None else contro
    for da, a in OSSA31:
        if da not in Q or a not in P: continue
        L = np.linalg.norm(G[a] - G[da]) * sB; v = P[a] - C; lu = np.linalg.norm(v); u = v / lu
        t, contro[a] = sr31(C, u, Q[da], L, vicino.get(a), prima.get(a), davanti, contro.get(a, 0))
        if t > .05: Q[a] = C + u * t
    return Q
def proietta_da(C, p):                                                  # la fotocamera in C, guarda verso −z
    return proietta(p - C)
rA = (G['anca_sx'] + G['anca_dx']) / 2; rS = (G['spalla_sx'] + G['spalla_dx']) / 2
rLat31 = (G['anca_sx'] - G['anca_dx']) + (G['spalla_sx'] - G['spalla_dx'])
NOMI31 = ['spalla_sx', 'spalla_dx', 'gomito_sx', 'gomito_dx', 'polso_sx', 'polso_dx', 'anca_sx', 'anca_dx', 'ginocchio_sx', 'ginocchio_dx', 'caviglia_sx', 'caviglia_dx']
def figura(k, R, T, avambraccio=None, coscia=None):
    """una persona vera: il modello grande k, girato e spostato; l'avambraccio destro (o la coscia) puntato dove si dice"""
    J = {n: G[n].copy() for n in NOMI31}
    if avambraccio is not None:
        d = np.array(avambraccio, float); d /= np.linalg.norm(d)
        J['polso_dx'] = J['gomito_dx'] + d * np.linalg.norm(G['polso_dx'] - G['gomito_dx'])
    if coscia is not None:
        d = np.array(coscia, float); d /= np.linalg.norm(d); Lc = np.linalg.norm(G['ginocchio_sx'] - G['anca_sx']); Lg = np.linalg.norm(G['caviglia_sx'] - G['ginocchio_sx'])
        J['ginocchio_sx'] = J['anca_sx'] + d * Lc; J['caviglia_sx'] = J['ginocchio_sx'] + np.array([0, -1.0, 0]) * Lg
    return {n: R @ (J[n] * k) + T for n in J}
def busto31(P, nuovo):
    """il busto: nuovo = dal centro delle anche al centro delle spalle (30); vecchio = dal bacino al «collo» di Vision (= tra le spalle)"""
    an, sp = (P['anca_sx'] + P['anca_dx']) / 2, (P['spalla_sx'] + P['spalla_dx']) / 2
    vLat = (P['anca_sx'] - P['anca_dx']) + (P['spalla_sx'] - P['spalla_dx'])
    a0, b0 = (rA, rS) if nuovo else (G['bacino'], G['collo'])
    rB = cornice(a0, b0, rLat31, verso=1); vB = cornice(an, sp, vLat, verso=1)
    sB = min(1.3, max(.75, np.linalg.norm(sp - an) / np.linalg.norm(b0 - a0)))
    return matrice(vB, sB) @ np.linalg.inv(matrice(rB)), sB, rB, vB
# 1) il busto: le spalle del modello sulle spalle vere
peggio_v = peggio_n = 0.0
for k in range(100):
    kk = rng.uniform(.85, 1.15); R = rot([0, 1, 0], rng.uniform(-.6, .6))
    P = figura(kk, R, np.array([rng.uniform(-.5, .5), rng.uniform(-.4, .2), -rng.uniform(2, 4)]))
    for nuovo in (False, True):
        M, sB, _, _ = busto31(P, nuovo)
        e = max(np.linalg.norm(punto(M, G[n]) - P[n]) for n in ('spalla_sx', 'spalla_dx', 'anca_sx', 'anca_dx'))
        if nuovo: peggio_n = max(peggio_n, e)
        else: peggio_v = max(peggio_v, e)
prova(peggio_n < 1e-6 and peggio_v > .03, f'il busto: spalle e anche del modello lontane da quelle vere fino a {peggio_v * 1000:.0f} mm (prima) → {peggio_n * 1000:.4f} mm (30)')
# 2) braccia e gambe puntate verso la fotocamera (una persona in TV, una foto, un'altra persona: Vision dà solo lo schermo)
for titolo, kw in [('l\'avambraccio puntato verso il telefono', dict(avambraccio=[.1, -.25, 1])),
                   ('l\'avambraccio alzato in avanti', dict(avambraccio=[0, .5, 1])),
                   ('la coscia alzata verso il telefono (seduto, un passo)', dict(coscia=[0, -.3, 1]))]:
    peggio_vecchio = peggio_nuovo = lung = 0.0
    for k in range(60):
        kk = rng.uniform(.9, 1.1); R = rot([0, 1, 0], rng.uniform(-.3, .3))
        Pv = figura(kk, R, np.array([rng.uniform(-.4, .4), rng.uniform(-.3, .1), -rng.uniform(2, 3.5)]), **kw)
        p2 = {n: proietta(v) for n, v in Pv.items()}
        d = F * np.linalg.norm(rS - rA) / np.linalg.norm((p2['spalla_sx'] + p2['spalla_dx']) / 2 - (p2['anca_sx'] + p2['anca_dx']) / 2)
        Pp = {n: nel_mondo(v, d) for n, v in p2.items()}                 # tutti alla stessa distanza (come arrivano da Vision)
        M, sB, rB, vB = busto31(Pp, True)
        for nuovo in (False, True):
            Q = solleva31(Pp, np.zeros(3), sB, {}, {}, True) if nuovo else Pp
            e = 0.0
            for da, a in OSSA31:
                cr = cornice(G[da], G[a], None, rB[3]); cv = cornice(Q[da], Q[a], None, vB[3])
                s_ = min(1.3, max(.75, np.linalg.norm(Q[a] - Q[da]) / np.linalg.norm(G[a] - G[da])))
                Mseg = matrice(cv, s_) @ np.linalg.inv(matrice(cr))
                e = max(e, np.linalg.norm(proietta(punto(Mseg, G[a])) - p2[a]), np.linalg.norm(proietta(punto(Mseg, G[da])) - p2[da]))
                if nuovo: lung = max(lung, abs(np.linalg.norm(Q[a] - Q[da]) / (np.linalg.norm(G[a] - G[da]) * sB) - 1))
            if nuovo: peggio_nuovo = max(peggio_nuovo, e)
            else: peggio_vecchio = max(peggio_vecchio, e)
    prova(peggio_nuovo < 1.0 and peggio_vecchio > 15 and lung < .01,
          f'{titolo}: la fine dell\'osso disegnato lontana dal punto vero fino a {peggio_vecchio:.0f} px (prima) → {peggio_nuovo:.2f} px (30), ossa lunghe come il modello (entro {lung * 100:.1f}%)')
# 3) niente salti avanti-indietro: la distanza di ARKit che trema a metà tra le due posizioni possibili
r9 = np.random.default_rng(31)
C0 = np.zeros(3); A0 = np.array([.2, 0, -2.5]); L0 = .26; Bv = A0 + np.array([.05, -.25, .02])
u0 = Bv / np.linalg.norm(Bv); w0 = A0 - C0; b0 = u0 @ w0; disc0 = b0 * b0 - (w0 @ w0 - L0 * L0)
t1, t2 = b0 - np.sqrt(disc0), b0 + np.sqrt(disc0); meta = C0 + u0 * (t1 + t2) / 2
salti_v = salti_n = 0; prima_v = prima_n = None; tn = None; cn = 0
for j in range(420):                                                    # 7 s a 60 Hz, il tremolio di ARKit 2 cm (peggio del vero)
    h = meta + u0 * r9.normal(0, .02)
    tv, _ = sr31(C0, u0, A0, L0, h, None, True, 0)                     # solo ARKit, immagine per immagine
    pn = None if tn is None else C0 + u0 * tn
    tn, cn = sr31(C0, u0, A0, L0, h, pn, True, cn)
    if prima_v is not None and abs(tv - prima_v) > .01: salti_v += 1
    if prima_n is not None and abs(tn - prima_n) > .01: salti_n += 1
    prima_v, prima_n = tv, tn
prova(salti_n == 0 and salti_v > 20, f'la distanza di ARKit che trema a metà: il gomito salta avanti e indietro {salti_v} volte in 7 s (solo ARKit) → {salti_n} (30)')
tt, cc, quando = t1, 0, None                                            # parte davanti, ARKit dice chiaro «dietro»
for j in range(30):
    tt, cc = sr31(C0, u0, A0, L0, C0 + u0 * t2, C0 + u0 * tt, True, cc)
    if quando is None and abs(tt - t2) < 1e-9: quando = j + 1
prova(quando == CAMBIO_DOPO, f'quando ARKit dice chiaro da che parte (oltre 4 cm), si passa lì dopo {quando} immagini ({(quando or 0) / 60 * 1000:.0f} ms)')
# 4) la testa: attaccata al collo del busto, sugli occhi veri, grande come il corpo
occhiR31 = (oS + oD) / 2
peggio_g = peggio_o2 = peggio_sv = peggio_sn = 0.0
for k in range(100):
    kk = rng.uniform(.88, 1.12); R = rot([0, 1, 0], rng.uniform(-.5, .5))
    T = np.array([rng.uniform(-.4, .4), rng.uniform(-.3, .2), -rng.uniform(1.5, 3.5)])
    Pv = figura(kk, R, T); eS = R @ (oS * kk) + T; eD = R @ (oD * kk) + T
    M, sB, _, _ = busto31(Pv, True)
    colloB = punto(M, G['collo'])
    Mt = testa_occhi(colloB, eS, eD)                                    # testaSugliOcchi(collo: colloBusto, …)
    peggio_g = max(peggio_g, np.linalg.norm(punto(Mt, colloR) - colloB))
    peggio_o2 = max(peggio_o2, np.linalg.norm(punto(Mt, occhiR31) - (eS + eD) / 2))
    peggio_sn = max(peggio_sn, abs(np.linalg.norm(Mt[:3, 0]) / kk - 1))
    Mv = testa_occhi((Pv['spalla_sx'] + Pv['spalla_dx']) / 2, eS, eD)   # prima: dal «collo» di Vision (tra le spalle)
    peggio_sv = max(peggio_sv, abs(np.linalg.norm(Mv[:3, 0]) / kk - 1))
prova(peggio_g < 1e-6 and peggio_o2 < 1e-6, f'la testa attaccata al collo del busto ({peggio_g * 1000:.4f} mm) e sugli occhi veri ({peggio_o2 * 1000:.4f} mm)')
prova(peggio_sn < 1e-6 and peggio_sv > .2, f'la testa grande come la persona: fuori misura fino al {peggio_sv * 100:.0f}% (prima, dal collo di Vision) → {peggio_sn * 100:.4f}% (30)')

print('\n== 10. 15.0 (31), 17 dic: il CORPO dallo scheletro 2D di ARKit (niente gigante sulle foto), la sola testa, il filtro sullo schermo ==')
def simile2d(da, a):                                                    # Scheletro2DX.simile
    da, a = np.array(da), np.array(a); cDa, cA = da.mean(0), a.mean(0); S, D = da - cDa, a - cA
    re = (S * D).sum(); im = (S[:, 0] * D[:, 1] - S[:, 1] * D[:, 0]).sum(); den = (S * S).sum()
    return None if den <= 1 else (cDa, cA, np.array([re / den, im / den]))
def applica2d(t, p):
    cDa, cA, k = t; s_ = p - cDa; return cA + np.array([k[0] * s_[0] - k[1] * s_[1], k[1] * s_[0] + k[0] * s_[1]])
def normalizza2d(P, C, busto):                                          # Scheletro2DX.normalizza
    k = np.linalg.norm((P['anca_sx'] + P['anca_dx']) / 2 - (P['spalla_sx'] + P['spalla_dx']) / 2) / busto
    if .85 <= k <= 1.2: return P
    f = min(1.2, max(.85, k)) / k; return {n: C + (v - C) * f for n, v in P.items()}
def sui_punti_2d(J3, visti):                                            # suiPunti2D (senza il filtro): J3 il 3D di ARKit, visti il 2D (px)
    pr = {k: proietta(v) for k, v in J3.items()}
    ks = [k for k in visti if k in pr]; sim = simile2d([pr[k] for k in ks], [visti[k] for k in ks])
    rad = (J3['anca_sx'] + J3['anca_dx']) / 2; z0 = -rad[2]
    if not (.8 <= np.linalg.norm(sim[2]) <= 1.25):                       # il 3D non combacia (la foto): proiezione «piatta» intorno al bacino
        q0 = proietta(rad)
        pr = {k: q0 + np.array([F * (v - rad)[0] / z0, -F * (v - rad)[1] / z0]) for k, v in J3.items()}
        sim = simile2d([pr[k] for k in ks], [visti[k] for k in ks])
    sc = np.linalg.norm(sim[2]); out = {}
    for k, v in J3.items():                                             # la profondità: le differenze in scala con la misura vera
        s2 = visti[k] if k in visti else applica2d(sim, pr[k]); out[k] = nel_mondo(s2, z0 + (-v[2] - z0) * sc)
    return out
rA10 = (G['anca_sx'] + G['anca_dx']) / 2; rS10 = (G['spalla_sx'] + G['spalla_dx']) / 2; L10 = np.linalg.norm(rS10 - rA10)
# 1) una persona in foto nello schermo del Mac a 55 cm: è alta 16 cm; ARKit mette lo scheletro di un adulto (1,71 m) alla distanza
#    del LiDAR (lo schermo): il 3D da solo viene gigante
peggio_v = peggio_n = peggio_f = ang10 = 0.0; sB_n = []
for k in range(80):
    R = rot([0, 1, 0], rng.uniform(-.4, .4)); kk = rng.uniform(.09, .11)               # la persona in foto: un decimo di un adulto
    T = np.array([rng.uniform(-.05, .05), rng.uniform(-.06, .03), -rng.uniform(.45, .65)])
    vera = figura(kk, R, T)                                             # dove sta davvero (16 cm, a mezzo metro)
    visti = {n: proietta(v) for n, v in vera.items() if n not in ('caviglia_sx', 'caviglia_dx')}   # i piedi fuori dall'inquadratura
    radice = (vera['anca_sx'] + vera['anca_dx']) / 2
    J3 = {n: radice + (v - radice) / kk for n, v in vera.items()}       # ARKit: la stessa posa, grande come un adulto, sulla radice
    old = max(np.linalg.norm(proietta(J3[n]) - proietta(vera[n])) for n in vera)
    D = normalizza2d(sui_punti_2d(J3, visti), np.zeros(3), L10)
    new = max(np.linalg.norm(proietta(D[n]) - proietta(vera[n])) for n in visti)
    piedi = max(np.linalg.norm(proietta(D[n]) - proietta(vera[n])) for n in vera if n not in visti) * 390 / LARGO   # in punti di schermo
    peggio_v, peggio_n, peggio_f = max(peggio_v, old), max(peggio_n, new), max(peggio_f, piedi)
    asse = lambda Q: ((Q['spalla_sx'] + Q['spalla_dx']) / 2 - (Q['anca_sx'] + Q['anca_dx']) / 2)
    a1, a2 = asse(D), asse(vera); ang10 = max(ang10, np.degrees(np.arccos(np.clip(a1 @ a2 / np.linalg.norm(a1) / np.linalg.norm(a2), -1, 1))))
    sB_n.append(np.linalg.norm((D['anca_sx'] + D['anca_dx']) / 2 - (D['spalla_sx'] + D['spalla_dx']) / 2) / L10)
prova(peggio_n < .5 and peggio_f < 3 and peggio_v > 500 and .85 - 1e-6 <= min(sB_n) and max(sB_n) <= 1.2 + 1e-6 and ang10 < 8,
      f'persona in foto sullo schermo del Mac: lo scheletro lontano dalla figura fino a {peggio_v:.0f} px (prima, il gigante del video) → {peggio_n:.2f} px (31); i piedi fuori inquadratura entro {peggio_f:.1f} punti di schermo; grande come un adulto ({min(sB_n):.2f}–{max(sB_n):.2f}), il busto inclinato come quello vero (entro {ang10:.1f}°)')
# 2) una persona vera a 2–4 m: ARKit 3D sbaglia di poco (misura +8%, qualche centimetro); il 2D è dove la vede la fotocamera
peggio_v = peggio_n = peggio_p = peggio_p3 = 0.0
for k in range(80):
    R = rot([0, 1, 0], rng.uniform(-.6, .6)); kk = rng.uniform(.92, 1.08)
    T = np.array([rng.uniform(-.4, .4), rng.uniform(-.5, .1), -rng.uniform(2, 4)])
    vera = figura(kk, R, T); visti = {n: proietta(v) for n, v in vera.items()}
    radice = (vera['anca_sx'] + vera['anca_dx']) / 2
    J3 = {n: radice + (v - radice) * 1.08 + rng.normal(0, .03, 3) for n, v in vera.items()}
    old = max(np.linalg.norm(proietta(J3[n]) - visti[n]) for n in vera)
    D = normalizza2d(sui_punti_2d(J3, visti), np.zeros(3), L10)
    new = max(np.linalg.norm(proietta(D[n]) - visti[n]) for n in vera)
    peggio_v, peggio_n = max(peggio_v, old), max(peggio_n, new)
    senza = {n: q for n, q in visti.items() if not n.startswith('caviglia')}      # i piedi fuori dall'inquadratura
    D2 = normalizza2d(sui_punti_2d(J3, senza), np.zeros(3), L10)
    ped = max(np.linalg.norm(proietta(D2[n]) - visti[n]) for n in ('caviglia_sx', 'caviglia_dx')) * 390 / LARGO
    vs = max(np.linalg.norm(proietta(J3[n]) - visti[n]) for n in ('caviglia_sx', 'caviglia_dx')) * 390 / LARGO
    peggio_p = max(peggio_p, ped); peggio_p3 = max(peggio_p3, vs)
prova(peggio_n < .5 and peggio_v > 25, f'persona vera: le giunture lontane da dove le vede la fotocamera fino a {peggio_v:.0f} px (solo 3D) → {peggio_n:.2f} px (31, a ogni immagine, senza aspettare Vision)')
prova(peggio_p <= peggio_p3, f'persona vera coi piedi fuori inquadratura: seguono il 3D portato sull\'immagine (scarto {peggio_p:.1f} punti; il 3D da solo {peggio_p3:.1f})')
# 3) la similitudine dal 3D al 2D si ritrova esatta (misura, rotazione, spostamento)
ang, sc, sp = .3, .37, np.array([120.0, -80.0]); Rm = np.array([[np.cos(ang), -np.sin(ang)], [np.sin(ang), np.cos(ang)]])
pts = [rng.uniform(0, 1000, 2) for _ in range(9)]; dst = [sc * Rm @ p_ + sp for p_ in pts]
t_ = simile2d(pts, dst); err = max(np.linalg.norm(applica2d(t_, p_) - q_) for p_, q_ in zip(pts, dst))
prova(err < 1e-6, f'la similitudine dal 3D al 2D: ritrovata esatta (scarto {err:.1e} px)')
# 4) il filtro sullo schermo (One Euro, 30 immagini al secondo): fermo toglie il tremolio, in movimento quasi niente ritardo
def euro2d(f, p_, dt):
    if f is None: return (p_.copy(), np.zeros(2))
    al = lambda c: 1 / (1 + 1 / (2 * np.pi * c * dt)); dx = f[1] + ((p_ - f[0]) / dt - f[1]) * al(1)
    return (f[0] + (p_ - f[0]) * al(1.5 + .04 * np.linalg.norm(dx)), dx)
r10 = np.random.default_rng(1712); dt = 1 / 30
f_ = None; err_f = []; err_r = []
for i in range(300):                                                    # fermo, tremolio di 2 punti
    vero = np.array([200.0, 400.0]); misura_ = vero + r10.normal(0, 2, 2); f_ = euro2d(f_, misura_, dt)
    if i > 30: err_f.append(np.linalg.norm(f_[0] - vero)); err_r.append(np.linalg.norm(misura_ - vero))
f_ = None; rit = []
for i in range(300):                                                    # in movimento a 400 punti al secondo
    vero = np.array([200.0 + 400 * dt * i, 400.0]); f_ = euro2d(f_, vero + r10.normal(0, 2, 2), dt)
    if i > 30: rit.append(abs(f_[0][0] - vero[0]))
prova(np.mean(err_f) < .55 * np.mean(err_r) and np.mean(rit) < 6,
      f'il filtro sullo schermo: fermo il tremolio {np.mean(err_r):.1f} → {np.mean(err_f):.1f} punti; a 400 punti al secondo indietro di {np.mean(rit):.1f} punti')
# 5) la sola testa (primo piano, foto tessera): gli occhi del modello sugli occhi veri, la faccia verso la fotocamera, anche coi lati scambiati
peggio_o = 0.0; verso_ok = True
for k in range(100):
    kk = rng.uniform(.9, 1.1); R = rot([0, 1, 0], rng.uniform(-.25, .25)) @ rot([0, 0, 1], rng.uniform(-.3, .3))
    T = np.array([rng.uniform(-.3, .3), rng.uniform(-.3, .3), -rng.uniform(.6, 3)])
    eS = R @ (oS * kk) + T; eD = R @ (oD * kk) + T; naso = R @ (np.array([0, -.07, .09]) * kk) + T
    d_ = -((eS + eD) / 2)[2]                                            # piatti alla distanza degli occhi (come da Vision)
    pS, pD, pN = (nel_mondo(proietta(x_), d_) for x_ in (eS, eD, naso))
    for scambia in (False, True):
        a_, b_ = (pD, pS) if scambia else (pS, pD)
        m_ = (a_ + b_) / 2; verso = -m_ / np.linalg.norm(m_)
        su = m_ - pN; su = su - verso * (su @ verso); su /= np.linalg.norm(su)
        lat = a_ - b_
        if np.cross(lat, su) @ verso < 0: lat = -lat
        ln = lat / np.linalg.norm(lat); su = su - ln * (su @ ln); su /= np.linalg.norm(su)
        oR = (oS + oD) / 2
        rT = cornice(oR, oR + np.array([0, .1, 0]), oS - oD, verso=1); vT = cornice(m_, m_ + su * .1, lat, verso=1)
        sT = min(1.3, max(.75, np.linalg.norm(a_ - b_) / np.linalg.norm(oS - oD)))
        M_ = matrice(vT, sT) @ np.linalg.inv(matrice(rT))
        for o_, e_ in ((oS, pS), (oD, pD)): peggio_o = max(peggio_o, np.linalg.norm(proietta(punto(M_, o_)) - proietta(e_)))
        if (M_[:3, 2] @ verso) <= 0: verso_ok = False
prova(peggio_o < 1.0 and verso_ok, f'la sola testa: gli occhi del modello sugli occhi veri (scarto {peggio_o:.2f} px), la faccia sempre verso la fotocamera, anche coi lati di Vision scambiati')

print('\n== 11. 15.0 (32), 17 dic (video delle 16:38): solo quello che si vede, il busto tagliato, il velo da un lato, Vision 15 al secondo ==')
# le formule dell'app (RaggiX.swift): taglioBusto, il taglio nel shader (maschera: xrTaglio), PersonaRaggiX.tagliato
def taglio_busto(spalle, su, viste, L):
    if L <= .01 or abs(np.linalg.norm(su) - 1) >= .01: return np.zeros(4)
    if 'anca_sx' in viste or 'anca_dx' in viste or 'bacino' in viste: return np.zeros(4)
    giu = 0.0
    for k_, p_ in viste.items(): giu = max(giu, (spalle - p_) @ su + (.2 * L if k_.startswith('polso') else 0))
    if giu >= L: return np.zeros(4)
    o_ = spalle - su * (giu + .35 * L)
    return np.append(su, -(su @ o_))
def m_taglio(t_, P_):                                                   # il shader: saturate((dot(mondo, n) + w) · 12,5)
    if t_[:3] @ t_[:3] <= .5: return np.ones(len(P_))
    return np.clip((P_ @ t_[:3] + t_[3]) * 12.5, 0, 1)
def tagliato(t_, p_): return t_[:3] @ t_[:3] > .5 and p_ @ t_[:3] + t_[3] < .04
h11, S11 = leggi(BIN)                                                   # l'intestazione (h qui sopra è stato riusato)
SEGN = h11['segmenti']; PELLE = next(x for x in h11['strati'] if x['nome'] == 'pelle')
VP, IP, _ = S11['pelle']
VSEG = {}
for g_, a_, n_ in PELLE['segmenti']: VSEG[SEGN[g_]] = VP[np.unique(IP[a_:a_ + n_])]
def posa32(P, camera, selfie, corpo=True):
    """posaAltra della 32: la posa di prima (posa_altra), poi gli arti senza i loro punti nascosti e, senza le anche, il busto tagliato"""
    seg, scambia, dietro = posa_altra(P, camera, selfie)
    g = lambda k: P.get(k[:-3] + ('_dx' if k.endswith('_sx') else '_sx')) if scambia and k[-3:] in ('_sx', '_dx') else P.get(k)
    nascosti = {nome for nome, x, z in ARTI if g(x) is None or g(z) is None}
    sS, sD = P['spalla_sx'], P['spalla_dx']; col = (sS + sD) / 2
    rAn, rSp = (r('anca_sx') + r('anca_dx')) / 2, (r('spalla_sx') + r('spalla_dx')) / 2; Lr = np.linalg.norm(rSp - rAn)
    visto = ('anca_sx' in P and 'anca_dx' in P) or 'bacino' in P
    if visto: bac = (P['anca_sx'] + P['anca_dx']) / 2 if 'anca_sx' in P and 'anca_dx' in P else P['bacino']
    else:
        giu = np.cross(sS - sD, col - camera); giu /= np.linalg.norm(giu)
        if giu[1] > 0: giu = -giu
        bac = col + giu * Lr * min(1.3, max(.75, np.linalg.norm(sS - sD) / spalle_r))
    su = (col - bac) / np.linalg.norm(col - bac)
    sB = min(1.3, max(.75, np.linalg.norm(bac - col) / Lr)) if visto else min(1.3, max(.75, np.linalg.norm(sS - sD) / spalle_r))
    t_ = np.zeros(4) if visto else taglio_busto(col, su, P, Lr * sB)
    vecchi = {'coscia_sx', 'gamba_sx', 'coscia_dx', 'gamba_dx'} & arti_nascosti(set(P)) if corpo else set()   # la 31: solo le gambe
    return seg, nascosti, t_, col, su, Lr * sB, vecchi
def sotto_spalle(seg, nascosti, t_, col, su, soglia=.02):
    """quanto scende sotto le spalle (lungo il busto) la pelle che si vede ancora (sfumatura oltre il 2%)"""
    peggio = 0.0
    for nome, V_ in VSEG.items():
        if nome in nascosti: continue
        W_ = (seg[nome] @ np.hstack([V_, np.ones((len(V_), 1))]).T).T[:, :3]
        vis = m_taglio(t_, W_) > soglia
        if vis.any(): peggio = max(peggio, ((col - W_[vis]) @ su).max())
    return peggio
def foto(kk, R, T, nomi):
    """una persona in foto (grande kk, girata R, spostata T): i suoi punti di Vision, solo quelli in `nomi`, rimessi nel mondo come l'app
    (alla distanza data dalle spalle: grande come un adulto, sopra la foto)"""
    V_ = {k_: R @ (r(k_) * kk) + T for k_ in ['spalla_sx', 'spalla_dx', 'gomito_sx', 'gomito_dx', 'polso_sx', 'polso_dx', 'anca_sx', 'anca_dx',
                                             'ginocchio_sx', 'ginocchio_dx', 'caviglia_sx', 'caviglia_dx']}
    V_['occhio_sx'] = R @ (r('collo') * kk + np.array([.03, .17, .08]) * kk) + T; V_['occhio_dx'] = R @ (r('collo') * kk + np.array([-.03, .17, .08]) * kk) + T
    p2 = {k_: proietta(v_) for k_, v_ in V_.items() if k_ in nomi}
    d_ = F * spalle_r / np.linalg.norm(p2['spalla_sx'] - p2['spalla_dx'])
    return {k_: nel_mondo(v_, d_) for k_, v_ in p2.items()}, p2
TESTA = {'occhio_sx', 'occhio_dx', 'spalla_sx', 'spalla_dx'}
# 1) un primo piano con le spalle (foto sullo schermo del Mac, come a 22 s del video): prima braccia a riposo e busto fino alle anche
#    stimate, giù sulla foto sotto; ora il busto finisce poco sotto le spalle e le braccia non ci sono
r11 = np.random.default_rng(171226); prima_ = []; ora_ = []; Lmax = 0.0; ok_n = True
for k_ in range(40):
    R = rot([0, 1, 0], r11.uniform(-.35, .35)) @ rot([0, 0, 1], r11.uniform(-.12, .12))
    P, p2 = foto(r11.uniform(.08, .12), R, np.array([r11.uniform(-.06, .06), r11.uniform(-.05, .05), -r11.uniform(.45, .6)]), TESTA)
    seg, nascosti, t_, col, su, L_, vecchi = posa32(P, np.zeros(3), False)
    sw = np.linalg.norm(P['spalla_sx'] - P['spalla_dx'])                 # in larghezze di spalle (come si vede sullo schermo)
    prima_.append(sotto_spalle(seg, vecchi, np.zeros(4), col, su) / sw); ora_.append(sotto_spalle(seg, nascosti, t_, col, su) / sw)
    ok_n &= nascosti >= {'braccio_sx', 'avambraccio_sx', 'braccio_dx', 'avambraccio_dx', 'coscia_sx', 'gamba_sx', 'coscia_dx', 'gamba_dx'}
    Lmax = max(Lmax, sotto_spalle(seg, nascosti, t_, col, su) / L_)
prova(ok_n and max(ora_) < .6 and min(prima_) > 1.7 and Lmax <= .35 + 1e-3,
      f'primo piano con le spalle (foto sul Mac): il disegno scendeva fino a {min(prima_):.1f}–{max(prima_):.1f} larghezze di spalle sotto le spalle (braccia appese, busto intero) → {min(ora_):.2f}–{max(ora_):.2f} (32: niente braccia, busto tagliato a un terzo, buio da lì)')
# 2) a mezzo busto coi gomiti e i polsi (dalla vita in su, come la persona col caffè a 62 s): braccia viste intere, busto fino alla
#    mano più bassa e poco oltre, le gambe no; senza i polsi: il braccio sì, l'avambraccio no
MEZZO = TESTA | {'gomito_sx', 'gomito_dx', 'polso_sx', 'polso_dx'}
oki = True; ora2 = []
for k_ in range(40):
    R = rot([0, 1, 0], r11.uniform(-.35, .35))
    P, p2 = foto(r11.uniform(.08, .12), R, np.array([r11.uniform(-.06, .06), r11.uniform(-.05, .05), -r11.uniform(.45, .6)]), MEZZO)
    seg, nascosti, t_, col, su, L_, _ = posa32(P, np.zeros(3), False)
    oki &= nascosti == {'coscia_sx', 'gamba_sx', 'coscia_dx', 'gamba_dx'}
    giu_p = max((col - P[k2]) @ su for k2 in ('polso_sx', 'polso_dx'))
    W_ = {n: (seg[n] @ np.hstack([V_, np.ones((len(V_), 1))]).T).T[:, :3] for n, V_ in VSEG.items() if n.startswith(('braccio', 'avambraccio'))}
    oki &= all((m_taglio(t_, W2) > .99).mean() > .97 for W2 in W_.values())     # le braccia viste restano piene
    ora2.append((sotto_spalle(seg, nascosti, t_, col, su) - giu_p) / L_)
    P2 = {k2: v2 for k2, v2 in P.items() if not k2.startswith('polso')}
    _, nas2, _, _, _, _, _ = posa32(P2, np.zeros(3), False)
    oki &= nas2 == {'coscia_sx', 'gamba_sx', 'coscia_dx', 'gamba_dx', 'avambraccio_sx', 'avambraccio_dx'}
prova(oki and max(ora2) <= .2 + .35 + 1e-3,
      f'mezzo busto coi polsi: braccia intere e piene, gambe no, il busto finisce al massimo {max(ora2):.2f} busti sotto il polso più basso (la mano e un terzo); senza i polsi solo gli avambracci nascosti')
# 3) la persona intera (in piedi, di fronte o di spalle, anche col selfie): niente di nascosto, niente taglio, disegno identico a prima
uguale = True
for k_ in range(30):
    R = rot([0, 1, 0], r11.uniform(-.6, .6) + (np.pi if k_ % 3 == 0 else 0))
    T = np.array([r11.uniform(-.5, .5), r11.uniform(-.4, .1), -r11.uniform(2, 4)])
    P = {k2: R @ r(k2) + T for k2 in NOMI31}
    seg, nascosti, t_, col, su, L_, vecchi = posa32(P, np.zeros(3), k_ % 4 == 1)
    uguale &= not nascosti and not vecchi and not t_.any()
prova(uguale, 'la persona intera (di fronte, di spalle, col selfie): niente nascosto e niente taglio, come prima')
# 4) il taglio segue il busto anche piegato o di traverso (persona sdraiata nella foto): il piano è perpendicolare al busto, non all'orizzonte
ok4 = True
for ang in (.0, .5, 1.2, np.pi / 2):
    R = rot([0, 0, 1], ang)
    P, _ = foto(.1, R, np.array([0, 0, -.5]), TESTA)
    seg, nascosti, t_, col, su, L_, _ = posa32(P, np.zeros(3), False)
    ok4 &= abs(np.linalg.norm(t_[:3]) - 1) < 1e-6 and abs(t_[:3] @ su - 1) < 1e-6
    ok4 &= abs(m_taglio(t_, np.array([col - su * (.35 * L_ - .08)]))[0] - 1) < 1e-6 and m_taglio(t_, np.array([col - su * .35 * L_]))[0] < 1e-6
prova(ok4, 'il taglio è lungo il busto (anche di traverso o sdraiato): pieno fino a 8 cm sopra, buio dal piano in giù')
# 5) i nomi: sotto il taglio (dalla metà della sfumatura in giù) non si scrivono; sopra sì; senza taglio sempre
t_ = taglio_busto(np.zeros(3), np.array([0, 1.0, 0]), {'spalla_sx': np.array([.18, 0, 0]), 'spalla_dx': np.array([-.18, 0, 0])}, .48)
prova(not tagliato(t_, np.array([0, -.10, 0])) and tagliato(t_, np.array([0, -.13, 0])) and not tagliato(np.zeros(4), np.array([0, -5.0, 0])),
      'i nomi: la clavicola (10 cm sotto le spalle) sì, il fegato (13 cm e più giù, sotto la metà della sfumatura) no; senza taglio tutti')
# 6) il velo da un lato: la pelle è un guscio chiuso (esterno e interno a 2 mm), coi triangoli girati tutti allo stesso modo; dai due lati
#    ogni raggio ne attraversa 4, da un lato solo 2 (il lavoro della scheda grafica dimezza) e a·(2 − a) dà lo stesso scuro
key_ = np.round(VP / 1e-5).astype(np.int64); _, inv_ = np.unique(key_, axis=0, return_inverse=True); J_ = inv_.reshape(-1)[IP]
lati_ = set(); doppi_ = 0
for a_, b_, c_ in J_:
    for x_, y_ in ((a_, b_), (b_, c_), (c_, a_)):
        if (x_, y_) in lati_: doppi_ += 1
        lati_.add((x_, y_))
coerenti_ = sum((y_, x_) in lati_ for x_, y_ in lati_) / len(lati_)
B0 = VSEG['busto']; g_, a_, n_ = PELLE['segmenti'][0]; TT = IP[a_:a_ + n_]
A_, B_, C_ = VP[TT[:, 0]], VP[TT[:, 1]], VP[TT[:, 2]]; Nn = np.cross(B_ - A_, C_ - A_); Nn /= np.linalg.norm(Nn, axis=1)[:, None]
occhio_ = np.array([0, B0[:, 1].mean(), 2.0]); conta4 = []; conta2 = []; dT = []
for a0 in (.35, .6, .85):
    for k_ in range(120):
        q_ = np.array([r11.uniform(-.12, .12), r11.uniform(B0[:, 1].min() + .1, B0[:, 1].max() - .1), 0]) - occhio_
        dir_ = q_ / np.linalg.norm(q_)
        e1, e2 = B_ - A_, C_ - A_; pv = np.cross(dir_, e2); det = np.einsum('ij,ij->i', e1, pv)
        ok_ = np.abs(det) > 1e-12; inv_d = np.where(ok_, 1 / np.where(ok_, det, 1), 0); tv = occhio_ - A_
        u_ = np.einsum('ij,ij->i', tv, pv) * inv_d; qv = np.cross(tv, e1); v_ = (qv @ dir_) * inv_d; tt = np.einsum('ij,ij->i', e2, qv) * inv_d
        hit = ok_ & (u_ >= 0) & (v_ >= 0) & (u_ + v_ <= 1) & (tt > 0)
        if hit.sum() == 0: continue
        nv = np.abs(Nn[hit] @ dir_); x_ = np.clip((nv - .04) / (.42 - .04), 0, 1); al = a0 * x_ * x_ * (3 - 2 * x_)   # smoothstep come il shader
        davanti_ = (Nn[hit] @ dir_) < 0
        conta4.append(hit.sum()); conta2.append(davanti_.sum())
        T2 = np.prod(1 - al); T1 = np.prod(1 - (al * (2 - al))[davanti_])
        if hit.sum() == 2 * davanti_.sum(): dT.append(abs(T2 - T1))       # i raggi con una pelle persa sul bordo tra due triangoli (i conti
                                                                          # del raggio, non il disegno: la scheda grafica non ne perde) no
c4 = np.bincount(conta4); c2 = np.bincount(conta2)
prova(doppi_ == 0 and coerenti_ > .99 and np.mean(np.array(conta4) == 2 * np.array(conta2)) > .97 and max(dT) < .03,
      f'il velo da un lato: guscio chiuso e girato bene ({coerenti_ * 100:.1f}% dei lati col loro opposto, {doppi_} storti); raggi attraverso il busto: {np.mean(conta4):.2f} pelli dai due lati → {np.mean(conta2):.2f} da un lato (la metà nel {np.mean(np.array(conta4) == 2 * np.array(conta2)) * 100:.0f}% dei raggi); lo scuro uguale entro {max(dT) * 100:.1f}%')
# 7) Vision per le persone 15 volte al secondo col tempo della foto, a 60 e a 30 immagini al secondo (prima: una su due nel CORPO)
def richieste(fps, secondi=10, occupato=0.0):
    ultima = 0.0; n_ = 0; libero = 0.0
    for i in range(int(fps * secondi)):
        t2 = i / fps
        if t2 - ultima >= 1 / 15 - .004 and t2 >= libero: ultima = t2; n_ += 1; libero = t2 + occupato
    return n_ / secondi
vecchie = {60: 30.0, 30: 15.0}
prova(all(abs(richieste(f2) - 15) < .2 for f2 in (60, 30)) and abs(richieste(60, occupato=.09) - 60 / 6) < .2,
      f'le persone: {richieste(60):.1f} analisi al secondo a 60 immagini (prima {vecchie[60]:.0f}), {richieste(30):.1f} a 30; con Vision lento (90 ms) {richieste(60, occupato=.09):.1f}')
# 8) la persona di ARKit senza il 2D: si disegna al massimo 0,3 s dopo l'ultimo 2D (prima, col 3D da solo, finché ARKit la teneva)
def disegnata(t2, ultimo2d, nuova=True):
    return (t2 - ultimo2d < .3) if nuova else True                        # prima: il 3D corretto da Vision, senza limite
tempi = np.arange(0, 2, 1 / 60); ultimo = 1.0                            # il 2D sparisce a 1 s (la foto esce, la pagina scorre)
dopo_n = max(t2 for t2 in tempi if t2 >= ultimo and disegnata(t2, ultimo)) - ultimo
prova(dopo_n < .3, f'la persona di ARKit senza il 2D: sparisce entro {dopo_n:.2f} s (prima restava finché ARKit la seguiva: sulla tastiera e sopra il testo)')

print('\n== 12. 15.0 (33), 18 dic: la profondità vera del selfie (TrueDepth), le mani sul viso, le persone che restano, Vision a vuoto ==')
import profondita as PR
# 1) il mezzo float letto a bit (ProfonditaX.mezzo) come numpy
def mezzo(b):
    segno = (b & 0x8000) << 16; e = (b >> 10) & 0x1f; m = b & 0x3ff
    if e == 0: v = m * 5.9604645e-8; return -v if segno else v
    if e == 31: return (-np.inf if segno else np.inf) if m == 0 else np.nan
    return float(np.array([segno | ((e + 112) << 23) | (m << 13)], np.uint32).view(np.float32)[0])
campioni = np.array([.05, .25, .4, .5517, 1.0, 2.75, 4.99, 6e-5, -.3, 65504], np.float16)
prova(all(abs(mezzo(int(b)) - float(f)) <= 1e-7 * max(1, abs(float(f))) for b, f in zip(campioni.view(np.uint16), campioni)),
      'il mezzo float del sensore letto a bit = numpy (anche i sottonormali e i negativi)')
# 2) la taratura: la lettura giusta dopo 6 mappe, mai una sbagliata, anche col viso quasi al centro
rng12 = np.random.default_rng(18122026)
def cammino12(n, base, yaw0=0.):
    P = []; c = np.array(base, float); a = yaw0
    for _ in range(n):
        c = c + rng12.normal(0, .004, 3) * np.array([1, 1, .5]); a = a + rng12.normal(0, .03)
        P.append((c.copy(), PR.rot_y(a) @ PR.rot_x(rng12.normal(0, .03))))
    return P
def tara12(pose, **k):
    T = PR.Taratura(); quando = None
    for i, (C, R) in enumerate(pose):
        M = PR.piccola(PR.mappa_vera(C, R, seme=i, **k)); q, z, r = PR.punti_viso(PR.viso_arkit(C, R))
        T.esamina(q, z, r, M)
        if T.lettura is not None and quando is None: quando = i + 1
    return T, quando
casi12 = [('di lato', (.03, -.02, .495), {}, (False, False)), ('quasi al centro', (.005, .003, .495), {}, (False, False)),
          ('sensore specchiato in orizzontale', (.03, -.02, .495), dict(specchioU=True), (True, False)),
          ('sensore specchiato in verticale', (.03, -.02, .495), dict(specchioV=True), (False, True)),
          ('distanza in linea retta', (.03, -.02, .495), dict(radiale=True), (False, False)),
          ('occhiali', (.03, -.02, .495), dict(occhiali=True), (False, False)), ('a 70 cm', (.04, -.03, .795), {}, (False, False))]
tarature = [(nome, *tara12(cammino12(10, b), **k), atteso) for nome, b, k, atteso in casi12]
prova(all(T.lettura is not None and (T.lettura.su, T.lettura.sv) == att and q_ <= 6 for _, T, q_, att in tarature),
      'la taratura sceglie la lettura giusta in 6 mappe (mezzo secondo): ' + ', '.join(f'{n} {T.lettura}' for n, T, _, _ in tarature))
# 2b) se l'immagine fosse 16:9 (la mappa resta 4:3, l'immagine ne è il centro): la lettura ritagliata, e l'esame funziona uguale
def mappa169(C, R, seme):
    rng_ = np.random.default_rng(seme)
    U, V = np.meshgrid((np.arange(PR.DW) + .5) / PR.DW, (np.arange(PR.DH) + .5) / PR.DH)
    D = PR.raggi(U, .5 + (V - .5) / .75)
    best = np.full(U.shape, 1.6); valido = np.ones(U.shape, bool)
    for (Ce, Re, re, _n) in PR.ellissoidi(C, R):
        t_, cs = PR.colpo_ellissoide(D, Ce, Re, re); m_ = t_ < best; best[m_] = t_[m_]; valido[m_] = cs[m_] > .2
    Z = best + rng_.normal(0, .002, best.shape); Z[~valido] = 0
    return PR.piccola(Z)
IW0, IH0 = PR.IW, PR.IH
PR.IW, PR.IH = 1440, 810
T169 = PR.Taratura(); T169.cand = PR.candidate((1440, 810), (160, 120)); T169.punt = np.zeros(len(T169.cand)); st169 = []
for i, (C, R) in enumerate(cammino12(10, (.03, -.02, .495))):
    q, z, r = PR.punti_viso(PR.viso_arkit(C, R)); T169.esamina(q, z, r, mappa169(C, R, i))
for i in range(4):
    q, z, r = PR.punti_viso(PR.viso_arkit(C + np.array([.22 * .13, 0, 0]), R)); T169.mappe = 101; st169.append(T169.esamina(q, z, r, mappa169(C, R, 50 + i)))
PR.IW, PR.IH = IW0, IH0
prova(T169.lettura is not None and T169.lettura.ky < 1 and not T169.lettura.su and not T169.lettura.sv and st169[1:] == [True] * 3,
      f'immagine 16:9: la lettura ritagliata ({T169.lettura}, alto ×{T169.lettura.ky:.2f}) e la testa spostata di 0,22 visi nascosta')
# 3) l'esame del viso, tarato: mai nascosta al suo posto; nascosta dalla seconda mappa se ARKit la mette di lato di 0,16 visi e oltre
L12 = PR.Lettura(False, False)
def serie12(pose, err, mano_fn=None, **k):
    T = PR.Taratura(); T.lettura = L12; T.cand = PR.candidate(); T.punt = np.zeros(len(T.cand)); st = []
    for i, (C, R) in enumerate(pose):
        M = PR.piccola(PR.mappa_vera(C, R, mano=mano_fn(C) if mano_fn else None, seme=100 + i, **k))
        q, z, r = PR.punti_viso(PR.viso_arkit(C + err, R)); T.mappe = 101
        st.append(T.esamina(q, z, r, M))
    return st
base12 = (.03, -.02, .495); P12 = cammino12(16, base12)
def mano_mezza(C): return (C + np.array([-.02, .01, -.175]), np.eye(3), np.array([.045, .05, .0125]))
def mano_tutta(C): return (C + np.array([0, 0, -.175]), np.eye(3), np.array([.07, .1, .0125]))
falsi = {'al suo posto': serie12(P12, np.zeros(3)), 'occhiali': serie12(P12, np.zeros(3), occhiali=True),
         'sole': serie12(P12, np.zeros(3), sole=True), 'muro 10 cm dietro': serie12(P12, np.zeros(3), muro=.6),
         'girato di 35°': serie12(cammino12(16, base12, .61), np.zeros(3)), 'a 70 cm': serie12(cammino12(16, (.04, -.03, .795)), np.zeros(3)),
         'mano davanti a mezzo viso': serie12(P12, np.zeros(3), mano_mezza), 'mano davanti a tutto il viso': serie12(P12, np.zeros(3), mano_tutta)}
prova(not any(any(v) for v in falsi.values()), 'col viso al suo posto la testa non si nasconde mai: ' + ', '.join(falsi))
spostati = {k_: serie12(P12[:6], np.array([k_ * .13, 0, 0])) for k_ in (.08, .12, .16, .22, .33, .5, 1.0)}
spostati.update({f'su {k_}': serie12(P12[:6], np.array([0, -k_ * .185, 0])) for k_ in (.12, .22)})
dietro12 = serie12([(C + np.array([0, 0, .15]), R) for C, R in P12[:6]], np.array([0, 0, -.15]))
ok12 = all(not any(spostati[k_]) for k_ in (.08, .12, 'su 0.12')) and all(v[1:] == [True] * 5 and not v[0] for k_, v in spostati.items() if k_ not in (.08, .12, 'su 0.12')) and dietro12[1:] == [True] * 5
prova(ok12, 'ARKit fuori posto: di lato 0,16–1 visi e in alto 0,22 nascosta dalla seconda mappa (circa 0,13 s); 0,08–0,12 (la mano che '
            'corre) no; la persona andata indietro di 15 cm sì (il video del 17 dic: circa 0,22 visi)')
prova(not any(serie12(P12[:6], np.array([.33 * .13, 0, 0]), sole=True)), 'al sole (il sensore non misura) niente si nasconde')
# 4) la mano sul viso: scartata se il sensore lì vede il viso (non c'è, o è dietro la testa); tenuta se c'è davvero, anche appoggiata
C12 = np.array([.03, -.02, .495]); R12 = PR.rot_y(.05); vq12, vz12, vr12 = PR.punti_viso(PR.viso_arkit(C12, R12))
PALMO12 = np.array([[0, .05], [.035, .03], [-.03, -.04], [-.01, -.04], [.01, -.04], [.03, -.04]])
def mano12(Cm, nella_mappa=True, **k):
    M = PR.piccola(PR.mappa_vera(C12, R12, mano=(Cm, np.eye(3), np.array([.045, .05, .0125])) if nella_mappa else None, seme=3, **k))
    sc = PR.esame(vq12, vz12, vr12, PR.piccola(PR.mappa_vera(C12, R12, seme=4, **k)), L12, .1, 6)['scarto']
    pq, _, _ = PR.punti_viso(Cm + np.c_[PALMO12, np.full(6, -.0125)])
    return PR.scartata(*PR.mano_sul_viso(pq, vq12, vz12, M, L12, sc))
d12 = np.array([0, 0, -.095])
mani12 = [('vera 8 cm davanti', mano12(C12 + d12 + [-.01, .01, -.0925]), False), ('vera 4 cm davanti', mano12(C12 + d12 + [-.01, .02, -.0525]), False),
          ('appoggiata alla guancia', mano12(C12 + [.05, .03, -.0875]), False), ('sotto il mento', mano12(C12 + [0, .19, -.15]), False),
          ('di lato al viso', mano12(C12 + [.14, 0, -.06]), False), ('vera davanti, occhiali', mano12(C12 + d12 + [-.01, .01, -.0725], occhiali=True), False),
          ('finta sul viso', mano12(C12 + d12 + [-.01, .01, -.05], False), True), ('finta, occhiali', mano12(C12 + d12 + [-.01, .01, -.05], False, occhiali=True), True),
          ('dietro la testa', mano12(C12 + [0, 0, .15]), True), ('dietro la testa di lato', mano12(C12 + [.06, 0, .15]), True),
          ('finta al sole (niente misure: si tiene)', mano12(C12 + d12 + [-.01, .01, -.05], False, sole=True), False)]
prova(all(s_ == a_ for _, s_, a_ in mani12), 'la mano: ' + ', '.join(f"{n} {'scartata' if s_ else 'tenuta'}" for n, s_, _ in mani12))
# 5) le persone che restano: telefono fermo → via dopo 2 analisi senza (prima 0,6 s); telefono che si muove → mai via per le analisi perse
def persone12(trovata, fermo, tenuta=.6):
    vista = 0.; mancate = 0; persa = False; via = None
    for i, (t_, tr, fe) in enumerate(zip(np.arange(len(trovata)) / 15, trovata, fermo)):
        if tr: vista = t_; mancate = 0; persa = False
        elif vista > 0 and t_ - vista < tenuta and not persa:
            if fe:
                mancate += 1
                if mancate >= 2: persa = True
            else: mancate = 0
        if (persa or t_ - vista >= tenuta) and via is None and not tr and vista > 0: via = t_ - vista
    return via
sparita = persone12([True] * 15 + [False] * 15, [True] * 30)
mossa = rng12.random(300) > .3; mossa[:3] = True
lampeggi = sum(1 for k_ in range(1, 300) if not mossa[k_] and persone12(list(mossa[:k_ + 1]) + [True], [False] * (k_ + 2)) is not None) 
singole = [True, True, False, True, True, False, True, False, True, True] * 3
prova(sparita is not None and sparita <= .14 and lampeggi == 0 and persone12(singole, [True] * 30) is None,
      f'la persona sparita col telefono fermo va via dopo {sparita:.2f} s di analisi (prima 0,6 s); col telefono che si muove e il 30% di '
      f'analisi perse non lampeggia mai; un\'analisi persa da sola (fermo) non la toglie')
# 6) Vision a vuoto col selfie: mani 10 al secondo dopo 10 analisi vuote, persone 5 dopo 8; caldo: 15 e 5; appena trova, come prima
def analisi12(passo_fn, secondi=10, fps=60, lavoro=.022, da=1.):
    ultima = -1.; libero = 0.; n_ = 0; vuote = 0                     # contate dopo il primo secondo (le prime analisi a vuoto vanno piene)
    for i in range(int(fps * secondi)):
        t_ = i / fps
        if t_ >= libero and t_ - ultima >= passo_fn(vuote) - .004:
            ultima = t_; libero = t_ + lavoro; vuote += 1
            if t_ >= da: n_ += 1
    return n_ / (secondi - da)
mani_prima = analisi12(lambda v: 0.); mani_dopo = analisi12(lambda v: .1 if v >= 10 else 0.)
pers_prima = analisi12(lambda v: 1 / 15, lavoro=.06); pers_dopo = analisi12(lambda v: .2 if v >= 8 else 1 / 15, lavoro=.06)
prova(mani_dopo <= 10.2 and pers_dopo <= 5.2 and mani_prima >= 29,
      f'senza mani e senza persone davanti: mani {mani_prima:.0f} → {mani_dopo:.0f} analisi al secondo, persone {pers_prima:.0f} → {pers_dopo:.0f} '
      f'(il processore neurale che serve anche al viso di ARKit: {mani_prima + pers_prima:.0f} → {mani_dopo + pers_dopo:.0f})')
# 7) l'ultima immagine arrivata: il main fermo 200 ms (le immagini si accodano), poi 5 ms per immagine
def coda12(salta):
    arrivi = np.arange(60) / 60; libero = .2; fatte = []; ultima = -1.
    for t_ in arrivi:
        inizio = max(t_, libero)
        f_ = t_
        if salta:
            f_ = max(a_ for a_ in arrivi if a_ <= inizio)            # currentFrame: l'ultima arrivata
            if f_ <= ultima: libero = inizio + .0002; continue          # già lavorata: si salta
        ultima = f_; libero = inizio + .005; fatte.append(inizio - f_)
    return np.array(fatte)
prima12, dopo12 = coda12(False), coda12(True)
prova(dopo12.max() < .21 and (dopo12 > .05).sum() < (prima12 > .05).sum() / 3,
      f'dopo un blocco di 200 ms: immagini lavorate in ritardo oltre 50 ms {int((prima12 > .05).sum())} → {int((dopo12 > .05).sum())}, '
      f'ritardo medio {prima12.mean() * 1000:.0f} → {dopo12.mean() * 1000:.0f} ms')

n = sum(esiti)
print(f'\n{n}/{len(esiti)} prove passate')
sys.exit(0 if n == len(esiti) else 1)
