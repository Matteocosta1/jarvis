"""indice delle dichiarazioni di primo livello dell'app: nome → (file, testo)"""
import re, os, glob
R = os.environ.get("REPO", os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))) + "/"
DIC = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:private|fileprivate|public|final|nonisolated|indirect|open)\s+)*(class|struct|enum|protocol|func|let|var|typealias|actor)\s+(`?\w+`?)")


def pulito(s, righe=True):
    """toglie stringhe e commenti (stessa lunghezza) per contare le graffe"""
    out = []; i = 0; n = len(s); pila = []          # pila: "s" stringa, "m" stringa lunga, "(" interpolazione
    prof = 0
    while i < n:
        c = s[i]
        if pila and pila[-1][0] in "sm" and pila[-1] != "(":
            m = pila[-1]
            if s.startswith("\\(", i): pila.append(["(", 1]) if False else pila.append("(1"); out.append("  "); i += 2; continue
            if c == "\\": out.append(" " + ("\n" if s[i + 1:i + 2] == "\n" and righe else " ")); i += 2; continue
            if m == "m" and s.startswith('"""', i): pila.pop(); out.append('  "'); i += 3; continue
            if m == "s" and c == '"': pila.pop(); out.append('"'); i += 1; continue
            out.append("\n" if c == "\n" and righe else " "); i += 1; continue
        if s.startswith("//", i):
            j = s.find("\n", i); j = n if j < 0 else j; out.append(" " * (j - i)); i = j; continue
        if s.startswith("/*", i):
            j = s.find("*/", i + 2) + 2; out.append(re.sub(r"[^\n]", " ", s[i:j])); i = j; continue
        if s.startswith('#"', i):                                      # stringa grezza: dentro non c'è niente da leggere
            j = s.find('"#', i + 2) + 2; out.append('"' + re.sub(r"[^\n]", " ", s[i + 1:j - 1]) + '"'); i = j; continue
        if s.startswith('"""', i): pila.append("m"); out.append('"  '); i += 3; continue
        if c == '"': pila.append("s"); out.append('"'); i += 1; continue
        if pila and pila[-1].startswith("("):
            k = int(pila[-1][1:])
            if c == "(": pila[-1] = f"({k + 1}"
            if c == ")":
                k -= 1
                if k == 0: pila.pop(); out.append(" "); i += 1; continue
                pila[-1] = f"({k}"
        out.append(c); i += 1
    return "".join(out)


def indice(files):
    d = {}; ext = {}
    for f in files:
        s = open(f, encoding="utf-8").read(); p = pulito(s); assert len(p) == len(s), (f, len(p), len(s))
        righe = s.split("\n"); rp = p.split("\n"); prof = 0; k = 0; attr = None
        while k < len(righe):
            r = rp[k]
            if prof == 0 and r.strip():
                inizio = k
                # gli attributi sulle righe prima
                while re.match(r"^@\w+(\([^)]*\))?\s*$", rp[k].strip()) and k + 1 < len(righe): k += 1
                m = DIC.match(rp[k].strip()) or re.match(r"^(?:(?:private|fileprivate|public|nonisolated)\s+)*(extension)\s+([\w.]+)", rp[k].strip())
                j = k; b = 0; visto = False
                while j < len(righe):
                    b += sum(rp[j].count(x) for x in "{([") - sum(rp[j].count(x) for x in "})]"); visto = visto or "{" in rp[j]
                    if b <= 0 and (visto or j > k or not rp[j].rstrip().endswith((",", "=", ":"))) and not (not visto and j + 1 < len(righe) and rp[j + 1].strip().startswith(("where", "{"))): break
                    j += 1
                testo = "\n".join(righe[inizio:j + 1])
                if m and m.group(1) == "extension": ext.setdefault(m.group(2).split(".")[0], []).append((f, testo))
                elif m: d.setdefault(m.group(2).strip("`"), (f, testo, m.group(1)))
                k = j + 1; continue
            k += 1
    return d, ext


if __name__ == "__main__":
    fs = [f for f in glob.glob(R + "Untitled Project/**/*.swift", recursive=True) + glob.glob(R + "*.swift")]
    d, e = indice(fs)
    print(len(fs), "file", len(d), "dichiarazioni", sum(map(len, e.values())), "estensioni")
    for n in ["Suoni", "Regia", "AzioneRegia", "EsitoRegia", "MiniSezioni", "TestataScheda", "DatiTestata", "CorniceScheda", "Pannello", "StatoHUD", "PaginaApp", "SfondoSezione", "BarraSezione", "CaricamentoHUD", "ProveOloVista", "StaffeHUD", "ScansioneHUD", "FineFrase", "Ascolto", "CampoInAlto", "Portachiavi", "TondoX", "Aptica", "ManoOlo", "Olo", "ScannerApp"]:
        x = d.get(n); print(n, "→", (os.path.relpath(x[0], R), x[1].count("\n") + 1, x[2]) if x else None)
