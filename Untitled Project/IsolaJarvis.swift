#if os(iOS)
import Foundation
import ActivityKit
import Combine
import UIKit

// MARK: - MARK X · DYNAMIC ISLAND: l'app accende, aggiorna e spegne l'attività di JARVIS (la disegna l'estensione JarvisIsola).
// TRAVEL: dopo «Avvisami» fino all'ora di uscire (+10 min). GUIDA: finché la guida di SATELLITE è accesa, aggiornata alla svolta.
// 26 ott sera (sì del signore): REC (il Wiretap registra anche fuori dall'app), PIOGGIA (la accende il cervello col radar, anche ad
// app chiusa: push-to-start). VOCE tolta dal signore lo stesso giorno (iOS non garantisce di riaccendere il microfono da fuori).
// Dentro JARVIS iOS non mostra la sua stessa attività: si vede quando lei esce dall'app o blocca il telefono.

@MainActor
enum IsolaJarvis {
    private static var attivita: Activity<AttivitaJarvis>?
    private static var guardiaGuida: AnyCancellable?
    /// REC: chi esegue i tasti dell'isola (lo imposta il Wiretap).
    static var rec: ((String) -> Void)?

    private static var permesso: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// All'avvio dell'app: i tasti dell'isola che non aprono JARVIS (ComandoIsola) passano da qui; il cervello riceve il
    /// gettone per accendere l'isola della PIOGGIA anche ad app chiusa.
    static func prepara() {
        // 30 nov sera: chiuso JARVIS (multitasking, o iOS mentre ascoltava fuori dall'app), l'isola VOCE non resta accesa
        _ = NotificationCenter.default.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            IsolaJarvis.spegniVociAllaChiusura()
        }
        ComandiIsola.esegui = { a in
            switch a {
            case "basta": AvvisoTravel.spegni()
            case "ferma": MotoreGuida.condiviso.ferma(); chiudi()
            case "pausa", "riprendi", "stoprec": rec?(a)
            case "ok": chiudiPioggia()
            case "nascondi": nascondiWorkshop()                     // 30 dic: l'andamento del Workshop
            case "finevoce": fineDialogo?(); chiudiVoci()       // 12.0 (11): si chiude sempre, anche se l'app era stata chiusa
            case "ascolta": Comandi.condiviso.richiesta = .ascolta  // 12.0 (12) · B4: il controllo JARVIS (Centro di Controllo)
            default: break
            }
        }
        // 12.0 (11): un'isola VOCE rimasta accesa da un'app chiusa da iOS (in sottofondo) non ha più padrone e restava fissa
        // fino al riavvio del telefono. JARVIS che parte da zero non ha dialoghi in corso: le spegne
        chiudiVoci()
        if #available(iOS 17.2, *) {
            Task {
                for await dati in Activity<AttivitaJarvis>.pushToStartTokenUpdates {
                    await inviaGettone(dati.map { String(format: "%02x", $0) }.joined())
                }
            }
        }
    }

    /// Il gettone per accendere l'isola da remoto (PIOGGIA): va al cervello (funzione jarvis-briefing, tabella jarvis_isola).
    private static func inviaGettone(_ hex: String) async {
        let base = Impostazioni.indirizzo.replacingOccurrences(of: "/functions/v1/jarvis", with: "/functions/v1/jarvis-briefing")
        guard let url = URL(string: base) else { return }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Portachiavi.leggi(), forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["isola_gettone": hex])
        _ = try? await URLSession.shared.data(for: req)
    }

    /// TRAVEL: il conto alla rovescia per uscire e la linea da prendere.
    static func travel(esci: Date, linea: String, ora: String, percorso: String, meta: String, coloreLinea: String? = nil) {
        let s = AttivitaJarvis.ContentState(tipo: "travel", esci: esci, sigla: linea.isEmpty ? nil : linea, coloreSigla: coloreLinea,
                                            oraMezzo: ora, freccia: nil, via: nil, metri: nil, riga: percorso)
        avvia(s, meta: meta, fine: esci.addingTimeInterval(600))
    }

    static func fineTravel() {
        guard let a = attivita, a.content.state.tipo == "travel" else { return }
        chiudi()
    }

    /// GUIDA: segue il motore della guida di SATELLITE (freccia, via, metri alla svolta) finché è acceso.
    static func seguiGuida(_ m: MotoreGuida) {
        guardiaGuida = m.objectWillChange
            .throttle(for: .seconds(2), scheduler: RunLoop.main, latest: true)
            .sink { _ in DispatchQueue.main.async { MainActor.assumeIsolated { aggiornaGuida(m) } } }   // dopo il cambio, non prima
        aggiornaGuida(m)
    }

    private static func aggiornaGuida(_ m: MotoreGuida) {
        guard m.attiva, let l = m.luogo else {
            guardiaGuida = nil
            if attivita?.content.state.tipo == "guida" { chiudi() }
            return
        }
        let metri = Int((m.mancaTappa ?? 0).rounded())
        let arrivo = m.manca.map { DatiTravel.ora(Date().addingTimeInterval($0 / 1.3)) } ?? ""
        let s = AttivitaJarvis.ContentState(tipo: "guida", esci: nil, sigla: nil, coloreSigla: nil, oraMezzo: nil,
                                            freccia: m.arrivato ? "⚑" : m.frecciaIsola, via: m.arrivato ? l.nome : m.viaIsola, metri: m.arrivato ? 0 : metri,
                                            riga: m.arrivato ? "È arrivato, Sir." : "\(m.dopoIsola.map { "poi \($0) · " } ?? "")arrivo \(arrivo)")
        if let a = attivita, a.content.state.tipo == "guida" {
            Task { await a.update(ActivityContent(state: s, staleDate: nil)) }
        } else {
            avvia(s, meta: l.nome, fine: nil)
        }
    }

    /// La guida è finita («Fine guida», «ferma la guida», l'arrivo): l'isola della guida si spegne.
    static func fineGuida() {
        guardiaGuida = nil
        if attivita?.content.state.tipo == "guida" { chiudi() }
    }

    // MARK: REC (26 ott sera)

    /// Il Wiretap registra fuori dall'app: il tempo (iOS lo fa contare da solo) o, in pausa, quello registrato fin lì.
    static func aggiornaRec(inizio: Date, pausaSecondi: Int?) {
        let s = AttivitaJarvis.ContentState(tipo: "rec", esci: nil, sigla: nil, coloreSigla: nil, oraMezzo: nil, freccia: nil, via: nil, metri: nil,
                                            riga: "Riunione · microfono dell'iPhone", inizio: inizio, pausaSecondi: pausaSecondi)
        if let a = attivita, a.content.state.tipo == "rec" {
            Task { await a.update(ActivityContent(state: s, staleDate: nil)) }
        } else {
            avvia(s, meta: "Wiretap", fine: nil)
        }
    }

    static func fineRec() {
        if attivita?.content.state.tipo == "rec" { chiudi() }
    }

    // MARK: VOCE (12 nov, #16): il dialogo che continua fuori dall'app

    /// «Fine» sull'isola della VOCE: il dialogo finisce e il microfono si spegne (lo imposta JARVIS).
    static var fineDialogo: (() -> Void)?
    /// 13.9 (22) (il signore, 28 nov 06:36: «ogni volta che la dynamic è in attesa, dopo 30 secondi deve sparire, in qualsiasi
    /// contesto: tasto Azione o no, app aperta o in background»): l'isola ferma su IN ATTESA da 30 secondi si chiude da sola, come
    /// con «Fine». Lo fa JARVIS (`attesaScaduta`: microfono spento se l'app è dietro); risponde falso se proprio adesso lui sta parlando
    /// (allora si riguarda fra 10 secondi). Il conto vale anche con l'app sospesa da iOS: un compito in background la tiene sveglia
    /// per quei secondi, e se iOS lo toglie prima l'isola si chiude subito, invece di restare accesa.
    /// 13.9 (27): `forza` vero = si chiude comunque (iOS sospende l'app, o i rinvii sono finiti): il microfono fuori dall'app si spegne
    /// anche se c'è chi parla, così non resta acceso senza l'isola che lo mostra.
    static var attesaScaduta: ((_ forza: Bool) -> Bool)?
    static let durataAttesa: TimeInterval = 30
    private static var chiusuraAttesa: Task<Void, Never>?
    private static let compitoAttesa = CompitoSfondo()

    /// L'isola VOCE è su `fase`: su IN ATTESA parte il conto (una volta sola finché resta in attesa), su ogni altra fase si ferma.
    private static func seguiAttesa(_ fase: String) {
        guard fase == Fase.attesa.rawValue else { fermaAttesa(); return }
        guard chiusuraAttesa == nil else { return }
        if compitoAttesa.id == .invalid {
            compitoAttesa.id = UIApplication.shared.beginBackgroundTask(withName: "jarvis-isola-attesa") {
                MainActor.assumeIsolated {
                    // iOS sta per sospendere JARVIS prima dei 30 secondi: l'isola non resta accesa da sola.
                    // 13.9 (27): in ATTESA si chiude sempre. Prima si chiudeva solo se nessuno stava parlando: con voci intorno restava accesa
                    // per ore, perché dopo la sospensione nessuno la spegneva più.
                    chiusuraAttesa?.cancel(); chiusuraAttesa = nil
                    // in ATTESA si chiude comunque (microfono fuori dall'app spento); se sta parlando con lui il dialogo non si tocca.
                    // 30 nov sera: il compito finisce solo dopo che l'isola è chiusa davvero (prima finiva subito, e l'isola restava)
                    let chiude = attesaScaduta?(true) ?? true
                    Task { @MainActor in
                        if chiude { await chiudiVociDavvero() }
                        compitoAttesa.chiudi()
                    }
                }
            }
        }
        chiusuraAttesa = Task { @MainActor in
            var attesa = durataAttesa
            var rinvii = 0
            while !Task.isCancelled {
                // 30 nov sera (isola IN ATTESA rimasta accesa con JARVIS chiuso): in sottofondo iOS concede circa 30 s; si chiude
                // 5 s prima che finiscano, così la chiusura arriva davvero (dopo, iOS sospende l'app e nessuno la spegne più)
                let margine = UIApplication.shared.backgroundTimeRemaining - 5
                let ultimaOccasione = margine < attesa
                try? await Task.sleep(for: .seconds(max(0.5, min(attesa, margine))))
                guard !Task.isCancelled else { return }
                if ultimaOccasione {
                    guard attesaScaduta?(true) ?? true else {                // sta parlando con lui: il dialogo non si tocca
                        chiusuraAttesa = nil; compitoAttesa.chiudi(); return
                    }
                    break
                }
                if attesaScaduta?(false) ?? true { break }
                // 13.9 (27) (29 nov, isola «ATTESA» accesa dalle 19:42 alle 19:52): con voci o rumore intorno si rimandava di 10 s
                // senza fine. Ora al massimo due volte (50 s in tutto), poi si chiude: se il signore parla davvero a JARVIS, la fase
                // non è più ATTESA e questa chiusura non parte nemmeno.
                rinvii += 1
                if rinvii > 2 {
                    guard attesaScaduta?(true) ?? true else {                // nel frattempo è cominciato un dialogo: non si chiude
                        chiusuraAttesa = nil; compitoAttesa.chiudi(); return
                    }
                    break
                }
                attesa = 10                                    // stava parlando proprio adesso: si riguarda fra poco
            }
            guard !Task.isCancelled else { return }
            chiusuraAttesa = nil
            if attivita?.content.state.tipo == "voce" { attivita = nil }
            // 30 nov sera: prima l'isola si chiude davvero, poi si lascia sospendere l'app. Prima `chiudiVoci()` chiedeva la
            // chiusura e subito dopo il compito in sottofondo finiva: iOS sospendeva JARVIS prima che la chiusura arrivasse
            await chiudiVociDavvero()
            compitoAttesa.chiudi()
        }
    }

    /// 30 nov sera: chiude le isole VOCE e aspetta che iOS le abbia chiuse (da chiamare prima di lasciar sospendere l'app).
    private static func chiudiVociDavvero() async {
        for a in Activity<AttivitaJarvis>.activities where a.content.state.tipo == "voce" {
            await a.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// 30 nov sera: JARVIS sta per essere chiuso (dal multitasking, o da iOS mentre ascoltava in sottofondo). L'isola VOCE si spegne
    /// adesso: dopo nessuno potrebbe più farlo, e toccandola l'app ripartirebbe dall'avvio. Si aspetta al massimo 1,5 s.
    nonisolated static func spegniVociAllaChiusura() {
        let fatto = DispatchSemaphore(value: 0)
        Task.detached {
            for a in Activity<AttivitaJarvis>.activities where a.content.state.tipo == "voce" {
                await a.end(nil, dismissalPolicy: .immediate)
            }
            fatto.signal()
        }
        _ = fatto.wait(timeout: .now() + 1.5)
    }

    private static func fermaAttesa() {
        chiusuraAttesa?.cancel()
        chiusuraAttesa = nil
        compitoAttesa.chiudi()
    }

    /// La VOCE si accende (iOS lo permette solo con l'app ancora davanti: si chiama quando l'app sta uscendo) o si aggiorna.
    /// Non prende mai il posto di un'altra attività di JARVIS (Travel, Guida, Rec): quelle contano di più, e il pallino
    /// arancione di iOS dice comunque che il microfono è acceso.
    static func voce(fase: String, riga: String) {
        let s = AttivitaJarvis.ContentState(tipo: "voce", esci: nil, sigla: nil, coloreSigla: nil, oraMezzo: nil, freccia: nil, via: nil,
                                            metri: nil, riga: riga, fase: fase)
        // 12.0 (11): l'isola ha una scadenza (2 minuti dall'ultimo aggiornamento): se l'app non la aggiorna più, iOS la dà per vecchia
        let scade = Date().addingTimeInterval(120)
        if attivita == nil, let orfana = Activity<AttivitaJarvis>.activities.first(where: { $0.content.state.tipo == "voce" }) {
            attivita = orfana                                   // una VOCE già accesa (anche da prima): si aggiorna quella, non se ne apre un'altra
        }
        if let a = attivita {
            guard a.content.state.tipo == "voce" else { return }
            seguiAttesa(fase)
            guard a.content.state != s else { return }
            Task { await a.update(ActivityContent(state: s, staleDate: scade)) }
        } else {
            avvia(s, meta: "JARVIS", fine: scade)
            if attivita != nil { seguiAttesa(fase) }
        }
    }

    static var voceAccesa: Bool {
        attivita?.content.state.tipo == "voce" || Activity<AttivitaJarvis>.activities.contains { $0.content.state.tipo == "voce" }
    }

    static func fineVoce() {
        if attivita?.content.state.tipo == "voce" { attivita = nil }
        chiudiVoci()
    }

    /// 12.0 (11): spegne tutte le isole VOCE che iOS tiene accese, non solo quella che l'app ricorda (dopo una chiusura in
    /// sottofondo l'app non la ricordava più, e «Fine» non la chiudeva).
    static func chiudiVoci() {
        fermaAttesa()
        for a in Activity<AttivitaJarvis>.activities where a.content.state.tipo == "voce" {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    // MARK: PIOGGIA (26 ott sera): la accende il cervello; qui solo «Ok»

    static func chiudiPioggia() {
        for a in Activity<AttivitaJarvis>.activities where a.content.state.tipo == "pioggia" {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    // MARK: WORKSHOP (30 dic): l'andamento di una costruzione, di una modifica o di una prova

    private static var gettoneWorkshop: Task<Void, Never>?

    /// Un lavoro appena partito dall'iPhone: l'isola si accende adesso (iOS lo permette solo con l'app davanti) e il suo gettone va al
    /// server, che da lì in poi la aggiorna a ogni passo, anche ad app chiusa, e alla fine la chiude. A parte dalle altre, come la
    /// pioggia; una sola del Workshop per volta. Con le notifiche del Workshop spente (AVVISI) niente isola.
    static func workshop(_ p: ProgettoApp) {
        guard permesso, VociChiamate.condivise.accese[VociChiamate.workshopAvvisi] ?? true else { return }
        chiudiWorkshop()
        let passi = p.passi.isEmpty ? PassoLavoro.primi(["CAPISCO", "PROGETTO", "CODICE", "PROVA", "PRONTA"]) : p.passi
        let prova = p.faseOra == "prova"
        let s = AttivitaJarvis.ContentState(tipo: "workshop", riga: "\(p.nome) · \(prova ? "la provo davvero" : "leggo la richiesta")",
                                            fase: passi.first(where: { $0.stato == "fa" })?.testo ?? "CAPISCO", segno: p.tipo, male: false,
                                            passi: passi.map { AttivitaJarvis.PassoIsola(t: $0.testo, s: $0.stato) })
        let vecchia = Date().addingTimeInterval(480)
        // banco: sull'iPhone virtuale l'app non è firmata e il gettone delle notifiche può mancare: l'isola si prova lo stesso
        let conGettone = try? Activity.request(attributes: AttivitaJarvis(meta: p.id), content: ActivityContent(state: s, staleDate: vecchia), pushType: .token)
        RegistaTocco.condiviso.segna("I", "isola del Workshop: " + (conGettone == nil ? "senza gettone" : "col gettone"))
        guard let a = conGettone ?? (try? Activity.request(attributes: AttivitaJarvis(meta: p.id), content: ActivityContent(state: s, staleDate: vecchia), pushType: nil)) else { return }
        let id = p.id
        gettoneWorkshop = Task {
            for await dati in a.pushTokenUpdates {
                await OfficinaApp.condivisa.isola(id, gettone: dati.map { String(format: "%02x", $0) }.joined())
            }
        }
    }

    /// Il progetto di cui parla l'isola del Workshop («Apri»).
    static var progettoWorkshop: String? {
        Activity<AttivitaJarvis>.activities.first(where: { $0.content.state.tipo == "workshop" })?.attributes.meta
    }

    /// Il lavoro è finito mentre lui guarda (o ne parte un altro): l'isola se ne va subito.
    static func chiudiWorkshop(_ id: String? = nil) {
        for a in Activity<AttivitaJarvis>.activities where a.content.state.tipo == "workshop" && (id == nil || a.attributes.meta == id) {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
        gettoneWorkshop?.cancel()
        gettoneWorkshop = nil
    }

    /// «Nascondi»: via l'isola; il server lo sa e non manda nemmeno le notifiche d'andamento, solo com'è finita.
    private static func nascondiWorkshop() {
        let id = progettoWorkshop
        chiudiWorkshop()
        guard let id else { return }
        Task { await OfficinaApp.condivisa.isola(id, gettone: "") }
    }

    // MARK: Accendere e spegnere

    private static func avvia(_ s: AttivitaJarvis.ContentState, meta: String, fine: Date?) {
        guard permesso else { return }
        if let a = attivita {                      // una sola attività di JARVIS alla volta (della pioggia a parte): quella nuova prende il posto
            let vecchia = a
            Task { await vecchia.end(nil, dismissalPolicy: .immediate) }
            attivita = nil
        }
        attivita = try? Activity.request(attributes: AttivitaJarvis(meta: meta), content: ActivityContent(state: s, staleDate: fine), pushType: nil)
    }

    static func chiudi() {
        guard let a = attivita else { return }
        attivita = nil
        Task { await a.end(nil, dismissalPolicy: .immediate) }
    }

    /// I tasti dell'isola che aprono JARVIS (it.discosizer.jarvis://isola/…): «percorso», «guida», «radar», «apri».
    /// «basta» e «ferma» restano per le isole accese dalla build di prima (prima tutti i tasti aprivano l'app).
    static func comando(_ url: URL) -> String? {
        guard url.host == "isola" else { return nil }
        let c = url.lastPathComponent
        switch c {
        case "basta": AvvisoTravel.spegni()
        case "ferma": MotoreGuida.condiviso.ferma(); chiudi()
        default: break
        }
        return c
    }
}
#endif
