#if os(iOS)
import Foundation
import CoreGraphics
import SwiftUI
import UIKit
import Combine

// MARK: - 14.0 (29) · IL TRASCINAMENTO DALLA TAB BASSA ALLA 3V (8 dic, il signore: «tengo premuto sulle sezioni della tab bassa e le
// trascino nella tab alta… la solita cosa olografica»; «rimane della stessa dimensione… quando è zoomata è della dimensione della tab
// zoomata»; «permettimi di lanciarla… fluida, reattiva, col feedback aptico quando la prendo e quando la lancio»; «dove la lascio lì si
// apre, non attirata in alto a sinistra»). Come la pagina di prova «JARVIS · Trascina» (mockup approvato, versione 1796717055-a29d).
// Una carta tenuta ferma 0,45 s si aggancia (due colpi) e diventa un ologramma grande quanto la carta, sotto il dito; la 3V si accende
// (se non c'era compare); lasciata sopra si scioglie lì, lanciata prosegue con la velocità del dito e rallenta: se la corsa incrocia la
// 3V ci entra, se no torna alla carta. Entrata: la sezione si chiude e la sua scheda (il piccolo ologramma e i dati) resta nella 3V,
// fissata. Tenuta ferma e lasciata: fissa la tab bassa, come prima.

/// La scheda di una sezione nella 3V: il piccolo ologramma (ritaglio della sua miniatura) e i dati che la sezione dice a JARVIS.
struct SchedaTab: Equatable {
    let sezione: String
    let immagine: UIImage?
    let grande: String
    let piccole: [String]

    /// Dalla riga che la sezione manda alla regia («Sezione Meteo. luogo: Milano · adesso 14°…»): il primo pezzo grande, i
    /// successivi sotto. Le sezioni che non la mandano ancora mostrano il loro ologramma (i dati arrivano con le schede vere).
    static func di(sezione: String, immagine: UIImage?, stato: String?) -> SchedaTab {
        let mini: UIImage? = immagine.map { ritaglio($0, sezione: sezione) }
        var t = (stato ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("Sezione ") {
            if let punto = t.range(of: ". ") { t = String(t[punto.upperBound...]) } else { t = "" }
        }
        let pezzi: [String] = t.components(separatedBy: " · ")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.lowercased().hasPrefix("scheda ") }
            .map { (p: String) -> String in p.prefix(1).uppercased() + p.dropFirst() }
        guard let primo = pezzi.first else {
            return SchedaTab(sezione: sezione, immagine: mini, grande: sezione, piccole: ["I dati arrivano con le prossime build"])
        }
        return SchedaTab(sezione: sezione, immagine: mini, grande: String(primo.prefix(90)),
                         piccole: pezzi.dropFirst().prefix(3).map { String($0.prefix(140)) })
    }

    /// Dove sta l'ologramma dentro la miniatura (240 × 519) di ogni sezione: gli stessi ritagli della pagina di prova.
    private static let ritagli: [String: CGRect] = [
        "foto": CGRect(x: 16, y: 142, width: 208, height: 108), "serata": CGRect(x: 12, y: 262, width: 220, height: 150),
        "bea": CGRect(x: 16, y: 100, width: 208, height: 130), "browser": CGRect(x: 20, y: 190, width: 200, height: 130),
        "confidente": CGRect(x: 16, y: 128, width: 208, height: 130), "cucina": CGRect(x: 16, y: 150, width: 208, height: 130),
        "impostazioni": CGRect(x: 10, y: 150, width: 220, height: 90), "lidar": CGRect(x: 16, y: 140, width: 208, height: 82),
        "profiler": CGRect(x: 16, y: 150, width: 208, height: 150), "ricordi": CGRect(x: 16, y: 100, width: 208, height: 150),
        "satellite": CGRect(x: 16, y: 92, width: 208, height: 148), "scanner": CGRect(x: 10, y: 160, width: 220, height: 170),
        "sentinella": CGRect(x: 10, y: 400, width: 220, height: 100), "shazam": CGRect(x: 16, y: 80, width: 208, height: 170),
        "social": CGRect(x: 10, y: 170, width: 220, height: 80), "studio": CGRect(x: 16, y: 200, width: 208, height: 130),
        "trainer": CGRect(x: 40, y: 165, width: 160, height: 165), "travel": CGRect(x: 10, y: 160, width: 220, height: 90),
        "wiretap": CGRect(x: 40, y: 235, width: 160, height: 80), "occhi": CGRect(x: 16, y: 380, width: 208, height: 120),
        "messaggi": CGRect(x: 118, y: 128, width: 114, height: 80),
    ]

    static func ritaglio(_ img: UIImage, sezione: String) -> UIImage {
        guard let cg = img.cgImage else { return img }
        let r: CGRect = ritagli[sezione.lowercased()] ?? CGRect(x: 16, y: 86, width: 208, height: 130)
        let k = CGFloat(cg.width) / 240
        guard let c = cg.cropping(to: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)) else { return img }
        return UIImage(cgImage: c, scale: img.scale, orientation: img.imageOrientation)
    }
}

/// La pagina presa: dove sta, cosa fa, dove va. Lo strato (StratoTrascina) la disegna a ogni fotogramma.
@MainActor
final class Trascina: ObservableObject {
    static let condiviso = Trascina()

    /// C'è una pagina in mano (o in volo): lo strato disegna.
    @Published private(set) var attiva = false
    /// La carta che è diventata ologramma: nella tab bassa resta un'ombra.
    @Published private(set) var fantasma: UUID?
    private(set) var immagine: UIImage?
    private(set) var misura: CGSize = .zero
    /// 14.0 (30) (il signore, 17:11: «cerca di fluidificarlo il più possibile»): il bordo di luce e il bagliore, fotografati una volta
    /// quando la pagina si prende (per misura): in volo si sposta una foto, non si ridisegnano ombra e sfocatura a ogni fotogramma.
    private(set) var alone: UIImage?
    private var aloni: [String: UIImage] = [:]
    static let margineAlone: CGFloat = 26

    private var nome = ""
    private var voce: UUID?
    private var indice = 0
    private var totale = 0
    private var chiudiSezione: ((UUID) -> Void)?
    private var dito: CGPoint = .zero
    private var inizio: CGPoint = .zero
    private var scarto: CGSize = .zero
    private var casa: CGPoint = .zero
    private var nata = Date()
    private var mosso = false
    private var sopra = false
    private var eraAperta = false

    private enum Fase {
        case dito
        case vola(da: CGPoint, a: CGPoint, t0: Date, durata: Double)
        case scioglie(da: CGPoint, t0: Date)
        case torna(da: CGPoint, a: CGPoint, t0: Date)
    }
    private var fase: Fase = .dito

    struct Vista {
        var pos: CGPoint
        var scala: CGFloat
        var luce: Double
        var opacita: Double
    }

    /// Agganciata: la carta `centro` (coordinate della finestra, già della misura della tab, anche ingrandita) sotto il `dito`.
    func prendi(voce v: UUID, nome n: String, immagine im: UIImage?, centro: CGPoint, misura m: CGSize, dito d: CGPoint,
                indice i: Int, totale t: Int, chiudi: @escaping (UUID) -> Void) {
        guard !attiva else { return }
        voce = v
        nome = n
        immagine = im
        misura = m
        alone = aloneDi(m)
        dito = d
        inizio = d
        scarto = CGSize(width: centro.x - d.x, height: centro.y - d.y)
        casa = centro
        indice = i
        totale = t
        chiudiSezione = chiudi
        nata = Date()
        mosso = false
        sopra = false
        fase = .dito
        let filo = Filo.condiviso
        eraAperta = filo.aperta
        if !eraAperta { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { _ = filo.richiama(muto: true) } }
        filo.bersaglio = 1
        fantasma = v
        attiva = true
        Aptica.presaTab()
    }

    /// Il dito si muove: l'ologramma lo segue uno a uno; sopra la 3V lei si accende di più (e un tocco leggero).
    func segui(_ p: CGPoint) {
        guard attiva, case .dito = fase else { return }
        dito = p
        if hypot(p.x - inizio.x, p.y - inizio.y) > 10 { mosso = true }
        let s = sopra3V(p)
        guard s != sopra else { return }
        sopra = s
        Filo.condiviso.bersaglio = s ? 2 : 1
        if s { Aptica.sopraTab() }
    }

    /// Il dito si alza (`velocita` in punti al secondo, nella finestra).
    func lascia(dito p: CGPoint, velocita v: CGSize) {
        guard attiva, case .dito = fase else { return }
        dito = p
        let pos = CGPoint(x: p.x + scarto.width, y: p.y + scarto.height)
        let sp = Double(hypot(v.width, v.height)) / 1000                     // punti al millisecondo
        let dentro = sopra3V(p)
        if !mosso && !dentro { torna(da: pos, fissa: true); return }        // tenuta ferma: fissa la tab bassa, come prima
        if sp > 0.4 { Aptica.lancioTab(); lancia(da: pos, v: v, sp: sp, dentro: dentro); return }
        if dentro { sciogli(da: pos) } else { torna(da: pos, fissa: false) }
    }

    /// 14.0 (30) · «lanciala nella tab»: appena agganciata (il lampo si vede), parte verso il centro della 3V alla velocità di un
    /// lancio deciso, e ci entra come lanciata col dito. La 3V appena richiamata: si aspetta che abbia il suo posto.
    func lanciaVerso3V() {
        guard attiva, case .dito = fase else { return }
        let da = CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height)
        let filo = Filo.condiviso
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(filo.rettScheda.width > 20 ? 180 : 420))
            guard self.attiva, case .dito = self.fase else { return }
            let r = filo.rettScheda
            guard filo.aperta, r.width > 20 else { self.torna(da: da, fissa: false); return }
            let verso = CGPoint(x: r.midX - da.x, y: r.midY - da.y)
            let n = max(1, hypot(verso.x, verso.y))
            Aptica.lancioTab()
            self.lancia(da: da, v: CGSize(width: verso.x / n * 2400, height: verso.y / n * 2400), sp: 2.4, dentro: false)
        }
    }

    /// Interrotta (il pizzico): torna alla sua carta.
    func annulla() {
        guard attiva, case .dito = fase else { return }
        torna(da: CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height), fissa: false)
    }

    /// Dove sta adesso (lo legge lo strato a ogni fotogramma).
    func vista(_ ora: Date) -> Vista {
        switch fase {
        case .dito:
            let colpo = 1 - Trascina.esce(min(1, ora.timeIntervalSince(nata) / 0.22))     // l'aggancio: un lampo che si spegne
            return Vista(pos: CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height), scala: 1 + 0.05 * CGFloat(colpo), luce: 0.4 * colpo, opacita: 1)
        case let .vola(da, a, t0, durata):
            let e = Trascina.esce(min(1, ora.timeIntervalSince(t0) / durata))
            return Vista(pos: Trascina.fra(da, a, e), scala: 1, luce: 0, opacita: 1)
        case let .scioglie(da, t0):
            let u = min(1, ora.timeIntervalSince(t0) / 0.19), e = 1 - (1 - u) * (1 - u)
            return Vista(pos: da, scala: 1 + 0.07 * CGFloat(e), luce: 0.5 * e, opacita: 1 - e)
        case let .torna(da, a, t0):
            let u = min(1, ora.timeIntervalSince(t0) / 0.26)
            return Vista(pos: Trascina.fra(da, a, Trascina.esce(u)), scala: 1, luce: 0, opacita: u < 0.7 ? 1 : 1 - (u - 0.7) / 0.3)
        }
    }

    // MARK: dentro

    private func sopra3V(_ p: CGPoint) -> Bool {
        let filo = Filo.condiviso, r = filo.rettScheda
        guard filo.aperta, r.width > 20 else { return false }
        let alta = max(r.height, 120 * filo.scalaVista)
        return CGRect(x: r.minX - 18, y: r.minY - 18, width: r.width + 36, height: alta + 42).contains(p)
    }

    /// Lanciata: prosegue con la velocità del dito e rallenta. Se la corsa incrocia la 3V ci entra (e si scioglie dove arriva).
    private func lancia(da: CGPoint, v: CGSize, sp: Double, dentro: Bool) {
        let n = max(0.001, hypot(v.width, v.height))
        let dir = CGPoint(x: v.width / n, y: v.height / n)
        let filo = Filo.condiviso
        let r = filo.rettScheda.insetBy(dx: 18, dy: 18)
        var arrivo: CGPoint?
        if dentro {
            let k = CGFloat(min(30, sp * 40))
            arrivo = CGPoint(x: da.x + dir.x * k, y: da.y + dir.y * k)
        } else if filo.aperta, !r.isNull, r.width > 0, r.height > 0 {
            var k: CGFloat = 0
            while k <= 760 {
                let q = CGPoint(x: da.x + dir.x * k, y: da.y + dir.y * k)
                if r.contains(q) { arrivo = CGPoint(x: q.x + dir.x * 22, y: q.y + dir.y * 22); break }
                k += 4
            }
        }
        let entra = arrivo != nil
        if entra { filo.bersaglio = 2 }
        let schermo: CGRect = FasciaAlta.finestra?.bounds ?? CGRect(x: 0, y: 0, width: 390, height: 844)
        let libera = CGFloat(min(520, sp * 300))
        let a: CGPoint = arrivo ?? CGPoint(x: max(20, min(schermo.width - 20, da.x + dir.x * libera)),
                                          y: max(70, min(schermo.height - 50, da.y + dir.y * libera)))
        let dist = Double(hypot(a.x - da.x, a.y - da.y))
        let durata = max(0.14, min(0.43, 3 * dist / max(0.3, sp) / 1000))   // parte alla velocità del dito
        fase = .vola(da: da, a: a, t0: Date(), durata: durata)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(durata * 1000)))
            guard self.attiva else { return }
            if entra { self.sciogli(da: a) } else { self.torna(da: a, fissa: false) }
        }
    }

    /// Si scioglie nella luce dove si trova ed entra nella 3V.
    private func sciogli(da: CGPoint) {
        fase = .scioglie(da: da, t0: Date())
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(190))
            self.arrivata()
        }
    }

    /// Dentro: la scheda della sezione nella 3V (fissata), la sezione si chiude, le carte chiudono il buco.
    private func arrivata() {
        guard attiva, let id = voce else { return }
        let scheda = SchedaTab.di(sezione: nome, immagine: immagine, stato: Regia.condivisa.statoPerTab(nome))
        let filo = Filo.condiviso
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { filo.mostraScheda(scheda) }
        filo.bersaglio = 3                                                 // il lampo dell'arrivo nella cornice
        Aptica.arrivoTab()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(520))
            if filo.bersaglio == 3 { filo.bersaglio = 0 }
        }
        let chiudi = chiudiSezione, i = indice, n = totale
        fine()
        chiudi?(id)
        Pagine.condivisa.vaiA(min(i, max(0, n - 2)), totale: max(1, n - 1))
    }

    /// Altrove: torna alla sua carta (tenuta ferma: in più fissa la tab bassa). La 3V, se non c'era, se ne va di nuovo.
    private func torna(da: CGPoint, fissa: Bool) {
        fase = .torna(da: da, a: casa, t0: Date())
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard self.attiva else { return }
            let filo = Filo.condiviso
            filo.bersaglio = 0
            if !self.eraAperta { withAnimation(.timingCurve(0.4, 0, 0.8, 0.4, duration: 0.24)) { filo.rimandaVia() } }
            self.fine()
            if fissa { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.22)) { Pagine.condivisa.fissaOSgancia() } }
        }
    }

    private func fine() {
        attiva = false
        fantasma = nil
        fase = .dito
        voce = nil
        chiudiSezione = nil
    }

    /// Il bordo di luce e il bagliore della pagina presa, grande `m`, fotografati (uno per misura, poi si riusano).
    private func aloneDi(_ m: CGSize) -> UIImage? {
        let chiave = "\(Int(m.width.rounded()))x\(Int(m.height.rounded()))"
        if let a = aloni[chiave] { return a }
        let forma = RoundedRectangle(cornerRadius: 4)
        let vista = ZStack {
            forma.stroke(Olo.azzurro.opacity(0.3), lineWidth: 6).blur(radius: 5).clipShape(forma)
            forma.strokeBorder(TintaTab.chiaro.opacity(0.85), lineWidth: 1)
        }
        .frame(width: m.width, height: m.height)
        .shadow(color: Olo.azzurro.opacity(0.45), radius: 12)
        .padding(Trascina.margineAlone)
        let foto = ImageRenderer(content: vista)
        foto.scale = FasciaAlta.finestra?.traitCollection.displayScale ?? 3
        guard let a = foto.uiImage else { return nil }
        if aloni.count > 12 { aloni.removeAll() }
        aloni[chiave] = a
        return a
    }

    private static func esce(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
    private static func fra(_ a: CGPoint, _ b: CGPoint, _ e: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * CGFloat(e), y: a.y + (b.y - a.y) * CGFloat(e))
    }
}

/// Lo strato sopra tutto (le due tab comprese) dove vola l'ologramma: non prende mai il dito.
struct StratoTrascina: View {
    @ObservedObject private var t = Trascina.condiviso

    var body: some View {
        GeometryReader { geo in
            let o = geo.frame(in: .global).origin
            if t.attiva {
                TimelineView(.animation(minimumInterval: nil, paused: !t.attiva)) { tl in
                    let v = t.vista(tl.date)
                    OlografiaPresa(immagine: t.immagine, alone: t.alone, misura: t.misura)
                        .scaleEffect(v.scala)
                        .brightness(v.luce)
                        .opacity(v.opacita)
                        .position(x: v.pos.x - o.x, y: v.pos.y - o.y)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// L'ologramma: la pagina vera, trasparente (si riconosce), velata di ciano, col bordo di luce. Niente altro.
/// 14.0 (30): il bordo e il bagliore sono una foto (`alone`), fatta quando la pagina si prende.
private struct OlografiaPresa: View {
    let immagine: UIImage?
    let alone: UIImage?
    let misura: CGSize

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: 4)
        ZStack {
            if let immagine {
                Image(uiImage: immagine)
                    .resizable()
                    .scaledToFill()
                    .frame(width: misura.width, height: misura.height, alignment: .top)
                    .clipped()
                    .saturation(0.6)
                    .contrast(1.1)
                    .brightness(0.1)
                    .opacity(0.52)
                    .blendMode(.screen)
            }
            LinearGradient(colors: [Olo.azzurro.opacity(0.22), Olo.azzurro.opacity(0.06), Olo.azzurro.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                .blendMode(.screen)
        }
        .frame(width: misura.width, height: misura.height)
        .clipShape(forma)
        .overlay {
            if let alone {
                Image(uiImage: alone)
                    .resizable()
                    .frame(width: misura.width + 2 * Trascina.margineAlone, height: misura.height + 2 * Trascina.margineAlone)
            } else {
                forma.strokeBorder(TintaTab.chiaro.opacity(0.85), lineWidth: 1)
            }
        }
    }
}

/// La scheda nella 3V: il piccolo ologramma della sezione e i suoi dati (il primo grande, gli altri sotto). Come la pagina di prova.
struct SchedaTabVista: View {
    let s: SchedaTab
    private static let testo = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Group {
                if let im = s.immagine {
                    Image(uiImage: im).resizable().scaledToFill()
                } else {
                    Color.clear
                }
            }
            .frame(width: 66, height: 46)
            .brightness(0.12)
            .contrast(1.15)
            .background(Color(red: 2 / 255, green: 9 / 255, blue: 11 / 255))
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Olo.azzurro.opacity(0.38), lineWidth: 1))
            .shadow(color: Olo.azzurro.opacity(0.18), radius: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.grande)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SchedaTabVista.testo)
                    .lineLimit(2)
                ForEach(Array(s.piccole.enumerated()), id: \.offset) { voce in
                    Text(voce.element)
                        .font(.system(size: 10))
                        .foregroundStyle(SchedaTabVista.testo.opacity(0.72))
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 5)
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
    }
}
#endif
