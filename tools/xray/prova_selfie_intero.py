# Prova della persona intera col SELFIE (15.0 (25), RaggiX.posaCorpoSelfie, rifatta qui in numpy con le stesse formule):
# una persona finta (le giunture vere del modello, girata verso la fotocamera, 4 posizioni × 3 misure × etichette di Vision
# giuste o scambiate) deve tornare giunto per giunto (errore < 0,1 cm), coi lati giusti e il busto rivolto alla fotocamera.
# Uso: python3 tools/xray/prova_selfie_intero.py (gratis, nella sessione di Claude). Se si cambia la formula nell app, qui uguale.
import zlib, json, struct, numpy as np
a = zlib.decompress(open(__import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "..", "..", "Untitled Project", "xray-corpo.bin"), "rb").read(), -15)
L = struct.unpack("<I", a[4:8])[0]; h = json.loads(a[8:8+L]); G = {k: np.array(v, dtype=float) for k, v in h["giunture"].items()}
def norm(v): return v / np.linalg.norm(v)
def cornice(a, b, laterale=None, avanti=None, verso=-1.0):
    d = (b - a) * verso
    if np.linalg.norm(d) <= 0.001: return None
    y = norm(d)
    if laterale is not None: x = laterale - y * np.dot(laterale, y)
    else:
        x = np.cross(y, avanti if avanti is not None else np.array([0,0,1.0]))
        if np.linalg.norm(x) < 0.05: x = np.cross(y, np.array([0,1.0,0]))
    if np.linalg.norm(x) <= 1e-4: return None
    x = norm(x); return (a, x, y, np.cross(x, y))
def matrice(c, s):
    o, x, y, z = c; M = np.eye(4); M[:3,0] = x*s; M[:3,1] = y*s; M[:3,2] = z*s; M[:3,3] = o; return M
def app(M, p): return (M @ np.append(p, 1))[:3]
ARTI = [("braccio_dx","spalla_dx","gomito_dx"),("avambraccio_dx","gomito_dx","polso_dx"),("braccio_sx","spalla_sx","gomito_sx"),("avambraccio_sx","gomito_sx","polso_sx"),
        ("coscia_dx","anca_dx","ginocchio_dx"),("gamba_dx","ginocchio_dx","caviglia_dx"),("coscia_sx","anca_sx","ginocchio_sx"),("gamba_sx","ginocchio_sx","caviglia_sx")]
rLat = (G["anca_sx"] - G["anca_dx"]) + (G["spalla_sx"] - G["spalla_dx"])
rB = cornice(G["bacino"], G["collo"], laterale=rLat, verso=1)
print("modello: avanti (z del busto) =", np.round(rB[3], 3), " sinistra (x) =", np.round(rB[1], 3))
def posa(seguiti, Pc, cam, scambia_prima=False):
    bac = (seguiti["anca_sx"] + seguiti["anca_dx"]) / 2
    vB = cornice(bac, Pc, avanti=cam - bac, verso=1)
    lati = np.dot(seguiti["spalla_sx"] - seguiti["spalla_dx"], vB[1])
    scambia = (lati < 0) if abs(lati) > 0.04 else scambia_prima
    def g(k):
        if not scambia: return seguiti.get(k)
        if k.endswith("_sx"): return seguiti.get(k[:-3] + "_dx")
        if k.endswith("_dx"): return seguiti.get(k[:-3] + "_sx")
        return seguiti.get(k)
    sB = min(1.3, max(0.75, np.linalg.norm(bac - Pc) / np.linalg.norm(G["bacino"] - G["collo"])))
    T = {"busto": matrice(vB, sB) @ np.linalg.inv(matrice(rB, 1))}
    for nome, a_, z_ in ARTI:
        va, vz = g(a_), g(z_)
        cr = cornice(G[a_], G[z_], avanti=rB[3]); cv = cornice(va, vz, avanti=vB[3])
        s = min(1.3, max(0.75, np.linalg.norm(va - vz) / np.linalg.norm(G[a_] - G[z_])))
        T[nome] = matrice(cv, s) @ np.linalg.inv(matrice(cr, 1))
    return T, scambia
def rot_y(t): c, s = np.cos(t), np.sin(t); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
peggiore = 0; esiti = []
for cam_ang in [0, 0.7, -1.2, 2.5]:                     # dove sta la fotocamera intorno alla persona
  for scala in [0.9, 1.0, 1.15]:
    for etichette_scambiate in [False, True]:
        P = np.array([0.3, -0.4, -2.0])
        # la persona guarda la fotocamera: il suo avanti (rB.z) ruotato verso la fotocamera
        fw = rot_y(cam_ang) @ np.array([0, 0, 1.0]); cam = P + fw * 2.5 + np.array([0, 0.6, 0])
        ang = np.arctan2(fw[0], fw[2]) - np.arctan2(rB[3][0], rB[3][2]); R = rot_y(ang)
        mondo = {k: P + scala * (R @ (v - G["bacino"])) for k, v in G.items()}
        visti = dict(mondo)
        if etichette_scambiate:                         # Vision chiama «sinistra» la destra della persona
            visti = {(k[:-3] + ("_dx" if k.endswith("_sx") else "_sx")) if k[-3:] in ("_sx", "_dx") else k: v for k, v in mondo.items()}
        T, sc = posa(visti, mondo["collo"], cam)
        err = 0
        # ogni segmento deve portare le sue giunture del modello su quelle vere della persona (lato giusto)
        err = max(err, np.linalg.norm(app(T["busto"], G["collo"]) - mondo["collo"]), np.linalg.norm(app(T["busto"], G["bacino"]) - mondo["bacino"]))
        for nome, a_, z_ in ARTI:
            err = max(err, np.linalg.norm(app(T[nome], G[a_]) - mondo[a_]), np.linalg.norm(app(T[nome], G[z_]) - mondo[z_]))
        # il busto deve guardare la fotocamera: il suo avanti nel mondo
        avanti_m = norm(T["busto"][:3,:3] @ rB[3])
        esiti.append((cam_ang, scala, etichette_scambiate, sc, round(err*100, 2), round(float(np.dot(avanti_m, norm(cam - mondo["bacino"]))), 3)))
        peggiore = max(peggiore, err)
for e in esiti: print("fotocamera %5.1f rad  misura %.2f  etichette scambiate %-5s → scambia %-5s  errore max %5.2f cm  busto verso la fotocamera %.3f" % e)
print("PEGGIORE errore (cm):", round(peggiore*100, 2))
assert peggiore < 0.001 and all(e[2] == e[3] for e in esiti) and all(e[5] > 0.95 for e in esiti), "PROVA NON SUPERATA"
print("Prova della persona intera col SELFIE superata.")
