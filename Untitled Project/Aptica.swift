#if os(iOS)
import UIKit
import CoreHaptics
import AVFoundation

// MARK: - L'aptica di JARVIS
// Il Taptic Engine suonato come uno strumento: ogni evento ha un istante, un'intensità (quanto forte) e una nitidezza
// (secco o morbido). Le regole: una vibrazione conferma un tocco o un cambio di stato, mai decorazione; suono e
// vibrazione sullo stesso istante; non più di una ogni 100 ms; più l'evento è importante, più si sente.
//
//   click        → la «selezione» di iOS, quasi impercettibile (icone, SISTEMI, cestino, rotella)
//   fotocamera   → un tocco medio e secco: il «clack» dell'obiettivo (Occhi, Cucina, Allenatore, Profiler, Scanner)
//   pronto       → la notifica di successo di Apple, che la mano conosce già come «fatto»
//   svuota       → un tocco morbido che cala, in sincronia con la barra che scende
//   avvio        → una partitura: un tocco quando si chiude ogni gruppo di icone (cinque in tutto), sulla musica
//
// Sul Mac (app «Designed for iPad») non c'è motore aptico: tutto resta in silenzio, senza errori.
@MainActor
enum Aptica {
    private static var motore: CHHapticEngine?
    private static var acceso = false
    private static var ultimoTransitorio = Date.distantPast
    private static let selezione = UISelectionFeedbackGenerator()
    private static let notifica = UINotificationFeedbackGenerator()
    private static let medio = UIImpactFeedbackGenerator(style: .medium)
    private static let morbido = UIImpactFeedbackGenerator(style: .soft)
    private static let forte = UIImpactFeedbackGenerator(style: .heavy)
    private static let leggero = UIImpactFeedbackGenerator(style: .light)
    private static let rigido = UIImpactFeedbackGenerator(style: .rigid)

    static var disponibile: Bool { SuoniTab.vibraQui }                // chiesto una volta sola

    /// Da chiamare all'apertura dell'app: il motore si scalda, così il primo tocco non arriva in ritardo.
    static func prepara() {
        guard disponibile else { return }
        // con il microfono aperto (ascolto all'apertura, richiamo) iOS spegne le vibrazioni dell'app: qui si lasciano passare
        try? AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
        selezione.prepare(); notifica.prepare(); medio.prepare(); morbido.prepare(); forte.prepare(); leggero.prepare(); rigido.prepare()
        _ = accendi()
    }

    // MARK: 16.0 (1), 24 dic · i colpi di iOS, da un punto solo
    // Con il microfono aperto iOS spegne le vibrazioni dell'app se il permesso non c'è più (la voce riconfigura la sessione audio). Prima
    // 75 punti dell'app creavano un generatore nuovo e lo facevano partire a freddo, senza guardare il permesso: «comando ricevuto» a voce,
    // cioè proprio col microfono aperto, poteva non sentirsi. Ora il permesso lo tiene d'occhio la coda dei suoni (lo schermo non aspetta
    // l'audio) e il colpo, lo stesso di prima, parte da un generatore già pronto (SuoniTab.colPermesso).

    /// Un tocco di iOS: lo stile e la forza sono quelli di sempre (senza `forza`: quella di iOS).
    static func tocca(_ stile: UIImpactFeedbackGenerator.FeedbackStyle, _ forza: CGFloat? = nil) {
        Rumori.quanti += 1                                                   // banco
        guard disponibile else { return }
        SuoniTab.condivisi.colPermesso {
            let g = generatore(stile)
            if let forza { g.impactOccurred(intensity: forza) } else { g.impactOccurred() }
            g.prepare()
        }
    }
    /// Riuscito, attenzione, errore: le tre notifiche di iOS.
    static func esito(_ tipo: UINotificationFeedbackGenerator.FeedbackType) {
        Rumori.quanti += 1                                                   // banco
        guard disponibile else { return }
        SuoniTab.condivisi.colPermesso { notifica.notificationOccurred(tipo); notifica.prepare() }
    }
    /// La selezione fine di iOS.
    static func scelta() {
        Rumori.quanti += 1                                                   // banco
        guard disponibile else { return }
        SuoniTab.condivisi.colPermesso { selezione.selectionChanged(); selezione.prepare() }
    }
    private static func generatore(_ stile: UIImpactFeedbackGenerator.FeedbackStyle) -> UIImpactFeedbackGenerator {
        switch stile {
        case .light: return leggero
        case .medium: return medio
        case .heavy: return forte
        case .soft: return morbido
        case .rigid: return rigido
        @unknown default: return medio
        }
    }

    /// Suona il colpo col motore (o, se non c'è, col generatore forte di iOS): secco, con un filo di corpo sotto (0 = solo il colpo).
    /// 23 dic (MARK XVI): dalla coda delle tab. Il motore, spento dal microfono, si riaccendeva aspettando sul filo dello schermo proprio
    /// mentre la pagina si alza o vola (la stessa causa trovata per le tab l'11 dic).
    private static func suona(intensita: Float, nitidezza: Float, corpo: Double = 0) {
        BattitoMani.ignora(per: 0.5)
        SuoniTab.condivisi.colpi([(t: 0, intensita: intensita, nitidezza: nitidezza)],
                                 corpo: corpo > 0 ? (intensita: intensita * 0.7, nitidezza: nitidezza * 0.45, durata: corpo) : nil) {
            forte.impactOccurred(intensity: CGFloat(intensita))
            forte.prepare()
        }
    }

    // MARK: MARK XI · le pagine (5 nov, il signore: «non c'è il feedback aptico come quando selezioni le pagine con lo swipe up
    // lento di Apple», «più forte»). Prima erano i tocchi «leggero» e «medio» di iOS, che col microfono aperto si perdevano.

    /// Le pagine olografiche compaiono (la pagina sollevata piano si aggancia): un colpo pieno e deciso, con un filo di corpo.
    static func pagine() {
        guard disponibile else { return }
        ultimoTransitorio = Date()
        suona(intensita: 1, nitidezza: 0.75, corpo: 0.06)
    }

    /// Sfogliando, arriva la pagina nuova al centro: un tocco secco e netto.
    static func sfoglia() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.8, nitidezza: 0.85)
    }

    /// La pagina scelta si apre a tutto schermo.
    static func sceltaPagina() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.85, nitidezza: 0.6)
    }

    /// La pagina spinta in su si chiude: il colpo più secco.
    static func chiusaPagina() {
        guard disponibile, libero() else { return }
        suona(intensita: 1, nitidezza: 0.95)
    }

    /// La pagina lanciata vola nel reattore (AGGANCIO): un colpo pieno e morbido alla partenza.
    static func lancioPagina() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.9, nitidezza: 0.35, corpo: 0.05)
    }

    private static func accendi() -> CHHapticEngine? {
        guard disponibile else { return nil }
        if let motore, acceso { return motore }
        do {
            let m = try motore ?? CHHapticEngine()
            m.playsHapticsOnly = true
            m.resetHandler = { Task { @MainActor in acceso = false; _ = accendi() } }       // il sistema l'ha spento: si riaccende al bisogno
            m.stoppedHandler = { _ in Task { @MainActor in acceso = false } }
            try m.start()
            motore = m
            acceso = true
            return m
        } catch {
            acceso = false
            return nil
        }
    }

    /// Non più di un tocco secco ogni 100 ms: due colpi troppo vicini la mano li sente come un ronzio.
    private static func libero() -> Bool {
        let ora = Date()
        guard ora.timeIntervalSince(ultimoTransitorio) > 0.1 else { return false }
        ultimoTransitorio = ora
        return true
    }

    // MARK: I cinque gesti

    /// Click: la selezione fine di iOS.
    #if DEBUG
    static var colpiBanco = 0                            // banco del tocco (solo ramo claude/tocco)
    #endif
    static func click() {
        #if DEBUG
        colpiBanco += 1
        #endif
        guard disponibile, libero() else { return }
        BattitoMani.ignora(per: 0.5)                     // la vibrazione arriva al microfono come un battito
        scelta()
    }

    /// La fotocamera è pronta: un «clack» medio e secco, insieme al suono.
    static func fotocamera() {
        guard disponibile, libero() else { return }
        BattitoMani.ignora(per: 0.5)
        SuoniTab.condivisi.colpi([(t: 0, intensita: 0.8, nitidezza: 0.9)]) { medio.impactOccurred() }
    }

    /// Fatto: la notifica di successo di Apple.
    static func pronto() {
        guard disponibile, libero() else { return }
        BattitoMani.ignora(per: 0.8)
        esito(.success)
    }

    /// La chat si svuota: un tocco morbido che cala per tutta la durata, come la barra che scende da 100 a 0.
    static func svuota(durata: Double) {
        guard disponibile, let m = accendi() else { return }
        let d = max(0.3, durata)
        BattitoMani.ignora(per: d + 0.5)
        let evento = CHHapticEvent(eventType: .hapticContinuous,
                                   parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                                                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2)],
                                   relativeTime: 0, duration: d)
        let calo = CHHapticParameterCurve(parameterID: .hapticIntensityControl,
                                          controlPoints: [.init(relativeTime: 0, value: 1.0),
                                                          .init(relativeTime: d * 0.7, value: 0.45),
                                                          .init(relativeTime: d, value: 0.0)],
                                          relativeTime: 0)
        let chiusura = CHHapticEvent(eventType: .hapticTransient,
                                     parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                                                  CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)],
                                     relativeTime: d)                                  // «memoria libera»: un punto fermo
        guard let pattern = try? CHHapticPattern(events: [evento, chiusura], parameterCurves: [calo]),
              let p = try? m.makePlayer(with: pattern) else { morbido.impactOccurred(); return }
        try? p.start(atTime: CHHapticTimeImmediate)
    }

    /// L'avvio: un tocco a ogni gruppo di icone completato, sull'istante dell'ultima icona del gruppo.
    /// Cinque tocchi in tutto: la mano sente il caricamento che avanza a reparti, non il ritmo delle icone.
    /// Forti (0,9) e l'ultimo, INTELLIGENCE, al massimo (1,0) con una coda piena: il colpo finale (20 ott, «aptica forte»).
    static func avvio(tempi: [Double]) {
        guard disponibile, let m = accendi(), !tempi.isEmpty else { return }
        BattitoMani.ignora(per: (tempi.max() ?? 0) + 0.6)
        try? AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
        var eventi: [CHHapticEvent] = []
        for (k, t) in tempi.enumerated() {
            let ultimo = k == tempi.count - 1
            eventi.append(CHHapticEvent(eventType: .hapticTransient,
                                        parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: ultimo ? 1.0 : 0.9),
                                                     CHHapticEventParameter(parameterID: .hapticSharpness, value: ultimo ? 1.0 : 0.8)],
                                        relativeTime: t))
            if ultimo {                                                                // la coda: 120 ms pieni sotto l'ultimo colpo
                eventi.append(CHHapticEvent(eventType: .hapticContinuous,
                                            parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                                                         CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)],
                                            relativeTime: t, duration: 0.12))
            }
        }
        guard let pat = try? CHHapticPattern(events: eventi, parameters: []), let p = try? m.makePlayer(with: pat) else { return }
        try? p.start(atTime: CHHapticTimeImmediate)
        ultimoTransitorio = Date().addingTimeInterval(tempi.last ?? 0)                 // per tutta la sequenza niente altri tocchi sopra
    }

    // MARK: 14 nov · la tab e la missione (il signore: «i feedback aptici nella tab, e che seguano una logica»)
    // La logica è quella di sempre: la tab vibra quando suona, nello stesso istante (Suoni.filo e Suoni.filoVia), mai da sola e
    // mai per decorazione (le righe che si accendono mentre JARVIS parla non vibrano: basta la voce). La missione: ogni passo fatto
    // è un tocco secco, il passo che aspetta il sì bussa due volte, un errore è l'errore di Apple, finita bene è «fatto».

    /// Arriva qualcosa nella tab (un dato, il richiamo dal bordo, «fissalo»): un tocco pieno e morbido.
    static func tabArriva() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.7, nitidezza: 0.4)
    }

    /// 14.0 (29) · la pagina presa dalla tab bassa (il signore, 08:29: «quando la prendo è importantissimo, sento che l'ho
    /// agganciata»): due colpi pieni e secchi, sempre (anche subito dopo un altro tocco).
    static func presaTab() {
        guard disponibile else { return }
        ultimoTransitorio = Date()
        BattitoMani.ignora(per: 0.5)
        SuoniTab.condivisi.colpi([(t: 0, intensita: 1, nitidezza: 0.8), (t: 0.07, intensita: 0.75, nitidezza: 0.55)]) {
            forte.impactOccurred(intensity: 1)
            forte.prepare()
        }
    }

    /// La pagina in mano arriva sopra la 3V: un tocco leggero e netto.
    static func sopraTab() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.45, nitidezza: 0.8)
    }

    /// La pagina entra nella 3V: due colpi, il secondo più leggero (insieme al suono della tab).
    static func arrivoTab() {
        guard disponibile else { return }
        ultimoTransitorio = Date()
        BattitoMani.ignora(per: 0.5)
        SuoniTab.condivisi.colpi([(t: 0, intensita: 0.85, nitidezza: 0.5), (t: 0.055, intensita: 0.55, nitidezza: 0.35)]) {
            medio.impactOccurred(intensity: 0.9)
            medio.prepare()
        }
    }

    /// La pagina lanciata parte: un colpo pieno e morbido.
    static func lancioTab() {
        guard disponibile else { return }
        ultimoTransitorio = Date()
        suona(intensita: 0.8, nitidezza: 0.4, corpo: 0.03)
    }

    /// Va via dalla tab (lo swipe, la X, «toglilo»), o la missione chiusa a metà: un tocco leggero e morbido.
    static func tabVia() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.5, nitidezza: 0.2)
    }

    /// Tenuta premuta: fissata è un colpo medio con un filo di corpo («resta lì»); sganciata, la selezione fine.
    static func tabFissa(_ fissata: Bool) {
        guard fissata else { click(); return }
        guard disponibile, libero() else { return }
        suona(intensita: 0.85, nitidezza: 0.55, corpo: 0.04)
    }

    /// Un passo della missione fatto (✓): un tocco secco e leggero.
    static func passoFatto() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.6, nitidezza: 0.85)
    }

    /// Un passo aspetta il sì (◇): bussa due volte.
    static func passoAspetta() {
        guard disponibile, libero() else { return }
        BattitoMani.ignora(per: 0.6)
        SuoniTab.condivisi.colpi([(t: 0, intensita: 0.65, nitidezza: 0.7), (t: 0.13, intensita: 0.65, nitidezza: 0.7)]) { medio.impactOccurred() }
    }

    /// Un passo non riuscito (✕): l'errore di Apple.
    static func passoErrore() {
        guard disponibile, libero() else { return }
        BattitoMani.ignora(per: 0.8)
        esito(.error)
    }

    /// Un comando a voce fatto dall'app, senza il cervello: il tocco leggero di sempre, ma dal motore (col microfono aperto quello
    /// di iOS si perde) e mai sopra un altro tocco (se la tab ha appena vibrato, basta quello).
    static func comandoFatto() {
        guard disponibile, libero() else { return }
        suona(intensita: 0.55, nitidezza: 0.5)
    }

}
#endif
