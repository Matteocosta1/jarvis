import SwiftUI
import WatchKit

@main
struct JarvisOrologioApp: App {
    @StateObject private var jarvis = JarvisOrologio()
    @WKApplicationDelegateAdaptor(DelegatoPolso.self) private var delegato   // 14.0 (34): «MISURA ADESSO» dall'iPhone

    init() {
        PonteOrologio.condiviso.avvia()     // riceve la parola d'ordine dall'iPhone
        Cuore.condiviso.avvia()             // battiti e allarme
    }

    var body: some Scene {
        WindowGroup {
            VistaOrologio()
                .environmentObject(jarvis)
                .onOpenURL { url in
                    // jarvis://ascolta arriva dalla complicazione sul quadrante
                    if url.host == "ascolta" { jarvis.ascoltaDaComplicazione() }
                }
        }
    }
}
