import Foundation

/// 13.9 (26) (il signore, 29 nov: «facciamolo»): dove si perdono i circa 2 secondi fra la prima parola del cervello e la voce di
/// JARVIS. Solo misura, nessun effetto su quello che fa l'app. Per il turno detto a voce che si sta misurando (`Jarvis.iniziaMisura`)
/// segna, in millisecondi dall'invio al cervello, la prima volta che succede ogni passo della PRIMA frase della risposta:
/// ms_parola (prima parola arrivata), ms_frase (prima frase pronta per la voce), ms_voce_coda (entrata nella coda della voce),
/// ms_voce_preparata (aspettava la frase già in preparazione), ms_voce_cache (era in cache), ms_voce_chiesta (richiesta mandata),
/// ms_voce_risposta (la voce ha cominciato a rispondere), ms_voce_pronta (tocca a lei: subito prima del vecchio «primo suono»),
/// ms_suono_vero (l'audio parte davvero). Vanno al cervello col turno dopo, insieme agli altri tempi (`tempi_app`).
enum TempiVoce {
    private static var inizio: Date?
    private static var chiave: ObjectIdentifier?
    private static var segni: [String: Int] = [:]

    /// Comincia la misura di un turno nuovo; restituisce i segni del turno di prima (che vanno con i suoi tempi).
    static func parti() -> [String: Int] {
        let vecchi = segni
        inizio = Date()
        chiave = nil
        segni = [:]
        return vecchi
    }

    static func segna(_ nome: String) {
        guard let inizio, segni[nome] == nil else { return }
        segni[nome] = Int(Date().timeIntervalSince(inizio) * 1000)
    }

    /// La prima frase della risposta misurata: da qui i passi della voce si segnano solo per lei.
    static func primaFrase(_ k: ObjectIdentifier) {
        guard inizio != nil, chiave == nil else { return }
        chiave = k
        segna("ms_frase")
    }

    static func segna(_ nome: String, per k: ObjectIdentifier?) {
        guard let k, k == chiave else { return }
        segna(nome)
    }
}
