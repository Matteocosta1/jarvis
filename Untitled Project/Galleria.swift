import Foundation
import SwiftUI
import UIKit
import Photos
import SafariServices
import AVKit
import AVFoundation
import WebKit

/// Un'immagine da mostrare: dal web (Brave, Discogs, Shazam) oppure dalla galleria del signore (`locale`).
nonisolated struct Immagine: Codable, Hashable, Sendable, Identifiable {
    var titolo: String?
    var miniatura: String?
    var grande: String?
    var pagina: String?
    var fonte: String?
    var locale: String?          // localIdentifier della foto nella libreria
    var secondi: Double?         // 5 dic: un video del rullino (la durata in ciano sulla miniatura; a tutto schermo si guarda)

    var id: String { locale ?? grande ?? miniatura ?? pagina ?? titolo ?? "?" }

    init(titolo: String? = nil, miniatura: String? = nil, grande: String? = nil, pagina: String? = nil, fonte: String? = nil, locale: String? = nil,
         secondi: Double? = nil) {
        self.titolo = titolo; self.miniatura = miniatura; self.grande = grande; self.pagina = pagina; self.fonte = fonte; self.locale = locale
        self.secondi = secondi
    }

    /// Dalle righe JSON del cervello (evento «immagini»).
    static func daJSON(_ x: Any?) -> [Immagine] {
        (x as? [[String: Any]] ?? []).compactMap { d in
            let i = Immagine(titolo: d["titolo"] as? String, miniatura: d["miniatura"] as? String, grande: d["grande"] as? String,
                             pagina: d["pagina"] as? String, fonte: d["fonte"] as? String)
            return (i.miniatura ?? i.grande) == nil ? nil : i
        }
    }
}

/// Indirizzo da aprire nel browser dentro l'app (serve Identifiable per il foglio).
nonisolated struct PaginaWeb: Identifiable { let url: URL; var id: String { url.absoluteString } }

// MARK: - Galleria sotto la risposta di JARVIS

struct GalleriaMessaggio: View {
    let immagini: [Immagine]
    @State private var aperta: Int?

    init(immagini: [Immagine]) { self.immagini = immagini }

    var body: some View { let _ = RegistaTocco.conta("GalleriaMessaggio");
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                ForEach(Array(immagini.enumerated()), id: \.offset) { k, img in
                    Button { aperta = k } label: {
                        Miniatura(immagine: img, lato: 300)
                            .frame(width: 112, height: 112)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ciano.opacity(0.25)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 112)
        .fullScreenCover(item: Binding(get: { aperta.map { Indice(valore: $0) } }, set: { aperta = $0?.valore })) { i in
            VistaImmagini(immagini: immagini, iniziale: i.valore)
        }
    }

    nonisolated private struct Indice: Identifiable { let valore: Int; var id: Int { valore } }
}

/// Miniatura: dal web con AsyncImage, dalla libreria con Photos.
struct Miniatura: View {
    let immagine: Immagine
    var lato: CGFloat = 300
    var adatta = false
    @State private var locale: UIImage?

    var body: some View { let _ = RegistaTocco.conta("Miniatura");
        Group {
            if immagine.locale != nil {
                if let locale {
                    disegna(Image(uiImage: locale))
                } else {
                    segnaposto
                }
            } else if let s = (lato > 400 ? (immagine.grande ?? immagine.miniatura) : (immagine.miniatura ?? immagine.grande)), let url = URL(string: s) {
                AsyncImage(url: url) { fase in
                    switch fase {
                    case .success(let img): disegna(img)
                    case .failure:
                        // la grande a volte non si lascia scaricare: ripiego sulla miniatura
                        if lato > 400, let m = immagine.miniatura, let u = URL(string: m), m != s {
                            AsyncImage(url: u) { disegna($0) } placeholder: { segnaposto }
                        } else {
                            Image(systemName: "photo").foregroundStyle(Color.tenue).frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    default: segnaposto
                    }
                }
            } else {
                segnaposto
            }
        }
        // 5 dic: un video del rullino ha la sua durata in ciano in basso a destra, come in chat e in FOTO
        .overlay(alignment: .bottomTrailing) {
            if let s = immagine.secondi, immagine.locale != nil, lato < 1000 {
                DurataVideo(secondi: s, misura: 11).padding(.trailing, 3).padding(.bottom, 2)
            }
        }
        .task(id: immagine.locale) {
            guard let id = immagine.locale else { return }
            locale = await FotoLocali.immagine(id: id, lato: lato)
        }
    }

    private func disegna(_ i: Image) -> some View {
        Group {
            if adatta { i.resizable().scaledToFit() } else { i.resizable().scaledToFill() }
        }
    }

    private var segnaposto: some View {
        ZStack {
            Color(red: 0.04, green: 0.12, blue: 0.15)
            ProgressView().tint(Color.ciano)
        }
    }
}

// MARK: - Visione a schermo intero, con pagina web nel browser interno

struct VistaImmagini: View {
    let immagini: [Immagine]
    @State var iniziale: Int
    @Environment(\.chiudiOVia) private var chiudi
    @State private var pagina: PaginaWeb?
    /// 5 dic (il signore, 03:24: «gli ho detto chiudi il video, ha chiuso direttamente l'app»): con il visore aperto le frasi di FOTO
    /// valgono qui, senza il cervello: «il prossimo», «quello prima», «chiudi il video» (chiude il visore, non la sezione), «chiudi».
    static var aVoce: ((Jarvis.AzioneFlusso) -> Bool)?

    var body: some View { let _ = RegistaTocco.conta("VistaImmagini");
        NavigationStack {
            TabView(selection: $iniziale) {
                ForEach(Array(immagini.enumerated()), id: \.offset) { k, img in
                    VStack(spacing: 12) {
                        if let id = img.locale, img.secondi != nil {
                            VideoRullino(id: id, attivo: k == iniziale)      // 5 dic: i video del rullino si guardano qui, con l'audio
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            Miniatura(immagine: img, lato: 1600, adatta: true)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        if let t = img.titolo, !t.isEmpty {
                            Text(t).font(.footnote).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal)
                        }
                        if let f = img.fonte, !f.isEmpty {
                            Text(f).font(.caption2.monospaced()).foregroundStyle(Color.tenue)
                        }
                    }
                    .padding(.bottom, 40)
                    .tag(k)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .background(Color.black.ignoresSafeArea())
            // 4 nov: «Chiudi» a destra e ciano, come in tutte le sezioni (era a sinistra); «Apri la pagina» passa a sinistra
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if let s = attuale?.pagina, let url = URL(string: s) {
                        Button { Aptica.click(); pagina = PaginaWeb(url: url) } label: { Label("Apri la pagina", systemImage: "safari") }   // 26 dic (il signore): il tocco leggero, senza click
                            .tint(Color.ciano)                     // 4 nov (il signore): ciano come il resto, mai il blu di iOS
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Chiudi") { Suoni.tocco(); chiudi() }.tint(Color.ciano) }
            }
            .toolbarBackground(.black, for: .navigationBar)
            .sheet(item: $pagina) { p in BrowserInterno(url: p.url).ignoresSafeArea() }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            let n = immagini.count
            VistaImmagini.aVoce = { a in
                switch a {
                case .prossimo:
                    guard iniziale + 1 < n else { Suoni.errore(); return true }    // l'ultima: un suono, niente cervello
                    withAnimation(.easeOut(duration: 0.25)) { iniziale += 1 }
                case .precedente:
                    guard iniziale > 0 else { Suoni.errore(); return true }        // la prima
                    withAnimation(.easeOut(duration: 0.25)) { iniziale -= 1 }
                case .ferma: chiudi()
                case .mostra: break                                  // è già a tutto schermo (un video parte da solo)
                case .apri: return false
                }
                Suoni.tocco()
                return true
            }
        }
        .onDisappear { VistaImmagini.aVoce = nil }
    }

    private var attuale: Immagine? { immagini.indices.contains(iniziale) ? immagini[iniziale] : nil }
}

/// 5 dic · Un video del rullino a tutto schermo, con l'audio (anche da iCloud, in streaming). Parte quando la sua pagina è davanti.
struct VideoRullino: View {
    let id: String
    let attivo: Bool
    @State private var lettore: AVPlayer?
    @State private var finito = false

    var body: some View { let _ = RegistaTocco.conta("VideoRullino");
        ZStack {
            if let lettore {
                VideoPlayer(player: lettore)
            } else if finito {
                Text("Il video non si apre, Sir.").font(.footnote).foregroundStyle(Color.tenue)
            } else {
                ProgressView().tint(Color.ciano)
            }
        }
        .task(id: id) {
            let elemento = await RullinoClip.elemento(id)
            finito = true
            guard let elemento else { return }
            let p = AVPlayer(playerItem: elemento)
            lettore = p
            if attivo { p.play() }
        }
        .onChange(of: attivo) { _, si in if si { lettore?.play() } else { lettore?.pause() } }
        .onDisappear { lettore?.pause() }
    }
}

/// 15.0 (2) (il signore, 10 dic 12:54: «va creata con massima competenza»): una pagina HTML dell'Archivio (quelle che scrive JARVIS
/// nella cartella codice, cervello 334) si vede disegnata, non come testo. Il disco nel cloud la manda come testo semplice (provato
/// il 10 dic: text/plain) e Safari mostrava il codice: qui l'app la scarica e la disegna con WebKit. Gli altri file (PDF, foto, il
/// codice degli altri linguaggi) e le pagine del web vanno nel browser interno come sempre. Sopra c'è la riga dell'Archivio (la sua
/// icona, il nome del file sotto, «Chiudi»: niente fotocamera) col caricamento di sempre, come nel mockup.
struct PaginaHTML: View {
    let url: URL
    @Environment(\.chiudiOVia) private var chiudi
    @State private var html: String?
    @State private var errore: String?

    /// Un file .html (o .htm) del disco di JARVIS: il link firmato che dà l'Archivio (a voce o dalla sezione).
    static func dellArchivio(_ url: URL) -> Bool {
        guard url.host?.hasSuffix(".supabase.co") == true, url.path.contains("/storage/v1/object/") else { return false }
        return ["html", "htm"].contains(url.pathExtension.lowercased())
    }

    private var nome: String { url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent }

    var body: some View { let _ = RegistaTocco.conta("PaginaHTML");
        ZStack {
            if let html {
                VistaHTML(html: html, base: url)
            } else if let errore {
                AvvisoJarvis(testo: errore, errore: true).padding(24)   // 15.0 (20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(ConBarraChiudi(tinta: Color.ciano, testata: DatiTestata(titolo: "Archivio", sottotitolo: nome,
                                                                          icona: "externaldrive.badge.icloud")) { chiudi() })
        .background(SfondoSezione())
        .task { await carica() }
    }

    private func carica() async {
        do {
            let (dati, risposta) = try await URLSession.shared.data(from: url)
            if let r = risposta as? HTTPURLResponse, !(200..<300).contains(r.statusCode) {
                errore = "Il file non si apre, Sir (risposta \(r.statusCode))."
                return
            }
            html = String(data: dati, encoding: .utf8) ?? String(data: dati, encoding: .isoLatin1) ?? ""
        } catch {
            errore = "Non raggiungo l'Archivio, Sir: riprovi tra poco."
        }
    }
}

/// La pagina disegnata da WebKit, come in Safari: JavaScript acceso (le pagine di JARVIS possono essere interattive), video dentro la
/// pagina, indietro e avanti col dito dal bordo; un link che apre una finestra nuova si apre qui.
private struct VistaHTML: UIViewRepresentable {
    let html: String
    let base: URL

    func makeCoordinator() -> Coordinatore { Coordinatore() }

    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true
        let w = WKWebView(frame: .zero, configuration: c)
        w.allowsBackForwardNavigationGestures = true
        w.uiDelegate = context.coordinator
        w.loadHTMLString(html, baseURL: base)
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {}

    final class Coordinatore: NSObject, WKUIDelegate {
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
            return nil
        }
    }
}

/// Browser dentro l'app (Safari, con lettore, condivisione e «apri in Safari»).
struct BrowserInterno: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let c = SFSafariViewController(url: url)
        c.preferredControlTintColor = UIColor(Color.ciano)
        c.dismissButtonStyle = .close
        return c
    }
    func updateUIViewController(_ c: SFSafariViewController, context: Context) {}
}
