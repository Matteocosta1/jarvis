"""14 dic 2026 (il signore: «fai le prime due»): le prove a voce del Workshop sul codice VERO dell'app, senza toccarlo.
Dal 21 dic (15.0 (35)) anche gli Obiettivi (ModelloObiettivi.swift e le frasi rapide di SezioneObiettivi.swift).
Prende da Regia.swift, ModelloApp.swift e SezioneApp.swift i pezzi puri (solo testo e numeri) con cui JARVIS capisce una frase
rapida e li scrive in un file da compilare insieme a DialogoVivo.swift e ProvaVoce.swift. Dal 15 dic anche i comandi a voce
degli Occhi (ComandoOcchi in OcchiStark.swift: X-RAY, etichette, ologramma, aereo…), dal 19 dic la ricerca video a voce
(RicercaVideoAVoce in ComandiVocali.swift), dal 21 dic (16.0 (35), MARK XVI) le chiamate a voce (ComandoChiamata in
ComandoChiamata.swift: «chiamami alle 8», «annulla la chiamata delle 8», il congedo al telefono), dal 29 dic il cielo negli Occhi
(ComandoCielo in Cielo/CieloVoce.swift: «che stella è quella?», «dov'è Giove?»). Se un pezzo cambia nome o sparisce,
questo script si ferma e lo dice: la prova va aggiornata insieme al codice.
Uso: python3 .github/prove/estrai.py <cartella del repository> <file da scrivere>"""
import pathlib
import re
import sys

RADICE = pathlib.Path(sys.argv[1])
FUORI = pathlib.Path(sys.argv[2])
APP = RADICE / "Untitled Project"


def leggi(nome):
    return (APP / nome).read_text(encoding="utf-8")


def fine_dichiarazione(t, i):
    """Dalla dichiarazione in `i` fino alla sua fine: parentesi chiuse e a capo. Salta stringhe e commenti."""
    prof, aperta, n = 0, False, len(t)
    while i < n:
        c = t[i]
        if t.startswith("//", i):
            j = t.find("\n", i)
            i = n if j < 0 else j
            continue
        if t.startswith("/*", i):
            i = t.index("*/", i) + 2
            continue
        if t.startswith('"""', i):
            i = t.index('"""', i + 3) + 3
            continue
        if t.startswith('#"', i):
            i = t.index('"#', i + 2) + 2
            continue
        if c == '"':
            i += 1
            while t[i] != '"':
                i += 2 if t[i] == "\\" else 1
            i += 1
            continue
        if c in "([{":
            prof += 1
            aperta = True
        elif c in ")]}":
            prof -= 1
        elif c == "\n" and aperta and prof == 0:
            return i
        i += 1
    return n


def prendi(t, schema, dove):
    m = re.search(schema, t, re.M)
    if not m:
        sys.exit(f"estrai.py: non trovo «{schema}» in {dove}: la prova va aggiornata insieme al codice")
    return t[m.start():fine_dichiarazione(t, m.start())].strip()


regia = leggi("Regia.swift")
modello = leggi("ModelloApp.swift")
sezione = leggi("SezioneApp.swift")

pezzi_regia = [prendi(regia, r"^\s*(?:private\s+)?static\s+" + s, "Regia.swift") for s in [
    r"func paroleComando\(", r"func combacia\(_ parole", r"func combaciaDove\(", r"let altroMondo\b", r"func ordinale\(",
    r"let destinazioni\b", r"func destinazione\(", r"func chiave\(", r"func eAssenso\("]]
destinazione = prendi(regia, r"^\s*struct Destinazione\b", "Regia.swift")
reparti = sorted(set(re.findall(r"\.apri\(\.(\w+)\)", pezzi_regia[5])))
# 30 dic: con le prove, i passi e il lavoro in corso del laboratorio
progetto = "\n\n".join(prendi(modello, r"^nonisolated struct " + s + r"\b", "ModelloApp.swift") for s in ["ProvaFatta", "EsitoProve", "PassoLavoro", "LavoroInCorso", "ProgettoApp"])
# 15 dic: i comandi a voce degli Occhi (solo testo: Foundation)
comandi_occhi = prendi(leggi("OcchiStark.swift"), r"^nonisolated enum ComandoOcchi\b", "OcchiStark.swift")
# 29 dic · CIELO: le frasi sul cielo (solo testo), con i nomi degli elenchi e la pulizia della frase
comando_cielo = prendi(leggi("Cielo/CieloVoce.swift"), r"^nonisolated enum ComandoCielo\b", "Cielo/CieloVoce.swift")
parole_cielo = leggi("Cielo/CieloParole.swift")
elenco_cielo = prendi(parole_cielo, r"^nonisolated enum ElencoCielo\b", "Cielo/CieloParole.swift")
piega_cielo = prendi(parole_cielo, r"^\s*static func piega\(", "Cielo/CieloParole.swift")
# 15 dic (giro di debug): il lato detto col giro della fotocamera («guardami» davanti, «fotocamera dietro» dietro)
verso_occhi = prendi(leggi("Occhi.swift"), r"^\s*static func verso\(_ frase: String\)", "Occhi.swift")
# 19 dic, 15.0 (34): la ricerca video a voce (un discorso con «voglio» e «video» non apre il Browser)
ricerca_video = prendi(leggi("ComandiVocali.swift"), r"^nonisolated enum RicercaVideoAVoce\b", "ComandiVocali.swift")

# l'estensione di OfficinaApp con i nomi detti a voce (nomeDetto, detti e i loro aiuti)
estensioni = [m.start() for m in re.finditer(r"^extension OfficinaApp \{", sezione, re.M)]
officina = next((sezione[i:fine_dichiarazione(sezione, i)] for i in estensioni
                 if "func nomeDetto(" in sezione[i:fine_dichiarazione(sezione, i)]), None)
if not officina:
    sys.exit("estrai.py: non trovo l'estensione di OfficinaApp con nomeDetto in SezioneApp.swift")

descrizione = prendi(sezione, r"^\s*private static func descrizione\(", "SezioneApp.swift").replace("private static", "static", 1)
gruppi = prendi(sezione, r"^\s*private static let gruppi\b", "SezioneApp.swift").replace("private static", "static", 1)

# le frasi rapide delle azioni del Workshop, nell'ordine in cui le prova la regia (l'elenco di `azioniRegia`)
inizio = sezione.index("private var azioniRegia")
elenco = sezione[inizio:fine_dichiarazione(sezione, inizio)]


def frasi_di(testo):
    m = re.search(r'AzioneRegia\("(\w+)"[^\n]*?(?:\n[^\n]*?)*?frasi: \[([^\]]*)\]', testo)
    if not m:
        sys.exit("estrai.py: un'azione del Workshop senza frasi")
    return m.group(1), re.findall(r'"([^"]*)"', m.group(2))


azioni = []
for m in re.finditer(r'(azione[A-Z]\w*)|AzioneRegia\("(\w+)"', elenco):
    if m.group(1):
        i = sezione.index(f"private var {m.group(1)}: AzioneRegia")
        azioni.append(frasi_di(sezione[i:fine_dichiarazione(sezione, i)]))
    else:
        azioni.append(frasi_di(elenco[m.start():]))
if [a for a, _ in azioni] != ["crea", "stanotte", "idee", "ora", "apri", "punto", "prova", "correggi", "chiama", "non_chiamare"]:
    sys.exit(f"estrai.py: le azioni del Workshop sono cambiate ({[a for a, _ in azioni]}): la prova va aggiornata")

# 21 dic, 15.0 (35): gli Obiettivi a voce. Da ModelloObiettivi.swift il modello e VoceObiettivi (l'obiettivo detto, MODIFICA o
# domanda); da SezioneObiettivi.swift le frasi rapide delle azioni, nell'ordine della regia, e quali hanno il valore libero (`.solo`)
modello_obi = leggi("ModelloObiettivi.swift")
pezzi_obi = [prendi(modello_obi, r"^nonisolated " + s, "ModelloObiettivi.swift") for s in [
    r"struct VoceObiettivo\b", r"struct GiroObiettivo\b", r"struct Obiettivo\b", r"enum TestiObiettivi\b", r"enum VoceObiettivi\b"]]
sez_obi = leggi("SezioneObiettivi.swift")
i_obi = sez_obi.index("private var azioniRegia")
elenco_obi = sez_obi[i_obi:fine_dichiarazione(sez_obi, i_obi)]
inizi_obi = [m.start() for m in re.finditer(r'AzioneRegia\("', elenco_obi)] + [len(elenco_obi)]
azioni_obi = []
for k in range(len(inizi_obi) - 1):
    pezzo = elenco_obi[inizi_obi[k]:inizi_obi[k + 1]]
    nome = re.match(r'AzioneRegia\("(\w+)"', pezzo).group(1)
    f = re.search(r'frasi: \[([^\]]*)\]', pezzo)
    azioni_obi.append((nome, re.findall(r'"([^"]*)"', f.group(1)) if f else [], ".solo" in pezzo))
if [a for a, _, _ in azioni_obi] != ["novita", "apri", "crea", "cerca"]:
    sys.exit(f"estrai.py: le azioni degli Obiettivi sono cambiate ({[a for a, _, _ in azioni_obi]}): la prova va aggiornata")

# 22 dic (debug): i comandi generali a voce (ComandoVocale, ComandoDedicato) come li vede l'iPhone, per provare i conflitti fra frasi
voci_app = leggi("ComandiVocali.swift").replace("#if os(iOS)", "#if true")
b22 = leggi("Build22.swift")
comandi_app = [prendi(voci_app, s, "ComandiVocali.swift") for s in [r"^enum Pronunce\b", r"^enum Reparto\b", r"^enum ComandoVocale\b"]]
comandi_app += [prendi(b22, r"^nonisolated enum ComandoDedicato\b", "Build22.swift"), prendi(leggi("Build22.swift"), r"^(?:nonisolated )?enum Protocollo\b", "Build22.swift"),
                prendi(leggi("Satellite23.swift"), r"^nonisolated enum AzioneSatellite\b", "Satellite23.swift"),
                "enum DatiTravel {\n" + prendi(leggi("TravelDati.swift"), r"^\s*static func numeroVolo\(", "TravelDati.swift") + "\n}",
                "// quello che i comandi toccano nell'app: qui vuoto",
                "enum Battute { static func apertura(_ r: Reparto) -> String? { nil } }",
                "final class Filo { static let condiviso = Filo(); var argomenti: [String] = [] }",
                "enum CercaWeb { static var richiesta: (String, Date)? }", "enum CercaVideo { static var richiesta: (String, Date)? }"]

# 21 dic, 16.0 (35) · MARK XVI: JARVIS che chiama (solo testo e date: Foundation)
chiamata = prendi(leggi("ComandoChiamata.swift"), r"^nonisolated enum ComandoChiamata\b", "ComandoChiamata.swift")

righe = ["// GENERATO da .github/prove/estrai.py a ogni controllo: non si scrive a mano.", "import Foundation", "",
         *comandi_app, "", "enum Regia {",
         "    enum Strada { case apri(Reparto), pagina(String) }", destinazione, *pezzi_regia, "}", "", progetto, "",
         "final class OfficinaApp { var progetti: [ProgettoApp] = [] }", "", officina, "",
         "enum VistaAppProva {", gruppi, descrizione, "}", "", comandi_occhi, "", elenco_cielo, "", "nonisolated enum ParoleCielo {", piega_cielo, "}", "", comando_cielo, "", "enum OcchiAperti {", verso_occhi, "}", "", ricerca_video, "",
         chiamata, "",
         "let frasiWorkshop: [(nome: String, frasi: [String])] = ["]
righe += [f'    ("{n}", [{", ".join(chr(34) + f + chr(34) for f in fr)}]),' for n, fr in azioni]
righe += ["]", "", *pezzi_obi, "", "let frasiObiettivi: [(nome: String, frasi: [String], solo: Bool)] = ["]
righe += [f'    ("{n}", [{", ".join(chr(34) + f + chr(34) for f in fr)}], {"true" if s else "false"}),' for n, fr, s in azioni_obi]
righe += ["]", ""]
FUORI.write_text("\n".join(righe), encoding="utf-8")
print(f"estrai.py: {len(pezzi_regia) + 11 + len(pezzi_obi) + 7} pezzi presi dal codice, {len(azioni)} azioni del Workshop, "
      f"{len(azioni_obi)} degli Obiettivi, {len(reparti)} sezioni")
