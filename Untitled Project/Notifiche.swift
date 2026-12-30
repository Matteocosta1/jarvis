#if os(iOS)
import UIKit
import UserNotifications

/// Le notifiche di JARVIS quando parla per primo: il briefing del mattino e gli avvisi mandati dal cervello.
/// L'iPhone si registra presso il cervello con il suo token; il cervello (jarvis-briefing) manda le push tramite Apple.
/// Le notifiche dell'iPhone compaiono da sole anche sull'Apple Watch.
final class Notifiche: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Task { await Notifiche.chiediPermesso(application) }
        PosizioneSfondo.condiviso.avvia()       // RADAR: gli spostamenti grandi (anche quando iOS riapre l'app in sottofondo per questo)
        ChiamataJarvis.condivisa.avvia()        // 16.0 (35): JARVIS che chiama (PushKit e CallKit; anche quando iOS apre l'app per una chiamata)
        return true
    }

    static func chiediPermesso(_ application: UIApplication) async {
        let centro = UNUserNotificationCenter.current()
        let ok = (try? await centro.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if ok { await MainActor.run { application.registerForRemoteNotifications() } }
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { await Notifiche.registra(token) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        print("notifiche push non disponibili: \(error.localizedDescription)")
    }

    /// Consegna il token al cervello (una volta ogni tre giorni, o quando cambia).
    static func registra(_ token: String) async {
        guard let url = URL(string: Impostazioni.indirizzo) else { return }
        let parola = Portachiavi.leggi()
        guard !parola.isEmpty else { return }
        let difese = UserDefaults.standard
        if difese.string(forKey: "pushToken") == token, let quando = difese.object(forKey: "pushRegistrato") as? Date,
           Date().timeIntervalSince(quando) < 3 * 86400 { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(parola, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["registra_push": token, "dispositivo": Impostazioni.dispositivo])
        guard let (_, r) = try? await URLSession.shared.data(for: req), (r as? HTTPURLResponse)?.statusCode == 200 else { return }
        difese.set(token, forKey: "pushToken")
        difese.set(Date(), forKey: "pushRegistrato")
    }

    /// App aperta: la notifica si mostra lo stesso, in alto.
    func userNotificationCenter(_ centro: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        // il Tocco d'aiuto di Bea con l'app aperta: la schermata d'allarme parte subito, senza dover toccare la notifica
        if let s = Notifiche.sos(n.request.content.userInfo) {
            // 16.0 (35): mentre squilla (o è in corso) la chiamata per Bea, l'allarme si apre a chiamata finita, non sopra la chiamata
            if await MainActor.run(body: { ChiamataJarvis.condivisa.rimandaBea(lat: s.lat, lon: s.lon, prova: s.prova, id: s.id) }) { return [.list] }
            await MainActor.run { Comandi.condiviso.richiesta = .beaSOS(lat: s.lat, lon: s.lon, prova: s.prova, id: s.id) }
        }
        return [.banner, .sound]
    }

    /// La richiesta d'aiuto di Bea, se la notifica è quella.
    nonisolated static func sos(_ info: [AnyHashable: Any]) -> (lat: Double?, lon: Double?, prova: Bool, id: Int)? {
        guard info["jarvis_azione"] as? String == "bea_sos" else { return nil }
        return ((info["lat"] as? NSNumber)?.doubleValue, (info["lon"] as? NSNumber)?.doubleValue, (info["prova"] as? Bool) ?? false,
                (info["sos_id"] as? NSNumber)?.intValue ?? 0)
    }

    /// Tocco sulla notifica: per il briefing JARVIS lo prepara completo (con calendario e sonno); per il resto legge il testo.
    func userNotificationCenter(_ centro: UNUserNotificationCenter, didReceive risposta: UNNotificationResponse) async {
        let contenuto = risposta.notification.request.content
        #if DEBUG
        RegistaTocco.condiviso.segna("N", "avviso toccato, arrivato all'app: \(contenuto.body.prefix(60))")        // banco
        #endif
        // 13.1 (2): Sì o No sulla notifica del sì in attesa (sul telefono o, con lo specchio acceso, sull'orologio). Toccata e basta:
        // si apre JARVIS, dove la domanda è ancora lì
        if contenuto.categoryIdentifier == SiPolso.categoria {
            let tasto = risposta.actionIdentifier
            let chiave = contenuto.userInfo["chiave"] as? String ?? ""
            if tasto == "si" || tasto == "no" { await SiPolso.condiviso.dallaNotifica(si: tasto == "si", chiave: chiave) }
            return
        }
        let azione = contenuto.userInfo["jarvis_azione"] as? String
        let testo = contenuto.userInfo["jarvis_testo"] as? String ?? contenuto.body
        let sos = Notifiche.sos(contenuto.userInfo)
        let idApp = contenuto.userInfo["jarvis_app"] as? String ?? ""
        let idObiettivo = (contenuto.userInfo["jarvis_obiettivo"] as? NSNumber)?.intValue ?? 0
        await MainActor.run {
            if let sos { Comandi.condiviso.richiesta = .beaSOS(lat: sos.lat, lon: sos.lon, prova: sos.prova, id: sos.id); return }
            // 15.0 (35): una buona nuova di un obiettivo («Lotti Mac: …, Sir.»): la pagina dell'obiettivo e JARVIS la ripete e ascolta
            if idObiettivo > 0 {
                RegistroObiettivi.condiviso.daAprire = idObiettivo
                Comandi.condiviso.richiesta = .obiettivo(testo)
                return
            }
            switch azione {
            case "briefing": Comandi.condiviso.richiesta = .briefing
            case "diario": Comandi.condiviso.richiesta = .diario(testo)     // la domanda della sera: JARVIS la legge e ascolta
            case "radar": Comandi.condiviso.richiesta = .radar              // arriva la pioggia: si apre il Meteo, con RADAR in testa
            case "app":                                                     // 15.0 (10): «Pronta: … La apro, Sir?»: la sezione App
                // 15.0 (13) (debug): e dentro l'app pronta, come il mockup (prima si apriva solo la sezione)
                OfficinaApp.condivisa.daAprire = idApp.isEmpty ? nil : idApp
                Comandi.condiviso.richiesta = .app
            case "avviso": break                                            // un avviso dell'app aperta (es. «Luogo salvato»): già visto, niente da leggere
            // 15.0 (16) · issue 42: tutto quello che JARVIS dice in una notifica (il maggiordomo, le iniziative, promemoria, build…):
            // toccata, la ripete a voce e ascolta la risposta
            default: Comandi.condiviso.richiesta = .leggi(testo)
            }
        }
    }
}
#endif
