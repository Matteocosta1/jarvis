#!/usr/bin/env python3
"""GLI OLOGRAMMI DEL WORKSHOP DISEGNATI DAVVERO, senza Xcode (gratis, Linux): il codice vero dell'app (OlogrammiApp.swift, ModelloApp.swift, gli
attrezzi degli ologrammi) compilato con un piccolo SwiftUI che disegna in SVG (SwiftUI.swift qui accanto), poi fotografato.
   python3 tools/workshop/disegno/monta.py            → compila, disegna le scene di main.swift, fotografa: $BANCO/disegno/*.png"""
import sys, re, glob, subprocess, os
QUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(QUI))
from tira import indice, R
A = R + "Untitled Project/"; BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(R.rstrip("/")), "banco-jarvis"); Q = BANCO + "/disegno/"; SW = os.environ.get("SW", "/opt/sw") + "/usr/bin/swiftc"
os.makedirs(Q + "moduli", exist_ok=True); os.makedirs(Q + "src", exist_ok=True)


def gira(*c):
    r = subprocess.run(c, capture_output=True, text=True); e = [x for x in (r.stdout + r.stderr).split("\n") if re.search(r"^\S+: error", x)]
    if r.returncode or e: print("\n".join(e[:40]) or r.stderr[-2000:]); sys.exit(1)
    return r.stdout


mod = Q + "moduli/libSwiftUI.so"
if not os.path.exists(mod) or os.path.getmtime(mod) < os.path.getmtime(QUI + "/SwiftUI.swift"):
    gira(SW, "-swift-version", "5", "-emit-library", "-emit-module", "-module-name", "SwiftUI", "-parse-as-library", QUI + "/SwiftUI.swift", "-o", mod, "-emit-module-path", Q + "moduli/SwiftUI.swiftmodule")
d, ext = indice(glob.glob(A + "*.swift")); veri = ["ModelloApp", "ProveTavola", "OlogrammiApp"]
testo = "import Foundation\nimport SwiftUI\n" + "\n".join(d[n][1] for n in ["P3", "OP", "ManoOlo", "FasciOlo", "PuntiOlo", "MotoreOlo", "Olo"]) + "\n" + "\n".join(t for n in ["Olo", "OP"] for _, t in ext.get(n, []))
open(Q + "src/Pezzi.swift", "w", encoding="utf-8").write(re.sub(r"^\s*@MainActor\s*$", "", testo, flags=re.M))
for v in veri:
    t = open(A + v + ".swift", encoding="utf-8").read()
    for _, x, _ in indice([A + v + ".swift"])[0].values():
        if re.search(r"struct \w+: (View|Shape)\b", x): t = t.replace(x, "")                 # le viste qui non servono
    open(Q + f"src/{v}.swift", "w", encoding="utf-8").write(t)
gira(SW, "-swift-version", "5", "-O", "-I", Q + "moduli", "-L", Q + "moduli", "-lSwiftUI", "-Xlinker", "-rpath", "-Xlinker", Q + "moduli", *[Q + f"src/{v}.swift" for v in veri], Q + "src/Pezzi.swift", QUI + "/main.swift", "-o", Q + "disegna")
os.makedirs(Q + "fuori", exist_ok=True); print(gira(Q + "disegna", Q + "fuori"), end="")
from playwright.sync_api import sync_playwright
nomi = [os.path.basename(f)[:-4] for f in sorted(glob.glob(Q + "fuori/*.svg"))]
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={"width": 1500, "height": 700})
    for i in range(0, len(nomi), 4):
        h = "".join(f"<div><div>{n}</div>{re.sub(r'(id=.|url.#)([gc])', lambda m: m[1] + n + m[2], open(Q + 'fuori/' + n + '.svg').read())}</div>" for n in nomi[i:i + 4])
        pg.set_content(f"<body style='margin:0;background:#000;display:flex;flex-wrap:wrap;gap:8px;padding:8px;font:12px sans-serif;color:#8ff'>{h}"); pg.screenshot(path=f"{Q}{i // 4 + 1}.png", full_page=True)
    b.close()
print("foto in", Q)
