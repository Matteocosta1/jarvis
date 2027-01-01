import Foundation
import ShazamKit
import AVFoundation

/// «Jarvis, che canzone è?»: riconoscimento con ShazamKit dal microfono. Vale per iPhone e Apple Watch (stesso file, due target).
/// Serve il servizio ShazamKit attivo sull'identificativo dell'app (developer.apple.com › Identifiers).
nonisolated enum Musica {

    nonisolated struct Brano: Sendable {
        let titolo: String
        let artista: String
        let album: String?
        let appleMusic: URL?
        let web: URL?
        let copertina: URL?
        let generi: [String]
        var appleMusicID: String? = nil      // MARK X: per far partire subito proprio quel brano su Apple Music
    }

    nonisolated enum Esito: Sendable { case trovato(Brano), nessuno, errore(String) }

    /// 14.0 (36) (il signore, 10 dic: «ci ascolta ma non c'è il tasto per smettere di ascoltare»): l'ascolto in corso e FERMA.
    nonisolated(unsafe) private static var corrente: SHManagedSession?
    nonisolated(unsafe) private(set) static var fermata = false
    nonisolated(unsafe) private static var inPartenza = false
    /// Ferma l'ascolto in corso (se c'è, o se sta partendo): `riconosci` restituisce subito, come senza risultato.
    static func ferma() {
        if inPartenza { fermata = true; return }
        guard let s = corrente else { return }
        fermata = true
        s.cancel()
    }

    static func riconosci(secondi: Double) async -> Esito {
        fermata = false
        inPartenza = true
        guard await AVAudioApplication.requestRecordPermission() else { inPartenza = false; return .errore("manca il permesso del microfono") }
        // 1 gen 2027 (il robot: il tocco sul logo teneva fermo lo schermo): l'audio si accende e Shazam si prepara fuori dal filo dello schermo, come il
        // REC del Wiretap (14.0 (36)): possono aspettare l'hardware
        let sessione = await Task.detached(priority: .userInitiated) { () -> SHManagedSession in
            // musica di altre app: la lasciamo suonare (mixWithOthers), così Shazam la sente
            let s = AVAudioSession.sharedInstance()
            #if os(iOS)
            try? s.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
            #else
            try? s.setCategory(.playAndRecord, mode: .default)
            #endif
            try? s.setActive(true)
            return SHManagedSession()
        }.value
        inPartenza = false
        if fermata { sessione.cancel(); return .nessuno }               // FERMA mentre si accendeva
        corrente = sessione                                             // 14.0 (36): FERMA la può interrompere
        defer { corrente = nil }
        let durata = min(max(secondi, 5), 20)
        let inizio = Date()
        // Rete di sicurezza: qualunque cosa succeda (Shazam che non risponde, prepare bloccato), entro durata+8 s si esce.
        let r: SHSession.Result? = await withCheckedContinuation { (c: CheckedContinuation<SHSession.Result?, Never>) in
            let una = UnaVolta()
            Task {
                await sessione.prepare()
                let scadenza = Task {
                    try? await Task.sleep(for: .seconds(durata))
                    if !Task.isCancelled { sessione.cancel() }
                }
                let esito = await sessione.result()
                scadenza.cancel()
                if una.prendi() { c.resume(returning: esito) }
            }
            Task {
                try? await Task.sleep(for: .seconds(durata + 8))
                if una.prendi() { sessione.cancel(); c.resume(returning: nil) }
            }
        }
        sessione.cancel()
        if fermata { return .nessuno }                                  // 14.0 (36): fermato da lui, niente errore da dire
        guard let r else { return .errore("Shazam non ha risposto in tempo: forse il servizio ShazamKit non è ancora attivo per questa app") }

        switch r {
        case .match(let m):
            guard let v = m.mediaItems.first else { return .nessuno }
            return .trovato(Brano(titolo: v.title ?? "senza titolo", artista: v.artist ?? "artista sconosciuto", album: v.subtitle,
                                  appleMusic: v.appleMusicURL, web: v.webURL, copertina: v.artworkURL, generi: v.genres, appleMusicID: v.appleMusicID))
        case .noMatch:
            return .nessuno
        case .error(let e, _):
            let ns = e as NSError
            if ns.domain == SHErrorDomain, ns.code == SHError.Code.matchAttemptFailed.rawValue { return .nessuno }
            // fermato dal nostro tempo massimo: semplicemente non l'ha riconosciuta
            if Date().timeIntervalSince(inizio) >= durata - 0.5 { return .nessuno }
            return .errore("\(e.localizedDescription) [\(ns.domain) \(ns.code)]")
        @unknown default:
            return .nessuno
        }
    }
}

/// Garantisce che la risposta venga data una volta sola (dal risultato o dal tempo massimo).
nonisolated final class UnaVolta: @unchecked Sendable {
    private let lock = NSLock()
    private var usata = false
    func prendi() -> Bool {
        lock.lock(); defer { lock.unlock() }
        if usata { return false }
        usata = true
        return true
    }
}
