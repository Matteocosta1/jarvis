#if os(iOS)
import Foundation
import EventKit
import MapKit
import CoreLocation
import UserNotifications
import UIKit

// MARK: - 14 nov · L'INIZIATIVA
// Il signore (14 nov, 03:23): «le dice le cose prima che lei chieda, al momento giusto e senza disturbare. «Sir, fra 40 minuti ha
// il dentista e c'è traffico», «Bea le ha scritto mentre parlava»». Tutto sul telefono, senza il cervello (subito, anche offline):
// - IMPEGNI: ogni minuto, con JARVIS davanti, guarda il calendario delle prossime due ore. Con un luogo calcola quanto ci vuole da
//   dove si trova (a piedi se è vicino, se no in auto col traffico di adesso, Apple Mappe) e avvisa dieci minuti prima dell'ora di
//   uscire; senza luogo, mezz'ora prima. Ogni impegno una volta sola. Con JARVIS dietro ci pensa una notifica all'ora di uscire
//   (arriva anche all'Apple Watch).
// - MESSAGGI (dall'automazione «Messaggio ricevuto»): arrivato mentre parlavate, lo dice alla prima pausa vera (finito il seguito);
//   se no subito. Corto lo legge, lungo chiede «Glielo leggo?» (un sì lo legge, senza cervello). Più messaggi insieme: una frase sola.
// - QUANDO (le regole delle INIZIATIVE del mockup): solo con JARVIS davanti e in attesa, mai sopra una voce (la sua o quella di
//   JARVIS), mai durante l'avvio, il rito, l'Interprete, il Trainer, il Wiretap, la Sentinella o la fotocamera; mai mentre lavora
//   (una sezione davanti o la tastiera aperta), con la musica, in RISERVATO o di notte (23–7): lì solo FILO, tranne quello che non
//   può aspettare (è ora di uscire). Col microfono spento o col muto mai la voce. Gli impegni al massimo uno ogni 4 minuti.
//   FILO lo mostra sempre, subito. «Non ora»: zitto per un'ora; «basta iniziative»: spente finché non dice «riprendi le iniziative».
// - 14 nov (il signore: «deve parlare anche quando l'app è aperta e non sto facendo niente… ci sta durante la missione»): parla
//   anche con una sezione davanti e con la musica, quando lui non parla e non tocca lo schermo da qualche secondo; zitto durante la
//   missione. Nuove: PIOGGIA PRIMA DI USCIRE, BATTERIA E USCITA, DOMANI MATTINA (la sera, il primo impegno di domani).

@MainActor
final class Iniziativa {
    static let condivisa = Iniziativa()

    /// Chi parla (Jarvis): la frase, con il seguito aperto dopo («sì», «rispondile che…», «portami lì» senza «Jarvis»).
    var parla: ((String) -> Void)?
    /// JARVIS può dire una cosa da sé adesso (Jarvis). `urgente`: vale anche con la musica e in RISERVATO.
    var libero: ((_ urgente: Bool) -> Bool)?
    /// Il signore sta parlando con JARVIS (ascolta, pensa, parla, o il seguito è ancora aperto).
    var inConversazione: (() -> Bool)?
    /// 14 nov: qualcosa aspetta il suo sì (un messaggio preparato, un invio, un tasto): i messaggi, che possono chiedere «Glielo
    /// leggo?», aspettano; le altre iniziative (che non chiedono niente) no.
    var aspettaSi: (() -> Bool)?

    private enum Tipo {
        case impegno, messaggio, batteria, pioggia, uscita, domani
        /// 14.0 (16): i consigli hanno il punteggio; i fatti (un messaggio di una persona, l'ora di uscire) parlano sempre.
        var consiglio: Consiglio? {
            switch self {
            case .batteria: return .batteria
            case .pioggia: return .pioggia
            case .uscita: return .uscita
            case .domani: return .domani
            case .impegno, .messaggio: return nil
            }
        }
    }
    private struct Avviso {
        let chiave: String
        let tipo: Tipo
        let frase: String
        let urgente: Bool
        let scade: Date
        var voce: VoceRegistro? = nil
        var mentreParlavamo = false
    }
    private var coda: [Avviso] = []
    private var giro: Task<Void, Never>?
    private var attesaPausa: Task<Void, Never>?
    private var ultimaDetta = Date.distantPast
    private var ultimoImpegnoDetto = Date.distantPast
    private var ultimoControllo = Date.distantPast
    /// 13.1 (2): l'ultima volta che si sono preparati gli audio delle notifiche (ogni 5 minuti, ad app aperta).
    private var ultimaPreparazione = Date.distantPast
    /// 13.1 (2): la pioggia all'ora di uscire per ogni impegno, tenuta un quarto d'ora (WeatherKit non va chiesto ogni minuto).
    private var pioggiaUscita: [String: (quando: Date, pioggia: Int?)] = [:]
    /// «Non ora»: niente iniziative fino a quest'ora (un'ora).
    private var pausaFino = Date.distantPast
    /// «Basta iniziative»: spente, anche dopo un riavvio, finché non dice «riprendi le iniziative».
    private var spente = UserDefaults.standard.bool(forKey: "iniziativa.spente") {
        didSet { UserDefaults.standard.set(spente, forKey: "iniziativa.spente") }
    }
    /// La tastiera è aperta: lui sta scrivendo (lavora).
    private(set) var tastieraSu = false
    /// Le iniziative tacciono («non ora», «basta iniziative»): anche le proposte delle abitudini.
    var tace: Bool { spente || Date() < pausaFino }

    private init() {
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Iniziativa.condivisa.tastieraSu = true }
        }
        NotificationCenter.default.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Iniziativa.condivisa.tastieraSu = false }
        }
    }
    private let calendario = EKEventStore()
    /// Il viaggio verso ogni impegno, ricalcolato ogni 5 minuti (Apple Mappe non va interrogato a ogni giro).
    private var viaggi: [String: (calcolato: Date, viaggio: Viaggio?)] = [:]
    private static var luoghi: [String: CLLocationCoordinate2D] = [:]
    /// Le cose già dette (chiave → quando), ricordate un giorno anche dopo un riavvio.
    private var dette: [String: Date] = {
        let d = (UserDefaults.standard.dictionary(forKey: "iniziativa.dette") as? [String: Date]) ?? [:]
        return d.filter { Date().timeIntervalSince($0.value) < 86_400 }
    }()

    struct Viaggio {
        let secondi: Double
        let metri: Double
        let aPiedi: Bool
        /// Più lento di 14 km/h su almeno 3 km: c'è traffico vero.
        var traffico: Bool { !aPiedi && metri >= 3000 && metri / max(secondi, 1) < 14 / 3.6 }
    }

    // MARK: Il giro

    /// JARVIS davanti (all'avvio e a ogni rientro): il giro parte (ogni 20 s guarda se può dire qualcosa, ogni minuto il calendario).
    /// Gli impegni già arrivati come notifica mentre era dietro non si ripetono a voce.
    func avvia() {
        Task { await riprendiDaNotifiche() }
        guard giro == nil else { return }
        giro = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(12))                   // prima l'avvio
            while !Task.isCancelled {
                guard let self else { return }
                // 2 gen 2027 (fluidità): l'avvio dura diciassette secondi, e a dodici ci sono gli ologrammi: il calendario letto lì li fermava. Il primo giro è il prossimo
                if UIApplication.shared.applicationState == .active, !Jarvis.unico().avvioInCorso {
                    self.scadenzaReazione()                                       // 14.0 (16): nessuna frase in 60 s
                    if Date().timeIntervalSince(self.ultimoControllo) >= 60 {
                        self.ultimoControllo = Date()
                        self.controllaBatteria()
                        await self.controllaImpegni()
                        await self.controllaDomani()                      // 14 nov: la sera, il primo impegno di domani mattina
                    }
                    if Date().timeIntervalSince(self.ultimaPreparazione) >= 300 {   // 13.1 (2): la voce delle notifiche, pronta prima
                        self.ultimaPreparazione = Date()
                        // 13.2 (debug): a parte, così lo scaricamento della voce non fa aspettare le iniziative di questo giro
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            await AvvisiVoce.prepara(await self.avvisiFuori(perPreparare: true).map(\.testo))
                        }
                    }
                    self.consegna()
                }
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    /// JARVIS dietro: il giro si ferma e gli impegni con un luogo diventano notifiche all'ora di uscire (iOS concede qualche secondo).
    func ferma() {
        giro?.cancel()
        giro = nil
        inReazione = nil                                                  // 14.0 (16): è uscito dall'app, non è un «ignorato»
        attesaPausa?.cancel()
        let compito = CompitoSfondo()
        compito.id = UIApplication.shared.beginBackgroundTask(withName: "jarvis-iniziativa") { compito.chiudi() }
        Task { @MainActor [weak self] in
            await self?.programmaNotificheImpegni()
            compito.chiudi()
        }
    }

    /// Una pausa nel dialogo (JARVIS ha finito di parlare): appena il seguito si chiude e nessuno parla, è il momento.
    func pausa() {
        guard !coda.isEmpty else { return }
        attesaPausa?.cancel()
        attesaPausa = Task { @MainActor [weak self] in
            for _ in 0..<8 {
                try? await Task.sleep(for: .seconds(2))
                guard let self, !Task.isCancelled, !self.coda.isEmpty else { return }
                if self.consegna() { return }
            }
        }
    }

    // MARK: Gli impegni

    private func controllaImpegni() async {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        let ora = Date()
        let eventi = calendario.events(matching: calendario.predicateForEvents(withStart: ora, end: ora.addingTimeInterval(7200), calendars: nil))
            .filter { !$0.isAllDay && $0.startDate > ora.addingTimeInterval(240) }
            .sorted { $0.startDate < $1.startDate }
        await controllaUscite(Array(eventi.prefix(3)))                   // 14 nov: pioggia e batteria prima di uscire
        for e in eventi.prefix(3) {
            let chiave = Iniziativa.chiave(e)
            guard dette[chiave] == nil, !coda.contains(where: { $0.chiave == chiave }) else { continue }
            let titolo = Iniziativa.titolo(e)
            let viaggio = await self.viaggio(verso: e, chiave: chiave)
            let adesso = Date()                                         // il viaggio può aver chiesto qualche secondo
            let mancano = e.startDate.timeIntervalSince(adesso)
            let quandoDirlo: Date
            if let v = viaggio, v.secondi >= 180 { quandoDirlo = e.startDate.addingTimeInterval(-v.secondi - 900) }   // 5' di margine, 10' prima di uscire
            else if viaggio != nil { quandoDirlo = e.startDate.addingTimeInterval(-900) }                           // è qui vicino: un quarto d'ora prima
            else { quandoDirlo = e.startDate.addingTimeInterval(-1800) }                                             // senza luogo: mezz'ora prima
            guard adesso >= quandoDirlo else { continue }
            let partenza = viaggio.map { e.startDate.addingTimeInterval(-$0.secondi - 300) }
            let urgente = partenza.map { $0.timeIntervalSince(adesso) < 300 } ?? (mancano < 900)
            coda.append(Avviso(chiave: chiave, tipo: .impegno, frase: Iniziativa.fraseImpegno(titolo: titolo, mancano: mancano, viaggio: viaggio),
                               urgente: urgente, scade: e.startDate))
            // FILO subito, anche se la voce aspetta: l'impegno, fra quanto, il viaggio
            // (niente « · »: in FILO l'Agenda va a capo lì, un impegno per riga) «17:30 Dentista — fra 40 min, in auto 25 min, traffico»
            var riga = "\(Iniziativa.orario(e.startDate)) \(titolo) — fra \(Iniziativa.minutiBrevi(mancano))"
            if let v = viaggio, v.secondi >= 180 {
                riga += ", \(v.aPiedi ? "a piedi" : "in auto") \(Int((v.secondi / 60).rounded())) min" + (v.traffico ? ", traffico" : "")
            }
            Filo.condiviso.mostra("iniz:" + chiave, titolo: "Agenda", riga: String(riga.prefix(90)), sezione: "Briefing", dura: 6)
            Filo.condiviso.metti(CosaFilo(chiave: "imp:" + chiave, tipo: "impegno", nomi: ["impegno", "appuntamento"], titolo: titolo,
                                          riga: riga, detto: "l'impegno delle \(Iniziativa.orario(e.startDate))",
                                          daMandare: "\(titolo) alle \(Iniziativa.orario(e.startDate)).", sezione: "Briefing"))
            Regia.condivisa.evento("iniziativa: \(riga)")
        }
    }

    // MARK: 14 nov · le iniziative nuove (il signore: «trova iniziative intelligenti ed utili»; «deve parlare anche quando l'app è
    // aperta e non sto facendo niente»). Ognuna una volta sola, nella tab subito e a voce appena è libero.

    /// PIOGGIA PRIMA DI USCIRE e BATTERIA E USCITA: per gli impegni con un luogo, quando all'ora di uscire mancano fra 20 e 90 minuti.
    /// «Sir, per il dentista esce verso le 11: a quell'ora è prevista pioggia, l'ombrello.» · «Sir, esce fra un'ora col 25 per cento:
    /// lo metterei in carica adesso.»
    private func controllaUscite(_ eventi: [EKEvent]) async {
        for e in eventi {
            let chiave = Iniziativa.chiave(e)
            guard let v = await viaggio(verso: e, chiave: chiave) else { continue }      // senza luogo non si esce
            let uscita = e.startDate.addingTimeInterval(-max(v.secondi, 0) - 300)
            let fra = uscita.timeIntervalSinceNow
            guard fra >= 1200, fra <= 5400 else { continue }
            let titolo = Iniziativa.titolo(e)
            if dette["pioggia:" + chiave] == nil, !coda.contains(where: { $0.chiave == "pioggia:" + chiave }),
               let p = await MeteoQui.pioggia(alle: uscita), p >= 50 {
                let frase = Battute.una("in.pioggia", [
                    "Sir, \(Iniziativa.per(titolo)) esce verso le \(Iniziativa.orario(uscita)): a quell'ora è prevista pioggia. L'ombrello.",
                    "Sir, quando esce \(Iniziativa.per(titolo)), verso le \(Iniziativa.orario(uscita)), piove: \(Battute.numero(p)) per cento. Prenda l'ombrello.",
                ])
                coda.append(Avviso(chiave: "pioggia:" + chiave, tipo: .pioggia, frase: frase, urgente: false, scade: uscita))
                Filo.condiviso.mostra("iniz:pioggia:" + chiave, titolo: "Meteo", riga: "Pioggia \(p)% alle \(Iniziativa.orario(uscita)) · ombrello",
                                      sezione: "Meteo", dura: 6)
                Regia.condivisa.evento("iniziativa: pioggia \(p)% all'uscita per \(titolo)")
            }
            let d = UIDevice.current
            // una volta ogni due ore al massimo, anche con più impegni vicini
            let gia = coda.contains(where: { $0.tipo == .uscita }) || dette.contains { $0.key.hasPrefix("uscita:") && Date().timeIntervalSince($0.value) < 7200 }
            if !gia, d.isBatteryMonitoringEnabled,
               d.batteryLevel >= 0, d.batteryState != .charging, d.batteryState != .full {
                let b = Int((d.batteryLevel * 100).rounded())
                guard b <= 30, b > 10 else { continue }                    // al 10% ci pensa già l'avviso della batteria
                let frase = Battute.una("in.uscita", [
                    "Sir, esce fra \(Iniziativa.minutiDetti(fra)) col \(Battute.numero(b)) per cento: lo metterei in carica adesso.",
                    "Sir, fra \(Iniziativa.minutiDetti(fra)) esce \(Iniziativa.per(titolo)) e la batteria è al \(Battute.numero(b)) per cento. Meglio caricarlo.",
                ])
                coda.append(Avviso(chiave: "uscita:" + chiave, tipo: .uscita, frase: frase, urgente: false, scade: uscita))
                Filo.condiviso.mostra("iniz:uscita:" + chiave, titolo: "Batteria", riga: "\(b)% · esce alle \(Iniziativa.orario(uscita))",
                                      sezione: "Batteria", dura: 6, icona: "battery.25percent")
            }
        }
    }

    /// DOMANI MATTINA: la sera (fra le 21 e le 22:30), se domani c'è un impegno prima delle 10:30, una volta: «Sir, domani alle 9 ha
    /// la riunione: per esserci deve uscire verso le 8:20.» (col viaggio di adesso, se l'impegno ha un luogo).
    private func controllaDomani() async {
        let cal = Calendar.current
        let ora = Date()
        let h = cal.component(.hour, from: ora), m = cal.component(.minute, from: ora)
        guard h == 21 || (h == 22 && m <= 30), EKEventStore.authorizationStatus(for: .event) == .fullAccess,
              let domani = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: ora)),
              let fino = cal.date(bySettingHour: 10, minute: 30, second: 0, of: domani) else { return }
        let chiave = "domani:" + Iniziativa.giorno(domani)
        guard dette[chiave] == nil, !coda.contains(where: { $0.chiave == chiave }) else { return }
        let eventi = calendario.events(matching: calendario.predicateForEvents(withStart: domani, end: fino, calendars: nil))
            .filter { !$0.isAllDay }.sorted { $0.startDate < $1.startDate }
        guard let e = eventi.first else { return }
        let titolo = Iniziativa.titolo(e)
        var frase = "Sir, domani alle \(Iniziativa.orario(e.startDate)) ha \(Iniziativa.articolato(titolo))"
        var riga = "Domani \(Iniziativa.orario(e.startDate)) \(titolo)"
        if let v = await viaggio(verso: e, chiave: Iniziativa.chiave(e)), v.secondi >= 180 {
            let uscita = e.startDate.addingTimeInterval(-v.secondi - 300)
            frase += ": per esserci deve uscire verso le \(Iniziativa.orario(uscita))."
            riga += " — uscire alle \(Iniziativa.orario(uscita))"
        } else {
            frase += "."
        }
        coda.append(Avviso(chiave: chiave, tipo: .domani, frase: frase, urgente: false, scade: ora.addingTimeInterval(5400)))
        Filo.condiviso.mostra("iniz:domani", titolo: "Agenda", riga: String(riga.prefix(90)), sezione: "Briefing", dura: 6)
    }

    /// «per il dentista», «per la riunione»; un titolo che non è un nome comune fra le virgolette («per «Marco»»).
    private static func per(_ titolo: String) -> String {
        let a = articolato(titolo)
        return a.hasPrefix("in agenda") ? "per «\(titolo)»" : "per " + a
    }

    private static func giorno(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    // MARK: La batteria (come nel mockup: «Batteria al 18 per cento, Sir: la metterei in carica.»)

    /// Sotto il 20% e staccato dalla corrente: una volta sola, e di nuovo al 10%, finché non torna in carica. 14 nov (il signore:
    /// «la batteria si vedesse nella tab, con un'icona»): anche nella tab, col simbolo della batteria, subito.
    private func controllaBatteria() {
        let d = UIDevice.current
        guard d.isBatteryMonitoringEnabled, d.batteryLevel >= 0 else { return }
        if d.batteryState == .charging || d.batteryState == .full {
            dette["batteria20"] = nil; dette["batteria10"] = nil
            _ = Filo.condiviso.togli("iniz:batteria")      // 14.0 (36): in carica, l'avviso esce dalla 3V (dalla 31 non scade da solo)
            // 14.0 (16): messo in carica entro un quarto d'ora dal consiglio (batteria o batteria prima di uscire): +1, una volta
            if let c = caricaDopo, Date().timeIntervalSince(c.quando) <= 900 { segna(c.consiglio, 1, "fatto") }
            caricaDopo = nil
            return
        }
        let p = Int((d.batteryLevel * 100).rounded())
        let soglia = p <= 10 ? "batteria10" : p <= 20 ? "batteria20" : nil
        guard let soglia, dette[soglia] == nil, !coda.contains(where: { $0.chiave == soglia }) else { return }
        if soglia == "batteria10" { dette["batteria20"] = Date() }               // al 10% la frase del 20% non serve più
        Filo.condiviso.mostra("iniz:batteria", titolo: "Batteria", riga: "\(p)% · " + (p <= 10 ? "da caricare subito" : "da caricare"),
                              sezione: "Batteria", dura: 6, icona: p <= 10 ? "battery.0percent" : "battery.25percent")
        let frase = p <= 10
            ? Battute.una("in.batt10", ["Sir, siamo al \(Battute.numero(p)) per cento: lo metterei in carica adesso.", "Batteria al \(Battute.numero(p)) per cento, Sir. Ormai è urgente."])
            : Battute.una("in.batt", ["Batteria al \(Battute.numero(p)) per cento, Sir: la metterei in carica.", "Sir, siamo al \(Battute.numero(p)) per cento. Meglio caricarlo adesso."])
        coda.append(Avviso(chiave: soglia, tipo: .batteria, frase: frase, urgente: false, scade: Date().addingTimeInterval(1800)))
    }

    private static func chiave(_ e: EKEvent) -> String {
        "evento:" + (e.eventIdentifier ?? e.title ?? "") + "@\(Int(e.startDate.timeIntervalSince1970))"
    }

    private static func titolo(_ e: EKEvent) -> String {
        let t = (e.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "un impegno" : t
    }

    /// Il viaggio verso l'impegno (nil: senza luogo, o Apple Mappe non risponde), al massimo ogni 5 minuti per impegno.
    private func viaggio(verso e: EKEvent, chiave: String) async -> Viaggio? {
        if let v = viaggi[chiave], Date().timeIntervalSince(v.calcolato) < 300 { return v.viaggio }
        var calcolato: Viaggio?
        if let dove = await destinazione(e) { calcolato = await tempoDiViaggio(a: dove) }
        viaggi[chiave] = (Date(), calcolato)
        return calcolato
    }

    /// Dove va l'impegno: il luogo del calendario (coordinate se ci sono, se no l'indirizzo cercato in Apple Mappe).
    private func destinazione(_ e: EKEvent) async -> CLLocationCoordinate2D? {
        if let g = e.structuredLocation?.geoLocation { return g.coordinate }
        guard let testo = e.location?.trimmingCharacters(in: .whitespacesAndNewlines), testo.count >= 4 else { return nil }
        if let c = Iniziativa.luoghi[testo] { return c }
        let q = MKLocalSearch.Request()
        q.naturalLanguageQuery = testo
        guard let c = try? await MKLocalSearch(request: q).start().mapItems.first?.placemark.coordinate else { return nil }
        Iniziativa.luoghi[testo] = c
        return c
    }

    /// Quanto ci vuole da qui: a piedi se è vicino (fino a 20 minuti), se no in auto col traffico di adesso (Apple Mappe).
    private func tempoDiViaggio(a: CLLocationCoordinate2D) async -> Viaggio? {
        guard let p = await Posizione.attuale(), let lat = p["lat"] as? Double, let lon = p["lon"] as? Double else { return nil }
        let da = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        if let piedi = await DatiTravel.aPiedi(da: da, a: a), piedi.secondi <= 1200 {
            return Viaggio(secondi: piedi.secondi, metri: piedi.metri, aPiedi: true)
        }
        let r = MKDirections.Request()
        r.source = MKMapItem(placemark: MKPlacemark(coordinate: da))
        r.destination = MKMapItem(placemark: MKPlacemark(coordinate: a))
        r.transportType = .automobile
        r.departureDate = Date()
        guard let eta = try? await MKDirections(request: r).calculateETA() else { return nil }
        return Viaggio(secondi: eta.expectedTravelTime, metri: eta.distance, aPiedi: false)
    }

    // MARK: I messaggi

    /// Un messaggio appena arrivato (l'automazione di Comandi, RegistroMessaggi). Con JARVIS dietro ci pensa iOS.
    func messaggio(_ v: VoceRegistro) {
        guard UIApplication.shared.applicationState == .active else { return }
        let parlavamo = inConversazione?() ?? false
        let testo = (v.testo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        Filo.condiviso.mostra("iniz:msg:" + v.id.uuidString, titolo: "Messaggi", riga: String("\(Filo.detto(v.nome)): \(testo)".prefix(90)),
                              sezione: "Messaggi", suono: false)          // il suono l'ha già fatto iOS
        coda.append(Avviso(chiave: "msg:" + v.id.uuidString, tipo: .messaggio, frase: "", urgente: false,
                           scade: Date().addingTimeInterval(360), voce: v, mentreParlavamo: parlavamo))
        pausa()
    }

    // MARK: I comandi a voce (come nel mockup)

    /// 14.0 (22) (7 dic, il signore: «mi devo concentrare niente distrazioni per un'ora» andava al cervello, che rispondeva «un'ora di
    /// silenzio» senza poterlo fare): chiedere di concentrarsi o di non essere disturbato vale come «non ora». Solo frasi corte e senza
    /// un messaggio da mandare, così «scrivi a Matteo che mi devo concentrare» o una domanda lunga vanno al cervello come prima.
    static func chiedeConcentrazione(_ nuda: String) -> Bool {
        let parole = nuda.split(separator: " ")
        guard parole.count <= 10 else { return false }
        if ["scrivi", "scrivigli", "scrivile", "manda", "mandagli", "mandale", "messaggio", "rispondi", "dille", "digli"].contains(where: { p in parole.contains { $0 == p } }) { return false }
        return ["niente distrazioni", "nessuna distrazione", "non disturbarmi", "non mi disturbare", "devo concentrarmi",
                "mi devo concentrare", "fammi concentrare", "lasciami concentrare"].contains { nuda.contains($0) }
    }

    /// Gli ordini che capiscono le iniziative da sole.
    enum Ordine { case comeVanno, nonOra, basta, notificheVia, notificheSi, riprendi }

    /// Che ordine è questa frase (nil: non è delle iniziative), senza fare niente. 1 gen 2027: lo chiede anche la risposta anticipata: a ogni
    /// «non ora» il cervello ne preparava una, pagata e buttata.
    static func ordine(_ frase: String) -> Ordine? {
        let n = Regia.paroleComando(frase).joined(separator: " ")
        if ["come vanno le iniziative", "come vanno le tue iniziative", "come stanno le iniziative", "a che punto sono le iniziative"].contains(n) { return .comeVanno }
        // 14.0 (16): paroleComando toglie l'«ora» finale («non ora» → «non»): il comando non scattava mai e la frase andava al cervello
        let nuda = FineFrase.paroleNude(frase).joined(separator: " ")
        if n == "non ora" || nuda == "non ora" || nuda == "non adesso" || chiedeConcentrazione(nuda) { return .nonOra }
        if ["basta iniziative", "basta le iniziative", "basta proposte", "basta le proposte", "niente iniziative", "niente piu iniziative"].contains(n) { return .basta }
        // 13.1 (2): le notifiche con la voce fuori dall'app (AvvisiVoce): «niente notifiche oggi», «riaccendi le notifiche»
        if ["niente notifiche oggi", "niente notifiche", "nessuna notifica oggi", "basta notifiche", "basta notifiche oggi", "stop notifiche",
            "niente avvisi oggi", "niente avvisi", "basta avvisi oggi"].contains(n) { return .notificheVia }
        if ["riaccendi le notifiche", "riattiva le notifiche", "rimetti le notifiche", "riaccendi gli avvisi", "riattiva gli avvisi", "notifiche si"].contains(n) { return .notificheSi }
        if ["riprendi le iniziative", "riattiva le iniziative", "rimetti le iniziative", "riprendi le proposte", "riattiva le proposte",
            "rimetti le proposte", "iniziative si"].contains(n) { return .riprendi }
        return nil
    }

    /// «Non ora», «basta iniziative», «riprendi le iniziative»: la battuta di JARVIS (nil: non è un comando delle iniziative).
    func comando(_ frase: String) -> String? {
        switch Self.ordine(frase) {
        case .comeVanno:
            Regia.condivisa.evento("iniziative: i punteggi")
            return comeVanno()
        case .nonOra:
            pausaFino = Date().addingTimeInterval(3600)
            coda.removeAll { !$0.urgente && $0.tipo == .messaggio }
            Regia.condivisa.evento("iniziative: zitto per un'ora")
            return Battute.una("nonOra", ["Come vuole: per un'ora niente iniziative.", "Ricevuto, Sir. Per un'ora me ne sto buono.", "Silenzio per un'ora, Sir."])
        case .basta:
            spente = true
            coda.removeAll()
            Regia.condivisa.evento("iniziative spente")
            return "Va bene, Sir: niente più iniziative. Quando le rivuole, me lo dica."
        case .notificheVia:
            AvvisiVoce.spegniOggi()
            Regia.condivisa.evento("notifiche spente fino a domattina")
            return "Niente notifiche fino a domattina, Sir. Qui dentro le parlo come sempre."
        case .notificheSi:
            AvvisiVoce.riaccendi()
            Regia.condivisa.evento("notifiche riaccese")
            return "Notifiche riaccese, Sir."
        case .riprendi:
            spente = false
            pausaFino = .distantPast
            Regia.condivisa.evento("iniziative accese")
            return Battute.una("riprendo", ["Bentornate. Solo cose utili, promesso.", "Iniziative di nuovo accese, Sir: poche e utili."])
        case nil:
            return nil
        }
    }

    // MARK: - 14.0 (16) · IL PUNTEGGIO (il signore, 5–6 dic: «autoimparante, una entra e una esce, come la memoria umana»)
    // Ogni consiglio ha un punteggio da 0 a 10 che parte da 5 e impara da come il signore reagisce. La prima frase entro 60 s dopo il
    // consiglio decide: un sì, un grazie o una frase sul tema +1; un «no» −1; «non ora» −2 (e zitto un'ora, come prima); un'altra
    // frase: niente. Nessuna frase in 60 s: −0,5 (ignorato). Messo in carica entro un quarto d'ora: +1. Sotto 3 il consiglio resta
    // solo scritto (FILO). Una entra, una esce: al massimo 6 tipi con la voce; uno nuovo entrerà in prova e prenderà la voce solo
    // superando il più debole. Ogni consiglio e ogni reazione vanno nel registro, che arriva al cervello coi tempi del turno.

    enum Consiglio: String, CaseIterable {
        case batteria, pioggia, uscita, domani, abitudini
        var nome: String {
            switch self {
            case .batteria: return "batteria"
            case .pioggia: return "pioggia"
            case .uscita: return "batteria prima di uscire"
            case .domani: return "domani mattina"
            case .abitudini: return "abitudini"
            }
        }
        /// Le parole che dicono «sto rispondendo proprio a questo».
        var tema: [String] {
            switch self {
            case .batteria, .uscita: return ["carica", "caricabatterie", "caricatore", "batteria"]
            case .pioggia: return ["ombrello", "piove", "pioggia", "piovera"]
            case .domani: return ["domani", "sveglia", "riunione", "appuntamento"]
            case .abitudini: return ["metti", "mettila", "mettilo", "apri", "aprila", "aprilo"]
            }
        }
    }
    static let sogliaVoce = 3.0
    static let postiVoce = 6
    private var tuttiPunti: [String: Double] = (UserDefaults.standard.dictionary(forKey: "iniziativa.punti") as? [String: Double]) ?? [:] {
        didSet { UserDefaults.standard.set(tuttiPunti, forKey: "iniziativa.punti") }
    }
    /// Il consiglio appena detto aspetta la prima frase del signore (60 s).
    private var inReazione: (consiglio: Consiglio, quando: Date)?
    /// Il consiglio della batteria appena detto: se la mette in carica entro un quarto d'ora, l'ha fatto.
    private var caricaDopo: (consiglio: Consiglio, quando: Date)?
    /// Il registro da mandare al cervello (al massimo 60 righe in attesa).
    private var registro: [[String: Any]] = (UserDefaults.standard.array(forKey: "iniziativa.registro") as? [[String: Any]]) ?? [] {
        didSet { UserDefaults.standard.set(registro, forKey: "iniziativa.registro") }
    }

    func punti(_ c: Consiglio) -> Double { tuttiPunti[c.rawValue] ?? 5 }

    /// Ha la voce: punteggio almeno 3 e fra i primi 6.
    func aVoce(_ c: Consiglio) -> Bool {
        let ordine = Consiglio.allCases.sorted { punti($0) > punti($1) }
        return punti(c) >= Iniziativa.sogliaVoce && (ordine.firstIndex(of: c) ?? 0) < Iniziativa.postiVoce
    }

    /// Un consiglio detto a voce: apre la finestra della reazione (e, per la batteria, quella del «messo in carica»).
    func detto(_ c: Consiglio) {
        if let r = inReazione { segna(r.consiglio, -0.5, "ignorata") }   // un altro consiglio prima della risposta: il primo è passato
        inReazione = (c, Date())
        if c == .batteria || c == .uscita { caricaDopo = (c, Date()) }
        registra(c, "detta")
    }

    /// La prima frase del signore dopo un consiglio (Regia.subito, prima di tutto il resto): il punteggio impara.
    func reazione(_ frase: String) {
        guard let r = inReazione else { return }
        inReazione = nil
        guard Date().timeIntervalSince(r.quando) <= 60 else { segna(r.consiglio, -0.5, "ignorata"); return }
        // le parole come dette (senza «Jarvis»): paroleComando toglierebbe «grazie», «ok» e anche l'«ora» di «non ora»
        let parole = FineFrase.paroleNude(frase)
        let n = parole.joined(separator: " ")
        if n.hasPrefix("non ora") || n.hasPrefix("non adesso") {
            segna(r.consiglio, -2, "non_ora")
        } else if ["no", "no grazie", "lascia stare", "lascia perdere", "non serve", "non mi serve", "non importa"].contains(n) {
            segna(r.consiglio, -1, "no")
        } else if Regia.eAssenso(frase) || ["grazie", "ok", "okay", "perfetto", "giusto", "bravo", "ottimo"].contains(parole.first ?? "")
                    || n.hasPrefix("va bene") || n.hasPrefix("d accordo") || parole.contains(where: { r.consiglio.tema.contains($0) }) {
            segna(r.consiglio, 1, "si")
        } else {
            registra(r.consiglio, "altro")
        }
    }

    /// Nessuna frase in 60 s dopo il consiglio: ignorato (−0,5). Lo guarda il giro, ogni 20 s.
    private func scadenzaReazione() {
        guard let r = inReazione, Date().timeIntervalSince(r.quando) > 60 else { return }
        inReazione = nil
        segna(r.consiglio, -0.5, "ignorata")
    }

    private func segna(_ c: Consiglio, _ delta: Double, _ reazione: String) {
        let nuovo = min(10, max(0, ((punti(c) + delta) * 2).rounded() / 2))
        tuttiPunti[c.rawValue] = nuovo
        registra(c, reazione)
        Regia.condivisa.evento("iniziativa \(c.nome): \(reazione) → \(Iniziativa.puntiScritti(nuovo))\(aVoce(c) ? "" : ", da adesso solo scritta")")
    }

    /// Una riga del registro: tipo, ora, reazione, punteggio dopo.
    private func registra(_ c: Consiglio, _ reazione: String) {
        var r = registro
        r.append(["t": c.rawValue, "q": ISO8601DateFormatter().string(from: Date()), "r": reazione, "p": punti(c)])
        registro = Array(r.suffix(60))
    }

    /// Le righe del registro da mandare al cervello con la prossima richiesta (al massimo 30: il cervello ne tiene 4.000 caratteri).
    func registroDaMandare() -> [[String: Any]]? {
        guard !registro.isEmpty else { return nil }
        let pezzo = Array(registro.prefix(30))
        registro = Array(registro.dropFirst(pezzo.count))
        return pezzo
    }

    /// «Come vanno le iniziative?»: i punteggi su dieci, detti dal telefono.
    private func comeVanno() -> String {
        let ordine = Consiglio.allCases.sorted { punti($0) > punti($1) }
        let elenco = ordine.map { "\($0.nome) \(Iniziativa.puntiDetti(punti($0)))" }.joined(separator: ", ")
        let zitte = ordine.filter { !aVoce($0) }.map(\.nome)
        let coda = zitte.isEmpty ? "Tutte a voce." : "Per ora solo scritt\(zitte.count > 1 ? "e" : "a"): \(zitte.joined(separator: " e "))."
        return "Su dieci: \(elenco). \(coda)"
    }

    static func puntiDetti(_ p: Double) -> String {
        Battute.numero(Int(p)) + (p - Double(Int(p)) >= 0.5 ? " e mezzo" : "")
    }
    static func puntiScritti(_ p: Double) -> String {
        p == p.rounded() ? String(Int(p)) : String(format: "%.1f", p).replacingOccurrences(of: ".", with: ",")
    }

    // MARK: Quando dirlo

    /// Dice la prossima cosa, se può adesso (le scadute si buttano). Vero se l'ha detta.
    @discardableResult
    func consegna() -> Bool {
        coda.removeAll { $0.scade < Date() }
        guard !coda.isEmpty else { return false }
        guard !tace else { return false }                               // «non ora», «basta iniziative»: solo FILO
        let ora = Calendar.current.component(.hour, from: Date())
        let notte = ora >= 23 || ora < 7
        // prima quello che non può aspettare
        guard let k = coda.firstIndex(where: \.urgente) ?? coda.indices.first else { return false }
        let a = coda[k]
        if a.tipo == .messaggio, aspettaSi?() == true { return false }   // 14 nov: un «sì» detto dopo sarebbe di chi?
        // 14.0 (16): un consiglio col punteggio sotto la soglia (o fuori dai posti con la voce) resta solo scritto: FILO l'ha già mostrato
        if let c = a.tipo.consiglio, !aVoce(c) {
            coda.remove(at: k)
            segnaDetta(a.chiave)
            registra(c, "scritta")
            Regia.condivisa.evento("iniziativa solo scritta (\(c.nome), punteggio \(Iniziativa.puntiScritti(punti(c))))")
            return false
        }
        if a.urgente {
            guard libero?(true) == true else { return false }
        } else {
            guard !notte, !tastieraSu, libero?(false) == true, Date().timeIntervalSince(ultimaDetta) > 20 else { return false }
            if a.tipo != .messaggio, Date().timeIntervalSince(ultimoImpegnoDetto) < 240 { return false }
        }
        let frase: String
        if a.tipo == .messaggio {
            let tutti = coda.filter { $0.tipo == .messaggio }
            coda.removeAll { $0.tipo == .messaggio }
            frase = fraseMessaggi(tutti)
        } else {
            coda.remove(at: k)
            frase = a.frase
            ultimoImpegnoDetto = Date()
            if a.tipo == .impegno { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["iniziativa." + a.chiave]) }
        }
        segnaDetta(a.chiave)
        ultimaDetta = Date()
        guard !frase.isEmpty else { return false }
        Regia.condivisa.evento("JARVIS di sua iniziativa: «\(frase.count > 120 ? String(frase.prefix(120)) + "…" : frase)»")
        parla?(frase)
        if let c = a.tipo.consiglio { detto(c) }                         // 14.0 (16): la prima frase dopo decide
        return true
    }

    private func segnaDetta(_ chiave: String) {
        dette[chiave] = Date()
        dette = dette.filter { Date().timeIntervalSince($0.value) < 86_400 }
        UserDefaults.standard.set(dette, forKey: "iniziativa.dette")
    }

    /// «Sir, le ha scritto Bea: «Arrivo alle nove».» · «Sir, mentre parlavamo le ha scritto la mamma. Glielo leggo?» ·
    /// «Sir, le hanno scritto Bea e Marco. Glieli leggo?» Il messaggio entra nel filo: «rispondile che…», «leggimelo» funzionano.
    private func fraseMessaggi(_ lista: [Avviso]) -> String {
        let voci = lista.compactMap(\.voce).sorted { $0.quando < $1.quando }
        guard let ultima = voci.last else { return "" }
        let mentre = lista.contains(where: \.mentreParlavamo) ? "mentre parlavamo " : ""
        for v in voci { Filo.condiviso.metti(Insieme.cosaMessaggio(v)) }
        Filo.condiviso.persona(ultima.nome)
        var nomi: [String] = []
        for v in voci where !nomi.contains(v.nome) { nomi.append(v.nome) }
        let chi = nomi.map { Iniziativa.mittente($0) }
        if voci.count == 1 {
            let t = (ultima.testo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if t.isEmpty { return "Sir, \(mentre)le ha scritto \(chi[0])." }
            if t.count <= 120 { return "Sir, \(mentre)le ha scritto \(chi[0]): «\(t)»" }
            proponiLettura(voci, frase: "Glielo leggo?")
            return "Sir, \(mentre)le ha scritto \(chi[0]). Glielo leggo?"
        }
        proponiLettura(voci, frase: "Glieli leggo?")
        if nomi.count == 1 { return "Sir, \(mentre)\(chi[0]) le ha scritto \(Battute.numero(voci.count)) messaggi. Glieli leggo?" }
        let elenco = chi.count == 2 ? "\(chi[0]) e \(chi[1])" : chi.dropLast().joined(separator: ", ") + " e " + (chi.last ?? "")
        return "Sir, \(mentre)le hanno scritto \(elenco). Glieli leggo?"
    }

    /// Un sì nei 45 secondi dopo la domanda li legge (Regia.proposta, senza cervello).
    private func proponiLettura(_ voci: [VoceRegistro], frase: String) {
        let letti = voci.map { v in
            Iniziativa.maiuscola(Iniziativa.mittente(v.nome)) + ": «" + (v.testo ?? "").trimmingCharacters(in: .whitespacesAndNewlines) + "»"
        }
        let testo = letti.joined(separator: " ")
        let leggi: @MainActor () async -> String? = { testo }
        Regia.condivisa.proposta = (frase, Date(), leggi)
    }

    /// Il mittente detto: «Bea», «la mamma»; un numero che non è in rubrica non si legge cifra per cifra.
    private static func mittente(_ nome: String) -> String {
        nome.filter(\.isNumber).count >= 6 ? "un numero che non è in rubrica" : Filo.detto(nome)
    }

    /// «la mamma» → «La mamma» (all'inizio della lettura).
    private static func maiuscola(_ s: String) -> String { (s.first.map { String($0).uppercased() } ?? "") + s.dropFirst() }

    // MARK: Con JARVIS dietro: le notifiche

    /// 13.1 (2) (AvvisiVoce, mockup FUORI): le notifiche di JARVIS dietro hanno la sua voce e sono solo per le cose importanti.
    /// L'impegno con un luogo delle prossime 4 ore all'ora di uscire meno dieci minuti (col viaggio di adesso), con la pioggia a
    /// quell'ora nella stessa frase; un sì rimasto in sospeso, dopo due ore. Al massimo 3 al giorno, mai fra le 23 e le 7, mai
    /// con «niente notifiche oggi»; l'impegno è «sensibile al tempo» (passa le concentrazioni che lo permettono), il resto no.
    /// Arrivano anche all'Apple Watch (se lo specchio è acceso: lì scritte, senza voce).
    private func programmaNotificheImpegni() async {
        let centro = UNUserNotificationCenter.current()
        let inizio = Date()
        for a in await avvisiFuori(perPreparare: false) {
            guard AvvisiVoce.permesso(a.quando), AvvisiVoce.posto(a.quando, id: a.id), a.quando > Date().addingTimeInterval(30) else { continue }
            let c = UNMutableNotificationContent()
            c.title = "JARVIS"
            c.body = a.testo
            // 13.2 (debug): iOS concede circa 30 secondi andando dietro: la voce si scarica adesso solo nei primi 12 (di solito è
            // già pronta da prima); dopo, quella dell'iPhone
            c.sound = await AvvisiVoce.suono(per: a.testo, rete: Date().timeIntervalSince(inizio) < 12)
            c.interruptionLevel = a.urgente ? .timeSensitive : .active
            // 15.0 (16) · issue 42: toccata, JARVIS la ripete a voce e ascolta la risposta (prima «avviso»: si apriva e basta)
            c.userInfo = ["jarvis_azione": "leggi"]
            let scatto = UNTimeIntervalNotificationTrigger(timeInterval: max(a.quando.timeIntervalSinceNow, 1), repeats: false)
            guard (try? await centro.add(UNNotificationRequest(identifier: a.id, content: c, trigger: scatto))) != nil else { continue }
            AvvisiVoce.segna(a.id, a.quando)
        }
    }

    /// Le notifiche che servirebbero andando dietro adesso (le stesse frasi per preparare l'audio e per programmarle).
    /// `perPreparare`: ad app aperta, solo per l'audio (niente posto, niente sì in sospeso).
    func avvisiFuori(perPreparare: Bool) async -> [(id: String, testo: String, quando: Date, urgente: Bool)] {
        var out: [(id: String, testo: String, quando: Date, urgente: Bool)] = []
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
            let ora = Date()
            let eventi = calendario.events(matching: calendario.predicateForEvents(withStart: ora, end: ora.addingTimeInterval(4 * 3600), calendars: nil))
                .filter { !$0.isAllDay && $0.startDate > ora.addingTimeInterval(600) }
                .sorted { $0.startDate < $1.startDate }
            for e in eventi.prefix(3) {
                let chiave = Iniziativa.chiave(e)
                guard dette[chiave] == nil, let v = await viaggio(verso: e, chiave: chiave), v.secondi >= 180 else { continue }
                // l'ora di uscire a 5 minuti (le frasi restano uguali col traffico che cambia di poco: l'audio preparato vale)
                let uscitaVera = e.startDate.addingTimeInterval(-v.secondi - 300)
                let uscita = Date(timeIntervalSince1970: (uscitaVera.timeIntervalSince1970 / 300).rounded(.down) * 300)
                let quando = uscita.addingTimeInterval(-600)
                guard quando > Date().addingTimeInterval(30) else { continue }
                let minuti = max(5, Int((v.secondi / 300).rounded()) * 5)
                var testo = "Sir, alle \(Iniziativa.orario(e.startDate)) ha \(Iniziativa.articolato(Iniziativa.titolo(e))): esca verso le \(Iniziativa.orario(uscita)), "
                    + "\(v.aPiedi ? "a piedi" : "in auto") circa \(Battute.numero(minuti)) minuti."
                if let p = await pioggia(alle: uscita, chiave: chiave), p >= 50 { testo += " A quell'ora piove: prenda l'ombrello." }
                out.append((id: "iniziativa." + chiave, testo: testo, quando: quando, urgente: true))
            }
        }
        // un sì rimasto in sospeso (il piano a metà): fra due ore, una volta
        if !perPreparare, let titolo = Piano.condiviso.ultimoInAttesa?.titolo {
            let cosa = titolo.isEmpty ? "il lavoro di prima" : Iniziativa.articolato(titolo)
            let detto = cosa.hasPrefix("in agenda") ? "«\(titolo)»" : cosa
            out.append((id: "iniziativa.si", testo: "Sir, \(detto) aspetta ancora il suo sì.", quando: Date().addingTimeInterval(7200), urgente: false))
        }
        return out.sorted { $0.quando < $1.quando }
    }

    /// La pioggia all'ora di uscire (WeatherKit), tenuta un quarto d'ora per impegno.
    private func pioggia(alle uscita: Date, chiave: String) async -> Int? {
        if let p = pioggiaUscita[chiave], Date().timeIntervalSince(p.quando) < 900 { return p.pioggia }
        let p = await MeteoQui.pioggia(alle: uscita)
        pioggiaUscita[chiave] = (quando: Date(), pioggia: p)
        return p
    }

    /// Di nuovo davanti: le notifiche ancora da arrivare le sostituisce la voce; quelle già arrivate non si ripetono a voce.
    private func riprendiDaNotifiche() async {
        let centro = UNUserNotificationCenter.current()
        let arrivate = await centro.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix("iniziativa.") }
        for id in arrivate { segnaDetta(String(id.dropFirst("iniziativa.".count))) }
        let inArrivo = await centro.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("iniziativa.") }
        if !inArrivo.isEmpty { centro.removePendingNotificationRequests(withIdentifiers: inArrivo) }
        AvvisiVoce.togli(inArrivo)                                     // 13.1 (2): tolte prima di arrivare, non contano nei 3 al giorno
    }

    // MARK: Le parole

    /// «Sir, fra quaranta minuti ha il dentista. In auto, col traffico di adesso, ci vogliono venticinque minuti: le conviene uscire
    /// fra dieci minuti.» · «… e c'è traffico: …» · «Sir, fra mezz'ora ha la riunione.»
    static func fraseImpegno(titolo: String, mancano: TimeInterval, viaggio: Viaggio?) -> String {
        let prima = "Sir, fra \(minutiDetti(mancano)) ha \(articolato(titolo))"
        guard let v = viaggio, v.secondi >= 180 else {
            return prima + (viaggio != nil ? ", qui vicino." : ".")
        }
        let viaggioDetto = minutiDetti(max(60, v.secondi))
        let uscire = mancano - v.secondi - 300
        let seconda: String
        if v.aPiedi { seconda = "A piedi sono \(viaggioDetto)" }
        else if v.traffico { seconda = "In auto ci vogliono \(viaggioDetto)" }
        else { seconda = "In auto, col traffico di adesso, ci vogliono \(viaggioDetto)" }
        let uscita = uscire <= 60 ? ": è ora di uscire." : ": le conviene uscire fra \(minutiDetti(uscire))."
        return prima + (v.traffico ? " e c'è traffico. " : ". ") + seconda + uscita
    }

    /// «il dentista», «la riunione con Marco», «l'aperitivo», «lo studio»; un titolo che non è un nome comune resta com'è,
    /// fra le virgolette («ha in agenda «Marco»»).
    static func articolato(_ titolo: String) -> String {
        let parole = FineFrase.paroleNude(titolo)
        guard let prima = parole.first else { return "in agenda «\(titolo)»" }
        let comune = titolo.first?.isLowercase == true || generiImpegni.contains(prima) || Filo.generi[prima] != nil
        guard comune else { return "in agenda «\(titolo)»" }
        let t = (titolo.first.map { String($0).lowercased() } ?? "") + titolo.dropFirst()
        let g = Filo.generi[prima] ?? (prima.hasSuffix("a") || prima.hasSuffix("ione") ? "f" : "m")
        if let c = prima.first, "aeiou".contains(c) { return "l'" + t }
        if g.hasPrefix("f") { return "la " + t }
        let seconda = prima.dropFirst().first
        let lo = prima.hasPrefix("z") || prima.hasPrefix("gn") || prima.hasPrefix("ps") || prima.hasPrefix("x") || prima.hasPrefix("y")
            || (prima.hasPrefix("s") && seconda.map { !"aeiou".contains($0) } == true)
        return (lo ? "lo " : "il ") + t
    }
    private static let generiImpegni: Set<String> = ["dentista", "palestra", "riunione", "medico", "cena", "pranzo", "call", "aperitivo",
                                                     "colazione", "visita", "appuntamento", "incontro", "lezione", "allenamento", "volo",
                                                     "treno", "serata", "festa", "compleanno", "colloquio", "meeting", "studio", "parrucchiere"]

    /// «un minuto», «quaranta minuti», «un quarto d'ora», «mezz'ora», «tre quarti d'ora», «un'ora e un quarto», «due ore».
    static func minutiDetti(_ secondi: TimeInterval) -> String {
        let m = max(1, Int((secondi / 60).rounded()))
        switch m {
        case 1: return "un minuto"
        case 15: return "un quarto d'ora"
        case 30: return "mezz'ora"
        case 45: return "tre quarti d'ora"
        case 60: return "un'ora"
        case 75: return "un'ora e un quarto"
        case 90: return "un'ora e mezza"
        default: break
        }
        if m < 60 { return "\(Battute.numero(m)) minuti" }
        let h = m / 60, r = m % 60
        let ore = h == 1 ? "un'ora" : "\(Battute.numero(h)) ore"
        if r == 0 { return ore }
        return ore + " e " + (r == 1 ? "un minuto" : "\(Battute.numero(r)) minuti")
    }

    static func minutiBrevi(_ secondi: TimeInterval) -> String {
        let m = max(1, Int((secondi / 60).rounded()))
        return m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min"
    }

    static func orario(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }
}
#endif
