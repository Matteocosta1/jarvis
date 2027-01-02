import Foundation
import SwiftUI
import Combine

// MARK: - OBIETTIVI (15.0 (35), 21 dic 2026) — la sezione, identica al mockup MARK XV (CONTENUTI.Obiettivi, foglioObi, rigaObi…)
// Il signore (20-21 dic): «nn lo voglio in workshop nn ha senso» · «mi piace come sezione, producila». Una sezione sua, con l'icona
// in alto tra Workshop e Social. Le ricerche che JARVIS porta avanti da solo nel tempo: cosa cercare, la regola, l'orario; il giro
// lo fa la funzione jarvis-app (azioni obi_*) e avvisa SOLO quando c'è una buona nuova. Come tutte le sezioni: anello, «Chiudi»,
// i 3 ologrammi RADAR · FILTRO · GIRI (OlogrammiObiettivi.swift); poi ATTIVI · NUOVE · AL MESE, il riquadro di JARVIS, CREA (la
// frase capita dal modello veloce, circa 0,001 $, e il costo detto prima di partire: «Avvia» salva e fa il primo giro, circa 0,05 $),
// l'elenco ATTIVI / SPENTI con la leva. Toccato un obiettivo, la sua pagina sale dal basso (come l'app aperta del Workshop).

/// Gli obiettivi: parla con la funzione jarvis-app (le azioni obi_*) e tiene l'elenco (uno solo per sezione, pagina e tab).
@MainActor
final class RegistroObiettivi: ObservableObject {
    static let condiviso = RegistroObiettivi()

    @Published private(set) var obiettivi: [Obiettivo] = []
    @Published private(set) var caricato = false
    @Published private(set) var errore: String?
    /// La notifica toccata («Lotti Mac: 12 MacBook Air M2, 287 € l'uno, Sir.»): l'obiettivo da aprire appena la sezione lo vede.
    @Published var daAprire: Int?

    private func chiama(_ corpo: [String: Any], attesa: TimeInterval = 20) async -> [String: Any]? {
        await OfficinaApp.condivisa.chiamaApp(corpo, attesa: attesa)
    }

    /// L'elenco da capo (gratis: solo il database).
    func aggiorna() async {
        guard let o = await chiama(["azione": "obi_elenco"]) else {
            if !caricato { errore = "Non raggiungo gli obiettivi, Sir."; caricato = true }
            return
        }
        if let e = o["errore"] as? String {
            if errore != e { errore = e }
            if !caricato { caricato = true }
            return
        }
        let nuovi = (o["obiettivi"] as? [[String: Any]] ?? []).map { Obiettivo($0) }.filter { $0.id > 0 }
        if nuovi != obiettivi { obiettivi = nuovi }
        if errore != nil { errore = nil }
        if !caricato { caricato = true }
    }

    /// CREA: la frase capita dal modello veloce (circa 0,001 $). La proposta (da mandare ad «Avvia») e la frase di JARVIS col costo;
    /// nil + motivo: la frase di JARVIS quando non si può («ogni 3 ore» non lo so ancora fare).
    func capisci(_ descrizione: String) async -> (proposta: [String: Any]?, detta: String, costo: Double, motivo: String?) {
        guard let o = await chiama(["azione": "obi_capisci", "descrizione": descrizione], attesa: 60) else {
            return (nil, "", 0, "Non raggiungo gli obiettivi, Sir: la frase resta qui, riprovi fra poco.")
        }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        guard let p = o["proposta"] as? [String: Any] else {
            return (nil, "", costo, o["frase"] as? String ?? (o["errore"] as? String).map { "Non ci sono riuscito, Sir: \($0)." })
        }
        return (p, o["detta"] as? String ?? "", costo, nil)
    }

    /// AVVIA: l'obiettivo salvato e il primo giro subito, in sottofondo (circa 0,05 $).
    func crea(_ proposta: [String: Any]) async -> Obiettivo? {
        guard let o = await chiama(["azione": "obi_crea", "proposta": proposta]), let d = o["obiettivo"] as? [String: Any] else { return nil }
        let nuovo = Obiettivo(d)
        guard nuovo.id > 0 else { return nil }
        obiettivi.removeAll { $0.id == nuovo.id }
        obiettivi.insert(nuovo, at: 0)
        return nuovo
    }

    /// CERCA: un giro adesso, in sottofondo (circa 0,05 $). Già in giro: niente doppio costo.
    func cerca(_ id: Int) async -> Bool {
        guard let o = await chiama(["azione": "obi_cerca", "id": id]), let d = o["obiettivo"] as? [String: Any] else { return false }
        metti(Obiettivo(d))
        return true
    }

    /// La leva (e PAUSA / RIPRENDI): subito sullo schermo; se la funzione non risponde torna com'era. Gratis.
    func accendi(_ o: Obiettivo, _ accesa: Bool) async -> Bool {
        if let i = obiettivi.firstIndex(where: { $0.id == o.id }) { obiettivi[i].accesa = accesa }
        guard let r = await chiama(["azione": "obi_accendi", "id": o.id, "accesa": accesa]), let d = r["obiettivo"] as? [String: Any] else {
            if let i = obiettivi.firstIndex(where: { $0.id == o.id }) { obiettivi[i].accesa = o.accesa }
            return false
        }
        metti(Obiettivo(d))
        return true
    }

    /// ELIMINA › CONFERMA. Nil: eliminato (anche se un altro dispositivo l'aveva già tolto); "" se la funzione non risponde; se no il motivo.
    func elimina(_ o: Obiettivo) async -> String? {
        guard let r = await chiama(["azione": "obi_elimina", "id": o.id]) else { return "" }
        let errore = r["errore"] as? String
        guard r["ok"] as? Bool == true || errore == "obiettivo non trovato" else { return errore ?? "" }
        obiettivi.removeAll { $0.id == o.id }
        if daAprire == o.id { daAprire = nil }
        return nil
    }

    /// SCARTA / RIPRENDI una voce (via). Gratis.
    func scarta(_ o: Obiettivo, _ v: VoceObiettivo, via: Bool) async -> Bool {
        guard let r = await chiama(["azione": "obi_voce", "id": o.id, "indice": v.indice, "n": v.n, "via": via]), let d = r["obiettivo"] as? [String: Any] else { return false }
        metti(Obiettivo(d))
        return true
    }

    /// Le voci aperte nella pagina: uscendo non sono più «nuove» (come `fuoriObi` del mockup). Gratis.
    func viste(_ o: Obiettivo, _ chiavi: Set<String>) async {
        for v in o.voci where chiavi.contains(v.chiave) {
            if let r = await chiama(["azione": "obi_voce", "id": o.id, "indice": v.indice, "n": v.n, "vista": true]), let d = r["obiettivo"] as? [String: Any] {
                metti(Obiettivo(d))
            }
        }
    }

    /// MODIFICA (dal foglio o a voce): il modello veloce cambia solo quello che dice (circa 0,001 $); l'orario lo legge la funzione.
    func modifica(_ o: Obiettivo, testo: String) async -> (fatto: [String], costo: Double, motivo: String?)? {
        guard let r = await chiama(["azione": "obi_modifica", "id": o.id, "testo": testo], attesa: 60) else { return nil }
        let costo = (r["costo"] as? NSNumber)?.doubleValue ?? 0
        guard let d = r["obiettivo"] as? [String: Any] else {
            return ([], costo, r["frase"] as? String ?? (r["errore"] as? String).map { "Non ci sono riuscito, Sir: \($0)." })
        }
        metti(Obiettivo(d))
        return ((r["fatto"] as? [Any] ?? []).map { "\($0)" }, costo, nil)
    }

    private func metti(_ o: Obiettivo) {
        guard o.id > 0 else { return }
        if let i = obiettivi.firstIndex(where: { $0.id == o.id }) {
            if obiettivi[i] != o { obiettivi[i] = o }
        } else {
            obiettivi.insert(o, at: 0)
        }
    }
}

// MARK: - La sezione

struct VistaObiettivi: View {
    let chiedi: (String) -> Void
    private let tinta = Color.ciano
    fileprivate static let bordo = Color.ciano.opacity(0.22)

    @ObservedObject private var registro = RegistroObiettivi.condiviso
    @StateObject private var dettatura = Wiretap()
    @State private var prove = ProveObiettivi()
    @State private var desc = ""
    @State private var baseDettatura = ""
    @State private var esito = ""                  // quello che dice JARVIS nel riquadro
    @State private var esitoCosto = ""
    @State private var proposta: [String: Any]?    // CREA capito: Annulla o Avvia
    @State private var lavoro = false
    @State private var scelto: Int?                // l'obiettivo scelto nel RADAR
    @State private var aperto: Int?                // la pagina dell'obiettivo, sopra la sezione
    @State private var orologio = Date()
    @FocusState private var scrive: Bool
    @Environment(\.sezioneDietro) private var dietro

    private var lista: [Obiettivo] { registro.obiettivi }
    private var inGiro: Bool { lista.contains { $0.gira } }

    var body: some View { let _ = RegistaTocco.conta("VistaObiettivi");
        conLavori
            .seCambia(registro.daAprire, initial: true) { _, _ in apriDaNotifica() }
            .seCambia(registro.obiettivi) { _, nuovi in
                apriDaNotifica()
                if let id = aperto, !nuovi.contains(where: { $0.id == id }) { aperto = nil }     // eliminato da un altro dispositivo
            }
            .regia("Obiettivi", stato: testoSchermo, azioni: azioniRegia)
            .schedaTab("Obiettivi", perLaTab) { await toccoTab($0) }
            // la pagina dell'obiettivo sale dal basso sopra la sezione (come `#obF` del mockup: 0,35 s, la curva dei fogli)
            .overlay {
                if let id = aperto {
                    PaginaObiettivo(id: id) { detto in
                        aperto = nil
                        if let detto { dice(detto) } else { dice(TestiObiettivi.fraseTutti(registro.obiettivi)) }
                        Task { await registro.aggiorna() }
                    }
                    .id(id)
                    .transition(.move(edge: .bottom))
                }
            }
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.35), value: aperto)
    }

    private var pagina: some View {
        CorniceScheda(titolo: "Obiettivi", sottotitolo: TestiObiettivi.sotto(lista), icona: "obiettivi", tinta: tinta, pronto: registro.caricato) {
            ProveOloVista(sezione: .obiettivi, altezza: 260, crea: { prove.crea($0) }) { k, gc, W, H, t, M in
                prove.disegna(k, &gc, W, H, t, M, datiOlo, piccolo: false)
            }
            .corniceOlo(tinta)
            hud
            if !esito.isEmpty { riquadroJarvis }
            crea
            if let e = registro.errore { AvvisoJarvis(testo: e, errore: true) }
            elenco
        }
    }

    /// La pagina coi lavori di sottofondo: l'elenco che si rilegge (solo il database: gratis).
    private var conLavori: some View {
        pagina
        .task { await rileggi() }
        // un giro in corso: l'elenco ogni 3 secondi (i passi, poi quello che ha trovato); dietro ogni 6; senza giri fermo
        .task(id: inGiro ? (dietro ? 2 : 1) : 0) {
            guard inGiro else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(dietro ? 6 : 3))
                guard !Task.isCancelled else { return }
                orologio = Date()
                await registro.aggiorna()
                if !registro.obiettivi.contains(where: { $0.gira }) { return }
            }
        }
        // davanti agli occhi l'ora della riga resta vera («oggi» → «domani») e, passata l'ora di uno acceso, l'elenco da capo
        .task(id: dietro) {
            guard !dietro else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                if registro.errore != nil { await rileggi(); continue }          // 25 dic (debug): la rete è tornata, l'elenco anche
                guard !registro.obiettivi.isEmpty else { continue }
                orologio = Date()
                if registro.obiettivi.contains(where: { $0.accesa && ($0.prossima ?? .distantFuture) < Date() }) { await registro.aggiorna() }
            }
        }
        .onDisappear { dettatura.ferma(); prove.congeda() }
        .chiudiFoglioDietro { dettatura.ferma() }                     // 1 gen 2027: come i Messaggi
        .seCambia(dettatura.testo) { _, nuovo in
            guard dettatura.attivo else { return }
            desc = (baseDettatura + " " + nuovo).trimmingCharacters(in: .whitespaces)
        }
    }

    /// L'elenco e, la prima volta che arriva, la frase di JARVIS (come DOPO.Obiettivi del mockup). 25 dic (debug): se non si raggiunge parla
    /// solo il riquadro dell'errore; prima JARVIS diceva «Nessun obiettivo acceso, Sir.» senza averli visti.
    private func rileggi() async {
        await registro.aggiorna()
        if esito.isEmpty, registro.errore == nil { dice(TestiObiettivi.fraseTutti(registro.obiettivi)) }
    }

    // MARK: ATTIVI · NUOVE · AL MESE

    private var hud: some View {
        let accesi = lista.filter { $0.accesa }
        let nuove = lista.reduce(0) { $0 + $1.nuoveBuone.count }
        let mese = accesi.reduce(0.0) { $0 + $1.alMese }
        return HStack(spacing: 10) {
            TesseraObiettivi(titolo: "ATTIVI", valore: "\(accesi.count)")
            TesseraObiettivi(titolo: "NUOVE", valore: "\(nuove)")
            TesseraObiettivi(titolo: "AL MESE", valore: dollariObi((mese * 100).rounded() / 100))
        }
    }

    private func dice(_ t: String, costo: String = "") {
        proposta = nil
        esito = t
        esitoCosto = costo
    }

    // MARK: il riquadro di JARVIS (con Annulla / Avvia dopo CREA)

    private var riquadroJarvis: some View {
        Pannello(titolo: "JARVIS", tinta: tinta) {
            (Text(esito).font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro)
             + Text(esitoCosto.isEmpty ? "" : " · \(esitoCosto)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue))
                .fixedSize(horizontal: false, vertical: true)
            if proposta != nil {
                HStack(spacing: 8) {
                    TastoComando(testo: "Annulla", attivo: !lavoro) { Suoni.tocco(); dice("Come non detto, Sir.") }
                    TastoComando(testo: "Avvia", attivo: !lavoro) { Suoni.tocco(); Task { await avvia() } }
                }
            }
        }
        .id("riquadroObiettivi")
    }

    // MARK: CREA

    private var crea: some View {
        Pannello(titolo: "CREA", tinta: tinta) {
            TextField("Es. ogni mattina cerca lotti Mac sotto 300 €", text: $desc, axis: .vertical)
                .lineLimit(2...6)
                .focused($scrive)
                .campoRegia("descrizione", testo: $desc)
                .textFieldStyle(.plain).font(.system(size: 16)).foregroundStyle(.white)
                .padding(10)
                .frame(minHeight: 66, alignment: .topLeading)
                .background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Cosa cerco")
            HStack(spacing: 8) {
                TastoComando(testo: "Crea", attivo: !lavoro) { Suoni.tocco(); Task { await capisci(desc) } }
                TastoComando(testo: "Detta") { detta() }
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(tinta, lineWidth: dettatura.attivo ? 1 : 0))
                    .shadow(color: dettatura.attivo ? tinta.opacity(0.45) : .clear, radius: 8)
                    .accessibilityValue(dettatura.attivo ? "in ascolto" : "")
            }
        }
        // 1 gen: con la tastiera aperta CREA sale in cima coi suoi tasti (CampoInAlto), come nel Workshop: Crea ci restava sotto
        .onChange(of: scrive) { _, su in if su { CampoInAlto.porta("creaObiettivi") } }
        .id("creaObiettivi")
    }

    private func detta() {
        Suoni.tocco()
        if dettatura.attivo { dettatura.ferma(); Suoni.pronto(); return }
        baseDettatura = desc
        Suoni.ascolto()
        Task {
            await dettatura.avvia()
            if !dettatura.attivo, let p = dettatura.problema { dice(p) }
        }
    }

    /// CREA: la regola capita e il costo prima di partire (proponiObi del mockup); «Avvia» salva e fa il primo giro.
    private func capisci(_ testo: String) async {
        guard !lavoro else { return }                  // un secondo Crea mentre capisce il primo non spende due volte
        dettatura.ferma()                              // 1 gen 2027: anche se DETTA si stava ancora accendendo
        let d = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !d.isEmpty else { scrive = true; return }
        scrive = false
        lavoro = true
        defer { lavoro = false }
        let r = await registro.capisci(d)
        guard let p = r.proposta else {
            dice(r.motivo ?? "Non raggiungo gli obiettivi, Sir: la frase resta qui, riprovi fra poco.", costo: r.costo > 0 ? dollariObi(r.costo) : "")
            return
        }
        dice(r.detta, costo: r.costo > 0 ? dollariObi(r.costo) : "")
        proposta = p
        CampoInAlto.porta("riquadroObiettivi")
    }

    private func avvia() async {
        guard let p = proposta, !lavoro else { return }
        lavoro = true
        defer { lavoro = false }
        guard let o = await registro.crea(p) else {
            esito = "Non raggiungo gli obiettivi, Sir: non è partito. Riprovi fra poco."
            return
        }
        proposta = nil
        desc = ""
        scelto = o.id
        orologio = Date()
        dice("Parto, Sir: il primo giro lo faccio adesso.")
    }

    // MARK: l'elenco, ATTIVI e SPENTI

    private var elenco: some View {
        let accesi = lista.filter { $0.accesa }, spenti = lista.filter { !$0.accesa }
        return VStack(alignment: .leading, spacing: 10) {
            if !accesi.isEmpty {
                TestaGruppoObiettivi(nome: "ATTIVI", n: accesi.count)
                ForEach(accesi) { o in riga(o) }
            }
            if !spenti.isEmpty {
                TestaGruppoObiettivi(nome: "SPENTI", n: spenti.count)
                ForEach(spenti) { o in riga(o) }
            }
            if lista.isEmpty && registro.caricato && registro.errore == nil {
                Text("Nessun obiettivo, Sir.").font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro.opacity(0.7))
            }
        }
    }

    /// Come `rigaObi` del mockup: l'orario e la prossima volta (o «cerca», «spento»), le buone nuove e la leva a destra.
    private func riga(_ o: Obiettivo) -> some View {
        let n = o.nuoveBuone.count
        let sotto = o.orario + (n > 0 ? "" : o.gira ? " · cerca" : o.accesa ? " · \(o.prossimaDetta)" : " · spento")
        return HStack(spacing: 12) {
            IconaObiettivi().frame(width: 20, height: 20).foregroundStyle(tinta).shadow(color: tinta.opacity(0.6), radius: 3)
                .frame(width: 42, height: 42)
                .background(RadialGradient(colors: [tinta.opacity(0.16), tinta.opacity(0.02)], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 30))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(tinta.opacity(0.38), lineWidth: 1))
            VStack(alignment: .leading, spacing: 3) {
                Text(o.nome).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                Text(sotto.uppercased()).font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.8)
                    .foregroundStyle(Color.tenue).lineLimit(1).truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if n > 0 { BadgeNuova(testo: "\(n) \(n == 1 ? "NUOVA" : "NUOVE")") }
            LevaApp(accesa: o.accesa, tinta: tinta) { Task { await leva(o) } }
        }
        .padding(.vertical, 11).padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [tinta.opacity(0.06), tinta.opacity(0.015)], startPoint: .leading, endPoint: .trailing))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Self.bordo, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture { Suoni.tocco(); apriObiettivo(o.id) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(o.nome), \(sotto)")
    }

    /// La leva: accesa o spenta subito sullo schermo; se la funzione non risponde torna com'era e JARVIS lo dice.
    private func leva(_ o: Obiettivo) async {
        Suoni.tocco()
        if !(await registro.accendi(o, !o.accesa)) { dice("Non raggiungo gli obiettivi, Sir: \(o.nome) resta \(o.accesa ? "acceso" : "spento").") }
    }

    private func apriObiettivo(_ id: Int) {
        dettatura.ferma()
        scelto = id
        aperto = id
    }

    /// L'obiettivo della notifica toccata: appena è nell'elenco.
    private func apriDaNotifica() {
        guard let id = registro.daAprire, lista.contains(where: { $0.id == id }) else { return }
        registro.daAprire = nil
        apriObiettivo(id)
    }

    // MARK: gli ologrammi

    private var datiOlo: DatiObiOlo {
        DatiObiOlo(obiettivi: lista, scelto: scelto, ora: orologio, scegli: { id in scelto = id }, apri: { id in apriObiettivo(id) })
    }

    // MARK: la scheda nella 3V (come «TAB» del mockup): le buone nuove, toccate aprono il loro obiettivo

    private var perLaTab: MiniSezioni.Dati {
        var d = MiniSezioni.Dati()
        d.grande = TestiObiettivi.sotto(lista)
        d.piccole = []
        d.voci = lista.flatMap { o in
            o.nuoveBuone.map { v in MiniSezioni.Voce(id: "\(o.id):\(v.indice)", testo: "\(o.nome) · \(v.n)", coda: v.v.map { o.num($0) }) }
        }
        d.nota = !d.voci.isEmpty ? nil : lista.isEmpty ? registro.errore ?? "Niente di nuovo, Sir." : "Niente di nuovo, Sir."
        return d
    }

    private func toccoTab(_ id: String) async -> String? {
        guard let oid = Int(id.split(separator: ":").first.map(String.init) ?? ""), lista.contains(where: { $0.id == oid }) else { return nil }
        if Regia.condivisa.davantiNome != "Obiettivi" { Regia.condivisa.porta("Obiettivi") }     // dietro o nella tab: prima davanti
        apriObiettivo(oid)
        return nil
    }

    // MARK: la regia (JARVIS vede la pagina e la usa a voce)

    private var testoSchermo: String {
        let righe = lista.prefix(15).map { o in
            "\(o.nome) (cerca \(o.cerca); \(o.regolaBreve.isEmpty ? "nessuna regola" : o.regolaBreve); \(o.accesa ? o.orario : "spento"); \(o.buone.count) buone, \(o.nuoveBuone.count) nuove)"
        }
        return Schermo.unisci("Obiettivi", [righe.isEmpty ? "nessun obiettivo" : "obiettivi: " + righe.joined(separator: "; "),
                                           Schermo.campo("frase nel campo CREA (non ancora creato)", desc),
                                           esito.isEmpty ? nil : "JARVIS a schermo: \(esito)"])
    }

    private var azioniRegia: [AzioneRegia] {
        [
            // «Jarvis, novità sui lotti Mac?»: la risposta dall'elenco, gratis (come OBI_VOCE del mockup)
            AzioneRegia("novita", "le buone nuove di un obiettivo", valore: "nome",
                        frasi: ["novità *", "ci sono novità *", "qualche novità *"]) { v in      // «novità sui lotti Mac?»
                await attendiElenco()
                guard let o = detto(v["nome"] ?? "") else { return .no("nessun obiettivo con quel nome") }
                let f = o.fraseJarvis
                dice(f)
                return .fatto("\(o.nome): \(f)", battuta: { f })
            }
            .solo { detto($0) != nil },
            AzioneRegia("apri", "apre la pagina di un obiettivo", valore: "nome", frasi: ["apri *", "aprimi *"]) { v in
                await attendiElenco()
                guard let o = detto(v["nome"] ?? "") else { return .no("nessun obiettivo con quel nome") }
                if Regia.condivisa.davantiNome != "Obiettivi" { Regia.condivisa.porta("Obiettivi") }
                apriObiettivo(o.id)
                return .fatto("\(o.nome) aperto", battuta: { o.fraseJarvis })
            }
            .solo { detto($0) != nil },
            // CREA a voce: capisce la frase (circa 0,001 $) e dice il costo; parte solo con «Avvia»
            AzioneRegia("crea", "capisce un obiettivo nuovo dalla frase e dice quanto costa (parte solo con Avvia)", valore: "cosa",
                        frasi: ["crea un obiettivo *", "nuovo obiettivo *"]) { v in
                let d = (v["cosa"] ?? "").trimmingCharacters(in: .whitespaces)
                guard !d.isEmpty else { return .no("manca cosa cercare") }
                desc = d
                await capisci(d)
                return .fatto(esito, battuta: { esito })
            },
            // CERCA: un giro adesso costa (circa 0,05 $): prima il sì
            AzioneRegia("cerca", "fa un giro adesso per un obiettivo (circa 0,05 $)", valore: "nome", conferma: true) { v in
                await attendiElenco()
                guard let o = detto(v["nome"] ?? "") else { return .no("nessun obiettivo con quel nome") }
                guard await registro.cerca(o.id) else { return .no("la funzione non risponde") }
                orologio = Date()
                return .fatto("giro partito per \(o.nome)", battuta: { "Faccio un giro adesso, Sir." })
            },
        ]
    }

    /// L'obiettivo detto a voce (VoceObiettivi: «lotti mac», «i lotti»).
    private func detto(_ frase: String) -> Obiettivo? { VoceObiettivi.detto(frase, fra: lista) }

    /// Gli obiettivi appena aperti dal cervello possono non essere ancora arrivati: li si aspetta (al massimo 3 secondi).
    private func attendiElenco() async {
        var giri = 0
        while !registro.caricato, giri < 30 {
            try? await Task.sleep(for: .milliseconds(100))
            giri += 1
        }
    }
}

// MARK: - La pagina di un obiettivo (foglioObi del mockup)

struct PaginaObiettivo: View {
    let id: Int
    /// Torna alla sezione: con la frase che JARVIS dice nel riquadro (nil: le buone nuove di tutti).
    let chiudi: (String?) -> Void
    private let tinta = Color.ciano

    /// «Jarvis, torna» con la pagina aperta torna alla sezione (come «‹ Obiettivi»), come l'app aperta del Workshop.
    static var torna: (() -> Void)?
    private static var tornaDi: UUID?
    @State private var mio = UUID()

    @ObservedObject private var registro = RegistroObiettivi.condiviso
    @StateObject private var dettatura = Wiretap()
    @State private var foglio: String?               // voce, cerca, giri, modifica, dettaglio
    @State private var lavora = false
    @State private var testoFoglio = ""
    @State private var costoFoglio = ""
    @State private var richiesta = ""
    @State private var sente = false
    @State private var detto = ""
    @State private var voceAperta: String?           // la voce nel foglio (la sua chiave: il posto cambia se arriva un giro)
    @State private var viste: Set<String> = []       // le voci aperte: uscendo non sono più nuove
    @State private var eliminaSicuro = false
    @State private var giroElimina = 0
    @State private var orologio = Date()
    @FocusState private var scrive: Bool
    @Environment(\.accessibilityReduceMotion) private var riduci
    @Environment(\.sezioneDietro) private var dietro

    private var o: Obiettivo? { registro.obiettivi.first { $0.id == id } }

    var body: some View { let _ = RegistaTocco.conta("PaginaObiettivo");
        ZStack(alignment: .bottom) {
            SfondoSezione(tinta: tinta)
            VStack(spacing: 0) {
                BarraSezione(testata: DatiTestata(titolo: (o?.nome ?? "").uppercased(), sottotitolo: sottotitolo, icona: "obiettivi", tinta: tinta),
                             tinta: tinta, testo: "Obiettivi", indietro: true, chiudi: { esci() })
                ScrollView {
                    if let o { corpo(o) }
                }
                .scrollDismissesKeyboard(.interactively)
                dock
            }
            if foglio != nil {
                Color.black.opacity(0.35).ignoresSafeArea()
                    .onTapGesture { if !lavora { chiudiFoglio() } }
                    .transition(.opacity)
                vistaFoglio
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3), value: foglio)
        // i passi del giro in corso (CERCO, LEGGO, CONFRONTO, SCELGO) vanno col tempo: ogni secondo, solo mentre gira
        .task(id: o?.gira == true) {
            guard o?.gira == true else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                orologio = Date()
            }
        }
        // VOCE: la frase finisce quando lui si ferma (1,4 s senza parole nuove), o al tocco sull'onda
        .task(id: sente ? detto : "") {
            guard sente, !detto.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(1400))
            guard !Task.isCancelled, sente else { return }
            Task { await mandaVoce() }                  // a parte: mandaVoce spegne l'ascolto, che cancellerebbe questo compito a metà
        }
        .seCambia(dettatura.testo) { _, nuovo in if sente { detto = nuovo } }
        .onAppear { registraTorna() }
        .seCambia(dietro) { _, _ in registraTorna() }
        .onDisappear {
            if PaginaObiettivo.tornaDi == mio { PaginaObiettivo.torna = nil; PaginaObiettivo.tornaDi = nil }
            dettatura.ferma()
        }
        .chiudiFoglioDietro { if sente, detto.isEmpty { chiudiFoglio() } }        // 1 gen 2027: VOCE senza una parola non resta in ascolto da dietro
    }

    private func registraTorna() {
        PaginaObiettivo.torna = dietro ? nil : { esci() }
        PaginaObiettivo.tornaDi = mio
    }

    private var sottotitolo: String {
        guard let o else { return "" }
        return o.gira ? "cerca" : o.accesa ? "prossimo \(o.prossimaDetta)" : "spento"
    }

    /// «‹ Obiettivi»: le voci aperte non sono più nuove, e si torna alla sezione. Mentre JARVIS lavora non si esce (come il mockup).
    private func esci(_ detto: String? = nil) {
        guard !lavora else { return }
        Suoni.tocco()
        dettatura.ferma()
        if let o, !viste.isEmpty {
            let chiavi = viste
            Task { await RegistroObiettivi.condiviso.viste(o, chiavi) }
        }
        chiudi(detto)
    }

    // MARK: il corpo

    private func corpo(_ o: Obiettivo) -> some View {
        let buone = o.buone, scartate = o.scartate, p = o.passo(orologio)
        return VStack(alignment: .leading, spacing: 12) {
            Pannello(titolo: "JARVIS", tinta: tinta) {
                Text(o.fraseJarvis).font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro).fixedSize(horizontal: false, vertical: true)
                if o.gira {
                    HStack(spacing: 6) {
                        ForEach(TestiObiettivi.passi.indices, id: \.self) { i in
                            PassoGiro(testo: TestiObiettivi.passi[i], fatto: i + 1 < p, adesso: i + 1 == p)
                        }
                    }
                }
            }
            HStack(spacing: 10) {
                TesseraObiettivi(titolo: "TROVATE", valore: "\(o.voci.count)")
                TesseraObiettivi(titolo: "BUONE", valore: "\(buone.count)")
                TesseraObiettivi(titolo: "SPESA", valore: dollariObi(o.costo))
            }
            Pannello(titolo: "REGOLA", tinta: tinta) {
                RegoleObiettivo(voci: [o.cerca, o.regolaBreve] + o.regole + [o.orario], tinta: tinta)
            }
            if o.soglia != nil, o.voci.contains(where: { $0.v != nil }) {
                Pannello(titolo: "MIRINO", tinta: tinta) {
                    MirinoObiettivo(obiettivo: o, tinta: tinta) { v in apriVoce(o, v) }
                }
            }
            if !buone.isEmpty {
                TestaGruppoObiettivi(nome: "BUONE", n: buone.count)
                ForEach(buone) { v in rigaVoce(o, v) }
            }
            if !scartate.isEmpty {
                TestaGruppoObiettivi(nome: "SCARTATE", n: scartate.count)
                ForEach(scartate) { v in rigaVoce(o, v) }
            }
            tastoElimina(o)
        }
        .padding(.top, 12).padding(.horizontal, 16).padding(.bottom, 24)
    }

    /// Come `rigaVoce` del mockup: le buone dicono quando scadono, le altre perché non vanno; a destra NUOVA e il numero.
    private func rigaVoce(_ o: Obiettivo, _ v: VoceObiettivo) -> some View {
        let si = o.buona(v)
        let sotto = si ? "scade \(v.riga("Scade") ?? "—")" : o.perche(v)
        return Button { Suoni.tocco(); apriVoce(o, v) } label: {
            HStack(spacing: 12) {
                IconaObiettivi().frame(width: 20, height: 20).foregroundStyle(tinta).shadow(color: tinta.opacity(0.6), radius: 3)
                    .frame(width: 42, height: 42)
                    .background(RadialGradient(colors: [tinta.opacity(0.16), tinta.opacity(0.02)], center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: 30))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(tinta.opacity(0.38), lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text(v.n).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Text(sotto.uppercased()).font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.8)
                        .foregroundStyle(Color.tenue).lineLimit(1).truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if v.nuovaDaVedere && si { BadgeNuova(testo: "NUOVA") }
                if let x = v.v, !o.unita.isEmpty {
                    Text(o.num(x)).font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro).lineLimit(1)
                }
            }
            .padding(.vertical, 11).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [tinta.opacity(0.06), tinta.opacity(0.015)], startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(VistaObiettivi.bordo, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
            .opacity(si ? 1 : 0.62)
        }
        .buttonStyle(StileStark())
        .accessibilityLabel("\(v.n), \(sotto)")
    }

    /// ELIMINA › CONFERMA (3 secondi), come il Workshop. Mentre cerca non si elimina.
    private func tastoElimina(_ o: Obiettivo) -> some View {
        let rosso = Color(red: 1, green: 107 / 255, blue: 107 / 255)                                            // #ff6b6b
        return Button { toccaElimina(o) } label: {
            Text(eliminaSicuro ? "CONFERMA" : "ELIMINA")
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1)
                .foregroundStyle(eliminaSicuro ? rosso : Color.ciano)
                .padding(.vertical, 6).padding(.horizontal, 10).frame(minHeight: 30)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(eliminaSicuro ? rosso.opacity(0.6) : Color.ciano.opacity(0.3), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(StileStark())
        .padding(.top, 10)
        .accessibilityLabel(eliminaSicuro ? "Conferma: elimina \(o.nome)" : "Elimina \(o.nome)")
    }

    private func toccaElimina(_ o: Obiettivo) {
        guard !o.gira, !lavora else { return }
        giroElimina += 1
        guard eliminaSicuro else {
            Suoni.tocco()
            eliminaSicuro = true
            let mioGiro = giroElimina
            Task { try? await Task.sleep(for: .seconds(3)); if giroElimina == mioGiro { eliminaSicuro = false } }
            return
        }
        eliminaSicuro = false
        lavora = true
        Task {
            let motivo = await registro.elimina(o)
            lavora = false
            if let motivo {
                Suoni.errore()
                testoFoglio = motivo.isEmpty ? "Non raggiungo gli obiettivi, Sir: «\(o.nome)» resta." : "Non l'ho eliminato, Sir: «\(o.nome)» resta (\(motivo))."
                foglio = "avviso"
            } else {
                Suoni.pronto()
                dettatura.ferma()
                chiudi("«\(o.nome)» eliminato, Sir.")
            }
        }
    }

    // MARK: il dock

    private var dock: some View {
        let acceso = o?.accesa ?? true
        return HStack(spacing: 6) {
            tastoDock("voce", "VOCE", IconaDock.mic())
            tastoDock("cerca", "CERCA", IconeObiettivi.lente())
            tastoDock("modifica", "MODIFICA", IconaDock.matita())
            tastoDock("giri", "GIRI", IconaDock.ore())
            tastoDock("pausa", acceso ? "PAUSA" : "RIPRENDI", acceso ? IconeObiettivi.pausa() : IconeObiettivi.via())
        }
        .padding(.top, 10).padding(.horizontal, 12).padding(.bottom, 10)
    }

    private func tastoDock(_ k: String, _ testo: String, _ forma: Path) -> some View {
        Button { toccaDock(k) } label: {
            VStack(spacing: 4) {
                Canvas { gc, size in RegistaTocco.tela("SezioneObiettivi:741");
                    let s = min(size.width, size.height) / 24
                    gc.scaleBy(x: s, y: s)
                    gc.stroke(forma, with: .color(tinta), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                }
                .frame(width: 20, height: 20)
                Text(testo).font(.system(size: 8.5, weight: .semibold, design: .monospaced)).tracking(1).foregroundStyle(tinta).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(tinta.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(VistaObiettivi.bordo, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel(testo.capitalized)
        .disabled(o == nil)
    }

    private func toccaDock(_ k: String) {
        Suoni.tocco()
        guard !lavora, let o else { return }
        testoFoglio = ""; costoFoglio = ""
        switch k {
        case "pausa":
            Task {
                if !(await registro.accendi(o, !o.accesa)) {
                    testoFoglio = "Non raggiungo gli obiettivi, Sir: resta \(o.accesa ? "acceso" : "spento")."
                    foglio = "avviso"
                }
            }
        case "cerca":
            guard !o.gira else { return }
            foglio = k
        case "giri":
            foglio = k
        case "modifica":
            richiesta = ""
            foglio = k
            scrive = true
        default:        // voce
            foglio = "voce"
            detto = ""
            sente = true
            Suoni.ascolto()
            Task {
                await dettatura.avvia()
                if sente && !dettatura.attivo {
                    sente = false
                    testoFoglio = dettatura.problema ?? "Il microfono non parte, Sir: riprovi."
                }
            }
        }
    }

    private func apriVoce(_ o: Obiettivo, _ v: VoceObiettivo) {
        guard !lavora else { return }
        viste.insert(v.chiave)
        voceAperta = v.chiave
        testoFoglio = ""; costoFoglio = ""
        foglio = "dettaglio"
    }

    private func chiudiFoglio() {
        if sente { sente = false; dettatura.ferma() }
        scrive = false
        foglio = nil
    }

    // MARK: il foglio dal basso

    private var vistaFoglio: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let o {
                switch foglio ?? "" {
                case "voce": foglioVoce
                case "cerca": foglioCerca(o)
                case "giri": foglioGiri(o)
                case "modifica": foglioModifica(o)
                case "dettaglio": foglioDettaglio(o)
                default: fraseJarvis(testoFoglio)
                }
            }
        }
        .padding(.top, 16).padding(.horizontal, 18).padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22)
                .fill(Color(red: 6 / 255, green: 14 / 255, blue: 18 / 255).opacity(0.98))
                .overlay(alignment: .top) { Rectangle().fill(tinta.opacity(0.35)).frame(height: 1).padding(.horizontal, 22) }
                .shadow(color: .black.opacity(0.5), radius: 20, y: -10)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func titoloFoglio(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2.4).foregroundStyle(tinta)
            .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
    }

    private func fraseJarvis(_ t: String, costo: String = "") -> some View {
        (Text("JARVIS: «\(t)»").font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro)
         + Text(costo.isEmpty ? "" : " · \(costo)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Una riga del foglio: l'etichetta a sinistra, il valore a destra (come `.ax-giu .r`).
    private func rigaFoglio(_ k: String, _ v: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(k).font(.system(size: 13, weight: .medium, design: .monospaced)).foregroundStyle(ColoriHUD.chiaro.opacity(0.85))
            Spacer(minLength: 8)
            Text(v).font(.system(size: 13, weight: .semibold)).foregroundStyle(ColoriHUD.chiaro).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(tinta.opacity(0.1)).frame(height: 1) }
    }

    // la voce trovata: le sue righe, perché è scartata, Scarta / Riprendi e Apri (nel Browser di JARVIS)
    @ViewBuilder private func foglioDettaglio(_ o: Obiettivo) -> some View {
        if let k = voceAperta, let v = o.voci.first(where: { $0.chiave == k }) {
            titoloFoglio(v.n)
            VStack(spacing: 0) {
                ForEach(v.r.indices, id: \.self) { i in rigaFoglio(v.r[i].first ?? "", v.r[i].count > 1 ? v.r[i][1] : "") }
                if !o.buona(v) { rigaFoglio("Scartata", o.perche(v)) }
            }
            if !testoFoglio.isEmpty { fraseJarvis(testoFoglio) }
            HStack(spacing: 8) {
                if v.no == nil {
                    TastoComando(testo: v.via ? "Riprendi" : "Scarta", attivo: !lavora) { Suoni.tocco(); Task { await scarta(o, v) } }
                }
                if let url = URL(string: v.url), !v.url.isEmpty {
                    TastoComando(testo: "Apri") { Suoni.tocco(); chiudiFoglio(); PaginaObiettivo.nelBrowser(url) }
                }
            }
        }
    }

    private func scarta(_ o: Obiettivo, _ v: VoceObiettivo) async {
        guard !lavora else { return }
        lavora = true
        let ok = await registro.scarta(o, v, via: !v.via)
        lavora = false
        if ok { chiudiFoglio() } else { testoFoglio = "Non raggiungo gli obiettivi, Sir: resta com'era." }
    }

    // CERCA: il costo prima, col sì
    @ViewBuilder private func foglioCerca(_ o: Obiettivo) -> some View {
        titoloFoglio("CERCA")
        fraseJarvis(testoFoglio.isEmpty ? "Faccio un giro adesso, Sir: circa \(dollariObi(TestiObiettivi.giro)). Procedo?" : testoFoglio)
        if testoFoglio.isEmpty {
            HStack(spacing: 8) {
                TastoComando(testo: "No", attivo: !lavora) { Suoni.tocco(); chiudiFoglio() }
                TastoComando(testo: "Sì", attivo: !lavora) { Suoni.tocco(); Task { await cerca(o) } }
            }
        }
    }

    private func cerca(_ o: Obiettivo) async {
        guard !lavora else { return }                 // un doppio tocco su Sì non fa due giri (due spese)
        lavora = true
        let ok = await registro.cerca(o.id)
        lavora = false
        if ok { orologio = Date(); chiudiFoglio() } else { testoFoglio = "Non raggiungo gli obiettivi, Sir: il giro non è partito." }
    }

    // GIRI: i giri fatti (al massimo sei) e la spesa al mese
    @ViewBuilder private func foglioGiri(_ o: Obiettivo) -> some View {
        titoloFoglio("GIRI")
        let G = o.giriDetti(orologio)
        VStack(spacing: 0) {
            if G.isEmpty {
                Text("Ancora nessuno, Sir.").font(.system(size: 14)).foregroundStyle(ColoriHUD.chiaro).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            }
            ForEach(G.indices, id: \.self) { i in
                rigaFoglio(G[i].q, G[i].b > 0 ? "\(G[i].b) \(G[i].b == 1 ? "buona" : "buone")" : "niente")
            }
            rigaFoglio("Al mese", dollariObi(o.alMese))
        }
    }

    // MODIFICA: cosa cambiare, Applica, «Fatto, Sir: …» col costo
    @ViewBuilder private func foglioModifica(_ o: Obiettivo) -> some View {
        titoloFoglio("MODIFICA")
        if lavora || !testoFoglio.isEmpty {
            fraseJarvis(lavora ? "Ci lavoro, Sir." : testoFoglio, costo: costoFoglio)
        } else {
            TextField(o.unita == "giorni" ? "Es. almeno 5 giorni, ogni lunedì alle 9" : "Es. sotto 350 €, ogni lunedì alle 9", text: $richiesta, axis: .vertical)
                .lineLimit(2...5)
                .focused($scrive)
                .textFieldStyle(.plain).font(.system(size: 16)).foregroundStyle(.white)
                .padding(10).frame(minHeight: 66, alignment: .topLeading)
                .background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel("Cosa cambio")
            HStack(spacing: 8) {
                TastoComando(testo: "Annulla") { Suoni.tocco(); chiudiFoglio() }
                TastoComando(testo: "Applica") { Suoni.tocco(); Task { await applica(o, richiesta) } }
            }
        }
    }

    private func applica(_ o: Obiettivo, _ testo: String) async {
        guard !lavora else { return }                 // un doppio tocco su Applica non manda due modifiche
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { scrive = true; return }
        scrive = false
        lavora = true
        let quale = foglio
        let r = await registro.modifica(o, testo: t)
        lavora = false
        guard foglio == quale else { return }
        guard let r else { testoFoglio = "Non raggiungo gli obiettivi, Sir: la modifica non è partita."; return }
        costoFoglio = r.costo > 0 ? dollariObi(r.costo) : ""
        if let m = r.motivo { testoFoglio = m; return }
        testoFoglio = r.fatto.isEmpty ? "Non ho capito cosa cambiare, Sir: me lo dica con altre parole." : "Fatto, Sir: \(r.fatto.joined(separator: ", "))."
        try? await Task.sleep(for: .milliseconds(2000))
        if foglio == quale, !lavora { chiudiFoglio() }
    }

    // VOCE: l'onda che ascolta, la frase, poi la risposta di JARVIS (una domanda: dall'elenco, gratis; un cambio: MODIFICA)
    private var etichettaVoce: String {
        if sente { return "LA ASCOLTO" }
        if lavora { return "CI PENSO" }
        return costoFoglio.isEmpty ? "JARVIS" : "JARVIS · " + costoFoglio
    }

    @ViewBuilder private var foglioVoce: some View {
        VStack(spacing: 10) {
            Button { if sente, !detto.isEmpty { Task { await mandaVoce() } } } label: {
                IconaDock.vista(IconaDock.mic(), tinta: tinta, lato: 24)
                    .frame(width: 62, height: 62)
                    .overlay(Circle().stroke(tinta, lineWidth: 1.5))
                    .contentShape(Circle())                                                // tutto il cerchio, non solo il microfono
                    .modifier(PulsaVoceObiettivo(acceso: sente && !riduci, tinta: tinta))
            }
            .buttonStyle(StileStark())
            .accessibilityLabel(sente ? "Manda la frase" : "Ascolto finito")
            Text(etichettaVoce)
                .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.4).foregroundStyle(tinta)
            Text(sente || lavora ? (detto.isEmpty ? "" : "«\(detto)»") : testoFoglio)
                .font(.system(size: 15, weight: .medium)).foregroundStyle(ColoriHUD.chiaro)
                .multilineTextAlignment(.center).frame(minHeight: 42).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func mandaVoce() async {
        guard sente else { return }
        sente = false
        dettatura.ferma()
        let frase = detto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !frase.isEmpty, let o else { chiudiFoglio(); return }
        if VoceObiettivi.cambia(frase) {
            lavora = true
            let r = await registro.modifica(o, testo: frase)
            lavora = false
            guard foglio == "voce" else { return }
            guard let r else { testoFoglio = "Non raggiungo gli obiettivi, Sir. Riprovi fra poco."; return }
            costoFoglio = r.costo > 0 ? dollariObi(r.costo) : ""
            testoFoglio = r.motivo ?? (r.fatto.isEmpty ? "Non ho capito cosa cambiare, Sir: me lo dica con altre parole." : "Fatto, Sir: \(r.fatto.joined(separator: ", ")).")
        } else {
            testoFoglio = o.fraseJarvis                   // «c'è qualcosa di buono?»: dall'elenco, gratis
        }
        try? await Task.sleep(for: .milliseconds(3600))
        if foglio == "voce", !sente, !lavora { chiudiFoglio() }      // intanto non è ripartita un'altra frase di VOCE
    }

    /// «Apri» di una voce trovata: la pagina nel Browser di JARVIS (come «cerca su Google» dalla tab: vivo dietro la apre subito,
    /// se no la prende appena si apre), e il Browser viene davanti. «Chiudi» del Browser riporta qui, sulla pagina dell'obiettivo.
    static func nelBrowser(_ url: URL) {
        CercaWeb.richiesta = (url.absoluteString, Date())
        NotificationCenter.default.post(name: .jarvisRichiestaSezione, object: nil,
                                        userInfo: ["reparto": Reparto.browser.rawValue, "guida": false, "salva": false])
        Regia.condivisa.porta("Browser")
    }
}

// MARK: - I pezzi

/// Una tessera coi numeri (come `.ob-num div` del mockup): l'etichetta in ciano, il numero grande.
private struct TesseraObiettivi: View {
    let titolo: String
    let valore: String
    var body: some View { let _ = RegistaTocco.conta("TesseraObiettivi");
        VStack(alignment: .leading, spacing: 8) {
            Text(titolo).font(.system(size: 9.5, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(Color.ciano)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(valore)
                .font(.system(size: 21, weight: .bold, design: .monospaced)).tracking(-0.5)
                .foregroundStyle(ColoriHUD.chiaro).shadow(color: Color.ciano.opacity(0.35), radius: 6)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.top, 11).padding(.horizontal, 14).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Color.ciano.opacity(0.08), Color.ciano.opacity(0.012)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(VistaObiettivi.bordo, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// La testa di un gruppo (ATTIVI, SPENTI, BUONE, SCARTATE), come `.ax-gr` del mockup.
private struct TestaGruppoObiettivi: View {
    let nome: String
    let n: Int
    var body: some View { let _ = RegistaTocco.conta("TestaGruppoObiettivi");
        HStack(spacing: 10) {
            Text(nome).font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2.8).foregroundStyle(Color.ciano)
            LinearGradient(colors: [Color.ciano.opacity(0.5), Color.ciano.opacity(0.04)], startPoint: .leading, endPoint: .trailing).frame(height: 1)
            Text("\(n)").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(OP.c(0.55))
        }
        .padding(.top, 8).padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
    }
}

/// «2 NUOVE», «NUOVA»: il bordo ciano a pillola (come `.ob-nuova`).
private struct BadgeNuova: View {
    let testo: String
    var body: some View { let _ = RegistaTocco.conta("BadgeNuova");
        Text(testo).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(Color.ciano)
            .lineLimit(1).fixedSize()
            .padding(.vertical, 3).padding(.horizontal, 8)
            .overlay(Capsule().stroke(Color.ciano, lineWidth: 1))
    }
}

/// Un passo del giro (CERCO, LEGGO, CONFRONTO, SCELGO): la riga sopra, accesa quando è fatto o in corso (come `.ob-passi`).
private struct PassoGiro: View {
    let testo: String
    let fatto: Bool
    let adesso: Bool
    var body: some View { let _ = RegistaTocco.conta("PassoGiro");
        VStack(alignment: .leading, spacing: 7) {
            Rectangle().fill(adesso ? Color.ciano : fatto ? Color.ciano.opacity(0.6) : Color.ciano.opacity(0.18)).frame(height: 2)
            Text(testo).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.8)
                .foregroundStyle(adesso ? ColoriHUD.chiaro : fatto ? Color.ciano : Color.tenue)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.2), value: adesso)
    }
}

/// La REGOLA in pillole: cosa cerca, il numero, le altre condizioni, l'orario (come `.ob-regole`).
struct RegoleObiettivo: View {
    let voci: [String]
    let tinta: Color
    var body: some View { let _ = RegistaTocco.conta("RegoleObiettivo");
        let piene = voci.filter { !$0.isEmpty }
        return FlussoObiettivi(spazio: 7) {
            ForEach(piene.indices, id: \.self) { i in
                Text(piene[i].uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(1).foregroundStyle(ColoriHUD.chiaro)
                    .lineLimit(1)
                    .padding(.vertical, 6).padding(.horizontal, 11)
                    .overlay(Capsule().stroke(tinta.opacity(0.35), lineWidth: 1))
            }
        }
    }
}

/// Le pillole che vanno a capo (flex-wrap del mockup).
struct FlussoObiettivi: Layout {
    let spazio: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, riga: CGFloat = 0, largo: CGFloat = 0
        for s in subviews {
            let d = s.sizeThatFits(ProposedViewSize(width: w, height: nil))       // una pillola lunga si ferma al bordo (coi puntini)
            if x > 0, x + d.width > w { x = 0; y += riga + spazio; riga = 0 }
            x += d.width + spazio
            riga = max(riga, d.height)
            largo = max(largo, x - spazio)
        }
        return CGSize(width: min(w, largo), height: y + riga)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, riga: CGFloat = 0
        for s in subviews {
            let d = s.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX, x + d.width > bounds.maxX { x = bounds.minX; y += riga + spazio; riga = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(d))
            x += d.width + spazio
            riga = max(riga, d.height)
        }
    }
}

/// Il MIRINO: ogni cosa trovata sul suo numero, la soglia e la zona buona; toccato un punto, si apre la sua scheda (asseObi).
private struct MirinoObiettivo: View {
    let obiettivo: Obiettivo
    let tinta: Color
    let tocca: (VoceObiettivo) -> Void

    var body: some View { let _ = RegistaTocco.conta("MirinoObiettivo");
        let o = obiettivo, V = o.voci.filter { $0.v != nil }
        let soglia = o.soglia ?? 0
        let valori = V.compactMap(\.v)
        let a = min(soglia, valori.min() ?? soglia), b = max(soglia, valori.max() ?? soglia)
        let m = (b - a == 0 ? 1 : b - a) * 0.12
        let X: (Double) -> Double = { v in (v - a + m) / (b - a + 2 * m) }
        let s = X(soglia)
        let alti = MirinoObiettivo.alti(V, X)
        return GeometryReader { g in
            let W = g.size.width
            ZStack(alignment: .topLeading) {
                // la zona buona, la riga, la soglia col suo numero
                LinearGradient(colors: [tinta.opacity(0.16), tinta.opacity(0.03)], startPoint: .top, endPoint: .bottom)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .frame(width: max(0, W * CGFloat(o.meglio == "sopra" ? 1 - s : s)), height: 112 - 8 - 26)
                    .offset(x: o.meglio == "sopra" ? W * CGFloat(s) : 0, y: 8)
                Rectangle().fill(tinta.opacity(0.35)).frame(width: W, height: 1).offset(y: 112 - 26 - 1)
                Rectangle().fill(tinta).frame(width: 1.5, height: 112 - 8 - 26).shadow(color: tinta, radius: 5).offset(x: W * CGFloat(s), y: 8)
                Text(o.num(soglia)).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(tinta).fixedSize()
                    .position(x: W * CGFloat(s), y: 112 - 4 - 6)
                ForEach(V) { v in
                    let x = W * CGFloat(X(v.v ?? 0)), y: CGFloat = (alti[v.indice] ?? false) ? 34 : 66, si = o.buona(v)
                    Button { Suoni.tocco(); tocca(v) } label: {
                        ZStack {
                            Circle().fill(si ? tinta : Color.clear)
                                .overlay(Circle().stroke(si ? tinta : Color(red: 138 / 255, green: 242 / 255, blue: 242 / 255).opacity(0.45), lineWidth: 1.5))
                                .frame(width: 11, height: 11)
                                .scaleEffect(v.nuovaDaVedere ? 1.35 : 1)
                                .shadow(color: si ? tinta : .clear, radius: 6)
                            // il numero sopra il punto, centrato (`.ob-asse button b`: 25 punti dal fondo del tasto)
                            Text(MirinoObiettivo.numero(v.v ?? 0)).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(ColoriHUD.chiaro)
                                .fixedSize()
                                .offset(y: -16)
                        }
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(StileStark())
                    .position(x: x, y: y)
                    .accessibilityLabel("\(v.n), \(o.num(v.v ?? 0))")
                }
            }
        }
        .frame(height: 112)
        .padding(.top, 2).padding(.horizontal, 4)
    }

    /// I punti troppo vicini (meno del 17% della riga) si alternano sopra e sotto, come il mockup.
    private static func alti(_ V: [VoceObiettivo], _ X: (Double) -> Double) -> [Int: Bool] {
        var fuori: [Int: Bool] = [:], prima = -99.0, su = false
        for v in V.sorted(by: { ($0.v ?? 0) < ($1.v ?? 0) }) {
            let x = X(v.v ?? 0) * 100
            su = x - prima < 17 ? !su : false
            fuori[v.indice] = su
            prima = x
        }
        return fuori
    }

    /// Il numero sul punto (senza €: c'è la soglia sotto), come `${v.v}` del mockup.
    private static func numero(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }
}

/// L'onda di VOCE che pulsa mentre ascolta (1 s), come quella dell'app aperta del Workshop.
private struct PulsaVoceObiettivo: ViewModifier {
    let acceso: Bool
    let tinta: Color
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: !acceso)) { t in
            let f = acceso ? (1 - cos(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1) * 2 * .pi)) / 2 : 0
            content
                .background(Circle().stroke(tinta.opacity(0.08), lineWidth: 10 * f).padding(-5 * f))
                .shadow(color: tinta.opacity(0.35 + 0.15 * f), radius: 12 + 3 * f)
        }
    }
}

/// Le icone del dock che il Workshop non ha (SVG 24×24 del mockup, `ST`): la lente di CERCA, la pausa, il via di RIPRENDI.
enum IconeObiettivi {
    static func lente() -> Path {
        var p = Path()
        p.addEllipse(in: CGRect(x: 4, y: 4, width: 13, height: 13))
        p.move(to: CGPoint(x: 15.5, y: 15.5)); p.addLine(to: CGPoint(x: 21, y: 21))
        return p
    }
    static func pausa() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 8.5, y: 5)); p.addLine(to: CGPoint(x: 8.5, y: 19))
        p.move(to: CGPoint(x: 15.5, y: 5)); p.addLine(to: CGPoint(x: 15.5, y: 19))
        return p
    }
    static func via() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 8, y: 5)); p.addLine(to: CGPoint(x: 19, y: 12)); p.addLine(to: CGPoint(x: 8, y: 19)); p.closeSubpath()
        return p
    }
}
