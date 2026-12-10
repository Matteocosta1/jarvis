#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import Photos
import AVFoundation
import CoreMedia

// MARK: - 5 dic · FOTO E VIDEO NELLA TAB ALTA, ZOOM A DUE DITA, COMANDI A VOCE DELLE TAB
// Il signore (04:13): «nelle tab si potessero mettere anche foto e video, come preview»; scelte delle 04:34: solo la tab alta, le
// miniature compaiono da sole; 04:57: «usassero lo spazio della tab alta aperta… i video girano lì… le foto caricano tipo le icone
// di sistemi… rendiamola un po' cool»; 05:06: «un giro del video»; 05:10–05:16: lo zoom a due dita su tutte e due le tab, «sempre in
// modo olografico, sempre cool», «super fluido in stile Apple», stretta «torna alla sua reale misura»; 05:08: «tutto comandato
// vocalmente». Come la pagina «JARVIS · Video» v10 (stessi tempi, stesse misure, stesse curve).

/// Quando è stata scattata una foto del rullino, per la riga della tab: «oggi 03:19», «ieri 00:12», «3 dic 16:52».
enum FiloMedia {
    private static let ora: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "HH:mm"
        return f
    }()
    private static let giorno: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMM"
        return f
    }()

    static func quando(_ id: String) -> String? {
        guard let d = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject?.creationDate else { return nil }
        let c = Calendar.current
        if c.isDateInToday(d) { return "oggi " + ora.string(from: d) }
        if c.isDateInYesterday(d) { return "ieri " + ora.string(from: d) }
        return giorno.string(from: d).lowercased().replacingOccurrences(of: ".", with: "") + " " + ora.string(from: d)
    }
}

/// I tempi della nascita, come le icone dell'avvio «SINGOLO» (secondi da quando l'argomento FOTO è arrivato nella tab).
nonisolated enum TempiMedia {
    static let anello = 0.26             // l'anello si accende (tremolando)
    static let anelloPieno = 0.42        // e si riempie con la percentuale
    static let eroe = 0.68               // il primo si accende tremolando e si rivela dall'alto col lampo
    static let accensione = 0.34
    static let rivela = 0.42
    static let primaCella = 0.30         // gli altri: nascono grandi in mezzo, ciano…
    static let trema = 0.25
    static let volo = 0.28               // …e volano al loro posto
    static let pausa = 0.23
    static let lampo = 0.38              // dove diventano la foto vera, col lampo

    /// Quando nasce la cella `i` (0 la prima sotto il grande).
    static func nasce(_ i: Int) -> Double { eroe + primaCella + Double(i) * (trema + volo + pausa) }
    static func atterra(_ i: Int) -> Double { nasce(i) + trema + volo }
    static func fine(celle n: Int) -> Double { n == 0 ? eroe + rivela + 0.1 : atterra(n - 1) + lampo + 0.1 }

    /// L'accensione dell'avvio: l'opacità trema 0 · ,8 · ,2 · ,95 · ,5 · 1 (u da 0 a 1).
    static func tremolio(_ u: Double) -> Double {
        let v: [Double] = [0, 0.8, 0.2, 0.95, 0.5, 1]
        guard u > 0 else { return 0 }
        guard u < 1 else { return 1 }
        let x = u * 5
        let k = min(4, Int(x))
        return v[k] + (v[k + 1] - v[k]) * (x - Double(k))
    }

    /// Esce veloce e si posa (cubic-bezier(.2, .8, .2, 1) del mockup, approssimata: 1 − (1 − u)³).
    static func posa(_ u: Double) -> Double {
        let v = min(1, max(0, u))
        return 1 - pow(1 - v, 3)
    }

    /// Il volo: cubic-bezier(.5, 0, .2, 1) come il mockup, valutata in x (bisezione: stabile anche dove la curva è piatta).
    static func vola(_ u: Double) -> Double {
        let x = min(1, max(0, u))
        func b(_ t: Double, _ p1: Double, _ p2: Double) -> Double {
            let m = 1 - t
            return 3 * m * m * t * p1 + 3 * m * t * t * p2 + t * t * t
        }
        var lo = 0.0, hi = 1.0
        for _ in 0..<20 {
            let mid = (lo + hi) / 2
            if b(mid, 0.5, 0.2) < x { lo = mid } else { hi = mid }
        }
        let t = (lo + hi) / 2
        return b(t, 0, 1)
    }
}

/// Le foto e i video nella tab: in cima il primo, largo quanto la tab (16:10), il video che gira muto con la durata e la barra;
/// sotto gli altri (al più 4, oltre «+N»). Nascono come le icone dell'avvio: l'anello che si riempie con la percentuale, il primo
/// che si accende tremolando e si rivela dall'alto col lampo, gli altri grandi e ciano in mezzo che volano al loro posto.
struct BloccoMediaFilo: View {
    let media: [MediaFilo]
    let totale: Int
    let nato: Date
    /// 14.0 (31): le foto di una scheda (FOTO nella 3V): il tocco apre il visore con queste, non con quelle cercate.
    var suoi = false
    @State private var fermo = false

    /// La larghezza dentro la tab (212 meno i margini, 12 a sinistra e 10 a destra).
    static let largo: CGFloat = 190
    static let altoEroe: CGFloat = (largo * 10 / 16).rounded()
    static let lato: CGFloat = (largo - 3 * 4) / 4

    /// Le celle sotto il grande: le foto (indice in `media`) e, se sono di più, il «+N».
    private enum Cella: Hashable { case media(Int), piu(Int) }
    private var celle: [Cella] {
        let altri = max(0, max(totale, media.count) - 1)
        guard altri > 0, media.count > 1 else { return [] }
        let qui: [Cella] = (1..<media.count).map { Cella.media($0) }
        if altri > 4, qui.count >= 3 { return Array(qui.prefix(3)) + [.piu(altri - 3)] }
        return Array(qui.prefix(4))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: fermo)) { tl in
            let t = tl.date.timeIntervalSince(nato)
            VStack(alignment: .leading, spacing: 5) {
                eroe(t)
                if !celle.isEmpty { fila(t) }
            }
            .overlay(alignment: .topLeading) { volanti(t) }
        }
        .frame(width: Self.largo, alignment: .leading)
        .padding(.top, 5)
        .task(id: nato) { await nascita() }
    }

    /// I colpi della nascita (solo se è appena arrivata), poi la nascita si ferma: resta il video che gira.
    private func nascita() async {
        let fine = TempiMedia.fine(celle: celle.count)
        let gia = Date().timeIntervalSince(nato)
        guard gia < fine else { fermo = true; return }
        fermo = false
        if gia < TempiMedia.eroe {
            try? await Task.sleep(for: .seconds(TempiMedia.eroe - gia))
            guard !Task.isCancelled else { return }
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
        }
        for k in celle.indices {
            let resta = TempiMedia.atterra(k) - Date().timeIntervalSince(nato)
            if resta > 0 {
                try? await Task.sleep(for: .seconds(resta))
                guard !Task.isCancelled else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.5)
            }
        }
        let ultimo = fine - Date().timeIntervalSince(nato)
        if ultimo > 0 { try? await Task.sleep(for: .seconds(ultimo)) }
        guard !Task.isCancelled else { return }
        fermo = true
    }

    // MARK: il primo, grande

    private func eroe(_ t: Double) -> some View {
        let p = media[0]
        let e = t - TempiMedia.eroe
        let acceso = TempiMedia.tremolio(e / TempiMedia.accensione)
        let rivela = CGFloat(TempiMedia.posa(e / TempiMedia.rivela))
        // il lampo: luminosità 2,4 → 1,5 (al 70 %) → 1, come il mockup
        let r = TempiMedia.rivela
        let lampo: Double = e < 0 ? 0 : e < r * 0.7 ? 0.6 - 0.35 * (e / (r * 0.7)) : max(0, 0.25 * (1 - (e - r * 0.7) / (r * 0.3)))
        let bagliore: Double = e < 0 ? 0 : max(0, 1 - e / 0.5)
        return ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Olo.azzurro.opacity(0.04))
            MediaTab(media: p, grande: true, gira: e >= 0)
                .opacity(acceso)
                .mask(alignment: .top) { Rectangle().frame(height: Self.altoEroe * rivela) }
                .brightness(lampo)
            anello(t)
        }
        .frame(width: Self.largo, height: Self.altoEroe)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Olo.ciano.opacity(0.38 + 0.5 * bagliore), lineWidth: 1))
        .shadow(color: Olo.azzurro.opacity(0.25 + 0.7 * bagliore), radius: 7 + 7 * bagliore)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .onTapGesture { apri(0) }
        .accessibilityElement()
        .accessibilityLabel(etichetta(p))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { apri(0) }
    }

    /// L'anello che si riempie con la percentuale (come «Importing» dell'avvio); quando nasce il primo, si allarga e sfuma.
    @ViewBuilder private func anello(_ t: Double) -> some View {
        let a = t - TempiMedia.anello
        let via = max(0, min(1, (t - TempiMedia.eroe) / 0.26))
        if a >= 0, via < 1 {
            let pieno = TempiMedia.posa(a / TempiMedia.anelloPieno)
            ZStack {
                Circle().stroke(Olo.azzurro.opacity(0.18), lineWidth: 1.3)
                Circle()
                    .trim(from: 0, to: pieno)
                    .stroke(Olo.ciano, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Olo.azzurro, radius: 3)
                Text("\(Int((pieno * 100).rounded()))%")
                    .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1)
                    .foregroundStyle(TintaTab.chiaro)
                    .shadow(color: Olo.azzurro.opacity(0.95), radius: 6)
            }
            .frame(width: 58, height: 58)
            .opacity((a < 0.26 ? TempiMedia.tremolio(a / 0.26) : 1) * (1 - via))
            .scaleEffect(1 + 0.35 * via)
            .allowsHitTesting(false)
        }
    }

    // MARK: gli altri, sotto

    private func fila(_ t: Double) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(celle.enumerated()), id: \.offset) { k, c in
                cella(c, k: k, t: t)
            }
            Spacer(minLength: 0)
        }
        .frame(width: Self.largo, alignment: .leading)
    }

    private func cella(_ c: Cella, k: Int, t: Double) -> some View {
        let l = t - TempiMedia.atterra(k)
        let arrivata = l >= 0
        let lampo: Double = arrivata ? max(0, 1 - l / TempiMedia.lampo) : 0
        return ZStack {
            if arrivata {
                switch c {
                case .media(let i):
                    MediaTab(media: media[i], grande: false, gira: true)
                case .piu(let n):
                    Olo.azzurro.opacity(0.07)
                    Text("+\(n)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(TintaTab.chiaro.opacity(0.85))
                }
            } else {
                Olo.azzurro.opacity(0.03)
            }
        }
        .frame(width: Self.lato, height: Self.lato)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .stroke(Olo.ciano.opacity(arrivata ? 0.3 : 0.14), style: StrokeStyle(lineWidth: 1, dash: arrivata ? [] : [3, 2])))
        .brightness(0.6 * lampo)
        .shadow(color: Olo.azzurro.opacity(arrivata ? 0.16 + 0.8 * lampo : 0), radius: 4 + 6 * lampo)
        .contentShape(Rectangle())
        // 5 dic (il signore, 06:20: «+8, cliccando lì non si aprivano altri treni»): «+N» apre il visore sulla prima foto che non si
        // vede (poi si scorrono tutte)
        .onTapGesture { switch c { case .media(let i): apri(i); case .piu: apri(4) } }
        .accessibilityElement()
        .accessibilityLabel(etichetta(c))
        .accessibilityAddTraits(.isButton)
    }

    /// Gli ologrammi che nascono grandi al centro del primo e volano al loro posto (uno dopo l'altro, come le icone dell'avvio).
    private func volanti(_ t: Double) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(celle.enumerated()), id: \.offset) { k, c in
                let x = t - TempiMedia.nasce(k)
                if x >= 0, x < TempiMedia.trema + TempiMedia.volo {
                    ologramma(c, k: k, x: x)
                }
            }
        }
        .frame(width: Self.largo, height: Self.altoEroe + 5 + Self.lato, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func ologramma(_ c: Cella, k: Int, x: Double) -> some View {
        let grande = Self.lato * 1.9
        let da = CGPoint(x: Self.largo / 2, y: Self.altoEroe / 2)
        let a = CGPoint(x: CGFloat(k) * (Self.lato + 4) + Self.lato / 2, y: Self.altoEroe + 5 + Self.lato / 2)
        let u = CGFloat(x < TempiMedia.trema ? 0 : TempiMedia.vola((x - TempiMedia.trema) / TempiMedia.volo))
        let l = grande + (Self.lato - grande) * u
        return Group {
            switch c {
            case .media(let i):
                Miniatura(immagine: media[i].immagine, lato: 160)
                    .saturation(0)
                    .colorMultiply(Olo.ciano)
                    .opacity(0.9)
            case .piu(let n):
                ZStack {
                    Olo.azzurro.opacity(0.1)
                    Text("+\(n)")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundStyle(TintaTab.chiaro)
                }
            }
        }
        .frame(width: l, height: l)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(TintaTab.chiaro.opacity(0.85), lineWidth: 1))
        .shadow(color: Olo.azzurro.opacity(0.9), radius: 7)
        .opacity(x < TempiMedia.trema ? TempiMedia.tremolio(x / 0.24) : 1)
        .position(x: da.x + (a.x - da.x) * u, y: da.y + (a.y - da.y) * u)
    }

    private func apri(_ i: Int) {
        guard !ZoomTab.tocchiFermi else { return }                    // il dito che si alza dal pizzico non apre il visore
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
        if suoi {
            guard media.indices.contains(i) else { return }
            Filo.condiviso.visore = VisoreFilo(lista: media, da: i)
        } else {
            _ = Filo.condiviso.apriMedia(i)
        }
    }

    private func etichetta(_ m: MediaFilo) -> String {
        m.secondi.map { "Video di \(VideoBreve.durata($0))" } ?? (m.web == nil ? "Foto" : "Immagine")
    }

    private func etichetta(_ c: Cella) -> String {
        switch c {
        case .media(let i): return etichetta(media[i])
        case .piu(let n): return "Altri \(n)"
        }
    }
}

/// Una foto o un video della tab: la miniatura vera e, per un video, il video che gira muto sopra (in loop); nel grande la durata
/// in ciano e la barra che avanza.
private struct MediaTab: View {
    let media: MediaFilo
    let grande: Bool
    let gira: Bool
    @State private var lettore = LettoreFilo()

    private var senzaDurata: Immagine {
        var i = media.immagine
        i.secondi = nil
        return i
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // 15.0 (2) (il signore, 10 dic 12:59: «la foto grande non si vede, quelle piccole sì»): la miniatura riempie il posto che
            // le danno e non oltre. Prima una foto verticale (quasi tutte quelle del telefono: 9:19,5 contro il 16:10 del grande)
            // diventava alta 411 punti in un posto di 119: la maschera della rivelazione, allineata in cima alla foto, scopriva solo
            // il pezzo sopra la cornice e la cornice lo tagliava, così il grande restava vuoto. Le piccole, quadrate e senza maschera,
            // si vedevano. Con il posto fissato la foto si centra e si taglia come le piccole, la durata del video sta nell'angolo.
            // La durata la scrive questa vista (sotto, come la pagina di prova): alla miniatura arriva l'immagine senza i secondi,
            // altrimenti nell'angolo ne comparivano due, una sopra l'altra (quella della miniatura a 11 punti e questa).
            Color.clear
                .overlay { Miniatura(immagine: senzaDurata, lato: grande ? 420 : 160) }
                .clipped()
            if media.secondi != nil {
                VideoMutoFilo(id: media.id, lettore: lettore, gira: gira)
                    .allowsHitTesting(false)
            }
            if let s = media.secondi {
                if grande {
                    VStack(alignment: .trailing, spacing: 3) {
                        DurataVideo(secondi: s, misura: 9)
                        BarraVideoFilo(lettore: lettore)
                            .frame(height: 2)
                            .padding(.horizontal, 7)
                            .padding(.bottom, 3)
                    }
                    .padding(.trailing, 5)
                } else {
                    DurataVideo(secondi: s, misura: 7.5)
                }
            }
        }
    }
}

/// Il lettore del video della tab (muto, in loop): lo tiene la vista che lo mostra, lo legge la barra.
@MainActor final class LettoreFilo {
    var player: AVQueuePlayer?
    var looper: AVPlayerLooper?
    /// Quanto ha già girato (0…1) del giro di adesso.
    var avanzamento: Double {
        guard let p = player, let d = p.currentItem?.duration.seconds, d.isFinite, d > 0 else { return 0 }
        return min(1, max(0, p.currentTime().seconds / d))
    }
}

/// La barra del video grande: segue il video vero (anche se il video da iCloud arriva più tardi).
private struct BarraVideoFilo: View {
    let lettore: LettoreFilo
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { _ in
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.16))
                    Capsule().fill(Color.ciano)
                        .frame(width: g.size.width * CGFloat(lettore.avanzamento))
                        .shadow(color: Color.ciano, radius: 2)
                }
            }
        }
    }
}

/// Il video del rullino che gira muto, a tutta la cella (anche da iCloud, in streaming); finché non arriva si vede la miniatura.
private struct VideoMutoFilo: UIViewRepresentable {
    let id: String
    let lettore: LettoreFilo
    let gira: Bool
    func makeUIView(context: Context) -> VistaVideoFilo {
        let v = VistaVideoFilo()
        v.carica(id: id, lettore: lettore, gira: gira)
        return v
    }
    func updateUIView(_ v: VistaVideoFilo, context: Context) { v.gira(gira) }
    static func dismantleUIView(_ v: VistaVideoFilo, coordinator: ()) { v.ferma() }
}

private final class VistaVideoFilo: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var lettore: LettoreFilo?
    private var vuole = false
    private var compito: Task<Void, Never>?

    func carica(id: String, lettore: LettoreFilo, gira: Bool) {
        self.lettore = lettore
        vuole = gira
        isUserInteractionEnabled = false
        (layer as? AVPlayerLayer)?.videoGravity = .resizeAspectFill
        compito = Task { @MainActor [weak self] in
            guard let item = await RullinoClip.elemento(id), !Task.isCancelled, let self else { return }
            let p = AVQueuePlayer()
            p.isMuted = true
            p.preventsDisplaySleepDuringVideoPlayback = false
            lettore.looper = AVPlayerLooper(player: p, templateItem: item)
            lettore.player = p
            (self.layer as? AVPlayerLayer)?.player = p
            if self.vuole { p.play() }
        }
    }

    func gira(_ si: Bool) {
        guard si != vuole else { return }
        vuole = si
        if si { lettore?.player?.play() } else { lettore?.player?.pause() }
    }

    func ferma() {
        compito?.cancel()
        lettore?.player?.pause()
        lettore?.looper?.disableLooping()
        lettore?.looper = nil
        lettore?.player = nil
    }
}

/// Il visore a tutto schermo aperto dalla tab (un tocco, «aprila», «la seconda»).
nonisolated struct VisoreFilo: Identifiable {
    let id = UUID()
    let lista: [MediaFilo]
    let da: Int
}

// MARK: - lo zoom a due dita (tab alta e tab bassa)

/// La misura delle tab col pizzico. Il signore (5 dic, 06:20): «che si allarghi, ma a una certa si fermi: quando arrivi al punto
/// massimo senti il feedback e si ferma; la pinzi indietro e altro feedback alla dimensione in cui si è aperta». Segue le dita tra
/// la misura di nascita (1) e 1,5 (08:39; meno se lo schermo è stretto); ai due limiti si ferma con un colpo; lasciata resta dove l'ha
/// lasciata il dito (issue 34). Niente elastico oltre i limiti.
enum ZoomTab {
    static let grande: CGFloat = 1.5                                  // 08:39 (il signore): 1,5 tutte e due
    /// La molla di iOS (risposta 0,36 s, smorzamento 0,8): un filo di rimbalzo e poi ferma, come lo zoom delle Foto.
    static let molla = Animation.spring(response: 0.36, dampingFraction: 0.8)
    /// La misura grande della tab alta che resta tutta nello schermo (212 punti di tab, 10 di margine per lato).
    static var massimoAlta: CGFloat {
        let w = FasciaAlta.finestra?.bounds.width ?? 390
        var m = min(grande, max(1, (w - 20) / 212))
        // 5 dic (il signore, 06:23: «i conflitti coi comandi touch di entrambe»): con la tab bassa aperta la alta cresce fino a
        // toccarla e non oltre, così le due tab non si coprono mai (sotto quella alta la bassa non si potrebbe toccare)
        let f = Filo.condiviso.rettScheda, p = Pagine.condivisa
        let alta = f.height / max(1, Filo.condiviso.scalaVista)          // l'altezza di nascita (rettScheda è già ingrandita)
        if p.su, alta > 0 {
            let q = p.posto()
            if q.height > 0, q.minY > f.minY { m = min(m, max(1, (q.minY - 8 - f.minY) / alta)) }
        }
        return m
    }

    /// La misura sotto le dita: mai oltre i limiti.
    static func limita(_ s: CGFloat, massimo: CGFloat) -> CGFloat { min(massimo, max(1, s)) }

    /// 07:42 (il signore: «quando la rimpicciolisco voglio che si senta bene con le dita e che scatti il tocco poco prima di tornare
    /// alla misura piccola»): stringendo, sotto questa misura la tab scatta da sola alla misura di nascita, col colpo.
    static let scattoPiccola: CGFloat = 1.06

    /// Lasciata: resta lì; vicino a un limite, esattamente sul limite.
    static func posa(_ s: CGFloat, massimo: CGFloat) -> CGFloat {
        let v = limita(s, massimo: massimo)
        return v < scattoPiccola ? 1 : (v > massimo - 0.02 ? massimo : v)
    }

    /// -1 alla misura di nascita, 1 al massimo, 0 in mezzo: quando cambia verso un limite, il colpo.
    static func limite(_ s: CGFloat, massimo: CGFloat) -> Int { s <= 1.001 ? -1 : (s >= massimo - 0.001 ? 1 : 0) }

    /// Il pizzico che continua: la misura nuova dalle dita. Fermo a un limite, si riparte da lì (stringendo dopo aver spinto oltre
    /// il massimo, la tab cala subito, senza un tratto morto).
    /// Stringendo (`prima` è la misura di un attimo fa) sotto `scattoPiccola` scatta a 1, e si riparte da lì.
    static func segui(_ appoggio: inout (scala: CGFloat, mag: CGFloat), mag: CGFloat, massimo: CGFloat, prima: CGFloat) -> CGFloat {
        let grezza = appoggio.scala * mag / max(0.01, appoggio.mag)
        var s = limita(grezza, massimo: massimo)
        if s < scattoPiccola, s < prima { s = 1 }
        if s != grezza { appoggio = (s, mag) }
        return s
    }

    /// Mentre due dita pizzicano, e per mezzo secondo dopo, i tocchi sulle tab non aprono niente (il dito che si alza non apre la
    /// sezione né il visore).
    static var fermoFino = Date.distantPast
    static var tocchiFermi: Bool { Date() < fermoFino }
    static func pizzico(_ inCorso: Bool) { fermoFino = inCorso ? .distantFuture : Date().addingTimeInterval(0.5) }

    static func tocca(_ inizio: Bool) {
        if inizio { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
        else { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.8) }
    }
}

// MARK: - i comandi a voce delle tab (il signore, 05:08: «tutto comandato vocalmente, tipo fissa la tab»; 05:09: «trova comandi
// adatti e cool»). 14.0 (30), 8 dic (il signore, 17:31–17:41: «nessun conflitto, nessun doppione… farli con massima competenza»):
// la mappa approvata, uguale per le due tab, tutta qui (una frase, un'azione) e tutta fatta dall'app, senza cervello:
// «ingrandisci» un gradino su, «riduci» un gradino giù (piccola · normale · grande), «compatta» subito piccola, «tab normale»,
// «fissala» / «sganciala» (la puntina), «nascondi» (va via, le sezioni restano aperte), «chiudi» (chiude con le sezioni dentro;
// con tutte e due aperte chiede «quale tab?»), «richiama», «lanciala nella tab». «La tab» è quella che si vede, prima l'alta;
// «la tab bassa» / «le pagine» la bassa; «le tab» tutte e due. «Chiudila» da sola resta la sezione davanti (ComandoVocale),
// «toglila» l'ultima cosa della tab (Insieme), «ingrandisci» da solo lo zoom della fotocamera (Occhi, Cucina).

/// Quale tab: quella alta (3V), quella bassa (PAGINE), tutte e due, o quella che si vede (prima l'alta).
nonisolated enum QualeTab: Equatable {
    case alta, bassa, tutte, vista
}

/// Le tre misure di una tab: piccola (compatta, il tasto −), normale, grande (lo zoom del pizzico).
nonisolated enum MisuraTab: Equatable {
    case piccola, normale, grande
}

nonisolated enum ComandoTab: Equatable {
    case gradino(su: Bool, QualeTab)  // «ingrandisci la tab» (su) / «riduci la tab», «rimpicciolisci la tab» (giù)
    case misura(MisuraTab, QualeTab)  // «compatta la tab», «tab normale», «tab grande», «pagine grandi»
    case fissa(Bool, QualeTab)        // «fissala», «fissa la tab bassa» / «sganciala»
    case nascondi(QualeTab)           // «nascondi la tab», «via la tab»: va via, si richiama, le sezioni restano aperte
    case chiudi(QualeTab)             // «chiudi la tab»: chiude, con le sezioni dentro
    case richiama(QualeTab)           // «richiama la tab», «riapri la tab», «apri la tab bassa», «mostrami le pagine»
    case lancia(QualeTab)             // «lanciala nella tab (alta)»: la pagina al centro della tab bassa vola nella 3V (verso la bassa: con la base)
    case sposta(String, su: Bool?)    // 14.0 (31): «su il meteo» (dalla bassa alla 3V) / «giù il meteo», «rimandalo giù» (dalla 3V alla bassa);
                                      // 14.0 (32): «lancia Bea nella tab alta» / «… nella tab bassa»; «nella tab» senza quale (nil): nell'altra
    case foto                         // «mettila nella tab», «riapri la tab con i graffiti»: le foto dell'ultima ricerca
    case vedi(Int, esplicito: Bool)   // «aprila», «a tutto schermo» (0), «la seconda» (1)…, «l'ultima» (-1); esplicito: dice «foto»/«video»
    case pagina(Int)                  // «pagina dopo» (+1) / «pagina prima» (-1): la carta al centro del Cover Flow
    case paginaApri                   // «apri questa pagina»: quella al centro
    case paginaChiudi                 // «chiudi questa pagina»: quella al centro vola via

    /// La frase normalizzata come la vede `riconosci` (minuscole, senza accenti né punteggiatura, senza le parole di contorno, la
    /// parola balbettata e la frase ripetuta una volta sola).
    static func pulisci(_ frase: String) -> String {
        var t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
            .replacingOccurrences(of: #"\btap\b"#, with: "tab", options: .regularExpression)     // la trascrizione a volte scrive «tap»
        // 5 dic (06:06, «Comunque riapri la TAB» finito al cervello): le parole di contorno davanti e dietro non contano
        var prima = ""
        while prima != t {
            prima = t
            t = t.replacingOccurrences(of: #"^(comunque|allora|ok|okay|dai|ora|adesso|e|ehi|senti|su|perfetto|bene|va bene|per favore|jarvis|sir) "#,
                                       with: "", options: .regularExpression)
                .replacingOccurrences(of: #" (per favore|grazie|adesso|ora|subito|dai|sir|jarvis)$"#, with: "", options: .regularExpression)
        }
        // 14.0 (28), 8 dic (video delle 06:46: «riduci, riduci la tab» finito al cervello): la parola balbettata vale una
        let tutte = t.split(separator: " ")
        t = tutte.enumerated().filter { $0.offset == 0 || tutte[$0.offset - 1] != $0.element }.map(\.element).joined(separator: " ")
        // 5 dic (test delle 07:30: «Mettilo nella TAB, mettilo nella TAB» finito al cervello): la frase detta due volte vale una
        let parole = t.split(separator: " ")
        if parole.count >= 2, parole.count % 2 == 0, parole[..<(parole.count / 2)].elementsEqual(parole[(parole.count / 2)...]) {
            t = parole[..<(parole.count / 2)].joined(separator: " ")
        }
        // «nella tavola»: la trascrizione di «nella TAB» (07:31, «perché non le metti nella tavola»)
        return t.replacingOccurrences(of: #" (nella|sulla) tavola$"#, with: " nella tab", options: .regularExpression)
    }

    /// Chi riceve il comando, detto in fondo alla frase (dal più lungo).
    private static let bersagli: [(String, QualeTab)] = [
        (" tutte e due le tab", .tutte), (" entrambe le tab", .tutte), (" le due tab", .tutte), (" le tab", .tutte),
        (" la tab alta", .alta), (" la tab di sopra", .alta), (" la tab in alto", .alta),
        (" la tab bassa", .bassa), (" la tab di sotto", .bassa), (" la tab in basso", .bassa), (" la tab delle pagine", .bassa), (" le pagine", .bassa),
        (" la tab", .vista), (" tab", .vista),
    ]

    /// I verbi della mappa. `pronome`: detto col pronome attaccato vale per la tab che si vede («fissala», «riducila»).
    private enum Verbo { case su, giu, compatta, fissa, sgancia, nascondi, chiudi, richiama }
    private static let verbi: [String: Verbo] = [
        "ingrandisci": .su, "allarga": .su, "zooma": .su,
        "riduci": .giu, "rimpicciolisci": .giu,
        "compatta": .compatta, "stringi": .compatta,
        "fissa": .fissa, "sgancia": .sgancia,
        "nascondi": .nascondi, "via": .nascondi, "togli": .nascondi, "manda via": .nascondi, "metti via": .nascondi,
        "chiudi": .chiudi,
        "richiama": .richiama, "riapri": .richiama, "rimetti": .richiama, "ridammi": .richiama, "riportami": .richiama,
        "apri": .richiama, "aprimi": .richiama, "mostrami": .richiama, "fammi vedere": .richiama, "tira fuori": .richiama,
    ]
    /// Col pronome attaccato (o staccato come lo scrive la dettatura, «fissa la»): la tab che si vede. Mai «chiudila» (la sezione
    /// davanti), «aprila» (la foto a tutto schermo), «toglila» (l'ultima cosa della tab).
    private static let conPronome: [String: Verbo] = [
        "ingrandiscila": .su, "allargala": .su, "riducila": .giu, "rimpiccioliscila": .giu, "compattala": .compatta,
        "fissala": .fissa, "sganciala": .sgancia, "nascondila": .nascondi, "richiamala": .richiama, "riaprila": .richiama,
        "ingrandisci la": .su, "riduci la": .giu, "rimpicciolisci la": .giu, "compatta la": .compatta, "fissa la": .fissa,
        "sgancia la": .sgancia, "nascondi la": .nascondi, "richiama la": .richiama,
    ]

    /// 14.0 (31) · la sezione detta per nome vola da una tab all'altra: «su il meteo», «manda su la musica» (dalla tab bassa alla
    /// 3V); «giù il meteo», «rimanda giù le foto», «rimandalo giù» (dalla 3V alla tab bassa: senza nome l'ultima arrivata).
    /// «Mandala su» è il lancio della pagina al centro. Prima di `pulisci`, che toglie «su» davanti come parola di contorno. Mai
    /// «metti su…» (è mettere la musica). Se il nome non è di una sezione aperta la frase va avanti (al cervello).
    private static func spostaDetta(_ frase: String) -> ComandoTab? {
        let t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
            .replacingOccurrences(of: #"^((jarvis|ok|okay|allora|dai|ehi|sir) )+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"( (per favore|grazie|sir|jarvis))+$"#, with: "", options: .regularExpression)
        if t.range(of: #"^(ri)?(manda|butta|porta|lancia)(lo|la|mel[oa]) giu$"#, options: .regularExpression) != nil { return .sposta("", su: false) }
        if t.range(of: #"^(ri)?(manda|butta|porta|lancia)(lo|la|mel[oa]) su$"#, options: .regularExpression) != nil { return .lancia(.alta) }
        // 14.0 (32) (il signore, 12:24–12:29: «lancia Bea nella tab alta», «manda Occhi nella tab»): la sezione aperta detta per nome
        // vola nella tab detta; «la sezione» davanti al nome si può dire o no; «nella tab» senza dire quale: nell'altra (una sezione
        // sta in un posto solo, si decide in Filo)
        if let v = t.range(of: #"^(ri)?(manda|sposta|butta|porta|lancia) (la sezione |sezione )?(il |la |lo |l |i |le |gli )?"#, options: .regularExpression),
           let f = t.range(of: #" (nella|sulla|in|dentro( la| alla)?) tab( alta| di sopra| in alto| bassa| di sotto| in basso| delle pagine)?$"#, options: .regularExpression),
           v.upperBound < f.lowerBound {
            let nome = String(t[v.upperBound..<f.lowerBound])
            guard (1...3).contains(nome.split(separator: " ").count) else { return nil }
            let dove = String(t[f])
            if dove.range(of: #"alta|sopra|in alto"#, options: .regularExpression) != nil { return .sposta(nome, su: true) }
            if dove.range(of: #"bassa|sotto|in basso|pagine"#, options: .regularExpression) != nil { return .sposta(nome, su: false) }
            return .sposta(nome, su: nil)
        }
        guard let r = t.range(of: #"^((ri)?(manda|sposta|butta|porta|lancia) )?(su|giu) (il |la |lo |l |i |le |gli )?"#, options: .regularExpression)
        else { return nil }
        let nome = String(t[r.upperBound...])
        guard (1...3).contains(nome.split(separator: " ").count) else { return nil }
        return .sposta(nome, su: String(t[r]).range(of: #"\bsu\b"#, options: .regularExpression) != nil)
    }

    /// La mappa delle tab; poi (14.0 (31)) la sezione detta per nome, su o giù. In quest'ordine: «su, ingrandisci la tab» resta
    /// lo zoom (lì «su» è una parola di contorno).
    static func riconosci(_ frase: String) -> ComandoTab? {
        mappa(frase) ?? spostaDetta(frase)
    }

    private static func mappa(_ frase: String) -> ComandoTab? {
        let t = pulisci(frase)
        func e(_ r: String) -> Bool { t.range(of: "^(" + r + ")$", options: .regularExpression) != nil }
        // le misure dette con l'aggettivo
        if e("(la )?tab grande|fai la tab grande|tab alta grande") { return .misura(.grande, .vista) }
        if e("pagine grandi|(la )?tab bassa grande") { return .misura(.grande, .bassa) }
        if e("(le )?tab grandi") { return .misura(.grande, .tutte) }
        if e("(la )?tab normale|rimetti la tab normale|torna normale|tab alla misura normale|apri la tab intera|tab intera") { return .misura(.normale, .vista) }
        if e("pagine normali|(la )?tab bassa normale") { return .misura(.normale, .bassa) }
        if e("(le )?tab normali|tab tutte normali") { return .misura(.normale, .tutte) }
        // il lancio: la pagina al centro della tab bassa nella 3V
        if e("(lancia|lanciala|lancialo|lanciami|butta|buttala|buttalo|manda|mandala|mandalo)( la pagina| questa pagina| la sezione)? (nella|sulla|in|dentro( la| alla)?) tab( alta| di sopra| grande| bassa| di sotto| piccola)?") {
            if t.hasSuffix(" bassa") || t.hasSuffix(" di sotto") || t.hasSuffix(" piccola") { return .lancia(.bassa) }
            if t.hasSuffix(" alta") || t.hasSuffix(" di sopra") || t.hasSuffix(" grande") { return .lancia(.alta) }
            return .lancia(.vista)
        }
        // la tab bassa detta da sola: la richiama
        if e("la tab bassa|tab bassa|tab delle pagine|la tab delle pagine") { return .richiama(.bassa) }
        // il verbo col pronome, da solo
        if let v = conPronome[t] { return comando(v, .vista) }
        // il verbo e la tab in fondo
        for (fondo, q) in bersagli where t.hasSuffix(fondo) {
            let resto = String(t.dropLast(fondo.count))
            guard let v = verbi[resto] else { continue }
            if v == .chiudi, q == .bassa, fondo == " le pagine" { return nil }   // «chiudi le pagine»: è «chiudi tutte le pagine» (le sezioni)
            return comando(v, q)
        }
        // pagina dopo, pagina prima, apri o chiudi quella al centro
        if e("(la )?pagina dopo|(la )?prossima pagina|(la )?pagina successiva|avanti di una pagina|vai alla pagina dopo") { return .pagina(1) }
        if e("(la )?pagina prima|(la )?pagina precedente|indietro di una pagina|vai alla pagina prima") { return .pagina(-1) }
        if e("apri (questa|la) pagina|aprimi (questa|la) pagina|apri (quella|la pagina) al centro") { return .paginaApri }
        if e("chiudi (questa|la) pagina|chiudimi questa pagina|via questa pagina|togli questa pagina") { return .paginaChiudi }
        // le foto dell'ultima ricerca nella tab, quando lo chiede lui (il signore, 06:20: «la tab devo dirlo io che la voglio vedere lì»)
        // 14.0 (23): anche le immagini del web e di Discogs («metti le immagini nella tab»)
        if e("(mettil|mettimel|aprimel|mostramel|portal|portamel|fammel)[aoei]( vedere)? (nella|sulla|in) tab|metti (le|la) (foto|immagini|immagine) (nella|sulla|in) tab|metti (i|il) video (nella|sulla|in) tab|(le foto|i video|la foto|il video|le immagini|l immagine) (nella|sulla|in) tab|nella tab") {
            return .foto
        }
        // «riapri la tab con i graffiti», «rimettimi la tab delle foto»: la tab con le foto (non la sezione FOTO, non il cervello)
        let riapre = "(ri)?apri(mi)?|rimetti(mi)?|ridammi"
        if let r = t.range(of: "^(" + riapre + ") la tab (con|coi|col|delle|dei|degli|della|del|di) ", options: .regularExpression) {
            let resto = String(t[r.upperBound...])
            if resto.range(of: #"pagin|bass|sotto"#, options: .regularExpression) != nil { return nil }   // la tab bassa: non è questa
            return .foto
        }
        let esplicito = t.range(of: #"\b(foto|video)\b"#, options: .regularExpression) != nil
        if e("aprila|aprilo|fammela vedere|fammelo vedere|mostramela|mostramelo|a tutto schermo|mettila a tutto schermo|mettilo a tutto schermo|aprila a tutto schermo|aprilo a tutto schermo") { return .vedi(0, esplicito: false) }
        // «la seconda», «il terzo», «apri la quarta foto», «fammi vedere il secondo video», «l'ultima»
        let ordinali = ["prim": 0, "second": 1, "terz": 2, "quart": 3, "quint": 4]
        let m = t.replacingOccurrences(of: #"^(apri |aprimi |fammi vedere |mostrami |guarda |vediamo )"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #" (foto|video)$"#, with: "", options: .regularExpression)
        for (radice, i) in ordinali where m == "la " + radice + "a" || m == "il " + radice + "o" { return .vedi(i, esplicito: esplicito) }
        if m == "l ultima" || m == "l ultimo" || m == "lultima" || m == "lultimo" { return .vedi(-1, esplicito: esplicito) }
        // «le altre», «fammi vedere le altre foto»: quelle dietro «+N» (la prima che non si vede)
        if m == "le altre" || m == "gli altri" || m == "tutte le altre" { return .vedi(4, esplicito: esplicito) }
        return nil
    }

    /// 14.0 (31) (il signore, 19:33–19:35: «se mi parli al singolare, con due tab è ovvio che Jarvis deve chiedere quale»): detto
    /// senza dire quale tab, con tutte e due aperte, il comando aspetta la risposta a «Sir, quale tab?». Con una sola aperta va a
    /// quella. Richiamare no (non è aperta: va all'alta).
    var senzaQuale: Bool {
        switch self {
        case .gradino(_, let q), .misura(_, let q), .fissa(_, let q), .nascondi(let q), .chiudi(let q), .lancia(let q): return q == .vista
        default: return false
        }
    }

    /// Lo stesso comando, per la tab della risposta.
    func per(_ q: QualeTab) -> ComandoTab {
        switch self {
        case .gradino(let su, _): return .gradino(su: su, q)
        case .misura(let m, _): return .misura(m, q)
        case .fissa(let si, _): return .fissa(si, q)
        case .nascondi: return .nascondi(q)
        case .chiudi: return .chiudi(q)
        case .lancia: return .lancia(q)
        default: return self
        }
    }

    private static func comando(_ v: Verbo, _ q: QualeTab) -> ComandoTab {
        switch v {
        case .su: return .gradino(su: true, q)
        case .giu: return .gradino(su: false, q)
        case .compatta: return .misura(.piccola, q)
        case .fissa: return .fissa(true, q)
        case .sgancia: return .fissa(false, q)
        case .nascondi: return .nascondi(q)
        case .chiudi: return .chiudi(q)
        case .richiama: return .richiama(q)
        }
    }

    /// La risposta a «Sir, quale tab?» (dopo «chiudi la tab» con tutte e due aperte).
    static func rispostaQuale(_ frase: String) -> QualeTab? {
        let t = pulisci(frase).replacingOccurrences(of: #"^(chiudi |chiudimi )"#, with: "", options: .regularExpression)
        let bassa: Set<String> = ["la bassa", "quella bassa", "bassa", "la tab bassa", "quella sotto", "la sotto", "sotto", "quella di sotto",
                                  "la piccola", "quella piccola", "le pagine", "quella delle pagine", "la tab delle pagine"]
        let alta: Set<String> = ["l alta", "la alta", "lalta", "quella alta", "alta", "la tab alta", "quella sopra", "la sopra", "sopra",
                                 "quella di sopra", "la grande", "quella grande", "la v", "la tre v"]
        let tutte: Set<String> = ["tutte e due", "tutte e due le tab", "entrambe", "tutte", "tutte due", "le tab", "tutte e due chiudile"]
        if bassa.contains(t) { return .bassa }
        if alta.contains(t) { return .alta }
        if tutte.contains(t) { return .tutte }
        return nil
    }

    /// Senza «Jarvis» vale solo quando la tab di cui parla è sullo schermo. «Aprila», «la seconda» senza «foto» valgono per la tab
    /// solo finché lui non ha chiesto altro a JARVIS (poi potrebbero voler dire altro: una mail appena letta, una domanda di JARVIS
    /// «la prima o la seconda?»). Richiamare una tab che non c'è vuole «Jarvis».
    @MainActor var valeSenzaNome: Bool {
        let alta = Filo.condiviso.aperta, bassa = Pagine.condivisa.su
        func vale(_ q: QualeTab) -> Bool {
            switch q {
            case .alta: return alta
            case .bassa: return bassa
            case .tutte, .vista: return alta || bassa
            }
        }
        switch self {
        case .vedi(_, let esplicito): return Filo.condiviso.mediaInVista && (esplicito || Filo.condiviso.fotoUltimaParola)
        case .foto: return Filo.condiviso.haFoto
        case .pagina, .paginaApri, .paginaChiudi: return bassa
        case .lancia: return alta || bassa
        case .sposta(let n, let su):
            let v = n.isEmpty ? nil : Filo.condiviso.sezioneAperta(n)
            guard n.isEmpty || v != nil else { return false }
            let sale = su ?? !(v.map { Pagine.condivisa.in3V.contains($0.id) } ?? false)    // senza quale: dove non sta
            return sale ? bassa : alta
        case .richiama: return false
        case .gradino(_, let q), .misura(_, let q), .fissa(_, let q), .nascondi(let q), .chiudi(let q): return vale(q)
        }
    }
}
#endif
