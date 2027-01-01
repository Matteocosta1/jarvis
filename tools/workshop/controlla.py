#!/usr/bin/env python3
"""I TIPI DELLE VISTE, senza Xcode (gratis, Linux): controlla i file veri dell'app con finte di SwiftUI, UIKit, WebKit, ActivityKit…
(cartella finte: solo le firme di Apple) e, per tutto il resto dell'app che usano, con i «gusci»: firme vere e corpi vuoti, tirati dal codice
da soli (tira.py, guscio.py). Trova refusi, etichette sbagliate, tipi che non tornano, isolamento. NON è Xcode: il verde vero resta [compila].
   python3 tools/workshop/controlla.py app       (le viste del Workshop sull'iPhone)
   python3 tools/workshop/controlla.py polso     (l'orologio) · isola (Dynamic Island)
   python3 tools/workshop/controlla.py Regia     (un file qualsiasi dell'app: i buchi delle finte si riconoscono confrontando con la
                                                  build consegnata: REPO=/cartella/della/build python3 … Regia)"""
import re, subprocess, os, sys
from concurrent.futures import ThreadPoolExecutor
QUI = os.path.dirname(os.path.abspath(__file__)); FINTE = QUI + "/finte/"; R = os.environ.get("REPO", os.path.dirname(os.path.dirname(QUI))) + "/"
BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(QUI))), "banco-jarvis"); M = BANCO + "/tipi"
SW = os.environ.get("SW", "/opt/sw") + "/usr/bin/swiftc"
MODULI = ["CoreGraphics", "Metal", "QuartzCore", "CoreText", "ImageIO", "AVFoundation", "UIKit", "CoreMotion", "CoreLocation", "WeatherKit", "Combine", "SwiftUI", "UserNotifications", "WebKit", "PhotosUI", "WatchKit", "ActivityKit", "AppIntents", "WidgetKit"]


def moduli():
    os.makedirs(M, exist_ok=True); rifai = False
    for m in MODULI:
        f = [FINTE + n for n in sorted(os.listdir(FINTE)) if n == m + ".swift" or n.startswith(m + "-")]
        if not f: continue
        o = f"{M}/{m}.swiftmodule"
        if rifai or not os.path.exists(o) or any(os.path.getmtime(x) > os.path.getmtime(o) for x in f):
            r = subprocess.run([SW, "-swift-version", "5", "-emit-module", "-module-name", m, "-parse-as-library", "-I", M, *f, "-o", o], capture_output=True, text=True)
            e = [x for x in (r.stdout + r.stderr).split("\n") if " error:" in x]
            if e or not os.path.exists(o): print("\n".join(e[:30]) or r.stderr[:2000]); sys.exit(f"{m} non si costruisce")
            rifai = True


def principale(s):
    """il progetto ha l'isolamento MainActor di serie: qui lo scriviamo sui tipi, sulle funzioni e sulle variabili di primo livello"""
    out = []; prima = ""
    for r in s.split("\n"):
        if prima.strip() == "@MainActor": out.append(r); prima = r; continue
        prima = r
        if re.match(r"(private |fileprivate |public )?(final |indirect )*(class|struct|enum|protocol|extension|func|let|var) ", r) and "nonisolated" not in r and "@MainActor" not in r:
            r = "@MainActor " + r
        out.append(r)
    return "\n".join(out)


from tira import indice, pulito
from guscio import guscio, membri, prima_graffa, chiude
import glob

APP = {
    "app": dict(veri=["ModelloApp", "Laboratorio", "SezioneApp", "AppAperta", "OlogrammiApp", "ProveTavola", "ProveOlo", "Battute", "Pannelli", "AttivitaJarvis", "IsolaJarvis"], finti=["Finti"]),
    "altri": dict(veri=["ChiamataJarvis", "Regia", "SchedeSignore", "SezioneObiettivi", "ModelloObiettivi", "CieloPannello"], finti=["Finti"]),
    "polso": dict(veri=["AppOrologio", "ModelloApp", "OlogrammiApp", "ProveTavola", "ProveOlo"], finti=["Finti"]),
    "isola": dict(veri=["AttivitaJarvis", "JarvisIsola"], finti=[]),
}
ATTRIBUTI = r"(?:@\w+(?:\([^)]*\))?\s+)*"


def file_app(n):
    v = [f for f in glob.glob(R + "Untitled Project/**/*.swift", recursive=True) + glob.glob(R + "*.swift") + glob.glob(R + "JarvisIsola/*.swift") + glob.glob(R + "JarvisOrologio Watch App/**/*.swift", recursive=True) if os.path.basename(f) == n + ".swift"]
    assert len(v) == 1, (n, v); return v[0]


def senza_se(s):
    """#if os(iOS) … #else … #endif: tiene la parte per iOS (o quella dell'orologio col bersaglio polso)"""
    vivo = {"os(iOS)": BERSAGLIO != "polso", "os(watchOS)": BERSAGLIO == "polso", "!os(watchOS)": BERSAGLIO != "polso", "canImport(UIKit)": True, "canImport(ActivityKit)": BERSAGLIO != "polso", "DEBUG": False}
    out = []; pila = []
    for r in s.split("\n"):
        t = r.strip()
        if t.startswith("#if "):
            c = t[4:].split("//")[0].strip(); k = vivo.get(c, False if "targetEnvironment" in c or "compiler" in c else True); pila.append(k); out.append(""); continue
        if t.startswith("#else"): pila[-1] = not pila[-1]; out.append(""); continue
        if t.startswith("#endif"): pila.pop(); out.append(""); continue
        out.append(r if all(pila) else "")
    return "\n".join(out)


def adatta(s):
    s = senza_se(s)
    s = re.sub(r"#selector\((?:[^()]|\([^()]*\))*\)", 'Selector("x")', s).replace("@objc ", "").replace("@concurrent ", "")
    s = re.sub(r"#available\([^)]*\)", "Bool(true)", s)
    s = re.sub(r"^@main\s*$", "", s, flags=re.M)
    s = re.sub(r"^\s*@available\([^)]*\)\s*$", "", s, flags=re.M)
    s = re.sub(r"^(?:@preconcurrency )?import (\w+)$", lambda m: m.group(0) if m.group(1) == "Foundation" or os.path.exists(f"{M}/{m.group(1)}.swiftmodule") else "", s, flags=re.M)
    s = re.sub(r"^import Foundation$", "import Foundation\nimport FoundationNetworking", s, flags=re.M)
    return principale(s)


def main(bersaglio, zitto=False):
    global BERSAGLIO; BERSAGLIO = bersaglio
    moduli(); c = APP.get(bersaglio) or dict(veri=[bersaglio], finti=["Finti"]); D = f"{BANCO}/prove/tipi-{bersaglio}/"; os.makedirs(D, exist_ok=True)
    for f in os.listdir(D): os.remove(D + f)
    veri = [file_app(n) for n in c["veri"]]
    for f in veri: open(D + os.path.basename(f).replace(" ", "_"), "w", encoding="utf-8").write(adatta(open(f, encoding="utf-8").read()))
    for n in c["finti"]: open(D + n + ".swift", "w", encoding="utf-8").write(open(FINTE + "app/" + n + ".swift", encoding="utf-8").read())
    radici = ["Untitled Project/**/*.swift", "*.swift", "JarvisIsola/AttivitaJarvis.swift"] if bersaglio not in ("isola", "polso") else ["JarvisIsola/*.swift"] if bersaglio == "isola" else ["JarvisOrologio Watch App/**/*.swift", "Untitled Project/**/*.swift", "*.swift"]
    altri = [f for r in radici for f in sorted(glob.glob(R + r, recursive=True)) if f not in veri]
    if bersaglio == "polso":                                           # dell'app iPhone entrano nell'orologio solo questi
        x = open(R + "Untitled Project.xcodeproj/project.pbxproj", encoding="utf-8").read(); i = x.index("membershipExceptions = ("); suoi = set(re.findall(r"(\w[\w ]*\.swift)", x[i:x.index(");", i)]))
        for f in veri: assert "Orologio" in f or os.path.basename(f) in suoi, f"{f} non è nell'orologio"
        altri = [f for f in altri if "Untitled Project/" not in f or os.path.basename(f) in suoi]
    d, ext = indice(altri)
    ini = {}; estm = {}                                                          # membri delle estensioni: nome → [(tipo, testo)]
    for tipo, vv in ext.items():
        for f, t in vv:
            t = senza_se(t); p = pulito(t, False); a = prima_graffa(p); z = chiude(p, a)
            for x, y in membri(t[a + 1:z], p[a + 1:z]):
                if re.match(r"\s*(?:@\w+\s+)*(?:(?:convenience|public|nonisolated)\s+)*init\b", y): ini.setdefault(tipo, []).append((t[:a].strip(), x, y, f)); continue
                m = re.search(r"\b(?:func|var|let|case|class|struct|enum)\s+(\w+)", y)
                if m: estm.setdefault(m.group(1), []).append((t[:a].strip(), x, y, f))
    presi = {}; gia = set(); est = []; mancano = set()
    for giro in range(60):
        import_ = "import Foundation\nimport FoundationNetworking\nimport SwiftUI\n" + ("import UIKit\nimport WebKit\nimport Combine\nimport AVFoundation\nimport UserNotifications\nimport ActivityKit\nimport AppIntents\n" if bersaglio != "polso" else "import WatchKit\nimport Combine\n")
        open(D + "Gusci.swift", "w", encoding="utf-8").write(import_ + principale("\n\n".join(presi.values()) + "\n\n" + "\n".join(est)))
        # un file per volta come principale: così si vedono gli errori di tutti (tutti insieme il compilatore si ferma al primo file che ne ha)
        tutti = sorted(D + f for f in os.listdir(D))
        def uno(f):
            cmd = [SW, "-frontend", "-typecheck", "-swift-version", "5", "-parse-as-library", "-module-name", "App", "-I", M, "-enable-upcoming-feature", "InferSendableFromCaptures", "-enable-upcoming-feature", "GlobalActorIsolatedTypesUsability",
                   "-enable-upcoming-feature", "DisableOutwardActorInference", "-enable-upcoming-feature", "MemberImportVisibility", "-warn-long-expression-type-checking=400", "-warn-long-function-bodies=2500", "-primary-file", f] + [x for x in tutti if x != f]
            try: r = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
            except subprocess.TimeoutExpired: return f"{os.path.basename(f)}:1:1: error: controllo troppo lungo"
            return (r.stdout + r.stderr).replace(D, "")
        with ThreadPoolExecutor(os.cpu_count()) as ex: t = "\n".join(ex.map(uno, [D + os.path.basename(f).replace(" ", "_") for f in veri]))
        nuovi = 0
        for x in re.findall(r"cannot find (?:type )?'(\w+)'(?: \(aka[^)]*\))? in scope", t):
            if x in presi or x in mancano: continue
            if x in d:
                presi[x] = "// " + os.path.relpath(d[x][0], R) + "\n" + guscio(senza_se(d[x][1])).replace("private ", "", 1 if d[x][1].lstrip().startswith("private ") else 0); nuovi += 1
                for testa, a, b, f in ini.get(x, []):
                    g = guscio("extension X {\n" + a + "\n}"); est.append(f"{testa} {{ {g[g.index('{') + 1:g.rindex('}')].strip()} }}")
            else: mancano.add(x)
        for x in re.findall(r"has no (?:static |instance |dynamic )?member '(\w+)'", t):
            if x in gia: continue
            gia.add(x)
            for testa, a, b, f in estm.get(x, []):
                g = guscio("extension X {\n" + a + "\n}"); g = g[g.index("{") + 1:g.rindex("}")].strip()
                est.append(f"// {os.path.relpath(f, R)}\n{re.sub(r'^(private|fileprivate) ', '', testa)} {{ {g} }}"); nuovi += 1
        if not nuovi: break
    v = list(dict.fromkeys(x for x in t.split("\n") if re.search(r"^\S+:\d+:\d+: (error|warning):", x)))
    open(f"{BANCO}/prove/tipi-{bersaglio}.txt", "w").write(t)
    return v, presi, mancano, giro


if __name__ == "__main__":
    b = sys.argv[1] if len(sys.argv) > 1 else "app"
    v, presi, mancano, giro = main(b)
    print(f"{giro + 1} giri, {len(presi)} gusci; mancano:", " ".join(sorted(mancano)))
    print("\n".join(v[:int(sys.argv[2]) if len(sys.argv) > 2 else 60])); print("righe", len(v))
