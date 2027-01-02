import SwiftUI

@main
struct JarvisApp: App {
    @UIApplicationDelegateAdaptor(Notifiche.self) private var notifiche   // push: briefing del mattino e avvisi
    @StateObject private var jarvis = Jarvis.unico()       // 16.0 (35): la stessa istanza che crea una chiamata con JARVIS chiuso
    @Environment(\.scenePhase) private var fase

    init() {
        #if DEBUG && os(iOS)
        RegistaTocco.partiSubito()                                             // banco: la spia dal primo istante (solo ramo claude/tocco)
        #endif
        // difetto 7 (controllo del 25 ott): «risponde a qualsiasi frase» parte acceso anche sul Mac, perché il Mac rispondeva già a
        // qualsiasi frase (l'interruttore non contava). Una volta sola, sul Mac, si torna al valore di partenza: un «spento» rimasto
        // da quando l'interruttore non faceva niente non deve cambiare all'improvviso come risponde il Mac. Da qui in poi conta davvero.
        if ProcessInfo.processInfo.isiOSAppOnMac, !UserDefaults.standard.bool(forKey: "ascoltoSempreMac25ott") {
            UserDefaults.standard.removeObject(forKey: "ascoltoSempre")
            UserDefaults.standard.set(true, forKey: "ascoltoSempreMac25ott")
        }
        UserDefaults.standard.register(defaults: ["ascoltaApertura": true, "voceCloud": true, "interruzioneVocale": true, "suoni": true, "richiamo": true,
                                                  "ascoltoSempre": true])
        #if DEBUG && os(iOS)
        if RegistaTocco.acceso {                                               // banco del tocco (solo ramo claude/tocco): niente microfono in attesa
            for k in ["richiamo", "ascoltaApertura", "interruzioneVocale", "voceCloud"] { UserDefaults.standard.set(false, forKey: k) }
        }
        #endif
        PonteTelefono.condiviso.avvia()        // Apple Watch: gli consegna la parola d'ordine
        TocchiSchermo.prepara()                // 26 ott sera: i tocchi sul vetro non sono battiti di mani
        IsolaJarvis.prepara()                  // 26 ott sera: i tasti della Dynamic Island e l'isola della PIOGGIA ad app chiusa
        CodaArchivio.condivisa.avvia()         // 13 nov: le copie per l'Archivio rimaste in coda ripartono all'avvio
        Task { _ = await RisorseReattore.carica() }   // 2 gen 2027: il reattore sulla scheda grafica si prepara subito, su un altro filo
        Glifi.scalda()                                // e i caratteri della chat che si stampa
        Fotogrammi.scalda()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(jarvis)
                .preferredColorScheme(.dark)
        }
        .onChange(of: fase) { _, nuova in
            if nuova == .active {
                PonteTelefono.condiviso.invia()   // parola d'ordine sempre aggiornata sull'orologio
                Posizione.risveglia()             // il GPS si scalda: la prima domanda non aspetta
                Task { await IndiceClip.condiviso.avviaFraPoco() }   // 5 dic: l'indice del rullino (foto e video), con l'app aperta
            } else {
                Posizione.dormi()
            }
        }
    }
}

extension Color {
    static let ciano = Color(red: 0.282, green: 0.886, blue: 0.91)
    static let ciano2 = Color(red: 0.059, green: 0.647, blue: 0.671)
    static let fondo = Color(red: 0.02, green: 0.03, blue: 0.04)
    static let tenue = Color(red: 0.30, green: 0.40, blue: 0.44)
}
