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
        .onTapGesture { if case .media(let i) = c { apri(i) } }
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
                Miniatura(immagine: Immagine(locale: media[i].id), lato: 160)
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
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
        _ = Filo.condiviso.apriMedia(i)
    }

    private func etichetta(_ m: MediaFilo) -> String {
        m.secondi.map { "Video di \(VideoBreve.durata($0))" } ?? "Foto"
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

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Miniatura(immagine: Immagine(locale: media.id), lato: grande ? 420 : 160)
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

/// La misura delle tab col pizzico: 1 la loro, 1,6 grande (o meno, se lo schermo è stretto); oltre si sente l'elastico.
enum ZoomTab {
    static let grande: CGFloat = 1.6
    /// La molla di iOS (risposta 0,36 s, smorzamento 0,8): un filo di rimbalzo e poi ferma, come lo zoom delle Foto.
    static let molla = Animation.spring(response: 0.36, dampingFraction: 0.8)
    /// La misura grande della tab alta che resta tutta nello schermo (212 punti di tab, 10 di margine per lato).
    static var massimoAlta: CGFloat {
        let w = FasciaAlta.finestra?.bounds.width ?? 390
        return min(1.72, max(1, (w - 20) / 212))
    }

    static func elastico(_ s: CGFloat, massimo: CGFloat) -> CGFloat {
        if s > massimo { return massimo + (s - massimo) * 0.25 }
        if s < 1 { return 1 - (1 - s) * 0.25 }
        return s
    }

    /// Dove va lasciata: la misura più vicina a dove arriverebbe con la velocità delle dita (un gesto svelto decide da solo).
    static func scatto(_ s: CGFloat, velocita v: CGFloat, massimo: CGFloat) -> CGFloat {
        let dove = s + v * 0.18
        let g = min(grande, massimo)
        return abs(g - dove) < abs(1 - dove) ? g : 1
    }

    static func tocca(_ inizio: Bool) {
        if inizio { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
        else { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.8) }
    }
}

/// Mentre le dita lavorano: la griglia olografica che scorre dentro la cornice, la luce ai bordi e la scala («ZOOM 140%»).
struct VeloZoom: View {
    let scala: CGFloat
    var dentro = EdgeInsets(top: 24, leading: 4, bottom: 3, trailing: 4)
    var body: some View {
        TimelineView(.animation) { tl in
            let s = CGFloat(tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 12)
            Canvas { gc, size in
                var p = Path()
                var x = s
                while x < size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)); x += 12 }
                var y = s
                while y < size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)); y += 12 }
                gc.stroke(p, with: .color(Olo.azzurro.opacity(0.07)), lineWidth: 1)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Olo.azzurro.opacity(0.35), lineWidth: 6).blur(radius: 8))
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .padding(dentro)
        .overlay(alignment: .topLeading) {
            Text("ZOOM \(Int((scala * 100).rounded()))%")
                .font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1.6)
                .foregroundStyle(TintaTab.chiaro)
                .shadow(color: Olo.azzurro.opacity(0.95), radius: 3)
                .padding(.leading, 10)
                .padding(.top, 4)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

// MARK: - i comandi a voce delle tab (il signore, 05:08: «tutto comandato vocalmente, tipo fissa la tab»; 05:09: «trova comandi
// adatti e cool»). «Fissala», «tienila», «riportami la tab» c'erano già (Insieme).

nonisolated enum ComandoTab: Equatable {
    case zoom(Bool)              // «ingrandisci la tab» / «tab normale»
    case apri                    // «apri la tab»
    case riduci                  // «riduci la tab»
    case chiudi                  // «chiudi la tab», «via la tab»
    case vedi(Int)               // «aprila», «a tutto schermo» (0), «la seconda» (1)…, «l'ultima» (-1)
    case pagine(Bool)            // «pagine grandi» / «pagine normali» (la tab bassa)

    static func riconosci(_ frase: String) -> ComandoTab? {
        let t = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
            .replacingOccurrences(of: #"[^a-z ]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+(sir|jarvis)\s*$"#, with: "", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        func e(_ r: String) -> Bool { t.range(of: "^(" + r + ")$", options: .regularExpression) != nil }
        if e("ingrandisci la tab|ingrandisci la tab alta|ingrandiscila|tab grande|la tab grande|fai la tab grande|allarga la tab|zooma la tab|zoom sulla tab") { return .zoom(true) }
        if e("tab normale|la tab normale|rimpicciolisci la tab|rimpiccioliscila|rimetti la tab normale|torna normale|tab alla misura normale") { return .zoom(false) }
        if e("riduci la tab|riducila|stringi la tab|compatta la tab|riduci la tab alta") { return .riduci }
        if e("apri la tab|apri la tab intera|tab intera|riapri la tab|apri la tab alta") { return .apri }
        if e("chiudi la tab|chiudi la tab alta|via la tab|togli la tab|nascondi la tab") { return .chiudi }
        if e("pagine grandi|ingrandisci le pagine|ingrandisci la tab bassa|tab bassa grande|la tab bassa grande") { return .pagine(true) }
        if e("pagine normali|rimpicciolisci le pagine|tab bassa normale|la tab bassa normale|rimpicciolisci la tab bassa") { return .pagine(false) }
        if e("aprila|aprilo|fammela vedere|fammelo vedere|mostramela|mostramelo|a tutto schermo|mettila a tutto schermo|mettilo a tutto schermo|aprila a tutto schermo|aprilo a tutto schermo") { return .vedi(0) }
        // «la seconda», «il terzo», «apri la quarta foto», «fammi vedere il secondo video», «l'ultima»
        let ordinali = ["prim": 0, "second": 1, "terz": 2, "quart": 3, "quint": 4]
        let m = t.replacingOccurrences(of: #"^(apri |aprimi |fammi vedere |mostrami |guarda |vediamo )"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #" (foto|video)$"#, with: "", options: .regularExpression)
        for (radice, i) in ordinali where m == "la " + radice + "a" || m == "il " + radice + "o" { return .vedi(i) }
        if m == "l ultima" || m == "l ultimo" || m == "lultima" || m == "lultimo" { return .vedi(-1) }
        return nil
    }

    /// Senza «Jarvis» vale solo quando la cosa di cui parla è sullo schermo (la tab alta, le sue foto, la tab bassa).
    @MainActor var valeSenzaNome: Bool {
        switch self {
        case .vedi: return Filo.condiviso.mediaInVista
        case .pagine: return Pagine.condivisa.su
        default: return !Filo.condiviso.visti.isEmpty
        }
    }
}
#endif
