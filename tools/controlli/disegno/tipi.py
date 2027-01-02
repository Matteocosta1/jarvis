"""Controlla i tipi (e l'isolamento dei fili) dei file nuovi dello schermo con le finte di iOS, senza Xcode: LuceReattore, ScenaReattore, SfondoVivo.
  python3 tools/controlli/disegno/tipi.py [file…]   → costruisce le finte (tools/cielo/finte) se servono e dice errori e avvisi"""
import os, re, subprocess, sys
QUI = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.abspath(QUI + "/../../.."); F = REPO + "/tools/cielo/finte"; A = REPO + "/Untitled Project/"; SW = os.environ.get("SW", "/opt/sw") + "/usr/bin/swiftc"
BANCO = os.environ.get("BANCO") or os.path.dirname(REPO) + "/banco-jarvis"; M = BANCO + "/reattore/tipi"; D = BANCO + "/reattore/prova"; os.makedirs(M, exist_ok=True); os.makedirs(D, exist_ok=True)
for m in ["CoreGraphics", "Metal", "QuartzCore", "CoreText", "ImageIO", "AVFoundation", "UIKit", "CoreMotion", "CoreLocation", "WeatherKit", "Combine", "SwiftUI"]:
    r = subprocess.run([SW, "-swift-version", "5", "-emit-module", "-module-name", m, "-parse-as-library", "-I", M, f"{F}/{m}.swift", "-o", f"{M}/{m}.swiftmodule"], capture_output=True, text=True)
    e = [x for x in (r.stdout + r.stderr).split("\n") if " error:" in x]
    if e: print("finta", m, "\n".join(e[:6]))
fuori = []
for f in sys.argv[1:] or ["ScenaReattore", "LuceReattore", "SfondoVivo"]:
    s = open(A + f + ".swift", encoding="utf-8").read()
    if "#if os(iOS)" in s: s = s.replace("#if os(iOS)", "//", 1); i = s.rindex("#endif"); s = s[:i] + "//" + s[i + 6:]
    s = re.sub(r"#selector\(([^)]*\)?)\)", lambda m: 'Selector("%s")' % m.group(1), s); s = s.replace("@objc ", "")
    righe = []
    for r in s.split("\n"):                                                     # quello che non dice altro sta sul filo dello schermo, come nell'app
        if re.match(r"(private |fileprivate |public |open )?(final )?(class|struct|enum|protocol|func|let|var) ", r) and "nonisolated" not in r: r = "@MainActor " + r
        righe.append(r)
    open(f"{D}/{f}.swift", "w", encoding="utf-8").write("\n".join(righe)); fuori.append(f"{D}/{f}.swift")
r = subprocess.run([SW, "-swift-version", "5", "-strict-concurrency=complete", "-parse-as-library", "-typecheck", "-I", M, "-enable-upcoming-feature", "MemberImportVisibility", "-enable-upcoming-feature", "InferSendableFromCaptures",
                    "-enable-upcoming-feature", "GlobalActorIsolatedTypesUsability", "-enable-upcoming-feature", "DisableOutwardActorInference", "-Xfrontend", "-warn-long-expression-type-checking=150", "-Xfrontend", "-warn-long-function-bodies=500", F + "/App.swift"] + fuori, capture_output=True, text=True)
v = [x for x in (r.stdout + r.stderr).replace(D + "/", "").split("\n") if re.search(r": (error|warning):", x) and "App.swift" not in x]
print("\n".join(dict.fromkeys(v)) or "nessun errore, nessun avviso")
sys.exit(1 if v else 0)
