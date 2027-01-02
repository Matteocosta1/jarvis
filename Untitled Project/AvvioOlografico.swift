#if os(iOS)
import Combine
import Foundation
import CoreGraphics
import SwiftUI

// MARK: - 20 nov · AVVIO «SINGOLO» (scelto dal signore sul mockup v33: «Singolo è veramente bello»)
// Le 6 icone in alto non arrivano più da destra: nascono una alla volta come ologramma GRANDE dove nasce la tab (in alto a destra),
// dentro un anello sottile che si riempie con la percentuale; ognuna si accende tremolando, resta un attimo (lo stesso per tutte) e sul suo suono di
// caricamento si stringe e vola al suo posto, dove diventa l'icona vera con un lampo. Sotto l'anello la percentuale grande e
// PREFERENZE; su «operational» OPERATIVI, poi tutto si spegne tremolando.
// I tempi sono le parole vere della voce d'avvio (avvio.m4a, trascritta parola per parola, identici al mockup `VOCE_AVVIO`):
// «Importing (10,02) all preferences (10,64) … Systems are now fully operational (14,44)». Le icone si posano sui suoni di
// `Avvio.testaVoce`. Tutto è una funzione del tempo della traccia, ridisegnata a ogni fotogramma (120 Hz): niente ritardi in fila.

/// I posti delle 6 icone in alto (Social … Impostazioni), misurati nella schermata: lì l'ologramma si posa.
nonisolated struct PostiTesta: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// La partitura dell'avvio olografico (secondi dall'inizio della voce d'avvio, come `Avvio.testaVoce`).
enum AvvioOlo {
    static let importing = 10.02          // «Importing»: si accendono il campo, l'anello e la percentuale
    static let preferences = 10.64        // «preferences» nella voce (fino al 14 dic qui nasceva il primo ologramma)
    /// 15.0 (21) (14 dic, il signore: «la prima icona carica più lenta delle altre… la voglio come le altre»): il primo ologramma nasceva
    /// su «preferences» e restava 1,1 s, gli altri 0,6 s; il primo tratto della percentuale durava 1,7 s, gli altri 0,5. Ora il primo
    /// tratto parte un passo prima del primo suono, alla stessa distanza che c'è fra il primo e il secondo: tutti i tratti uguali.
    static var inizioPrimo: Double {
        let t = Avvio.testaVoce
        return t.count > 1 ? 2 * t[0] - t[1] : preferences
    }
    /// 15.0 (10): con la settima icona (Impostazioni a 14,791 s) OPERATIVI e lo spegnimento aspettano l'ultima, come il mockup
    /// (avvio-singolo.js: OPERATIVI a max(14,44, ultima), lo spegnimento a max(15,08 − 0,3, ultima + 0,2), lungo 0,34 s).
    static let parolaOperational = 14.44                                           // la parola «operational» nella voce (la tab PAGINE)
    static var posate: Double { Avvio.testaVoce.last ?? parolaOperational }                                    // l'ultima icona in alto al suo posto
    static var operational: Double { max(parolaOperational, Avvio.testaVoce.last ?? parolaOperational) }   // OPERATIVI e il lampo dell'anello
    static var spegni: Double { max(14.78, (Avvio.testaVoce.last ?? 0) + 0.2) }      // si spegne tremolando…
    static var fine: Double { spegni + 0.34 }                                       // …ed è sparito
    static let accensione = 0.34          // l'ologramma si accende
    static let accensioneAnello = 0.42    // anello e scritte si accendono
    static let volo = 0.28                // l'ologramma si stringe e vola al suo posto
    static let lato: CGFloat = 74         // l'ologramma grande (punti)
    static let raggio: CGFloat = 58       // l'anello

    /// La percentuale: 0 fino a `inizioPrimo`, +1/8 a ogni suono di caricamento (15.0 (35): otto icone), 100 sull'ultimo (sale continua tra un suono e l'altro).
    static func percento(_ t: Double) -> Double {
        let tempi = Avvio.testaVoce
        guard t > inizioPrimo, !tempi.isEmpty else { return 0 }
        let n = Double(tempi.count)
        for j in tempi.indices {
            let a = j == 0 ? inizioPrimo : tempi[j - 1], b = tempi[j]
            if t <= b { return (Double(j) + (t - a) / (b - a)) / n * 100 }
        }
        return 100
    }

    /// Quando nasce l'ologramma `j`: 0,06 s prima che si posi il precedente (il primo, 0,06 s prima di `inizioPrimo`): restano tutti uguali.
    static func nascita(_ j: Int) -> Double { (j == 0 ? inizioPrimo : Avvio.testaVoce[j - 1]) - 0.06 }

    /// L'accensione di un ologramma (come il mockup): trema (opacità 0 · ,8 · ,2 · ,95 · ,5 · 1), si rivela dall'alto, il lampo si spegne.
    static func accendi(_ u: Double) -> (opacita: Double, rivela: Double, luce: Double) {
        let x = min(1, max(0, u))
        return (spezzata(x, [(0, 0), (0.25, 0.8), (0.4, 0.2), (0.55, 0.95), (0.7, 0.5), (1, 1)]), x, 1.5 + (1 - 1.5) * x)
    }

    /// Lo spegnimento tremolante di tutta la scena.
    static func spento(_ t: Double) -> Double {
        guard t > spegni else { return 1 }
        return spezzata(min(1, (t - spegni) / (fine - spegni)), [(0, 1), (0.2, 0.3), (0.35, 0.85), (0.6, 0.1), (0.72, 0.5), (1, 0)])
    }

    /// Valore di una spezzata [(x, y)] in x (x crescenti, da 0 a 1).
    static func spezzata(_ x: Double, _ punti: [(Double, Double)]) -> Double {
        guard let primo = punti.first else { return 0 }
        if x <= primo.0 { return primo.1 }
        for k in 1..<punti.count where x <= punti[k].0 {
            let (x0, y0) = punti[k - 1], (x1, y1) = punti[k]
            return y0 + (y1 - y0) * (x - x0) / max(x1 - x0, 0.0001)
        }
        return punti[punti.count - 1].1
    }

    /// Curva di Bézier cubica come in CSS (`cubic-bezier(x1, y1, x2, y2)`), valutata in x.
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double) -> Double {
        let x = min(1, max(0, x))
        func cx(_ s: Double) -> Double { 3 * x1 * s * (1 - s) * (1 - s) + 3 * x2 * s * s * (1 - s) + s * s * s }
        func cy(_ s: Double) -> Double { 3 * y1 * s * (1 - s) * (1 - s) + 3 * y2 * s * s * (1 - s) + s * s * s }
        var lo = 0.0, hi = 1.0, s = x
        for _ in 0..<24 {                                   // bisezione: stabile anche dove la curva è piatta
            s = (lo + hi) / 2
            if cx(s) < x { lo = s } else { hi = s }
        }
        return cy(s)
    }
}

/// La scena olografica dell'avvio, sopra titolo e reattore (non si tocca: i tocchi passano sotto). Identica al mockup Novità
/// (versione A3 «SINGOLO», `olo3Avvia`): stesse misure, stessi tempi, stesse curve.
struct AvvioOlografico: View {
    /// La chiave del riquadro della testata in `PostiTesta` (le icone sono 0…5).
    static let testata = -1

    /// L'istante in cui parte la voce d'avvio (il tempo 0 di `AvvioOlo` e di `Avvio.testaVoce`).
    let inizio: Date
    /// Avvio interrotto (voce sfumata prima): da qui si spegne tremolando come alla fine.
    let spegniDa: Date?
    /// La testata (titolo e icone), nello spazio di questa vista: sotto di lei, a destra, nasce la tab e lì nasce l'anello.
    let testata: CGRect?
    /// I disegni delle 6 icone in alto, nello spazio di questa vista: lì si posa l'ologramma.
    let posti: [CGRect]
    /// Quante icone vere sono già al loro posto: l'ologramma resta finché la sua icona non c'è (nessun fotogramma vuoto). Si legge a ogni fotogramma.
    let passi: PassiAvvio

    // 20 nov, 06:06 (il signore: «deve essere quel ciano chiaro che non è bianco»): tutto nel ciano chiaro degli ologrammi di JARVIS
    // (#8FF0FF, lo stesso dell'ologramma della ruota), con gli aloni nel ciano pieno; prima era quasi bianco (#B4F7FF)
    fileprivate static let chiaro = Color(red: 138 / 255, green: 242 / 255, blue: 242 / 255)     // #8ff0ff
    private static let buio = Color(red: 2 / 255, green: 9 / 255, blue: 12 / 255)
    /// Il riquadro dell'anello (raggio 58 + le tacche), come `S` del mockup.
    private static let latoAnello: CGFloat = AvvioOlo.raggio * 2 + 8

    /// 2 gen 2027 (fluidità): la scena si monta mentre la voce parla e non si muove niente, trasparente, e il suo tempo parte solo un attimo prima di
    /// «Importing». Prima ogni ologramma si costruiva nell'istante in cui nasceva (lo scatto che si vedeva) e per dieci secondi si contava a vuoto.
    @State private var montata = false
    @State private var viva = false
    private static let montaggio = 6.0

    var body: some View { let _ = RegistaTocco.conta("AvvioOlografico");
        TimelineView(.animation(minimumInterval: nil, paused: !viva)) { ctx in
            if montata { scena(viva ? ctx.date.timeIntervalSince(inizio) : 0, spento: spegniDa.map { ctx.date.timeIntervalSince($0) }) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .compitoPer(inizio) {
            for (quando, fai) in [(Self.montaggio, { montata = true }), (AvvioOlo.importing - 0.05, { viva = true })] {
                let manca = quando - Date().timeIntervalSince(inizio)
                if manca > 0 { try? await Task.sleep(for: .seconds(manca)) }
                guard !Task.isCancelled else { return }
                fai()
            }
        }
    }

    @ViewBuilder
    private func scena(_ t: Double, spento: Double?) -> some View {
        if t < AvvioOlo.fine, let testata, posti.count == ContentView.postoTesta.totale {
            // come il mockup: il centro della zona dove nasce la tab (a 10 punti dal bordo, larga 212: W − 116) e 86 punti sotto
            // l'inizio della tab (6 punti sotto la testata, come FiloWidget)
            let cx: CGFloat = testata.maxX - 116
            let cy: CGFloat = testata.maxY + 6 + 86
            let p = AvvioOlo.percento(t)
            let acceso = AvvioOlo.accendi((t - AvvioOlo.importing) / AvvioOlo.accensioneAnello)
            let entra = AvvioOlo.bezier(0.2, 0.8, 0.2, 1, (t - AvvioOlo.importing) / AvvioOlo.accensioneAnello)
            let lampo = t > AvvioOlo.operational
                ? AvvioOlo.spezzata(min(1, (t - AvvioOlo.operational) / 0.56), [(0, 0), (0.3, 1), (1, 0)]) : 0
            // lo spegnimento: alla fine (14,78 s) o, se l'avvio è stato interrotto, da quel momento (stesso tremolio, 0,34 s)
            // 2 gen 2027 (fluidità): fino a «Importing» campo, anello e scritte ci sono già, invisibili. iOS li disegna mentre non si muove niente, e in quell'istante
            // deve solo accenderli
            let prima = t < AvvioOlo.importing
            let visibile: Double = prima ? .quasiNiente : min(AvvioOlo.spento(t), spento.map { AvvioOlo.spento(AvvioOlo.spegni + $0) } ?? 1)
            ZStack {
                // il campo di proiezione: un buio morbido senza bordi, perché la luce si legga sopra la corona (06:06: più trasparente,
                // la corona si intravede). Nel mockup è un cerchio da 250 col gradiente «circle» (che arriva all'angolo del riquadro:
                // 125 × √2), quindi le stesse percentuali qui sono su quel raggio
                Circle()
                    .fill(RadialGradient(stops: [.init(color: Self.buio.opacity(0.68), location: 0), .init(color: Self.buio.opacity(0.68), location: 0.40),
                                                 .init(color: Self.buio.opacity(0.38), location: 0.58), .init(color: Self.buio.opacity(0), location: 0.72)],
                                         center: .center, startRadius: 0, endRadius: 176.78))   // 125 × √2
                    .frame(width: 250, height: 250)
                    .opacity(prima ? .quasiNiente : min(1, max(0, (t - AvvioOlo.importing) / 0.36)))
                    .position(x: cx, y: cy + 14)
                // l'anello con le tacche, che si riempie con la percentuale
                Anello(percento: p)
                    .frame(width: Self.latoAnello, height: Self.latoAnello)
                    .shadow(color: Color.ciano.opacity(0.8), radius: 2 + 5 * lampo)
                    .brightness(0.3 * (acceso.luce - 1) + 0.18 * lampo)
                    .clipShape(DallAlto(quanto: prima ? 1 : acceso.rivela))        // si rivela dall'alto
                    .opacity(prima ? .quasiNiente : acceso.opacita)
                    .scaleEffect(CGFloat(0.6 + 0.4 * entra))
                    .rotationEffect(.degrees(-40 * (1 - entra)))
                    .position(x: cx, y: cy)
                // la percentuale grande e la scritta, 12 punti sotto l'anello
                VStack(spacing: 0) {
                    Text("\(Int(p))%")
                        .font(.system(size: 22, weight: .regular, design: .monospaced))
                        .monospacedDigit()
                    Text(t >= AvvioOlo.operational ? "OPERATIVI" : "PREFERENZE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(2)
                }
                .foregroundStyle(Self.chiaro)
                .shadow(color: Color.ciano.opacity(0.95), radius: 3)
                .shadow(color: Color.ciano.opacity(0.5), radius: 8)
                .brightness(0.3 * (acceso.luce - 1))
                .clipShape(DallAlto(quanto: prima ? 1 : acceso.rivela))
                .opacity(prima ? .quasiNiente : acceso.opacita)
                .fixedSize()
                .frame(width: 160, alignment: .top)
                .position(x: cx, y: cy + AvvioOlo.raggio + 12 + 19)
                // l'ologramma di turno (al cambio due per un attimo: uno vola via, l'altro si accende)
                ForEach(0..<posti.count, id: \.self) { j in
                    // finché la sua icona vera non è al suo posto (sul suo suono) l'ologramma c'è: fermo in fondo al volo, mai un fotogramma vuoto. Prima e dopo è
                    // già (ancora) costruito, trasparente e fermo: non costa niente
                    let si = t >= AvvioOlo.nascita(j) && passi.arrivate <= j
                    OlogrammaTesta(j: j, t: si ? t : AvvioOlo.nascita(j), si: si, cx: cx, cy: cy, posto: CGPoint(x: posti[j].midX, y: posti[j].midY))
                }
            }
            .opacity(visibile)
        }
    }

    /// L'icona in alto `j` disegnata `m` volte più grande (stesse proporzioni e stesso tratto delle icone vere, `intestazione`).
    @ViewBuilder
    static func glifo(_ j: Int, m: CGFloat) -> some View {
        switch j {
        case ContentView.postoTesta.app:
            IconaBacchetta().frame(width: 18 * m, height: 18 * m)
        case ContentView.postoTesta.obiettivi:
            IconaObiettivi().frame(width: 18 * m, height: 18 * m)
        case ContentView.postoTesta.social:
            Image("GlifoInstagram").renderingMode(.template).resizable().interpolation(.high)
                .frame(width: 15 * m, height: 15 * m).padding(1.5 * m)
        case ContentView.postoTesta.musica:
            IconaVinile().frame(width: 18 * m, height: 18 * m)
        case ContentView.postoTesta.studio:
            IconaStudio(pieno: true).frame(width: 18 * m, height: 18 * m)
        case ContentView.postoTesta.sistemi:
            Image(systemName: "server.rack").font(.system(size: 11.8 * m, weight: .semibold))
        case ContentView.postoTesta.cestino:
            Image(systemName: "trash").font(.system(size: 13.9 * m, weight: .semibold))
        default:
            Image(systemName: "gearshape").font(.system(size: 14.4 * m, weight: .regular))
        }
    }
}

/// Un ologramma delle icone in alto. Riceve solo numeri: finché non cambiano (non è ancora nato, è già volato) SwiftUI non lo rifà.
private struct OlogrammaTesta: View {
    let j: Int
    let t: Double
    let si: Bool
    let cx: CGFloat, cy: CGFloat
    /// Dove vola: il centro dell'icona vera.
    let posto: CGPoint

    var body: some View {
        let posa = Avvio.testaVoce[min(j, Avvio.testaVoce.count - 1)]
        let nasce = AvvioOlo.nascita(j)
        let parte = posa - AvvioOlo.volo
        let m: CGFloat = AvvioOlo.lato / 18                               // l'icona vera è in un riquadro da 18 punti
        let acceso = AvvioOlo.accendi((t - nasce) / AvvioOlo.accensione)
        // il volo: si stringe fino alla misura dell'icona vera e arriva al suo posto esattamente sul suo suono (come il mockup:
        // a metà strada un terzo in orizzontale e metà in verticale, un filo più luminoso)
        let e = CGFloat(AvvioOlo.bezier(0.6, 0, 0.25, 1, (t - parte) / AvvioOlo.volo))
        let f: CGFloat = 1 / m, dx: CGFloat = posto.x - cx, dy: CGFloat = posto.y - cy
        let meta: CGFloat = (1 + f) / 2
        let a: CGFloat = min(1, e / 0.5), b: CGFloat = max(0, (e - 0.5) / 0.5)
        let sx: CGFloat = e < 0.5 ? 1 + (meta - 1) * a : meta + (f - meta) * b
        let ox: CGFloat = dx * 0.3 * a + dx * 0.7 * b
        let oy: CGFloat = dy * 0.55 * a + dy * 0.45 * b
        // come nel mockup la luce del volo prende il posto di quella dell'accensione (non si sommano)
        let luce: Double = t >= parte ? (e < 0.5 ? 1 + 0.25 * Double(a) : 1.25 - 0.15 * Double(b)) : acceso.luce
        DisegnoTesta(j: j)
            .brightness(0.3 * (luce - 1))
            .clipShape(DallAlto(quanto: acceso.rivela))                    // si rivela dall'alto
            .opacity(si ? acceso.opacita : 0)
            .blendMode(.screen)                                            // luce: si somma a quello che c'è sotto
            .scaleEffect(sx)
            .offset(x: ox, y: oy)
            .position(x: cx, y: cy)
    }
}

/// Il disegno fermo di un ologramma: l'icona grande nel ciano chiaro, le righe di scansione, i tre aloni.
private struct DisegnoTesta: View {
    let j: Int
    var body: some View {
        AvvioOlografico.glifo(j, m: AvvioOlo.lato / 18)
            .frame(width: AvvioOlo.lato, height: AvvioOlo.lato)
            .foregroundStyle(AvvioOlografico.chiaro)
            .mask { RigheScansione() }                                     // le righe di scansione dell'ologramma
            .shadow(color: Color.ciano.opacity(0.9), radius: 1)
            .shadow(color: Color.ciano.opacity(0.6), radius: 5)
            .shadow(color: Color.ciano.opacity(0.3), radius: 11)
    }
}

/// La parte in alto, fino a `quanto`: così si rivelano anello, scritte e ologrammi.
private struct DallAlto: Shape {
    let quanto: Double
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * CGFloat(quanto))) }
}

/// L'anello sottile con 60 tacche (una più lunga ogni cinque) e l'arco pieno della percentuale, da ore 12 in senso orario. 2 gen 2027: il cerchio e le tacche
/// stanno fermi e si disegnano una volta; a ogni fotogramma cresce solo l'arco.
private struct Anello: View {
    let percento: Double
    var body: some View {
        ZStack {
            TaccheAnello()
            if percento > 0 { ArcoAnello(quanto: min(100, percento) / 100, raggio: AvvioOlo.raggio).stroke(AvvioOlografico.chiaro, lineWidth: 2.2) }
        }
    }
}

private struct ArcoAnello: Shape {
    let quanto: Double, raggio: CGFloat
    func path(in r: CGRect) -> Path {
        var arco = Path()
        arco.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: raggio, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * quanto), clockwise: false)
        return arco
    }
}

private struct TaccheAnello: View {
    var body: some View {
        Canvas { c, size in RegistaTocco.tela("AvvioOlografico:316");
            let centro = CGPoint(x: size.width / 2, y: size.height / 2), r = AvvioOlo.raggio
            let cerchio = Path(ellipseIn: CGRect(x: centro.x - r, y: centro.y - r, width: 2 * r, height: 2 * r))
            c.stroke(cerchio, with: .color(Color.ciano.opacity(0.18)), lineWidth: 1.5)
            var tacche = Path()
            for k in 0..<60 {
                let a = Double(k) / 60 * 2 * .pi, r1 = r + 4, r2 = r + (k % 5 == 0 ? 9 : 6)
                tacche.move(to: CGPoint(x: centro.x + cos(a) * r1, y: centro.y + sin(a) * r1))
                tacche.addLine(to: CGPoint(x: centro.x + cos(a) * r2, y: centro.y + sin(a) * r2))
            }
            c.stroke(tacche, with: .color(Color.ciano.opacity(0.45)), lineWidth: 1)
        }
    }
}

/// Le righe di scansione di un ologramma, come il mockup: ogni 3 punti una riga di 1 punto che resta al 45 % (dal basso).
private struct RigheScansione: View {
    var body: some View { let _ = RegistaTocco.conta("RigheScansione");
        Canvas { c, size in RegistaTocco.tela("AvvioOlografico:334");
            var y: CGFloat = size.height
            while y > 0 {
                c.fill(Path(CGRect(x: 0, y: y - 1, width: size.width, height: 1)), with: .color(.black.opacity(0.45)))
                c.fill(Path(CGRect(x: 0, y: y - 3, width: size.width, height: 2)), with: .color(.black))
                y -= 3
            }
        }
    }
}
// MARK: - La scritta sotto J.A.R.V.I.S. all'avvio · NOMI (scelta dal signore il 27 dic sul mockup «JARVIS Avvio»; prima a ogni click
// giravano due lettere a caso). AVVIO sta fermo e accanto si accende il nome della sezione di quel click; poi SISTEMI IN LINEA e la
// MARK si scrivono da sinistra. Niente lettere a caso. Tutto è una funzione del tempo: i numeri, gli stessi del mockup, stanno in PassiScritta.swift.

/// 2 gen 2027 · quello che cambia mentre l'avvio si muove, in un posto solo. Ogni pezzo della testata guarda il suo; la schermata grande non lo guarda, così
/// un click dell'avvio non la fa rifare tutta (era uno scatto a ogni click: il filo dello schermo si fermava proprio mentre le icone si accendevano).
final class PassiAvvio: ObservableObject {
    /// AVVIO SISTEMI, poi SISTEMI IN LINEA e la MARK.
    @Published var scritta = ""
    /// NOMI (27 dic): la sezione che si è accesa con l'ultimo click (vuoto: nessuna ancora).
    @Published var nome = ""
    /// Quante icone in alto sono già arrivate, una alla volta, sui loro suoni.
    @Published var arrivate = 0
    /// A sistemi in linea il titolo prende un leggero bagliore bianco, poi resta fermo.
    @Published var bagliore = false
    /// Le cuffie accanto alla MARK: quando la MARK è scritta.
    @Published var cuffie = false
    /// 20 nov · avvio SINGOLO: quando è partita la voce d'avvio (lo zero dell'avvio olografico delle icone in alto); nil = scena spenta.
    @Published var olo: Date?
    /// Avvio SINGOLO interrotto (voce sfumata prima della fine): da qui la scena si spegne tremolando invece di sparire di colpo.
    @Published var spegne: Date?
    /// Le icone in alto entrano al posto dell'ologramma (di colpo, col lampo), anche quelle che arrivano tutte insieme a voce sfumata.
    @Published var stile = false
}

/// La scritta: AVVIO SISTEMI (coi nomi delle sezioni), SISTEMI IN LINEA, la MARK. Il carattere e la spaziatura li dà chi la usa.
struct ScrittaAvvio: View {
    static let avvio = "AVVIO SISTEMI", linea = "SISTEMI IN LINEA"

    @ObservedObject var passi: PassiAvvio
    private var testo: String { passi.scritta }
    private var nome: String { passi.nome }
    @State private var ferma = ""                 // l'ultima scritta arrivata: finché `testo` è diverso, si disegna il passaggio
    @State private var cambio = Date()            // quando è cominciato il passaggio verso `verso`
    @State private var verso = ""
    @State private var acceso = ""                // il nome che si vede, dal suo click
    @State private var click = Date()

    var body: some View { let _ = RegistaTocco.conta("ScrittaAvvio");
        // la scritta ferma tiene il posto (e la linea di base) anche durante i passaggi: arrivata, prende il suo posto senza salti
        Text(testo)
            .foregroundStyle(testo == ferma ? (testo == ScrittaAvvio.linea ? Color.ciano : Color.tenue) : Color.clear)
            .overlay(alignment: .leading) {
                if testo != ferma {
                    TimelineView(.animation) { ctx in
                        passaggio(verso == testo ? max(0, ctx.date.timeIntervalSince(cambio)) : 0, adesso: ctx.date)
                    }
                    .fixedSize()
                    .accessibilityHidden(true)
                }
            }
            .transaction { $0.animation = nil }                              // i passaggi li disegna il tempo, non un'animazione di SwiftUI
            .accessibilityLabel(testo)
            .seCambia(testo) { _, nuovo in
                let ora = Date()
                verso = nuovo
                cambio = ora
                guard nuovo != ScrittaAvvio.avvio else { acceso = ""; return }      // AVVIO va avanti finché non cambia la scritta
                let durata = nuovo == ScrittaAvvio.linea ? PassiScritta.durataLinea : PassiScritta.durataMarca
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(durata))
                    if cambio == ora { ferma = nuovo }                       // arrivata: il testo fermo, niente più fotogrammi
                }
            }
            .seCambia(nome) { _, nuovo in
                acceso = nuovo
                click = Date()
            }
    }

    @ViewBuilder
    private func passaggio(_ t: Double, adesso: Date) -> some View {
        ZStack(alignment: .leading) {
            if testo == ScrittaAvvio.avvio {
                parola("AVVIO", a: 1, luce: 0)
                if !acceso.isEmpty {
                    let n = PassiScritta.nome(max(0, adesso.timeIntervalSince(click)))
                    parola("      " + acceso, a: n.a, luce: n.luce).offset(y: CGFloat(n.giu))       // sei posti: «AVVIO» e lo spazio
                }
            } else if testo == ScrittaAvvio.linea {
                parola(acceso.isEmpty ? "AVVIO" : "AVVIO " + acceso, a: PassiScritta.avvioVia(t), luce: 0)
                lettere(PassiScritta.pezzi(testo) { PassiScritta.linea($0, t) })
            } else {
                lettere(PassiScritta.pezzi(ScrittaAvvio.linea) { (a: PassiScritta.lineaVia($0, t), luce: 0) })
                lettere(PassiScritta.pezzi(testo) { PassiScritta.marca($0, t) }, grigia: true)
            }
        }
    }

    /// Il ciano e il grigio dell'app (Color.ciano, Color.tenue), qui a numeri per andare verso il bianco quando c'è luce.
    private static func tinta(_ luce: Double, grigia: Bool) -> Color {
        let l = PassiScritta.lim(luce), base: (r: Double, g: Double, b: Double) = grigia ? (r: 0.30, g: 0.40, b: 0.44) : (r: 0.282, g: 0.886, b: 0.91)
        let r: Double = base.r + (1 - base.r) * l, g: Double = base.g + (1 - base.g) * l, b: Double = base.b + (1 - base.b) * l
        return Color(red: r, green: g, blue: b)
    }
    private static let alone = Color(red: 0.588, green: 0.98, blue: 1)

    /// Una parola accesa tutta allo stesso modo: un testo semplice, che cambia solo colore. L'alone c'è solo finché c'è luce.
    private func parola(_ riga: String, a: Double, luce: Double) -> some View {
        Text(riga)
            .foregroundStyle(ScrittaAvvio.tinta(luce, grigia: false).opacity(a))
            .background { if luce > 0.03 { Text(riga).foregroundStyle(ScrittaAvvio.alone.opacity(0.85 * luce * a)).blur(radius: 3.5) } }
    }

    /// Una riga in cui ogni lettera è accesa per conto suo.
    private func lettere(_ pezzi: [(testo: String, a: Double, luce: Double)], grigia: Bool = false) -> some View {
        var sopra = AttributedString(), sotto = AttributedString()
        for p in pezzi {
            var lettera = AttributedString(p.testo), luce = AttributedString(p.testo)
            lettera.foregroundColor = ScrittaAvvio.tinta(p.luce, grigia: grigia).opacity(p.a)
            luce.foregroundColor = ScrittaAvvio.alone.opacity(0.85 * p.luce * p.a)
            sopra.append(lettera)
            sotto.append(luce)
        }
        let illuminata = pezzi.contains { $0.luce > 0.03 }
        return Text(sopra).background { if illuminata { Text(sotto).blur(radius: 3.5) } }
    }
}

#endif
