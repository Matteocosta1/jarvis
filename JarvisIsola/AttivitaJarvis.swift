import Foundation
import SwiftUI
import ActivityKit
import AppIntents

// MARK: - MARK X · DYNAMIC ISLAND (mockup approvato, build 32): l'attività di JARVIS fuori dall'app.
// Questo file è sia nell'app (che accende, aggiorna e spegne l'attività) sia nell'estensione JarvisIsola (che la disegna).
// TRAVEL: dopo «Avvisami», il conto alla rovescia per uscire e la linea da prendere. GUIDA: la guida a piedi di SATELLITE
// col telefono in tasca: la freccia, la via e i metri. 26 ott sera (sì del signore): REC (il Wiretap registra anche fuori
// dall'app), PIOGGIA (il radar, anche ad app chiusa). 12 nov (#16, il signore: «procedi»): VOCE, il dialogo che continua fuori
// dall'app (il disegno del mockup approvato della build 32, con Apri e Fine al posto di Muto e Fine).

nonisolated struct AttivitaJarvis: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        /// "travel", "guida", "rec", "pioggia", "voce" o "workshop".
        var tipo: String
        /// TRAVEL: quando uscire. PIOGGIA: quando comincia (il conto alla rovescia lo fa iOS, anche ad app chiusa).
        var esci: Date?
        /// TRAVEL: la sigla della prima linea («M1»), il suo colore (esadecimale) e l'ora del mezzo («19:27»).
        var sigla: String?
        var coloreSigla: String?
        var oraMezzo: String?
        /// GUIDA: la freccia della svolta (↱ ↰ ↑ ⚑), la via e i metri alla svolta.
        var freccia: String?
        var via: String?
        var metri: Int?
        /// La riga sotto, nell'isola grande: il percorso (TRAVEL), la svolta dopo e l'arrivo (GUIDA), la stanza (REC), i
        /// millimetri (PIOGGIA).
        var riga: String
        /// REC: da quando conta (già spostato delle pause) e, in pausa, i secondi registrati fin lì.
        var inizio: Date? = nil
        var pausaSecondi: Int? = nil
        /// VOCE (12 nov, #16): la fase del dialogo fuori dall'app, come la scritta sotto il reattore («LA ASCOLTO», «ELABORO»,
        /// «PARLO», «IN ATTESA»). La riga è quello che sente o quello che risponde.
        var fase: String? = nil
        /// WORKSHOP (30 dic): l'andamento di un lavoro, scritto dal server a ogni passo anche ad app chiusa (jarvis-app, `contenutoIsola`):
        /// la fase è la parola dell'isola stretta («CODICE», «10 SU 12», «PRONTA»), la riga «Magazzino · scrivo il codice», il segno il tipo
        /// del progetto, `male` se qualcosa non passa (arancione), i passi con «ok», «fa», «no» o vuoto.
        var segno: String? = nil
        var male: Bool? = nil
        var passi: [PassoIsola]? = nil
    }
    nonisolated struct PassoIsola: Codable, Hashable, Sendable {
        var t: String
        var s: String
    }
    /// Dove va: il luogo di SATELLITE (TRAVEL, GUIDA); «Wiretap» o «Radar» per le altre; WORKSHOP: l'id del progetto.
    var meta: String
}

/// I tasti dell'isola che non aprono l'app (Pausa, Stop, Ok, Basta avvisi, Ferma guida): li esegue l'app,
/// anche in sottofondo, senza che il signore debba tornare in JARVIS. Nell'estensione `esegui` resta vuoto.
@MainActor
enum ComandiIsola {
    static var esegui: ((String) -> Void)?
    /// 13.1 (2): il tasto Azione da bloccato (AscoltaDaBloccato): JARVIS ascolta senza aprirsi. Falso: non può (lo imposta Jarvis).
    static var ascoltaFuori: (() -> Bool)?
    /// 13.9 (4): il Wiretap sta registrando (il microfono è suo): il tasto Azione lo dice invece di fingere di ascoltare.
    static var wiretapRegistra: (() -> Bool)?
}

// niente «nonisolated» sul tipo: il @Parameter è una proprietà che cambia, e Swift 6 non lo permette (avviso di Xcode, 26 ott)
struct ComandoIsola: LiveActivityIntent {
    static let title: LocalizedStringResource = "Comando di JARVIS"
    @Parameter(title: "Azione") var azione: String

    init() {}
    init(_ azione: String) { self.azione = azione }

    func perform() async throws -> some IntentResult {
        let a = azione
        // 12.0 (11): «Fine» sull'isola VOCE la spegne qui, sempre: anche se iOS aveva chiuso JARVIS e l'app non la ricorda più
        if a == "finevoce" {
            for v in Activity<AttivitaJarvis>.activities where v.content.state.tipo == "voce" { await v.end(nil, dismissalPolicy: .immediate) }
        }
        await MainActor.run { ComandiIsola.esegui?(a) }
        // 30 dic: «Nascondi» sull'isola del Workshop la toglie sempre, anche se iOS aveva chiuso JARVIS (dopo: l'app legge da lì il progetto)
        if a == "nascondi" {
            for v in Activity<AttivitaJarvis>.activities where v.content.state.tipo == "workshop" { await v.end(nil, dismissalPolicy: .immediate) }
        }
        return .result()
    }
}

/// 12.0 (12) · B4: il controllo JARVIS nel Centro di Controllo, sulla schermata bloccata e sul tasto Azione (iOS 18): un tocco
/// apre JARVIS già in ascolto, senza cercare l'app. L'app lo riceve da `ComandiIsola` («ascolta»), come Siri e il tasto Azione.
struct ParlaDalControllo: AppIntent {
    nonisolated static var title: LocalizedStringResource { "Parla con JARVIS" }
    nonisolated static var description: IntentDescription { IntentDescription("Apre JARVIS già in ascolto.") }
    nonisolated static var openAppWhenRun: Bool { true }

    init() {}

    func perform() async throws -> some IntentResult {
        await MainActor.run { ComandiIsola.esegui?("ascolta") }
        return .result()
    }
}

/// 18 nov · 13.1 (2) · IL TASTO AZIONE DA BLOCCATO (mockup FUORI approvato dal signore). Il controllo «JARVIS · Ascolto» (iOS 18):
/// col telefono bloccato JARVIS ascolta senza sbloccare, risponde a voce e mostra l'isola VOCE già approvata (Apri e Fine); quello
/// che va guardato lo apre e lo trova aperto allo sblocco. È un intent di registrazione audio: iOS lo lascia partire da bloccato
/// solo con l'attività accesa (Jarvis.ascoltaDaFuori la accende subito). Il controllo «JARVIS» di prima resta com'era.
@available(iOS 18.0, *)
struct AscoltaDaBloccato: AudioRecordingIntent {
    nonisolated static var title: LocalizedStringResource { "JARVIS ascolta" }
    nonisolated static var description: IntentDescription { IntentDescription("JARVIS ascolta anche col telefono bloccato e risponde a voce.") }

    init() {}

    func perform() async throws -> some IntentResult {
        // 13.9 (4): col Wiretap aperto il microfono è suo: l'isola non dice «La ascolto» a vuoto
        if await MainActor.run(body: { ComandiIsola.wiretapRegistra?() ?? false }) { throw ErroreAscoltoFuori.wiretap }
        // JARVIS appena svegliato da iOS (era chiuso): gli si lasciano al massimo 3 secondi per esserci
        var partito: Bool?
        for _ in 0..<15 {
            partito = await MainActor.run { ComandiIsola.ascoltaFuori?() }
            if partito != nil { break }
            try? await Task.sleep(for: .milliseconds(200))
        }
        guard let partito else { throw ErroreAscoltoFuori.chiuso }
        guard partito else { throw ErroreAscoltoFuori.microfono }     // 13.2 (debug): il microfono spento a mano non è «JARVIS chiuso»
        return .result()
    }
}

/// Quello che iOS mostra se JARVIS non riesce ad ascoltare da bloccato.
nonisolated enum ErroreAscoltoFuori: Error, CustomLocalizedStringResourceConvertible {
    case chiuso, microfono, wiretap
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .wiretap: return "Il Wiretap sta registrando, Sir: il microfono è suo. Lo chiuda per parlarmi."
        case .chiuso: return "Apra JARVIS una volta, Sir: poi la ascolto anche da bloccato."
        case .microfono: return "Il microfono di JARVIS è spento, Sir: lo riaccenda toccando il reattore."
        }
    }
}

/// 30 dic (era in SezioneApp.swift, uguale): il segno di un tipo (APP, SITO, NEGOZIO, PORTFOLIO, PROGRAMMA, AUTOMAZIONE), come `SEGNO` del
/// mockup, su un quadro di 24. Qui perché lo disegnano sia l'app (righe, CREA, testata) sia l'isola del Workshop.
nonisolated enum DisegnoTipo {
    static func percorso(_ tipo: String, k: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * k, y: dy + y * k) }
        func spezzata(_ v: [(CGFloat, CGFloat)], chiusa: Bool = false) -> Path {
            var q = Path()
            q.move(to: p(v[0].0, v[0].1))
            for (x, y) in v.dropFirst() { q.addLine(to: p(x, y)) }
            if chiusa { q.closeSubpath() }
            return q
        }
        var d = Path()
        switch tipo {
        case "SITO":
            d.addEllipse(in: CGRect(x: dx + 3.5 * k, y: dy + 3.5 * k, width: 17 * k, height: 17 * k))
            d.move(to: p(3.5, 12)); d.addLine(to: p(20.5, 12))
            d.move(to: p(12, 3.5)); d.addCurve(to: p(12, 20.5), control1: p(14.6, 6.1), control2: p(14.6, 17.9))
            d.move(to: p(12, 3.5)); d.addCurve(to: p(12, 20.5), control1: p(9.4, 6.1), control2: p(9.4, 17.9))
        case "NEGOZIO":
            d.addPath(spezzata([(5, 8), (19, 8), (17.8, 20), (6.2, 20)], chiusa: true))
            d.move(to: p(9, 8))
            d.addArc(center: p(12, 8), radius: 3 * k, startAngle: .radians(.pi), endAngle: .radians(2 * .pi), clockwise: false)
        case "PORTFOLIO":
            d.addRoundedRect(in: CGRect(x: dx + 3.5 * k, y: dy + 5 * k, width: 17 * k, height: 14 * k), cornerSize: CGSize(width: 1.5 * k, height: 1.5 * k))
            d.addPath(spezzata([(6, 16), (10, 11), (13, 14), (15, 12), (18, 16)]))
        case "PROGRAMMA":
            d.addPath(spezzata([(9, 8), (5, 12), (9, 16)]))
            d.addPath(spezzata([(15, 8), (19, 12), (15, 16)]))
        case "AUTOMAZIONE":
            d.addPath(spezzata([(13, 3), (5, 13.5), (11, 13.5), (10, 21), (18, 10.5), (12, 10.5)], chiusa: true))
        default:   // APP: quattro quadrati
            for (x, y) in [(4.5, 4.5), (13.5, 4.5), (4.5, 13.5), (13.5, 13.5)] as [(CGFloat, CGFloat)] {
                d.addRect(CGRect(x: dx + x * k, y: dy + y * k, width: 6 * k, height: 6 * k))
            }
        }
        return d
    }
}
