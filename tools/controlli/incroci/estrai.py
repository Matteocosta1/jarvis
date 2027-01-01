"""GLI INCROCI DELLA VOCE (1 gen 2027, il signore: «conflitti fra comandi vocali ed interazioni fra sezioni»).
Prende dal codice VERO dell'app tutti i riconoscitori delle frasi (Jarvis, ComandoVocale, Regia, Insieme, ComandoDedicato, ComandoTab, Palco,
Occhi, Browser…) e le azioni a voce di ogni sezione, e li mette in un file solo: Incroci.swift ci rifà sopra l'ordine vero in cui una frase
trova il suo padrone. Così ogni frase si prova con ogni sezione davanti, gratis e senza Xcode.
   python3 estrai.py <cartella del repository> <file swift da scrivere>
Se si ferma, un pezzo ha cambiato nome: si aggiorna qui insieme al codice."""
import json, pathlib, re, subprocess, sys
R = pathlib.Path(sys.argv[1]); FUORI = pathlib.Path(sys.argv[2])
APP = R / "Untitled Project"
base = FUORI.parent / "base.swift"
subprocess.run([sys.executable, str(R / ".github/prove/estrai.py"), str(R), str(base)], check=True)
testo_estrai = (R / ".github/prove/estrai.py").read_text(encoding="utf-8")
# le stesse funzioni di estrai.py (fine_dichiarazione, prendi), senza rifare il giro
spazio = {}
ini, fin = testo_estrai.index("def fine_dichiarazione"), testo_estrai.index("regia = leggi(")
exec("import re, sys\n" + testo_estrai[ini:fin], spazio)
prendi, fine = spazio["prendi"], spazio["fine_dichiarazione"]
def salta(t, i):
    """Da una parentesi aperta in i fino a dopo la sua chiusura (salta stringhe e commenti)."""
    prof = 0; n = len(t)
    while i < n:
        c = t[i]
        if t.startswith("//", i): i = t.find("\n", i); i = n if i < 0 else i; continue
        if t.startswith('#"', i): i = t.index('"#', i + 2) + 2; continue
        if c == '"':
            i += 1
            while t[i] != '"':
                if t.startswith("\\(", i): i = salta(t, i + 1); continue
                i += 2 if t[i] == "\\" else 1
            i += 1; continue
        if c in "([{": prof += 1
        elif c in ")]}":
            prof -= 1
            if prof == 0: return i + 1
        i += 1
    return n


def azioni():
    """Le azioni di ogni sezione nell'ordine del codice: {sezione: [azione]}. La sezione è quella del `.regia("Nome"` della stessa vista."""
    per = {}
    for f in sorted(list(APP.glob("**/*.swift")) + list(R.glob("*.swift"))):
        t = f.read_text(encoding="utf-8")
        if "AzioneRegia(" not in t: continue
        viste = [(m.start(), m.group(1)) for m in re.finditer(r"(?m)^(?:private |fileprivate )?(?:final )?(?:struct|class|enum|extension) (\w+)", t)]
        for m in re.finditer(r'AzioneRegia\(\s*"', t):
            i = m.start() + len("AzioneRegia"); j = salta(t, i); e = t[i:j]
            da = max([p for p, _ in viste if p < m.start()], default=0); fino = min([p for p, _ in viste if p > m.start()], default=len(t))
            r = re.search(r'\.regia\("([^"]+)"', t[da:fino])
            s = r.group(1) if r else {"Regia.swift": "tasti", "StudioWeb.swift": "Studio", "Sessione.swift": "Social", "SezioneApp.swift": "Workshop"}.get(f.name)
            fr = re.search(r'frasi:\s*', e); frasi = []
            if fr and e[fr.end()] == "[": frasi = re.findall(r'"((?:[^"\\]|\\.)*)"', e[fr.end():salta(e, fr.end())])
            z = j                                               # dopo la chiamata: la chiusura { } e un eventuale .solo
            while t[z] in " \n": z += 1
            if t[z] == "{": z = salta(t, z)
            dopo = re.sub(r"(?m)^\s*//[^\n]*\n", "", re.sub(r"^[^\n]*//[^\n]*\n", "\n", t[z:z + 900]))
            va = re.search(r'valore:\s*"(\w+)"', e)
            per.setdefault(s, []).append(dict(nome=re.search(r'"([^"]*)"', e).group(1), valore=va and va.group(1), conferma="conferma: true" in e, frasi=frasi,
                                              solo=bool(re.match(r"\s*\.solo", dopo)), tutto=not re.match(r"\s*\.solo\(conTutto: false", dopo)))
    return per

def leggi(n): return (APP / n).read_text(encoding="utf-8")
def nudo(t): return re.sub(r"^\s*(?:@MainActor\s+)?(?:nonisolated\s+)?private\s+", "", t)
def statico(t): return re.sub(r"\bprivate (static|func|let|var|enum|struct)", r"\1", t)

regia, insieme, jarvis, media, filo, b22 = (leggi(n) for n in ["Regia.swift", "Insieme.swift", "Jarvis 2.swift", "FiloMedia.swift", "Filo.swift", "Build22.swift"])
fuori = [base.read_text(encoding="utf-8")]

# ── la regia: i pezzi che estrai.py non prende
pezzi = [statico(prendi(regia, r"^\s*(?:private\s+)?static\s+" + s, "Regia.swift")) for s in [
    r"func mandaA\(", r"func versoScorri\(", r"func eAnnulla\(", r"func originale\(", r"let intenzioni\b", r"let frasiMetti\b", r"let musicaGenerica\b", r"let nonMusica\b", r"func pezzi\(", r"func paroleComandoDavanti\(", r"let cortesieDavanti\b", r"func eSuaDavanti\(", r"func cercaAltrove\(", r"func dicePocoDiSe\("]]
if "static func scegli<T>" not in fuori[0]: pezzi.append(statico(prendi(regia, r"^\s*static func scegli<T>\(", "Regia.swift")))
if "static func ordinale(" not in fuori[0]: pezzi.append(statico(prendi(regia, r"^\s*static func ordinale\(", "Regia.swift")))
if "static func eAssenso(" not in fuori[0]: pezzi.append(statico(prendi(regia, r"^\s*static func eAssenso\(", "Regia.swift")))
intenzione = statico(prendi(regia, r"^\s*private struct Intenzione\b", "Regia.swift"))
fuori.append("extension Regia {\n" + intenzione + "\n" + "\n".join(pezzi) + "\n}\n")
vista = statico(prendi(regia, r"^\s*static func vistaDetta\(", "Regia.swift")).replace("condivisa.nomiViste(sezione)", "nomiViste(sezione)")
olo = leggi("ProveOlo.swift") if (APP / "ProveOlo.swift").exists() else ""
fuori.append("extension Regia {\n" + vista + "\n}\n")
po = leggi("ProveOlo.swift")
fuori.append("nonisolated enum SezioneOlo: String, CaseIterable {\n" + "\n".join(re.findall(r"^    case [a-z, A-Z]+$", po[po.index("nonisolated enum SezioneOlo"):po.index("var nomi: [String]")], re.M)) + "\n" + prendi(po, r"^\s*var nomi: \[String\]", "ProveOlo.swift") + "\n}\n")
fuori.append("extension Regia {\n" + prendi(regia, r"^\s*static func sezioneOlo\(", "Regia.swift") + "\n    static func nomiViste(_ s: String) -> [String]? { sezioneOlo(s)?.nomi }\n}\n")
# ── Insieme: la grammatica del dialogo, com'è (gli intenti diventano pubblici)
corpo = prendi(insieme, r"^\s*(?:private\s+)?func riconosci\(", "Insieme.swift")
tipi = [statico(prendi(insieme, r"^\s*private (?:enum|struct) " + s + r"\b", "Insieme.swift")) for s in ["Destinatario", "QualeCosa", "Intento"]]
aiuti = [statico(prendi(insieme, r"^\s*(?:private\s+)?static func " + s + r"\(", "Insieme.swift")) for s in ["norma", "pron", "cerca", "testoOriginale", "diretto", "eRichiesta", "eUnoScritto"]]
fuori.append("enum Insieme {\n    nonisolated(unsafe) static var regole: [String: NSRegularExpression] = [:]\n" + "\n".join(tipi + aiuti) + "\n" +
             statico(corpo).replace("func riconosci(", "static func riconosci(", 1).replace("static static", "static") + "\n}\n")
# ── i pezzi di Jarvis
statici = [prendi(jarvis, r"^\s*nonisolated (?:private )?static " + s, "Jarvis 2.swift") for s in [
    r"func eSoloSilenzio\(", r"func chiedeScatto\(", r"func azioneFotoSecca\(", r"func azioneFoto\(", r"func azioneFlusso\(", r"func chiedeVista\(", r"func chiedeLettura\(", r"func togliRichiamo\("]]
statici.append(prendi(jarvis, r"^\s*nonisolated enum AzioneFlusso\b", "Jarvis 2.swift"))
statici.insert(0, re.search(r"nonisolated private static let paroleScatto = .*", jarvis).group(0).replace("private ", ""))
fuori.append("enum Jarvis {\n" + "\n".join(statico(s) for s in statici) + "\n}\n")
# ── le tab, il palco, Tony, il Browser, le iniziative
fuori.append(prendi(media, r"^nonisolated enum MisuraTab\b", "FiloMedia.swift"))
q = [f for f in APP.glob("*.swift") if re.search(r"^(?:nonisolated )?enum QualeTab\b", f.read_text(encoding="utf-8"), re.M)]
fuori.append(prendi(q[0].read_text(encoding="utf-8"), r"^(?:nonisolated )?enum QualeTab\b", q[0].name))
ct = prendi(media, r"^nonisolated enum ComandoTab\b", "FiloMedia.swift")
i = ct.index("@MainActor var valeSenzaNome"); i = ct.rfind("\n", 0, i); j = fine(ct, ct.index("@MainActor var valeSenzaNome"))
k = ct.rfind("    /// Senza «Jarvis» vale solo", 0, i)
ct = ct[:k] + ct[j:]
fuori.append(ct)
fuori.append(leggi("ComandoPalco.swift").replace("import Foundation", ""))
fuori.append("enum Benvenuto {\n" + prendi(leggi("Benvenuto.swift"), r"^\s*nonisolated static func eFraseDiTony\(", "Benvenuto.swift") + "\n}\n")
bv = (R / "BrowserPrivato.swift").read_text(encoding="utf-8")
i = bv.index("enum BrowserVoce {"); f = bv.index("/// Scrive nel campo attivo della pagina", i)
fuori.append("nonisolated(unsafe) var browserMosse = \"\"\n" + bv[i:f].rstrip().replace("static var", "nonisolated(unsafe) static var") + "\n}\n")
ini_i = leggi("Iniziativa.swift")
fuori.append("enum IniziativaP {\n" + "\n".join(statico(prendi(ini_i, r"^\s*" + s, "Iniziativa.swift")) for s in [r"static func chiedeConcentrazione\(", r"enum Ordine\b", r"static func ordine\("]) + "\n}\n")
# ── generi del filo
g = prendi(filo, r"^\s*static let generi\b", "Filo.swift")
fuori.append("extension Filo {\n" + g + "\n}\n")
fuori.append("""
enum Richiamo { static let nomi = FineFrase.nomiJarvis }
enum Rubrica { nonisolated(unsafe) static var nomi: [String] = ["bea", "matteo", "marco", "luca", "pier", "camilla", "sara", "mamma"]
    static func chiamatoCosi(_ s: String) -> Bool { nomi.contains(Regia.chiave(s)) } }
final class Sessione { nonisolated(unsafe) static let condivisa = Sessione(); var aperta = false; var bozza: String? }
""")
# ── i valori che ogni sezione riconosce come suoi, dal codice vero
daily, sensi, vit = leggi("SchedeDaily.swift"), leggi("SchedeSensi.swift"), leggi("Vitals.swift")
sist = (R / "SchedeSistemi.swift").read_text(encoding="utf-8")
def sola(t, schema, nome): return statico(prendi(t, schema, nome))
fuori.append("enum PostaP {\n" + sola(daily, r"^\s*private static let cartelleDette\b", "SchedeDaily.swift") + "\n" + sola(daily, r"^\s*static func cartellaDetta\(", "SchedeDaily.swift") + "\n}\n")
fuori.append("enum VistaSpesa {\n" + sola(daily, r"^\s*static let nonSpesa\b", "SchedeDaily.swift") + "\n" + sola(daily, r"^\s*static func daSpesa\(", "SchedeDaily.swift") + "\n}\n")
fuori.append("enum FotoP {\n    enum Periodo { case oggi, ieri, settimana, mese, tutte }\n" + sola(sensi, r"^\s*private static func periodoDetto\(", "SchedeSensi.swift") + "\n}\n")
fuori.append("enum VitalsP {\n" + sola(vit, r"^\s*static func periodo\(", "Vitals.swift") + "\n}\n")
fuori.append("enum SupabaseP {\n" + sola(sist, r"^\s*private static func periodoDetto\(", "SchedeSistemi.swift") + "\n}\n")
# ── le azioni delle sezioni
per = azioni()
tasti = [x for x in per.pop("tasti") if x["frasi"] and x["nome"] in ("play", "pausa", "avanti", "indietro", "casuale", "ripeti")]
ordine_workshop = ["crea", "stanotte", "idee", "ora", "apri", "punto", "prova", "correggi", "chiama", "non_chiamare"]      # come le mette insieme la sezione
per["Workshop"].sort(key=lambda x: ordine_workshop.index(x["nome"]))
righe = ["struct Azione { let nome: String; let valore: String?; let conferma: Bool; let frasi: [String]; let solo: Bool; let tutto: Bool }", "let azioniDi: [String: [Azione]] = ["]
st = lambda s: json.dumps(s, ensure_ascii=False)
for s, v in per.items():
    righe.append(f"    {st(s)}: [")
    for x in v:
        fr = ", ".join(st(y) for y in (x["frasi"] or []))
        righe.append(f"        Azione(nome: {st(x['nome'])}, valore: {st(x['valore']) if x['valore'] else 'nil'}, conferma: {'true' if x['conferma'] else 'false'}, frasi: [{fr}], solo: {'true' if x['solo'] else 'false'}, tutto: {'true' if x.get('tutto', True) else 'false'}),")
    righe.append("    ],")
righe.append("]")
righe.append("let tastiMusica: [Azione] = [")
for x in tasti: righe.append(f"    Azione(nome: {st(x['nome'])}, valore: nil, conferma: false, frasi: [{', '.join(st(y) for y in x['frasi'])}], solo: false, tutto: false),")
righe.append("]")
fuori.append("\n".join(righe))
FUORI.write_text("\n\n".join(fuori), encoding="utf-8")
