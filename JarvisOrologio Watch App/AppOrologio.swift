import Foundation
import SwiftUI
import WatchKit

// MARK: - APP AL POLSO (15.0 (12), 12 dic 2026, pezzo 5) — come «APP_POLSO» del mockup MARK XV
// Il signore (12 dic): «sul watch dico quello che voglio creare e inizio a crearlo di là sull'iPhone». Come le altre sezioni del
// polso: in testa l'ologramma (ORBITA, FUCINA o ESPLOSO, quello scelto sull'iPhone) con PROGETTI e quante sono online; «Crea a voce»
// (la dettatura dell'orologio, gratis); la frase di JARVIS; fino a 6 app con lo stato vivo, prima quelle in costruzione.
// L'app la costruisce la funzione jarvis-app su Supabase: tipo, nome e lavoro lungo li capisce lei («auto», come il CREA dell'iPhone).
// Le app si aprono e si usano sull'iPhone; qui si creano e si guardano.
// 30 dic (il laboratorio): le carte dicono anche le modifiche in corso e quello che non passa le prove («10 su 12», «da provare»).

struct VistaAppOrologio: View {
    @State private var progetti: [ProgettoApp] = []
    @State private var caricato = false
    @State private var errore: String?
    @State private var testo = VistaAppOrologio.inizio
    @State private var mia: String?                  // l'app creata da qui: lì arriva «Pronta»
    @State private var invio = false
    @State private var ora = Date()                  // le percentuali che salgono durante «Codice»
    @State private var prove = ProveApp()
    /// 15.0 (19): quando è stata creata l'ultima app da qui. Un elenco chiesto prima è vecchio: non la conosce ancora, e senza questo
    /// la carta appena creata spariva fino alla lettura dopo.
    @State private var creataAlle = Date.distantPast
    private let ciano = TintaOrologio.ciano
    private static let inizio = "Dica cosa le serve"

    /// 15.0 (16) (debug, batteria): ogni 4 secondi solo mentre un'app si costruisce; con un'app di stanotte ogni minuto (se dall'iPhone
    /// tocca Ora, qui lo vede); senza lavori fermo. Prima l'attesa di stanotte teneva la lettura ogni 4 secondi per ore.
    private var passoLettura: Int { progetti.contains { $0.alLavoro } ? 4 : progetti.contains { $0.inAttesa } ? 60 : 0 }
    private var online: Int { progetti.filter { $0.online != nil }.count }

    /// Le carte: prima quelle in costruzione (e di stanotte), poi le altre; sei al massimo.
    private var carte: [ProgettoApp] {
        let vive = progetti.filter { $0.alLavoro || $0.inAttesa }
        return Array((vive + progetti.filter { !($0.alLavoro || $0.inAttesa) }).prefix(6))
    }

    var body: some View {
        CorniceOrologio(titolo: "Workshop", pronto: caricato) {
            #if DEBUG && targetEnvironment(simulator)
            if !ProvaPolso.soloCarte { testaPagina }                      // banco: per fotografare le carte, sopra si toglie tutto
            #else
            testaPagina
            #endif
            ForEach(carte) { a in carta(a) }
        }
        .task { await carica() }
        // mentre una costruisce: l'elenco ogni 4 secondi (la percentuale, il passo, Pronta); cambiato il passo, il compito riparte
        .task(id: passoLettura) {
            let passo = passoLettura
            guard passo > 0 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(passo))
                guard !Task.isCancelled else { return }
                await carica()
            }
        }
    }

    @ViewBuilder private var testaPagina: some View {
            HStack(spacing: 8) {
                ProvaOloPiccola(sezione: .app) { k, gc, W, H, t, M in prove.disegna(k, &gc, W, H, t, M, datiOlo, piccolo: true) }
                    .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PROGETTI").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                    Text("\(progetti.count)").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("\(online) online").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                }
            }
            // la dettatura dell'orologio (voce, scarabocchio o tastiera): detta la frase, la crea
            TextFieldLink(prompt: Text(Self.inizio)) {
                Label("Crea a voce", systemImage: "waveform").font(.footnote)
            } onSubmit: { detto in
                Task { await crea(detto) }
            }
            .tint(ciano)
            .disabled(invio)
            Text(testo).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let errore {
                Text(errore).font(.footnote).foregroundStyle(.orange)
            }
    }

    /// Una carta: il nome e lo stato a destra, sotto il passo o il tipo (come `cartePolso` del mockup).
    private func carta(_ a: ProgettoApp) -> some View {
        let male = a.inErrore || (a.storta && !a.alLavoro)
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    if a.id == mia { Circle().fill(ciano).frame(width: 5, height: 5) }     // quella creata da qui
                    Text(a.nome).font(.system(size: 11, weight: .bold)).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(stato(a)).font(.system(size: 8, design: .monospaced)).foregroundStyle(male ? Color.arancioLab : Color.secondary)
            }
            Text(riga(a)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(6).background(Color.white.opacity(a.id == mia ? 0.08 : 0.05)).clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// A destra del nome: la percentuale del lavoro, «10 su 12», «da provare», «online», «pronta».
    private func stato(_ a: ProgettoApp) -> String {
        if a.inAttesa { return "stanotte" }
        if a.alLavoro { return "\(a.pctOra(ora))%" }
        if a.inErrore { return "errore" }
        if a.daProvare { return "da provare" }
        if a.storta, let p = a.prove { return "\(p.ok) su \(p.tot)" }
        return a.online != nil ? "online" : "pronta"
    }

    /// Sotto il nome: il passo, cosa non passa, o il tipo. 15.0 (19): un progetto non riuscito dice il motivo («si è interrotta a metà»).
    private func riga(_ a: ProgettoApp) -> String {
        if a.inCostruzione { return "In costruzione · \(a.passo)" }
        if let l = a.lavora { return l.passo }
        if a.inAttesa { return "Pronta alle 7:00" }
        if a.inErrore { return a.passo.isEmpty ? "non finita" : a.passo }
        if a.daProvare { return "Scritta, non provata" }
        if a.storta { return "Non finita · \(a.prove?.no.first?.nome.lowercased() ?? "")" }
        return "\(a.tipo.lowercased()) · \(a.quando)"
    }

    /// Quello che l'ologramma legge (sul polso non si tocca: le app si aprono sull'iPhone).
    private var datiOlo: DatiAppOlo {
        DatiAppOlo(app: progetti, scelta: mia, ora: ora, scegli: { _ in }, apri: { _ in }, costruisciOra: { _ in }, vediProve: { _ in })
    }

    // MARK: la funzione jarvis-app (come l'iPhone, con la parola d'ordine dell'orologio)

    private static var indirizzo: URL? {
        let base = ImpostazioniOrologio.indirizzo
        return URL(string: base.hasSuffix("/jarvis") ? String(base.dropLast(7)) + "/jarvis-app" : base.replacingOccurrences(of: "/jarvis", with: "/jarvis-app"))
    }

    private static func chiama(_ corpo: [String: Any], attesa: TimeInterval) async -> [String: Any]? {
        #if DEBUG && targetEnvironment(simulator)
        if ProvaPolso.lab { return FintoPolso.risposta() }              // banco: il laboratorio al polso, senza rete
        #endif
        let token = PortachiaviOrologio.leggi()
        guard !token.isEmpty, let url = indirizzo else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = attesa
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
        guard let (d, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }

    private func carica() async {
        defer { caricato = true }
        guard ProvaPolso.lab || !PortachiaviOrologio.leggi().isEmpty else { errore = "Manca la parola d'ordine, Sir: apra JARVIS sull'iPhone."; return }
        let chiesto = Date()
        guard let o = await Self.chiama(["azione": "elenco"], attesa: 20) else {
            if progetti.isEmpty { errore = "Non raggiungo il workshop, Sir." }
            return
        }
        if let e = o["errore"] as? String { errore = e; return }
        guard chiesto > creataAlle else { return }              // 15.0 (19): chiesto prima della creazione da qui: è vecchio
        let nuovi = (o["app"] as? [[String: Any]] ?? []).map { ProgettoApp($0) }.filter { !$0.id.isEmpty }
        if nuovi != progetti { progetti = nuovi }
        ora = Date()
        errore = nil
        // 15.0 (19): creata da qui e poi eliminata dall'iPhone (prima la frase «alle 7 la trova pronta» restava per sempre)
        if let id = mia, !progetti.contains(where: { $0.id == id }) {
            mia = nil
            testo = Self.inizio
        }
        // l'app creata da qui: «Pronta» (o l'errore) arriva anche sul polso
        if let id = mia, let a = progetti.first(where: { $0.id == id }), !a.inCostruzione, !a.inAttesa {
            if a.pronta {
                testo = "Pronta: \(a.nome). La trova sull'iPhone."
                WKInterfaceDevice.current().play(.success)
            } else if a.storta {                                // 30 dic: si apre lo stesso, ma lo dice
                testo = a.daProvare ? "\(a.nome) è scritta ma non l'ho provata, Sir. La trova sull'iPhone."
                    : "Non finita: \(a.nome), \(a.prove?.detto ?? ""). La trova sull'iPhone."
                WKInterfaceDevice.current().play(.failure)
            } else if a.inErrore {
                testo = "Non sono riuscito a finire \(a.nome), Sir: la trova sull'iPhone."
                WKInterfaceDevice.current().play(.failure)
            }
            mia = nil
        }
    }

    /// La frase detta: la funzione capisce tipo e nome (mai uno già usato) e la costruisce; il lavoro lungo va stanotte.
    private func crea(_ detto: String) async {
        let d = detto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !d.isEmpty, !invio else { return }
        invio = true
        defer { invio = false }
        WKInterfaceDevice.current().play(.click)
        testo = "«\(d)»"
        guard let o = await Self.chiama(["azione": "crea", "descrizione": d, "auto": true], attesa: 60) else {
            testo = "Non raggiungo il workshop, Sir: riprovi fra poco."
            WKInterfaceDevice.current().play(.failure)
            return
        }
        // 15.0 (13): un'automazione («ogni giorno alle 9 …»): la funzione capisce orario e passi; JARVIS dice quando parte
        if let a = o["automazione"] as? [String: Any] {
            let detta = o["detta"] as? String ?? (a["orario"] as? String ?? "")
            let prima = o["prima"] as? String ?? ""
            testo = "Fatta, Sir: parte \(detta)" + (prima.isEmpty ? "." : ", la prima volta \(prima).")
            WKInterfaceDevice.current().play(.success)
            return
        }
        guard let r = o["app"] as? [String: Any] else {
            // la frase di JARVIS col motivo, se c'è (es. una cosa che da qui non vede), se no l'errore
            testo = o["frase"] as? String ?? ("Non è partita, Sir: " + (o["errore"] as? String ?? "il workshop non risponde") + ".")
            WKInterfaceDevice.current().play(.failure)
            return
        }
        let p = ProgettoApp(r)
        creataAlle = Date()
        progetti.removeAll { $0.id == p.id }
        progetti.insert(p, at: 0)
        mia = p.id
        ora = Date()
        testo = p.inAttesa ? "È un lavoro lungo, Sir: alle 7 la trova pronta." : "Ci lavoro sull'iPhone, Sir. Glielo dico quando è pronta."
        WKInterfaceDevice.current().play(.success)
    }
}
