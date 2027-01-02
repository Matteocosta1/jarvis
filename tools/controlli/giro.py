#!/usr/bin/env python3
"""IL GIRO DI DEBUG: diciotto ricerche automatiche dei difetti già capitati almeno una volta in JARVIS, su tutto il codice (iPhone, orologio,
isola, complicazione, voce, i tre file fuori dalle cartelle, le funzioni di Supabase). Gratis, un paio di secondi.
Trovano punti DA LEGGERE, non errori certi: ognuno si guarda nel codice prima di dire che è un difetto.
  python3 tools/controlli/giro.py              → solo i punti NUOVI rispetto a visti.txt (com'era la 16.0 (1), commit ecf3c3c)
  python3 tools/controlli/giro.py --tutto      → tutti
  python3 tools/controlli/giro.py occupato     → una ricerca sola, tutti i suoi punti
  python3 tools/controlli/giro.py --segna      → quelli di adesso diventano «visti» (dopo averli letti, a build consegnata)"""
import collections, glob, hashlib, os, re, sys
QUI = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(QUI, "..", ".."))
BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(REPO), "banco-jarvis")
IPHONE, POLSO = "Untitled Project", "JarvisOrologio Watch App"
CARTELLE = [IPHONE, POLSO, "JarvisIsola", "JarvisComplicazione", "JarvisVoce", "."]        # «.»: BrowserPrivato, ReattoreHUD, SchedeSistemi


def senza_commento(r):
    q, i = False, 0
    while i < len(r):
        if r[i] == "\\" and q: i += 2; continue
        if r[i] == '"': q = not q
        if not q and r[i:i + 2] == "//": return r[:i].rstrip()
        i += 1
    return r.rstrip()


def leggi(p):
    t = re.sub(r"/\*.*?\*/", lambda m: "\n" * m[0].count("\n"), open(p, encoding="utf-8").read(), flags=re.S)
    return [senza_commento(r) for r in t.split("\n")]


SWIFT = {(c, os.path.basename(p)): leggi(p) for c in CARTELLE for p in sorted(glob.glob(os.path.join(REPO, c, "*.swift")))}
FUNZIONI = {p.split(os.sep)[-2]: open(p, encoding="utf-8").read() for p in sorted(glob.glob(os.path.join(REPO, "supabase/functions/*/index.ts")))}


def righe(*cartelle):
    for (c, b), L in SWIFT.items():
        if not cartelle or c in cartelle:
            for i, r in enumerate(L, 1): yield b, i, r


def corpo_da(L, i):
    """Il blocco che comincia alla riga i (da zero): righe fino alla graffa che lo chiude."""
    d, j, dentro, out = 0, i, False, []
    while j < len(L):
        for c in L[j]:
            if c == "{": d += 1; dentro = True
            elif c == "}": d -= 1
        out.append((j + 1, L[j]))
        if dentro and d <= 0: break
        j += 1
    return out


def attese():
    """Dopo un'attesa si tocca lo schermo senza ricontrollare che sia ancora quello (LISTA FISSA, punto 5)."""
    for (c, b), L in SWIFT.items():
        for i, r in enumerate(L):
            if "await Task.sleep" not in r: continue
            dopo = next((x.strip() for x in L[i + 1:i + 6] if x.strip()), "")
            resto = r[r.index("await Task.sleep"):]
            if re.search(r"\b(guard|if|while)\b", dopo) or re.search(r";\s*(guard|if)\b", resto) or dopo in ("}", "continue", "}.value", "})"): continue
            yield b, i + 1, f"{r.strip()[:90]} => {dopo[:110]}"


def chiavi():
    """Impostazioni salvate: stessa chiave con tipi o valori di partenza diversi, lette e mai scritte, scritte e mai lette."""
    for nome, cart in (("iPhone", (IPHONE, ".")), ("orologio", (POLSO,))):
        uso = collections.defaultdict(list)
        for b, i, r in righe(*cart):
            for m in re.finditer(r'\.(string|bool|integer|double|float|data|array|stringArray|object|dictionary|url)\(forKey: "([^"]+)"\)', r): uso[m[2]].append((m[1], b, i))
            for m in re.finditer(r'\.set\((.+?), forKey: "([^"]+)"\)', r): uso[m[2]].append(("set " + m[1][:50], b, i))
            for m in re.finditer(r'@AppStorage\("([^"]+)"\)[^=]*?var \w+\s*(?::\s*([\w?]+))?\s*(?:=\s*(.+))?$', r): uso[m[1]].append((f"AppStorage {m[2] or ''} = {m[3] or ''}", b, i))
        for k, v in sorted(uso.items()):
            tipi = set()
            for t, _, _ in v:
                x = t[4:] if t.startswith("set ") else t.split(" = ")[1].strip() if t.startswith("AppStorage") else None
                if x is None:
                    if t != "object": tipi.add({"stringArray": "array"}.get(t, t))
                elif x in ("true", "false") or x.startswith("!") or "Bool" in t: tipi.add("bool")
                elif x.startswith('"') or "String" in t: tipi.add("string")
                elif re.match(r"^-?\d+$", x) or re.search(r"\bInt\b", t): tipi.add("integer")
                elif re.match(r"^-?\d+\.\d+$", x) or "Double" in t: tipi.add("double")
            if len(tipi) > 1: yield v[0][1], v[0][2], f"{nome}: «{k}» con tipi diversi {sorted(tipi)}"
            if not [x for x in v if x[0].startswith(("set ", "AppStorage"))]: yield v[0][1], v[0][2], f"{nome}: «{k}» letta e mai scritta"
            if not [x for x in v if not x[0].startswith("set ")]: yield v[0][1], v[0][2], f"{nome}: «{k}» scritta e mai letta"
            partenze = {t.split(" = ")[1].strip() for t, _, _ in v if t.startswith("AppStorage")}
            if len(partenze) > 1: yield v[0][1], v[0][2], f"{nome}: «{k}» con valori di partenza diversi {sorted(partenze)}"


def cicli():
    """Cicli senza uscita, orologi mai fermati."""
    for (c, b), L in SWIFT.items():
        tutto = "\n".join(L)
        for i, r in enumerate(L):
            if re.search(r"\bwhile (true|!Task\.isCancelled)\b", r):
                x = "\n".join(t for _, t in corpo_da(L, i))
                if "while true" in r:
                    if "isCancelled" not in x and not re.search(r"\bbreak\b|\breturn\b", x): yield b, i + 1, "senza uscita: " + r.strip()[:120]
                    elif "try? await Task.sleep" in x and "isCancelled" not in x: yield b, i + 1, "gira a vuoto se annullato: " + r.strip()[:120]
                if "await" not in x: yield b, i + 1, "ciclo senza attesa: " + r.strip()[:120]
            m = re.search(r"(\w+)\s*=\s*Timer\.(?:scheduledTimer|init)|(\w+)\s*=\s*Timer\(", r)
            if m and not re.search(re.escape(m[1] or m[2]) + r"\??\.invalidate\(\)", tutto): yield b, i + 1, "timer mai fermato: " + r.strip()[:120]
            elif not m and "Timer.scheduledTimer" in r: yield b, i + 1, "timer senza nome: " + r.strip()[:120]
            if "CADisplayLink(" in r and ".invalidate()" not in tutto: yield b, i + 1, "displaylink mai fermato: " + r.strip()[:120]


def collegamenti():
    """Avvisi interni con due nomi uguali, indirizzi jarvis:// nuovi."""
    nomi = collections.defaultdict(list)
    for b, i, r in righe():
        for m in re.finditer(r'"(jarvis[a-z-]*://[^"]*)"', r): yield b, i, "indirizzo " + m[1]
        for m in re.finditer(r'Notification\.Name\("([^"]+)"\)|\.init\(rawValue: "([^"]+)"\)', r): nomi[m[1] or m[2]].append((b, i))
    for k, v in nomi.items():
        if len(v) > 1: yield v[1][0], v[1][1], f"avviso «{k}» definito {len(v)} volte"


def risorse():
    """Immagini, suoni, colori e file chiamati nel codice e non presenti nel pacchetto."""
    for c in CARTELLE[:-1]:
        tutti = {x for _, d, f in os.walk(os.path.join(REPO, c)) for x in d + f}
        nomi = lambda est: {os.path.splitext(x)[0] for x in tutti if x.endswith(est)}
        imm, col, dat = nomi(".imageset"), nomi(".colorset"), nomi(".dataset")
        for b, i, r in righe(c, "."):
            if b not in {x for (k, x) in SWIFT if k == c}: continue
            for m in re.finditer(r'(?<!UI)\bImage\("([^"\\]+)"', r):
                if m[1] not in imm: yield b, i, f"immagine che manca: {m[1]}"
            for m in re.finditer(r'UIImage\(named: "([^"\\]+)"', r):
                if m[1] not in imm and not any(m[1] in (x, os.path.splitext(x)[0]) for x in tutti): yield b, i, f"immagine che manca: {m[1]}"
            for m in re.finditer(r'\bColor\("([^"\\]+)"', r):
                if m[1] not in col: yield b, i, f"colore che manca: {m[1]}"
            for m in re.finditer(r'NSDataAsset\(name: "([^"\\]+)"', r):
                if m[1] not in dat: yield b, i, f"dati che mancano: {m[1]}"
            for m in re.finditer(r'forResource: "([^"\\]+)", (?:withExtension|ofType): "([^"\\]+)"', r):
                if f"{m[1]}.{m[2]}" not in tutti: yield b, i, f"file che manca: {m[1]}.{m[2]}"


TRAPPOLE = [("dizionario con chiavi doppie", r"Dictionary\(uniqueKeysWithValues"),
            ("numero che scoppia se è fuori misura", r"\b(Int16|Int32|UInt8|UInt32|UInt16|Int8|UInt|UInt64)\((?!bitPattern|truncatingIfNeeded|clamping|exactly|ascii|littleEndian|bigEndian|\s*0x)[^)]*[*/+\-]"),
            ("as!", r"\bas! "), ("pezzo di split preso per numero", r"(split|components)\([^)]*\)+\s*\[\d"),
            ("removeLast/removeFirst su un elenco vuoto", r"\.(removeLast|removeFirst)\("), ("resto per count (zero?)", r"%\s*\(?\w[\w.]*\.count"),
            ("remove(at:) fuori posto", r"\.remove\(at:"), ("URL!", r'URL\(string:[^"]*\)!|URL\(string: "[^"]*\\\([^"]*"\)!'),
            ("Int a 32 bit sul polso (millisecondi dal 1970)", r"\bInt\([^)]*(timeIntervalSince1970|timeIntervalSinceReferenceDate)[^)]*\*\s*1000")]


def trappole():
    """Forzature che possono chiudere l'app."""
    for b, i, r in righe():
        for nome, rx in TRAPPOLE:
            if re.search(rx, r): yield b, i, f"{nome}: {r.strip()[:170]}"


def azioni():
    """Azioni mandate dall'app che nessuna funzione del server conosce; funzioni chiamate che non stanno nel repository."""
    note = {n: set(re.findall(r'"([a-z_0-9]+)"', t)) for n, t in FUNZIONI.items()}
    for b, i, r in righe():
        for m in re.finditer(r'"(azione|modo|cosa|op|tipo_richiesta)"\s*:\s*"([a-z_0-9]+)"', r):
            if not any(m[2] in n for n in note.values()): yield b, i, f"nessuna funzione conosce {m[1]} = {m[2]}"
        for m in re.finditer(r"functions/v1/([a-z0-9-]+)", r):
            if m[1] not in FUNZIONI: yield b, i, f"funzione non nel repository: {m[1]}"


def occupato():
    """Un interruttore «occupato» acceso e un'uscita prima di spegnerlo: il tasto resta morto."""
    for (c, b), L in SWIFT.items():
        for i, r in enumerate(L):
            m = re.search(r"^(\s*)(?:[@\w() ]*\s)?func\s+(\w+)", r)
            if not m or ("{" not in r and "{" not in (L[i + 1] if i + 1 < len(L) else "")): continue
            corpo = corpo_da(L, i); testo = "\n".join(x for _, x in corpo)
            if "await" not in testo: continue
            for f in sorted(set(re.findall(r"(?<![\w.])([a-z]\w*)\s*=\s*true\b", testo))):
                if not re.search(r"(?<![\w.])" + f + r"\s*=\s*false\b", testo) or re.search(r"defer\s*\{[^}]*\b" + f + r"\s*=\s*false", testo): continue
                if re.search(r"\b(var|let)\s+(\([^)]*\b)?" + f + r"\b", testo) or re.search(r"\bvar [^\n]*\b" + f + r"\s*=", testo): continue
                acceso = None
                for n, x in corpo:
                    if re.search(r"(?<![\w.])" + f + r"\s*=\s*true\b", x): acceso = n
                    spento = re.search(r"(?<![\w.])" + f + r"\s*=\s*false\b", x)
                    if acceso and n > acceso and re.search(r"\breturn\b", x) and not spento: yield b, n, f"{m[2]}: {f} acceso, esce con «{x.strip()[:120]}»"
                    if spento and (acceso is None or n > acceso) and not re.search(r"if|guard|else", x): acceso = None


def polso():
    """Messaggi fra iPhone e orologio: ogni chiave mandata da una parte la legge l'altra?"""
    mandate, lette = collections.defaultdict(list), collections.defaultdict(set)
    for c in (IPHONE, POLSO):
        for b, i, r in righe(c):
            if re.search(r"sendMessage\(|transferUserInfo\(|updateApplicationContext\(|manda\(\[|rispondi\(\[|replyHandler\(\[|\bmanda\(", r):
                for m in re.finditer(r'"([a-zA-Z_]+)"\s*:', r): mandate[c, m[1]].append((b, i))
            for m in re.finditer(r'\["([a-zA-Z_]+)"\]|\.(?:keys\.contains|index\(forKey:|removeValue\(forKey:)\s*\(?"([a-zA-Z_]+)"', r): lette[c].add(m[1] or m[2])
    for (c, k), v in mandate.items():
        altro = POLSO if c == IPHONE else IPHONE
        if k not in lette[altro]: yield v[0][0], v[0][1], f"mandata {'dal telefono' if c == IPHONE else 'dal polso'} e mai letta dall'altra parte: {k}"


def strumenti():
    """Strumenti che il cervello chiede al dispositivo e che l'iPhone non esegue."""
    t = FUNZIONI["jarvis"]
    casi = {s for b, i, r in righe(IPHONE, ".") for m in re.finditer(r'case ((?:"[a-z_]+"(?:, )?)+)', r) for s in re.findall(r'"([a-z_]+)"', m[1])}
    for n in sorted(set(re.findall(r'\{ name: "([a-z_]+)"', t)) - set(re.findall(r'case "([a-z_]+)":', t)) - casi): yield "jarvis/index.ts", 0, f"strumento che l'iPhone non esegue: {n}"


PAROLE_TU = (r"\b(esci|hai|sei|puoi|vuoi|devi|dovresti|potresti|vorresti|tuo|tua|tuoi|tue|ti|te|tu|stai|dimmi|dammi|fammi|scegli|tocca|premi|riprova|inquadra|avvicina|avvicinati|"
             r"allontana|tieni|trascina|scorri|inserisci|seleziona|attendi|aspetta|ricorda|controlla|guarda|metti|togli|prova|scrivi|chiedi|sposta|spostati|muovi|muoviti|gira|girati|alza|"
             r"abbassa|stringi|appoggia|resta|rimani|fermati|vai|torna|collega|attiva|disattiva|abilita|consenti|accendi|spegni|indossa|porta|cammina|corri|respira|parti|arrivi|entri|"
             r"prendi|scendi|sali|cambia|cambi|vedi|leggi|senti|sai|fai|dici|parli|parla|aggiungi|elimina|cancella|salva|copia|incolla|invia|manda|conferma|annulla)\b")


def tu():
    """Frasi scritte nel codice con un verbo o un pronome che può essere un tu (a lui sempre il Lei). Molte sono comandi suoi: si leggono."""
    for b, i, r in righe():
        for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', r):
            if " " in m[1].strip() and re.search(PAROLE_TU, m[1], re.I): yield b, i, m[1][:200]


def simboli():
    """Simboli di Apple che non esistono, o nati dopo iOS 17 (l'app parte da iOS 17.6)."""
    indice = os.path.join(BANCO, "npm/node_modules/sf-symbols-typescript/dist/index.d.ts")
    if not os.path.exists(indice): yield "-", 0, "elenco dei simboli non installato: bash tools/controlli/prepara.sh"; return
    da, v = {}, None
    for l in open(indice, encoding="utf-8"):
        m = re.match(r"export type SFSymbols(\d+)_(\d+) =", l)
        if m: v = (int(m[1]), int(m[2]))
        elif l.startswith("export "): v = None
        if v:
            for n in re.findall(r"\|\s*'([^']+)'", l): da.setdefault(n, v)
    nostri = {os.path.basename(p).rsplit(".", 1)[0] for e in ("imageset", "symbolset") for p in glob.glob(os.path.join(REPO, "**", "*." + e), recursive=True)}
    for b, i, r in righe():
        for q in re.findall(r'"([a-z0-9]+(?:\.[a-z0-9]+)*)"', r):
            forte = re.search(r'(systemName|systemImage|systemImageName|icona|simbolo)\w*:\s*(?:[^"]*\?\s*)?"' + re.escape(q) + '"', r)
            if q in da:
                if da[q] > (5, 3) and ("." in q or forte): yield b, i, f"simbolo nato dopo iOS 17: {q}"
            elif forte and q not in nostri: yield b, i, f"simbolo che non esiste (o icona disegnata da noi): {q}"


def finestra():
    """I margini della finestra di iOS letti dal codice: dentro un body che si disegna all'avvio, iOS 27 blocca quella vista per sempre (tab alta, 26 dic)."""
    for b, i, r in righe(IPHONE):
        if re.search(r"FasciaAlta\.(altezza|fondo|margineAlto)\b|(finestra|window)\??\.safeAreaInsets", r): yield b, i, r.strip()[:160]


def dito():
    """Il dito misurato dentro la vista del gesto: se quella vista si muove col dito, la misura si annulla da sé (le due tab, 26 dic): si misura da un posto fermo."""
    for b, i, r in righe():
        if "DragGesture(" in r and "coordinateSpace: .global" not in r: yield b, i, r.strip()[:160]


def pagine():
    """Al polso una pagina aperta con «isPresented:» o con NavigationLink senza il guscio vuoto PaginaPolso: appena acceso l'orologio l'app può restare ferma per minuti (Vitals, 30 dic)."""
    for (c, b), L in SWIFT.items():
        if c != POLSO: continue
        for i, r in enumerate(L, 1):
            m = re.search(r"\bNavigationLink *\{(.*)|\.navigationDestination\(isPresented:[^)]*\) *\{(.*)", r)
            if not m: continue
            dentro = (m[1] or m[2] or "").strip() or next((x.strip() for x in L[i:i + 3] if x.strip()), "")
            if not dentro.startswith("PaginaPolso<"): yield b, i, r.strip()[:160]


def cambi():
    """Un .onChange o un .task(id:) nuovo: con lo schermo occupato SwiftUI ne salta l'azione e non la ripete (1 gen 2027). Se decide chi è davanti, di chi sono le dita o il microfono: seCambia o compitoPer."""
    for b, i, r in righe(IPHONE, "."):
        if re.search(r"\.(?:onChange\(of:|task\(id:)", r) and b != "PaginaPiena.swift": yield b, i, r.strip()[:160]


def resta():
    """Una funzione messa dentro un oggetto della sezione (orecchio.comando = { … }) tiene la sezione, che tiene l'oggetto: se alla chiusura non si toglie restano in memoria tutti e due (1 gen 2027)."""
    for (c, b), L in SWIFT.items():
        T = "\n".join(L)
        suoi = set(re.findall(r"@(?:State|StateObject)\s+(?:private\s+|private\(set\)\s+|fileprivate\s+)?var\s+(\w+)", T))
        for i, r in enumerate(L, 1):
            m = re.match(r"\s*(\w+)\.(\w+) = \{", r)
            if m and m[1] in suoi and "[weak" not in r and not re.search(rf"\b{m[1]}\.(?:{m[2]} = nil|congeda\(\))", T): yield b, i, r.strip()[:160]
            if re.search(r"\bself\.D = D\b", r) and "D = nil" not in T: yield b, i, r.strip()[:160]


def fili():
    """Chi tiene fermo il filo su cui gira: le voci chieste a iOS (iOS 27 le dà da un lavoro suo sui fili in comune di Swift) e le attese con un semaforo. Da Task.detached o @concurrent, finiti quei fili, l'app non risponde più (2 gen 2027): vanno su una coda loro (Jarvis.filoVoci)."""
    for (c, b), L in SWIFT.items():
        for i, r in enumerate(L, 1):
            voci = re.search(r"\bAVSpeechSynthesisVoice\((?:identifier|language)|\.speechVoices\(\)", r)
            if voci and not any(re.search(r"\bfiloVoci\.async|\bdaiVoci \{", x) for x in L[max(0, i - 8):i]): yield b, i, "voci di iOS: " + r.strip()[:140]
            if re.search(r"\.wait\((?:timeout:|wallTimeout:|\))", r): yield b, i, "attesa col semaforo: " + r.strip()[:140]


GIRI = [attese, chiavi, cicli, collegamenti, risorse, trappole, azioni, occupato, polso, strumenti, tu, simboli, finestra, dito, pagine, cambi, resta, fili]
VISTI = os.path.join(QUI, "visti.txt")


def firma(giro, b, testo): return hashlib.sha256(f"{giro}|{b}|{re.sub(r'[0-9]+', '#', testo)}".encode()).hexdigest()[:10]


def main():
    scelti = [a for a in sys.argv[1:] if not a.startswith("--")]
    visti = set(open(VISTI).read().split()) if os.path.exists(VISTI) else set()
    segna, tutto, firme, nuovi_in_tutto = "--segna" in sys.argv, "--tutto" in sys.argv or bool(scelti), set(), 0
    for g in GIRI:
        if scelti and g.__name__ not in scelti: continue
        trovati = [(b, i, t, firma(g.__name__, b, t)) for b, i, t in g()]
        firme |= {f for *_, f in trovati}
        nuovi = [x for x in trovati if x[3] not in visti]
        nuovi_in_tutto += len(nuovi)
        print(f"{'·' if not nuovi else '→'} {g.__name__}: {len(trovati)} punti, {len(nuovi)} nuovi. {g.__doc__.strip().splitlines()[0]}")
        if not segna:
            for b, i, t, f in (trovati if tutto else nuovi): print(f"    {b}:{i}  {t}")
    if segna: open(VISTI, "w").write("\n".join(sorted(firme)) + "\n"); print(f"{len(firme)} punti segnati come visti")
    else:
        print(f"{nuovi_in_tutto} punti nuovi da leggere" if nuovi_in_tutto else "Niente di nuovo da leggere")
        sys.exit(3 if nuovi_in_tutto and not scelti else 0)


main()
