#!/usr/bin/env python3
"""APERTE E CHIUSE AL VOLO (1 gen 2027, il signore: «interazioni fra sezioni e possibili bug»).
Una sezione con la fotocamera o il microfono ci mette un attimo ad accendersi, a tradurre, a scaricare la voce: se in quell'attimo la si chiude o la si
manda dietro, niente deve accendersi, parlare o ascoltare dopo. Prende le funzioni VERE di Sentinella, Interprete, Trainer, Shazam, Musica, Wiretap (e
DETTA, che è lo stesso) e dell'orecchio dei comandi, ci mette sotto una fotocamera, un microfono e una voce finti coi loro tempi, e prova tutti i momenti (gratis, pochi secondi).
E `seCambia` (PaginaPiena.swift), l'`.onChange` che non si perde: uno SwiftUI finto che salta le azioni a caso, in 400 storie di cambi.
   python3 tools/controlli/lampo/prova.py
Se si ferma, un pezzo ha cambiato nome: si aggiorna qui insieme al codice."""
import os, pathlib, re, subprocess, sys
QUI = pathlib.Path(__file__).resolve().parent; REPO = QUI.parents[2]; APP = REPO / "Untitled Project"
SW = os.environ.get("SW", "/opt/sw"); BANCO = pathlib.Path(os.environ.get("BANCO", REPO.parent / "banco-jarvis")); D = BANCO / "prove/lampo"; D.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(QUI.parent / "incroci"))

def chiusa(t, i):
    """Dalla prima graffa dopo i fino a dopo la sua chiusura (salta stringhe e commenti)."""
    n = len(t); i = t.index("{", i); prof = 0
    while i < n:
        if t.startswith("//", i): i = t.find("\n", i); continue
        c = t[i]
        if c == '"':
            i += 1
            while t[i] != '"':
                if t.startswith("\\(", i):
                    k = 0; i += 1
                    while True:
                        if t[i] == "(": k += 1
                        elif t[i] == ")":
                            k -= 1
                            if k == 0: break
                        elif t[i] == '"':
                            i += 1
                            while t[i] != '"': i += 2 if t[i] == "\\" else 1
                        i += 1
                    i += 1; continue
                i += 2 if t[i] == "\\" else 1
            i += 1; continue
        if c == "{": prof += 1
        elif c == "}":
            prof -= 1
            if prof == 0: return i + 1
        i += 1
    sys.exit("error: parentesi")

def prendi(file, dentro, firme):
    """Le dichiarazioni (funzioni, o variabili con una riga) di un tipo, così come sono scritte."""
    t = (APP / file).read_text(encoding="utf-8"); a = re.search(dentro, t)
    if not a: sys.exit(f"error: {file}: non trovo {dentro}")
    corpo = t[a.start():chiusa(t, a.start())]; fuori = []
    for f in firme:
        m = re.search(r"(?m)^[ \t]*(?:(?:private(?:\(set\))?|fileprivate|static|nonisolated(?:\(unsafe\))?)\s+)*" + f, corpo)
        if not m: sys.exit(f"error: {file}: non trovo «{f}»")
        fine = corpo.index("\n", m.start()) if f.startswith("var ") else chiusa(corpo, m.start())
        v = corpo[m.start():fine]; testa, resto = v[:v.index(f[:4].strip())], v[v.index(f[:4].strip()):]
        fuori.append(re.sub(r"\b(?:private(?:\(set\))?|fileprivate)\s+", "", testa) + resto)
    return "\n".join(fuori)

pezzi = {
    "SENTINELLA": prendi("Sentinella.swift", r"final class Sentinella: ObservableObject", ["var voluta", r"func avvia\(\) async", r"func ferma\(\)"]),
    "INTERPRETE": prendi("Interprete.swift", r"final class MotoreInterprete:", ["var audioPreso", "func prendeAudio", r"func ferma\(\)", r"func ascolta\(", r"func aggiorna\(", r"func arma\(", r"func fermaAscolto\(",
                  r"func concludiAscolto\(", r"func traduciEParla\(", r"func ripeti\(", r"func annuncia\(", r"func parla\(", r"func rilasciaVoce\("]),
    "TRAINER": prendi("Allenatore.swift", r"final class MotoreAllenatore:", [r"func avvia\(\) async", r"func ferma\(\)", "var fermato", r"func parla\("]),
    "ORECCHIO": prendi("ComandiVocali.swift", r"final class OrecchioComandi", ["var voluto", "var attivo", "var dietro", "var sezione", r"func eChiusa\(", r"func vaDietro\(", r"func tornaDavanti\(", r"func congeda\(", r"func avvia\(\)", r"func ferma\(\)"]),
    "MUSICA": prendi("MusicaJarvis.swift", r"final class LettoreMusica", ["var voluta", r"func ferma\(\)", r"func playPausa\(", r"func play\(\)", r"func avvia\(\)", r"func pausa\(\)", r"func metti<T: PlayableMusicItem>\(_ lista"]),
    "RICONOSCI": prendi("Musica 2.swift", r"enum Musica\b|struct Musica\b|class Musica\b", ["var corrente", "var fermata", "var inPartenza", r"func ferma\(\)", r"func riconosci\("]),
    "WIRETAP": prendi("Wiretap.swift", r"final class Wiretap: ObservableObject", ["var partenza", "var fermataAlla", "final class Debole", "var accesi", "var unAltroAscolta", r"func avvia\(da", r"func ferma\(\)"]),
    "SHAZAM": prendi("AscoltoShazam.swift", r"final class AscoltoShazam", [r"func chiudiMicrofono\(\)"]),
}
t = (APP / "PaginaPiena.swift").read_text(encoding="utf-8"); i = t.find("final class ValoreDetto<")
if i < 0: sys.exit("error: PaginaPiena.swift: non trovo ValoreDetto")
pezzi["VALOREDETTO"] = "@MainActor " + t[i:chiusa(t, i)]
m = (QUI / "Lampo.swift").read_text(encoding="utf-8")
for k, v in pezzi.items():
    if f"//«{k}»" not in m: sys.exit("error: Lampo.swift senza " + k)
    m = m.replace(f"//«{k}»", v)
(D / "lampo.swift").write_text(m, encoding="utf-8")
r = subprocess.run([SW + "/usr/bin/swiftc", "-swift-version", "5", "-parse-as-library", "-module-name", "lampo", str(D / "lampo.swift"), "-o", str(D / "lampo")], capture_output=True, text=True)
if r.returncode: print("\n".join([x for x in (r.stdout + r.stderr).split("\n") if "error:" in x][:25])); sys.exit("error: la prova non si compila")
r = subprocess.run([str(D / "lampo")], capture_output=True, text=True, timeout=240)
print(r.stdout.strip()); sys.exit(1 if r.returncode or "✗" in r.stdout else 0)
