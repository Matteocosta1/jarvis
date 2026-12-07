import Foundation
import UserNotifications

// MARK: - 14.0 (21) · LA VOCE DI JARVIS NELLE NOTIFICHE, AD APP CHIUSA (il signore, 6 dic 22:06: «vorrei che jarvis potesse
// mandarmi notifiche audio ad app chiusa in background»; 22:15: «procediamo»)
// iOS sveglia questo pezzo quando arriva una notifica con "mutable-content": 1, anche ad app chiusa. Se la notifica porta «voce»
// (il link, che scade presto, del file con la frase detta da JARVIS), lo scarica nella cartella condivisa del gruppo
// (Library/Sounds) e lo mette come suono della notifica: iOS lo suona al posto del suono di sempre. Qui l'audio non si può
// suonare da sé (Apple): passa solo dal suono della notifica, sotto i 30 secondi, in wav, aiff o caf.
// Se qualcosa non va (niente link, rete lenta, file sbagliato, tempo scaduto) la notifica arriva com'era: testo e suono di sempre.
final class NotificationService: UNNotificationServiceExtension {
    /// La cartella condivisa con l'app (vedi JarvisVoce.entitlements e Untitled Project.entitlements).
    static let gruppo = "group.it.discosizer.jarvis"

    private var consegna: ((UNNotificationContent) -> Void)?
    private var contenuto: UNMutableNotificationContent?
    private var scaricamento: URLSessionDownloadTask?
    /// Lo scaricamento finisce su un'altra coda, il tempo scaduto arriva da iOS: la consegna passa da qui, una alla volta.
    private let chiave = NSLock()

    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        guard let c = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        consegna = contentHandler
        contenuto = c
        guard let indirizzo = c.userInfo["voce"] as? String, let url = URL(string: indirizzo), url.scheme == "https",
              let cartella = Self.cartellaSuoni() else {
            consegnaUnaVolta(c)
            return
        }
        let compito = URLSession.shared.downloadTask(with: url) { [weak self] scaricato, risposta, errore in
            guard let self else { return }
            let codice = (risposta as? HTTPURLResponse)?.statusCode ?? 0
            if errore == nil, codice == 200, let scaricato {
                let nome = "jarvis-\(UUID().uuidString.prefix(8)).wav"
                let destinazione = cartella.appendingPathComponent(nome)
                do {
                    try FileManager.default.moveItem(at: scaricato, to: destinazione)
                    c.sound = UNNotificationSound(named: UNNotificationSoundName(nome))
                    Self.pulisci(cartella, tranne: nome)
                } catch {
                    // il file non è andato al suo posto: resta il suono di sempre
                }
            }
            self.consegnaUnaVolta(c)
        }
        scaricamento = compito
        compito.resume()
    }

    /// iOS sta per chiudere il pezzo (pochi secondi a disposizione): la notifica parte com'è, col suono di sempre.
    override func serviceExtensionTimeWillExpire() {
        scaricamento?.cancel()
        if let c = contenuto { consegnaUnaVolta(c) }
    }

    /// La notifica si consegna una volta sola, chiunque arrivi prima (lo scaricamento o il tempo scaduto).
    private func consegnaUnaVolta(_ c: UNNotificationContent) {
        chiave.lock()
        let h = consegna
        consegna = nil
        chiave.unlock()
        h?(c)
    }

    /// Library/Sounds dentro la cartella condivisa (la crea se non c'è).
    private static func cartellaSuoni() -> URL? {
        guard let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gruppo) else { return nil }
        let cartella = base.appendingPathComponent("Library/Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        return cartella
    }

    /// Le voci vecchie non servono più: resta solo quella appena arrivata (e quelle degli ultimi 10 minuti, se due notifiche si
    /// sovrappongono), così la cartella non cresce.
    private static func pulisci(_ cartella: URL, tranne nome: String) {
        let fm = FileManager.default
        guard let file = try? fm.contentsOfDirectory(at: cartella, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let limite = Date().addingTimeInterval(-600)
        for f in file where f.lastPathComponent != nome && f.lastPathComponent.hasPrefix("jarvis-") {
            let data = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if data < limite { try? fm.removeItem(at: f) }
        }
    }
}
