#!/usr/bin/env python3
"""IL SERVER E L'APP DICONO LA STESSA COSA: jarvis-app vera (su un Supabase finto) racconta una giornata di Workshop, e il codice vero dell'app
(ModelloApp, Laboratorio, SezioneApp) legge ogni risposta. Se un campo cambia nome da una parte sola, si vede qui. Gratis, pochi secondi.
   python3 tools/workshop/contratto/prova.py"""
import sys, os, re, subprocess
QUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(QUI))
from tira import indice, R
A = R + "Untitled Project/"; BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(R.rstrip("/")), "banco-jarvis"); D = BANCO + "/prove/contratto"; os.makedirs(D, exist_ok=True)
d, ext = indice([A + n + ".swift" for n in ("ModelloApp", "Laboratorio", "SezioneApp", "AppAperta", "Battute")])
testo = "import Foundation\n" + "\n".join(d[n][1] for n in ["ProvaFatta", "EsitoProve", "PassoLavoro", "LavoroInCorso", "ProgettoApp", "AutomazioneApp", "CostiMeseApp", "EsitoLavoro", "FrasiLab"])
testo += "\n" + "\n".join(t for n in ["ProgettoApp", "FrasiLab"] for f, t in ext.get(n, []) if "Laboratorio" in f)
b = d["Battute"][1]; aiuti = [b[m.start():].split("\n    }\n")[0] + "\n    }" for m in re.finditer(r"^    static func (?:elenco|quanti)\(", b, re.M)]
testo += "\nenum Battute {\n" + "\n".join(aiuti) + "\n}\n"
open(D + "/Pezzi.swift", "w", encoding="utf-8").write(testo)
r = subprocess.run(["node", "--no-warnings", QUI + "/racconta.mjs", D + "/racconto.jsonl"], capture_output=True, text=True); print(r.stdout.strip() or r.stderr[-1500:])
if r.returncode: sys.exit(1)
c = subprocess.run([os.environ.get("SW", "/opt/sw") + "/usr/bin/swiftc", "-swift-version", "5", "-parse-as-library", D + "/Pezzi.swift", QUI + "/Contratto.swift", "-o", D + "/contratto"], capture_output=True, text=True)
e = [x for x in (c.stdout + c.stderr).split("\n") if re.search(r"^\S+: error", x)]
if e or c.returncode: print("\n".join(e[:20]) or c.stderr[-1500:]); sys.exit(1)
sys.exit(subprocess.run([D + "/contratto", D + "/racconto.jsonl"]).returncode)
