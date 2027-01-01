#!/usr/bin/env python3
"""GLI INCROCI DELLA VOCE: ogni frase di ogni sezione con ogni altra sezione davanti, sul codice vero (gratis, mezzo minuto).
1. le frasi di attese.txt (i conflitti già corretti e le regole da tenere);
2. ogni frase scritta nelle azioni di una sezione, con quella sezione davanti, deve restare sua;
3. «apri / aprimi / riapri» + il nome di ogni sezione, con ogni altra davanti, deve aprire quella;
4. una frase che fa l'app non deve far partire la risposta anticipata del cervello (sarebbe pagata e buttata);
5. nelle sezioni col loro microfono «Jarvis, apri…» e «Jarvis, chiudi tutto» arrivano alla schermata principale.
   python3 tools/controlli/incroci/prova.py            (tutto)
   python3 tools/controlli/incroci/prova.py "apri la mappa" "vai in fondo"     (dove va una frase, da ogni sezione)"""
import json, os, pathlib, re, subprocess, sys, collections
QUI = pathlib.Path(__file__).resolve().parent; REPO = QUI.parents[2]
SW = os.environ.get("SW", "/opt/sw"); BANCO = pathlib.Path(os.environ.get("BANCO", REPO.parent / "banco-jarvis")); D = BANCO / "prove/incroci"; D.mkdir(parents=True, exist_ok=True)
F = str(BANCO / "finti")
subprocess.run([sys.executable, str(QUI / "estrai.py"), str(REPO), str(D / "pezzi.swift")], check=True, stdout=subprocess.DEVNULL)
r = subprocess.run([SW + "/usr/bin/swiftc", "-swift-version", "5", "-parse-as-library", "-module-name", "matrice", "-I", F, "-L", F, "-lAVFoundation", "-Xlinker", "-rpath", "-Xlinker", F,
                    str(REPO / "Untitled Project/DialogoVivo.swift"), str(D / "pezzi.swift"), str(QUI / "Incroci.swift"), "-o", str(D / "incroci")], capture_output=True, text=True)
if r.returncode: print("\n".join([x for x in (r.stdout + r.stderr).split("\n") if "error:" in x][:20])); sys.exit("error: gli incroci non si compilano")
SEZIONI = ["Meteo", "Spesa", "Email", "Messaggi", "Telefono", "Musica", "Workshop", "Obiettivi", "Foto", "Diario", "Sonno", "Cuore", "Briefing", "Serata", "Bea", "Satellite", "Ricordi", "Shazam",
           "Occhi", "LiDAR", "Sentinella", "Wiretap", "Profiler", "Trainer", "Interprete", "Browser", "EDITH", "Costi", "GitHub", "Supabase", "Archivio", "Sistemi", "Impostazioni", "Vitals",
           "Confidente", "Studio", "Social", "Scanner"]
scena = lambda s: {"Occhi": "occhi", "LiDAR": "lidar", "Browser": "browser", "Musica": "Musica+musica"}.get(s, s)
buttate = []
def chi(righe):
    x = subprocess.run([str(D / "incroci")], input="\n".join(f"{f}|{s}" for f, s in righe) + "\n", capture_output=True, text=True)
    if x.returncode: sys.exit("error: gli incroci si sono fermati: " + x.stderr[-400:])
    v = [l.split("\t") for l in x.stdout.splitlines()]
    buttate.extend(f"✗ «{f}» con {s} davanti la fa l'app («{c}»), ma parte anche la risposta anticipata del cervello" for f, s, c, a in v
                   if a == "anticipo" and not c.startswith(("cervello", "composto", "dialogo sessione")))
    return [x[2] for x in v]

if len(sys.argv) > 1:
    for f in sys.argv[1:]:
        per = collections.OrderedDict()
        for s, c in zip(["-"] + SEZIONI, chi([(f, scena(s)) for s in ["-"] + SEZIONI])): per.setdefault(c, []).append(s)
        for c, v in per.items(): print(f"«{f}» → {c}   [{', '.join(v) if len(v) < 12 else str(len(v)) + ' sezioni'}]")
    sys.exit(0)

male = []
# 1. le frasi attese
attese = [[y.strip() for y in x.split(" | ")] for x in (QUI / "attese.txt").read_text(encoding="utf-8").split("\n") if x.strip() and not x.startswith("#")]
for (f, s, a), c in zip(attese, chi([(f, s) for f, s, _ in attese])):
    if not c.startswith(a): male.append(f"✗ «{f}» con {s} davanti: «{c}», attesa «{a}»")
# 2. ogni frase con la sua sezione davanti resta sua
t = (D / "pezzi.swift").read_text(encoding="utf-8"); t = t[t.index("let azioniDi"):t.index("let tastiMusica")]
valori = {"Email.cartella": "bozze", "Email.apri": "Marco", "Telefono.pagina": "tastiera", "Telefono.componi": "392", "Ricordi.scheda": "posti", "Musica.scheda": "radio", "Satellite.scegli": "il locale",
          "Satellite.filtro": "luoghi", "Serata.scegli": "Halloween", "Shazam.suona": "Popstar", "Foto.periodo": "ieri", "Foto.apri": "seconda", "Vitals.periodo": "7 giorni", "Supabase.periodo": "24 ore",
          "GitHub.apri": "Discogs", "Archivio.cartella": "Messina", "Archivio.apri": "listino", "Workshop": "Lavori", "Workshop.crea": "un sito per Bea", "Workshop.stanotte": "un gioco di carte",
          "Obiettivi": "Vespa", "Messaggi.a": "Marco", "Satellite.ricognizione": "Via Savona 20"}
# comandi generali che vincono apposta su quella sezione (fanno la stessa cosa, o sono più importanti)
apposta = {("Satellite", "ricognizione"), ("Satellite", "travel"), ("Ricordi", "guida"), ("Ricordi", "salva_qui"), ("Shazam", "chiudi_player"), ("Bea", "ti_penso")}
sue = []; sez = None
for l in t.split("\n"):
    m = re.match(r'    "([^"]+)": \[', l)
    if m: sez = m.group(1); continue
    m = re.match(r'        Azione\(nome: "([^"]+)", valore: (?:"\w+"|nil), conferma: (\w+), frasi: (\[.*?\]), solo:', l)
    if not m or m.group(2) == "true" or (sez, m.group(1)) in apposta: continue
    for f in json.loads(m.group(3)): sue.append((f.replace("*", valori.get(f"{sez}.{m.group(1)}", valori.get(sez, "la carbonara"))), sez, m.group(1)))
for (f, s, n), c in zip(sue, chi([(f, scena(s)) for f, s, _ in sue])):
    if not c.startswith(f"{s}.{n}("): male.append(f"✗ «{f}» con {s} davanti dovrebbe fare {s}.{n}: «{c}»")
# 3. aprire una sezione da ogni altra
nomi = {"meteo": "il meteo", "spesa": "la spesa", "email": "la posta", "messaggi": "i messaggi", "telefono": "il telefono", "musica": "la musica", "app": "il workshop", "obiettivi": "gli obiettivi", "foto": "le foto",
        "diario": "il diario", "sonno": "il sonno", "cuore": "il cuore", "briefing": "il briefing", "serata": "la serata", "bea": "Bea", "satellite": "il satellite", "ricordi": "i ricordi", "shazam": "Shazam",
        "occhi": "gli occhi", "lidar": "il lidar", "sentinella": "la sentinella", "wiretap": "il wiretap", "profiler": "il profiler", "allenatore": "il trainer", "interprete": "l'interprete", "browser": "il browser",
        "edith": "Edith", "costi": "i costi", "github": "GitHub", "supabase": "Supabase", "archivio": "l'archivio", "sistemi": "i sistemi", "impostazioni": "le impostazioni", "vitals": "i vitals",
        "confidente": "il confidente", "Studio": "lo studio", "Social": "i social", "scanner": "lo scanner", "cucina": "la cucina"}
# qui la stessa frase vuol dire un'altra cosa, apposta: l'app Mail di Apple, la scheda già davanti, FOTO degli Occhi
altro = {("apri la posta", "Email"), ("aprimi la posta", "Email"), ("apri i ricordi", "Ricordi"), ("apri le foto", "Occhi")}
aperture = [(v + w, s, k) for k, w in nomi.items() for v in ("apri ", "aprimi ", "riapri ") for s in ["-"] + SEZIONI if (v + w, s) not in altro]
for (f, s, k), c in zip(aperture, chi([(f, scena(s)) for f, s, _ in aperture])):
    if not (c == f"apre {k}" or (k in ("Studio", "Social") and c.startswith(f"apre {k}"))): male.append(f"✗ «{f}» con {s} davanti: «{c}»")
# 4. niente risposte pagate e buttate
ordini = ["non ora", "non adesso", "basta iniziative", "niente notifiche", "riprendi le iniziative", "spegni il microfono", "rifammi vedere", "chiudi tutto", "quella di prima", "metti i Daft Punk",
          "chiamami alle 8", "annulla la chiamata delle 8", "raggi X", "apri il cielo", "torna su", "apri i cerchi", "è tutto, grazie", "leggimi l'ultimo messaggio", "che tempo fa"]
chi([(f, scena(s)) for f in ordini for s in ["-"] + SEZIONI])
male += buttate
# 5. dentro una sezione col suo microfono «Jarvis, apri…» e «Jarvis, chiudi tutto» vanno alla schermata principale; senza «Jarvis» niente
ORECCHIE = ["Trainer", "Scanner", "Profiler", "Sentinella", "Interprete"]
dentro = [("Jarvis, apri " + w, s + "+orecchio", "schermata") for k, w in nomi.items() for s in ORECCHIE] \
    + [(f, s + "+orecchio", "schermata") for f in ("Jarvis, chiudi tutto", "Jarvis, quella di prima", "Jarvis, sezioni aperte", "Jarvis, mettila da parte", "Jarvis, apri Instagram") for s in ORECCHIE] \
    + [("Jarvis, chiudi", s + "+orecchio", "sezione torna") for s in ORECCHIE] + [(f, s + "+orecchio", "niente") for f in ("apri il meteo", "chiudi tutto", "chiudi") for s in ORECCHIE]
for (f, s, a), c in zip(dentro, chi([(f, s) for f, s, _ in dentro])):
    if not c.startswith(a): male.append(f"✗ «{f}» detto dentro {s.split('+')[0]}: «{c}», attesa «{a}»")
for m in male[:60]: print(m)
print(f"incroci: {len(attese)} frasi attese, {len(sue)} frasi delle sezioni, {len(aperture)} aperture, {len(dentro)} dentro le sezioni col microfono: " + ("tutte al loro posto" if not male else f"error: {len(male)} fuori posto"))
sys.exit(1 if male else 0)
