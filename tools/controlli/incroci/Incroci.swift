import Foundation

// GLI INCROCI DELLA VOCE (1 gen 2027): chi prende una frase, con quale sezione davanti. L'ordine è quello vero dell'app, rifatto a mano sui
// riconoscitori veri (estrai.py): `locale` è Jarvis.eseguiComandoLocale, `instrada` è Jarvis.instrada, `regia` è Regia.subito e subitoUno.
// Se lì cambia l'ordine, cambia anche qui. Ogni riga che entra: «frase|scena»; esce «frase, scena, chi la prende».
struct Scena {
    var davanti: String?          // il nome della sezione davanti
    var musica = false            // un brano in coda (i tasti della musica)
    var occhi = false, lidar = false
    var fotoFlusso = false        // FOTO negli Occhi, visore a tutto schermo
    var browser = false
    var filoVuoto = true
    var progetti = ["Meteo barca", "Lavori", "Mostra", "Sito Bea", "Rinomina foto"]
    var obiettivi = ["Casa al mare", "Vespa", "Voli"]
    var si = false                // qualcosa aspetta il sì
    var repo = false              // un repository aperto in GitHub
    var orecchio = false          // la sezione ascolta col suo microfono (OrecchioComandi): la frase non la sente JARVIS
    static let luoghi = ["Lo studio Via Savona 20", "Casa Viareggio Via Bottego", "Il locale Milano Navigli", "Casa di Matteo", "Bea"]
    static let serate = ["Halloween 31/10/2026", "Capodanno 31/12/2026", "Discosizer sabato 20/12/2026"]
    static let repository = ["jarvis", "Discogs", "messina-sistema", "jarvis-programmi"]
    static let file = ["fattura marzo.pdf", "contratto locale.docx", "listino Messina.xlsx"]
    static let cartelle = ["Messina", "occhi", "king rusto"]
    static let storico = ["Popstar Sfera Ebbasta", "Around the World Daft Punk"]
}
func scelto(_ v: String, _ fra: [String]) -> Bool { Regia.scegli(v, fra: fra, testo: { $0 }) != nil }
func unaDi(_ v: String, _ nomi: [String]) -> Bool { let k = Regia.chiave(v); return nomi.contains { k.contains(Regia.chiave($0)) } }


let repartoDi: [String: Reparto] = {
    var d: [String: Reparto] = [:]
    for x in Regia.destinazioni { if case .apri(let r) = x.strada { d[x.nome] = r } }
    return d
}()

func contiene(_ elenco: [String], _ detto: String) -> Bool {
    let k = Regia.chiave(detto)
    return elenco.contains { Regia.chiave($0) == k }
}

func suo(_ s: Scena, _ sez: String, _ a: Azione, _ v: String) -> Bool {
    guard a.solo else { return true }
    switch (sez, a.nome) {
    case ("Workshop", _): return contiene(s.progetti, v)
    case ("Obiettivi", _): return contiene(s.obiettivi, v)
    case ("Email", "cartella"): return PostaP.cartellaDetta(v) != nil
    case ("Telefono", "pagina"): return unaDi(v, ["tastiera", "rubrica", "recenti", "chiamate"])
    case ("Ricordi", "scheda"): return unaDi(v, ["traccia", "ricordi", "posti"]) || Regia.chiave(v) == "luoghi"
    case ("Musica", "scheda"): return unaDi(v, ["oggi", "radio", "libreria", "cerca"])
    case ("Satellite", "scegli"): return scelto(v, Scena.luoghi)
    case ("Satellite", "filtro"): return unaDi(v, ["tutti", "luoghi", "locali", "persone"])
    case ("Serata", "scegli"):
        let c = Regia.ordinale(v) != nil ? v : FineFrase.paroleNude(v).filter { !["serata", "serate", "quella", "conti", "incassi", "di", "del", "della"].contains($0) }.joined(separator: " ")
        return !c.isEmpty && scelto(c, Scena.serate)
    case ("Shazam", "suona"): return scelto(v, Scena.storico)
    case ("Foto", "periodo"): return FotoP.periodoDetto(v) != nil
    case ("Foto", "apri"): return Regia.ordinale(v) != nil
    case ("Vitals", "periodo"): return VitalsP.periodo(v) != nil
    case ("Supabase", "periodo"): return SupabaseP.periodoDetto(v) != nil
    case ("GitHub", "apri"): return scelto(v, Scena.repository)
    case ("Archivio", "cartella"): return Regia.chiave(v).contains("tutt") || scelto(v, Scena.cartelle)
    case ("Archivio", "apri"): return scelto(v, Scena.file)
    case ("Spesa", _): return VistaSpesa.daSpesa(v)
    default: fatalError("prova mancante per \(sez).\(a.nome)")
    }
}
func combacia(_ s: Scena, _ sez: String, _ a: Azione, _ parole: [String], _ schema: String) -> (valore: String, da: Int, a: Int)? {
    guard let m = Regia.combaciaDove(parole, schema, altro: a.solo && a.tutto ? [] : nil) else { return nil }
    if !a.solo { return a.nome == "cerca" && Regia.cercaAltrove(m.valore) ? nil : m }
    return m.valore.isEmpty || suo(s, sez, a, m.valore) ? m : nil
}
func azioni(_ nome: String, _ s: Scena) -> [Azione] {
    let a = azioniDi[nome] ?? []
    guard nome == "GitHub", s.repo else { return a }              // «indietro» è suo solo con un repository aperto
    return a + [Azione(nome: "tutti", valore: nil, conferma: false, frasi: ["indietro"], solo: false, tutto: false)]
}
func inOrdine(_ azioni: [Azione]) -> [(Azione, String)] {
    var ordine: [(Azione, String)] = []
    var libere: [(parole: Int, n: Int, azione: Azione, schema: String)] = []
    for a in azioni where !a.conferma {
        for s in a.frasi {
            if s.contains("*") { libere.append((parole: s.split(separator: " ").count, n: libere.count, azione: a, schema: s)) } else { ordine.append((a, s)) }
        }
    }
    libere.sort { x, y in x.parole == y.parole ? x.n < y.n : x.parole > y.parole }
    for l in libere { ordine.append((l.azione, l.schema)) }
    return ordine
}

func davantiCapisce(_ f: String, _ s: Scena) -> Bool {
    guard let d = s.davanti else { return false }
    let p = Regia.paroleComando(f)
    guard !p.isEmpty else { return false }
    return azioni(d, s).contains { a in !a.conferma && a.frasi.contains { combacia(s, d, a, p, $0) != nil } }
}
func eTastoMusica(_ f: String) -> Bool {
    let p = Regia.paroleComando(f)
    return tastiMusica.contains { a in a.frasi.contains { Regia.combacia(p, $0) != nil } }
}
func davantiHaSua(_ f: String, _ s: Scena) -> Bool {
    let p = Regia.paroleComando(f)
    guard !p.isEmpty, p != ["torna", "indietro"] else { return false }
    let tasto = eTastoMusica(f)
    guard let d = s.davanti else { return tasto && s.musica }
    if tasto, d == "Musica" { return s.musica }
    return azioni(d, s).contains { a in
        !a.conferma && a.frasi.contains { schema in
            guard let m = combacia(s, d, a, p, schema) else { return false }
            return Regia.eSuaDavanti(a.nome, schema: schema, valore: m.valore, sezione: d, conLaProva: a.solo && d != "Spesa")
        }
    }
}

func locale(_ intera: String, _ s: Scena) -> String? {
    let ripensata = FineFrase.ultimaIntenzione(intera)
    if ripensata.isEmpty { return nil }
    if Pronunce.modalitaDelCervello(ripensata) { return "cervello (modalità)" }
    let frase = ripensata
    if let c = ComandoChiamata.capisci(frase) { return "chiamata \(c)" }
    if s.si, Regia.eAssenso(frase) || Regia.eAnnulla(frase) { return nil }
    let detta = Jarvis.togliRichiamo(frase).0
    if s.occhi || s.fotoFlusso, let a = Jarvis.azioneFlusso(detta) { return "foto: \(a)" }
    if let c = ComandoTab.riconosci(detta) {
        // le tab: «richiama» si fa sempre, le altre solo se la tab c'è; «sposta» solo se la sezione è aperta; «foto» e «vedi» solo con le foto
        switch c {
        case .sposta, .foto, .vedi, .pagina, .paginaApri, .paginaChiudi, .lancia: break       // dipende da cosa c'è: qui niente
        case .richiama: return "tab: \(c)"
        default: if !s.filoVuoto { return "tab: \(c)" }
        }
    }
    if Benvenuto.eFraseDiTony(frase) { return "rito" }
    let ordine = frase.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?;:"))
    if ["spegni il microfono", "spegni microfono", "microfono spento", "chiudi il microfono"].contains(ordine) { return "microfono" }
    if let d = ComandoDedicato.riconosci(frase) { return "dedicato \(d)" }
    if !s.occhi, !s.lidar, davantiHaSua(detta, s) { return nil }
    if let c = ComandoPalco.riconosci(detta) { return "palco \(c)" }
    if !s.lidar, let o = ComandoOcchi.riconosci(frase) { return "occhi \(o)" }
    if !s.lidar, s.davanti != "Studio", let o = ComandoOcchi.raggiXInFondo(frase) { return "occhi \(o)" }
    if s.davanti == "Workshop" {
        let p = Regia.paroleComando(frase)
        if ["apri", "aprimi"].contains(p.first ?? ""), contiene(s.progetti, p.dropFirst().joined(separator: " ")) { return nil }
    }
    if s.browser, let b = browser(detta) { return b }
    let dentro: Reparto? = s.occhi ? .occhi : s.lidar ? .lidar : s.davanti.flatMap { repartoDi[$0] }
    guard !FineFrase.comandoComposto(frase), let c = ComandoVocale.riconosci(frase, dentro: dentro) else { return nil }
    switch c {
    case .apri(let r): return "apre \(r)"
    case .torna: return Jarvis.eSoloSilenzio(frase) ? nil : "chiude"
    case .pagina(let sez, let voce, let scheda): return "apre \(sez)" + (voce != nil ? " (voce)" : "") + (scheda.map { " \($0)" } ?? "")
    case .allenatore, .sentinella, .profiler, .dentroInterprete: return "dentro \(c)"
    default: return "generale \(c)"
    }
}

func browser(_ f: String) -> String? {
    browserMosse = ""
    BrowserVoce.sbloccato = true
    BrowserVoce.scrivi = { browserMosse = "browser scrive «\($0)»" }
    BrowserVoce.invia = { browserMosse = "browser invia" }
    BrowserVoce.naviga = { browserMosse = "browser \($0)"; return true }
    return BrowserVoce.comando(f) ? browserMosse : nil
}

func instrada(_ intera: String, _ s: Scena) -> String {
    let frase = intera
    if Jarvis.eSoloSilenzio(frase) { return "silenzio" }
    if s.occhi, Jarvis.chiedeScatto(frase) || Jarvis.chiedeVista(frase) || Jarvis.chiedeLettura(frase) { return "scatto" }
    let ff = Jarvis.togliRichiamo(frase).0
    if s.occhi || s.fotoFlusso {
        if let v = Jarvis.azioneFoto(ff) ?? Jarvis.azioneFotoSecca(ff) { return "foto \(v)" }
    }
    let (pulito, chiede) = Jarvis.togliRichiamo(frase)
    if chiede && pulito.isEmpty { return "aspetta" }
    return regia(pulito, s) ?? "cervello"
}

func regia(_ detta: String, _ s: Scena) -> String? {
    guard !detta.isEmpty else { return nil }
    if s.si, Regia.eAssenso(detta) { return "sì a quello che aspetta" }
    if s.si, Regia.eAnnulla(detta) { return "no a quello che aspetta" }
    let n = Insieme.norma(detta), nudo = FineFrase.paroleNude(detta).joined(separator: " ")
    if let i = Insieme.riconosci(n, nudo: nudo) {
        // «mostrami X»: con la sezione davanti che ha una frase sua, un nome secco è suo; se l'app non ce l'ha va avanti
        switch i {
        case .mostra(let cosa, let pron):
            let t = cosa
            let noto = t.isEmpty || pron != nil || ["questo", "questa", "quello", "quella"].contains(t)
                || Insieme.cerca(#"^(?:(?:i |gli |nuovi |ultimi )*messaggi(?: nuovi| arrivati| di oggi)?|chi mi ha scritto)$"#, t) != nil
                || Insieme.cerca(#"\\b(meteo|previsioni|previsione|cielo)\\b|(?:^|che )tempo\\b|\\b(agenda|impegni|impegno|appuntamenti|calendario|giornata)\\b|\\b(canzone|brano|pezzo|musica|cosa suona|che canzone)\\b"#.replacingOccurrences(of: "\\\\b", with: "\\b"), t) != nil
            if noto { return "dialogo mostra «\(cosa)»" }
        case .togli, .togliTutti: if !s.filoVuoto { return "dialogo \(i)" }
        case .salva, .manda, .fissa: if !s.filoVuoto { return "dialogo \(i)" }
        default: return "dialogo \(i)"
        }
    }
    if IniziativaP.ordine(detta) != nil { return "iniziative" }
    let frase = FineFrase.ultimaIntenzione(detta)
    if frase.isEmpty { return "lasciamo stare" }
    let parole = Regia.paroleComando(frase)
    guard !parole.isEmpty else { return nil }
    if FineFrase.comandoComposto(frase) { return "composto \(Regia.pezzi(frase))" }
    if !davantiCapisce(frase, s) {
        if let m = Regia.mandaA(parole) { return "apre \(m) (mandalo)" }
        if let v = Regia.versoScorri(parole) { return "scorre \(v)" }
        if let d = s.davanti, let v = Regia.vistaDetta(parole, sezione: d) { return "vista \(v)" }
    }
    let d = s.davanti ?? "JARVIS"
    for (a, schema) in inOrdine((s.davanti.map { azioni($0, s) } ?? []) + (s.musica ? tastiMusica : [])) {
        guard let m = combacia(s, d, a, parole, schema) else { continue }
        if a.nome == "apri", !m.valore.isEmpty, Regia.dicePocoDiSe(schema), Regia.destinazione(m.valore) != nil { continue }
        return "\(tastiMusica.contains { $0.nome == a.nome && $0.frasi == a.frasi } ? "musica" : d).\(a.nome)(\(m.valore))"
    }
    for i in Regia.intenzioni {
        for schema in i.frasi + (s.davanti == i.sezione ? i.frasiDentro : []) {
            if let v = Regia.combacia(parole, schema), i.sezione != "Spesa" || VistaSpesa.daSpesa(v) { return "\(i.sezione).\(i.azione)(\(v)) da fuori" }
        }
    }
    if Regia.musicaGenerica.contains(parole.joined(separator: " ")) { return "musica play" }
    for schema in Regia.frasiMetti { if let m = Regia.combaciaDove(parole, schema, altro: Regia.nonMusica) { return "musica cerca «\(m.valore)»" } }
    return apreRegia(parole).map { "apre \($0) (regia)" }
}
/// Una sezione per nome, come la apre la regia (Regia.riconosci, subitoUno).
func apreRegia(_ p: [String]) -> String? {
    for schema in ["apri *", "aprimi *", "riapri *", "vai alla *", "vai al *", "vai in *", "portami alla *", "portami al *", "porta davanti *", "riportami il *", "riportami la *", "riportami *"] {
        if let v = Regia.combacia(p, schema, altro: []), let x = Regia.destinazione(v), !x.dopoLaVoce { return x.nome }
    }
    return nil
}

func chi(_ f: String, _ s: Scena) -> String { s.orecchio ? orecchio(f, s) : locale(f, s) ?? instrada(f, s) }
/// OrecchioComandi.valuta: nel Trainer, nello Scanner, nel Profiler, nella Sentinella e nell'Interprete.
func orecchio(_ f: String, _ s: Scena) -> String {
    guard !Pronunce.modalitaDelCervello(f), let c = ComandoVocale.riconosci(f, serveJarvis: true, dentro: s.davanti.flatMap { repartoDi[$0] }) else { return "niente" }
    return (c.navigaSezioni || c.apreUnAltra ? "schermata " : "sezione ") + "\(c)"
}

// ── la risposta anticipata del cervello (Jarvis.comandoLocale, Regia.forseLocale): parte mentre lui finisce di parlare. Se la frase la fa l'app
// è pagata e buttata; se la frase è del cervello e non parte, JARVIS risponde più tardi.
func dialogoSuo(_ f: String, _ s: Scena) -> Bool {          // Insieme.sua
    if FineFrase.comandoComposto(f), Regia.pezzi(f).count >= 2 { return false }
    guard let i = Insieme.riconosci(Insieme.norma(f), nudo: FineFrase.paroleNude(f).joined(separator: " ")) else { return false }
    switch i {
    case .sessione: return false
    case .mostra: return regia(f, s)?.hasPrefix("dialogo mostra") == true
    case .togli, .togliTutti, .salva, .manda: return !s.filoVuoto
    default: return true
    }
}
func pezzoSuo(_ f: String, davanti d: String?, _ s: Scena) -> Bool {          // Regia.riconosci
    let p = Regia.paroleComando(f)
    guard !p.isEmpty else { return false }
    if ComandoVocale.navigazione(p) != nil { return true }
    if ["chiudila", "chiudilo"].contains(p[0]), p.count == 1 { return d != nil }
    if ["chiudi", "chiudimi"].contains(p[0]), p.count >= 2, p.count <= 4 {
        let resto = p.dropFirst().filter { !["il", "lo", "la", "l", "i", "gli", "le", "sezione", "anche"].contains($0) }
        if resto == ["questa"] || resto == ["questo"] { return d != nil }
        if resto.count == 1, let n = ComandoVocale.nomeSezione(resto[0]) ?? Regia.destinazione(resto[0])?.nome, n == d { return true }
    }
    if apreRegia(p) != nil { return true }
    if Regia.mandaA(p) != nil || Regia.versoScorri(p) != nil { return true }
    if let d, Regia.vistaDetta(p, sezione: d) != nil { return true }
    if dialogoSuo(f, s) { return true }
    for i in Regia.intenzioni where (i.frasi + (d == i.sezione ? i.frasiDentro : [])).contains(where: { q in Regia.combacia(p, q).map { i.sezione != "Spesa" || VistaSpesa.daSpesa($0) } ?? false }) { return true }
    if Regia.musicaGenerica.contains(p.joined(separator: " ")) || Regia.frasiMetti.contains(where: { Regia.combacia(p, $0, altro: Regia.nonMusica) != nil }) { return true }
    return s.musica && eTastoMusica(f)
}
func anticipoParte(_ f: String, _ s: Scena) -> Bool {
    if s.orecchio || s.occhi || s.lidar || s.browser || Jarvis.eSoloSilenzio(f) || f.count < 6 { return false }       // messaggioAnticipabile
    let (detta, chiede) = Jarvis.togliRichiamo(f)
    if chiede || detta.split(separator: " ").count < 2 || Pronunce.modalitaDelCervello(f) { return !chiede && Pronunce.modalitaDelCervello(f) }
    if s.si, Regia.eAssenso(f) || Regia.eAnnulla(f) { return false }
    if Benvenuto.eFraseDiTony(f) || ComandoDedicato.riconosci(f) != nil || ComandoOcchi.riconosci(f) != nil { return false }
    let u = FineFrase.ultimaIntenzione(f)
    if u.isEmpty || dialogoSuo(f, s) || IniziativaP.ordine(f) != nil || ["spegni il microfono", "spegni microfono", "microfono spento", "chiudi il microfono"].contains(f.lowercased()) { return false }
    let pezzi = FineFrase.comandoComposto(u) ? Regia.pezzi(u) : [u]
    if pezzi.count >= 2 { if pezzi.allSatisfy({ pezzoSuo($0, davanti: s.davanti, s) }) { return false } }
    else if pezzoSuo(u, davanti: s.davanti, s) || davantiCapisce(u, s) || Regia.mandaA(Regia.paroleComando(u)) != nil { return false }
    if ComandoTab.riconosci(detta) != nil || ComandoPalco.riconosci(detta) != nil || ComandoChiamata.capisci(u) != nil { return false }
    return FineFrase.comandoComposto(u) || ComandoVocale.riconosci(u, dentro: s.davanti.flatMap { repartoDi[$0] }) == nil
}

@main struct M {
    static func main() {
        // la scena: la sezione davanti («-» niente), «occhi», «lidar», «browser»; con «+»: «musica» un brano in coda, «foto» il visore o FOTO degli
        // Occhi, «filo» una tab con qualcosa, «si» qualcosa aspetta il sì, «repo» un repository aperto in GitHub
        while let r = readLine() {
            let p = r.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard p.count >= 2, !p[0].isEmpty else { continue }
            var s = Scena()
            for x in p[1].split(separator: "+").map({ String($0) }) {
                switch x {
                case "-": break
                case "musica": s.musica = true
                case "occhi": s.occhi = true; s.davanti = "Occhi"
                case "foto": s.fotoFlusso = true
                case "lidar": s.lidar = true; s.davanti = "LiDAR"
                case "filo": s.filoVuoto = false
                case "si": s.si = true
                case "repo": s.repo = true
                case "orecchio": s.orecchio = true
                case "browser": s.browser = true; s.davanti = "Browser"
                default: s.davanti = x
                }
            }
            print("\(p[0])\t\(p[1])\t\(chi(p[0], s))\t\(anticipoParte(p[0], s) ? "anticipo" : "-")")
        }
    }
}
