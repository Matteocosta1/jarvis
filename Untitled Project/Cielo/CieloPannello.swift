#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import CoreGraphics

// MARK: - CIELO · i comandi e la scheda (29 dic 2026)
// Il signore: «cerca di creare un'interfaccia per i comandi touch», «sì, stessa interfaccia tipo occhi» (con la foto di X-RAY), «tutte queste tab falle
// in vetro scuro olografico come stiamo usando nell'app», «le tabelle non devono sovrapporsi, e falla più piccola», «deve esserci sempre il modo di
// poter tornare indietro alle sezioni di occhi (i cerchi)». Il pannello è quello di X-RAY con due file di tasti; quello che si apre sta sotto i tasti,
// piccolo, e non copre mai la scheda; i cerchi degli Occhi restano sempre lì sotto.

/// Il vetro scuro olografico delle tab, davanti a una sezione.
private struct VetroCielo<Forma: InsettableShape>: View {
    let forma: Forma
    var body: some View { let _ = RegistaTocco.conta("VetroCielo");
        ZStack {
            forma.fill(Color(red: 3 / 255, green: 12 / 255, blue: 16 / 255).opacity(StileOlo.scelto.fondoDavanti))
            LuceOlografica(forma: forma)
        }
    }
}

// MARK: - Sopra la ripresa: il cielo e la scheda

struct CieloDegliOcchi: View {
    let regia: RegiaCielo
    let risorse: RisorseCielo

    var body: some View { let _ = RegistaTocco.conta("CieloDegliOcchi");
        ZStack(alignment: .topLeading) {
            CieloSullaRipresa(regia: regia, risorse: risorse)
            SchedaCieloVista(regia: regia, risorse: risorse, viva: regia.scheda)
                .offset(x: ScenaCielo.scheda.x, y: ScenaCielo.scheda.y)
        }
        .ignoresSafeArea()
    }
}

/// La scheda a sinistra: l'ologramma che gira e i dati. Una tab dritta coi quattro angoli chiari. Toccata, apre POSIZIONE.
private struct SchedaCieloVista: View {
    let regia: RegiaCielo
    let risorse: RisorseCielo
    @ObservedObject var viva: SchedaCieloViva

    var body: some View { let _ = RegistaTocco.conta("SchedaCieloVista");
        Button { regia.toccaScheda() } label: {
            VStack(alignment: .leading, spacing: 0) {
                OlogrammaSullaScheda(regia: regia, risorse: risorse)
                    .frame(width: OlogrammaAstro.W, height: OlogrammaAstro.H)
                    .background(RadialGradient(colors: [Color.ciano.opacity(0.16), .clear], center: UnitPoint(x: 0.5, y: 0.7), startRadius: 0, endRadius: 70))
                    .padding(.horizontal, 4)
                if let d = viva.dati {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d.titolo).font(.system(size: d.titolo.count > 15 ? max(8, 13 * 15.4 / CGFloat(d.titolo.count)) : 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                        Text(d.sotto).font(.system(size: d.sotto.count > 21 ? 9.5 * 21.5 / CGFloat(d.sotto.count) : 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.ciano).lineLimit(1).minimumScaleFactor(0.6)
                        ForEach(d.righe, id: \.k) { r in
                            HStack(spacing: 4) {
                                Text(r.k).foregroundStyle(Color(red: 200 / 255, green: 240 / 255, blue: 250 / 255).opacity(0.65))
                                Spacer(minLength: 0)
                                Text(r.v).foregroundStyle(.white).minimumScaleFactor(0.7)
                            }
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                        }
                    }
                    .padding(.leading, 12).padding(.trailing, 10)
                }
                Spacer(minLength: 0)
            }
            .frame(width: ScenaCielo.scheda.w, height: ScenaCielo.scheda.h, alignment: .topLeading)
            .background { VetroCielo(forma: Rectangle()) }
            .overlay { AngoliChiari().stroke(TintaTab.chiaro.opacity(0.9), lineWidth: 1.5) }
            .contentShape(Rectangle())
        }
        .buttonStyle(StileStark())
        .opacity(viva.visibile ? 1 : 0)
        .scaleEffect(viva.visibile ? 1 : 0.9)
        .animation(.easeOut(duration: 0.35), value: viva.visibile)
        .allowsHitTesting(viva.visibile)
        .accessibilityHidden(!viva.visibile)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detta)
        .accessibilityHint("Apre la posizione")
        .accessibilityAddTraits(.isButton)
    }
    private var detta: String {
        guard let d = viva.dati else { return "Scheda" }
        return ([d.titolo.capitalized, d.sotto.lowercased()] + d.righe.map { "\($0.k.lowercased()) \($0.v)" }).filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// I quattro angoli di luce delle tab: 9 punti per lato.
private struct AngoliChiari: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k: CGFloat = 9
        let angoli: [(x: CGFloat, y: CGFloat, sx: CGFloat, sy: CGFloat)] = [(x: r.minX, y: r.minY, sx: 1, sy: 1), (x: r.maxX, y: r.minY, sx: -1, sy: 1),
                                                                             (x: r.minX, y: r.maxY, sx: 1, sy: -1), (x: r.maxX, y: r.maxY, sx: -1, sy: -1)]
        for a in angoli {
            p.move(to: CGPoint(x: a.x + a.sx * k, y: a.y))
            p.addLine(to: CGPoint(x: a.x, y: a.y))
            p.addLine(to: CGPoint(x: a.x, y: a.y + a.sy * k))
        }
        return p
    }
}

/// Le righe sotto OCCHI · CIELO: cosa è agganciato e dove si guarda.
struct RigheCieloVista: View {
    @ObservedObject var righe: RigheCielo
    var body: some View { let _ = RegistaTocco.conta("RigheCieloVista");
        RigheOcchi(righe: righe.righe)
            .shadow(color: Color.ciano.opacity(0.6), radius: 6)
    }
}

// MARK: - Sopra i cerchi: lo zoom, SEGUI e il pannello

struct ComandiCielo<Zoom: View>: View {
    @ObservedObject var regia: RegiaCielo
    /// Il foglio del pannello si guarda solo da qui e si passa: zoom, tasti e contenuto sono sempre dello stesso momento.
    @ObservedObject var dati: PannelloCieloVivo
    /// Quanto può essere alto quello che si apre: mai sopra la scheda.
    let massimo: CGFloat
    /// Lo zoom degli Occhi: sta sopra il pannello, e lascia il posto a quello che si apre.
    let zoom: Zoom

    var body: some View { let _ = RegistaTocco.conta("ComandiCielo");
        let foglio = dati.foglio
        VStack(spacing: 0) {
            AltoQuantoServe(massimo: 200, quanto: foglio.aperto ? 0 : 1) { zoom.padding(.bottom, 14) }
                .opacity(foglio.aperto ? 0 : 1)
                .animation(foglio.mossa, value: foglio.aperto)
                .allowsHitTesting(!foglio.aperto)
                .accessibilityHidden(foglio.aperto)
            PannelloCielo(regia: regia, foglio: foglio, massimo: massimo)
        }
        .overlay(alignment: .topTrailing) {
            // un riquadro alto zero in cima al blocco: SEGUI ci poggia sopra e non copre mai lo zoom né il pannello
            ZStack(alignment: .bottom) {
                if regia.aMano && regia.conBussola {
                    TastoSeguiCielo { regia.segui() }
                        .transition(AnyTransition.opacity.combined(with: AnyTransition.offset(y: 6)))
                }
            }
            .frame(height: 0, alignment: .bottom)
            .offset(y: -4)
        }
    }
}

private extension PannelloCieloVivo.Foglio {
    /// Come si apre e si chiude: lo zoom che lascia il posto e il pannello che cresce vanno insieme.
    var mossa: Animation { .easeOut(duration: aperto ? 0.2 : 0.16) }
}

/// Quello che si apre e si chiude: alto quanto serve, al massimo `massimo`, anche se intorno c'è poco posto. `quanto` va da 0 (chiuso) a 1 (aperto) con
/// l'animazione. Il contenuto resta montato: aprendo e chiudendo di corsa non si perde per strada (29 dic, trovato dal robot: il tasto acceso e sotto niente).
nonisolated struct AltoQuantoServe: Layout {
    var massimo: CGFloat
    var quanto: CGFloat
    var animatableData: CGFloat {
        get { quanto }
        set { quanto = newValue }
    }

    private func serve(_ largo: CGFloat?, _ v: Subviews) -> CGSize {
        guard let s = v.first else { return .zero }
        let d = s.sizeThatFits(ProposedViewSize(width: largo, height: nil))
        return CGSize(width: d.width, height: min(d.height, massimo))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let d = serve(proposal.width, subviews)
        return CGSize(width: d.width, height: d.height * max(0, quanto))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let s = subviews.first else { return }
        s.place(at: CGPoint(x: bounds.minX, y: bounds.minY), proposal: ProposedViewSize(width: bounds.width, height: serve(bounds.width, subviews).height))
    }
}

/// SEGUI: compare quando il cielo è girato a mano, lo riporta dove punta il telefono.
private struct TastoSeguiCielo: View {
    let azione: () -> Void
    var body: some View { let _ = RegistaTocco.conta("TastoSeguiCielo");
        Button(action: azione) {
            VStack(spacing: 4) {
                FrecciaSegui().stroke(Color.ciano, style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
                    .frame(width: 18, height: 18)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color(red: 3 / 255, green: 9 / 255, blue: 11 / 255).opacity(0.7)))
                    .overlay(Circle().stroke(Color.ciano, lineWidth: 1))
                    .shadow(color: Color.ciano.opacity(0.35), radius: 6)
                Text("SEGUI").font(.system(size: 7, weight: .bold, design: .monospaced)).tracking(0.5).foregroundStyle(Color.ciano)
            }
            .frame(width: 44)
            .areaDito(4)
        }
        .buttonStyle(StileStark())
        .accessibilityLabel("Segui il telefono")
    }
}

/// La freccia della bussola (viewBox 24×24 del mockup).
private struct FrecciaSegui: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 24
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * s, y: r.minY + y * s) }
        var p = Path()
        p.move(to: q(20.5, 3.5)); p.addLine(to: q(3.8, 10.6)); p.addLine(to: q(10.7, 13.3)); p.addLine(to: q(13.4, 20.2))
        p.closeSubpath()
        return p
    }
}

/// I tasti in fila: ognuno largo quanto la sua parola, lo spazio che resta diviso in parti uguali.
private struct FilaElastica: Layout {
    let spazio: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let d = subviews.map { $0.sizeThatFits(.unspecified) }
        let serve = d.reduce(0) { $0 + $1.width } + spazio * CGFloat(max(0, subviews.count - 1))
        let largo = proposal.width ?? serve
        return CGSize(width: largo.isFinite ? largo : serve, height: d.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let larghi = subviews.map { $0.sizeThatFits(.unspecified).width }
        let liberi = bounds.width - spazio * CGFloat(subviews.count - 1), somma = larghi.reduce(0, +), resto = liberi - somma
        var x = bounds.minX
        for (i, s) in subviews.enumerated() {
            // se non ci stanno (schermi molto stretti) si stringono tutti insieme
            let w = resto >= 0 ? larghi[i] + resto / CGFloat(subviews.count) : larghi[i] * liberi / max(1, somma)
            s.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: w, height: bounds.height))
            x += w + spazio
        }
    }
}

/// Il pannello di X-RAY con i comandi del cielo.
private struct PannelloCielo: View {
    let regia: RegiaCielo
    let foglio: PannelloCieloVivo.Foglio
    let massimo: CGFloat

    private let prima: [PannelloCieloVivo.Tasto] = [.stelle, .pianeti, .satelliti, .costellazioni]
    private let seconda: [PannelloCieloVivo.Tasto] = [.eventi, .posizione, .mito]

    var body: some View { let _ = RegistaTocco.conta("PannelloCielo");
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 5) {
                FilaElastica(spazio: 4) { ForEach(prima, id: \.self) { tasto($0) } }
                HStack(spacing: 6) {
                    FilaElastica(spazio: 4) { ForEach(seconda, id: \.self) { tasto($0) } }
                    Button { regia.toccaFreccia() } label: {
                        Text(foglio.aperto ? "▾" : "▴").font(.system(size: 12))
                            .foregroundStyle(Color.ciano).frame(width: 30, height: 30)
                            .overlay(Circle().stroke(Color.ciano.opacity(0.4), lineWidth: 1))
                            .areaDito(EdgeInsets(top: 2, leading: 3, bottom: 6, trailing: 8))
                    }
                    .buttonStyle(StileStark())
                    .accessibilityLabel(foglio.aperto ? "Chiudi il pannello" : "Apri il pannello")
                }
            }
            AltoQuantoServe(massimo: massimo + 9, quanto: foglio.aperto ? 1 : 0) {
                ContenutoCielo(regia: regia, foglio: foglio)
                    .transaction { $0.animation = nil }                          // si muove il pannello, non quello che c'è scritto
            }
            .clipped()
            .opacity(foglio.aperto ? 1 : 0)
            .animation(foglio.mossa, value: foglio.aperto)
            .allowsHitTesting(foglio.aperto)
            .accessibilityHidden(!foglio.aperto)
        }
        .padding(.horizontal, 9).padding(.top, 8).padding(.bottom, 9)
        .frame(maxWidth: 520)
        .background {
            // un tocco fra un tasto e l'altro resta sul pannello: non arriva al cielo dietro
            VetroCielo(forma: RoundedRectangle(cornerRadius: 18))
                .contentShape(RoundedRectangle(cornerRadius: 18))
                .onTapGesture {}
        }
    }

    private func tasto(_ k: PannelloCieloVivo.Tasto) -> some View {
        let scelto = foglio.tasto == k
        return Button { regia.tocca(k) } label: {
            Text(k.rawValue.uppercased()).font(.system(size: 8.5, weight: .bold, design: .monospaced)).tracking(0.8)
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(scelto ? Color.fondo : Color.ciano.opacity(0.75))
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(Capsule().fill(scelto ? Color.ciano : Color.clear))
                .overlay(Capsule().stroke(Color.ciano.opacity(scelto ? 1 : 0.28), lineWidth: 1))
                .areaDito(EdgeInsets(top: 3, leading: 2, bottom: 2, trailing: 2))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel(k.rawValue.capitalized)
        .accessibilityAddTraits(scelto ? .isSelected : [])
    }
}

/// Quello che si apre sotto i tasti: alto quanto serve, al massimo quattro righe; oltre, scorre.
private struct ContenutoCielo: View {
    let regia: RegiaCielo
    let foglio: PannelloCieloVivo.Foglio

    private let colonne = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 5), count: 3)
    private let chiaro = Color(red: 0.87, green: 0.97, blue: 1)

    var body: some View { let _ = RegistaTocco.conta("ContenutoCielo");
        ViewThatFits(in: .vertical) {
            contenuto
            ScrollViewReader { p in
                ScrollView(.vertical, showsIndicators: false) { contenuto }
                    .onAppear { if foglio.pieno == .mito, foglio.dalSenso { p.scrollTo("senso", anchor: .top) } }
                    .onChange(of: foglio.dalSenso) { _, s in if foglio.pieno == .mito { p.scrollTo(s ? "senso" : "mito", anchor: .top) } }
            }
            .id(foglio.pieno)                                                      // ogni elenco comincia dall'inizio
        }
        .padding(.top, 9)                                                        // fermo sopra: le quattro righe ci stanno intere
    }

    private var contenuto: some View {
        VStack(alignment: .leading, spacing: 7) {
            switch foglio.pieno {
            case .stelle?, .pianeti?, .costellazioni?: griglia
            case .satelliti?: righe
            case .eventi?:
                HStack(spacing: 5) {
                    parte("STANOTTE", acceso: !foglio.prossimi) { regia.tocca(prossimi: false) }
                    parte("PROSSIMI", acceso: foglio.prossimi) { regia.tocca(prossimi: true) }
                }
                righe
            case .posizione?: posizione
            case .mito?: mito
            case nil: EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Come le righe di tasti di X-RAY.
    private func parte(_ t: String, acceso: Bool, _ azione: @escaping () -> Void) -> some View {
        Button(action: azione) {
            Text(t).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.5)
                .foregroundStyle(acceso ? Color.ciano : chiaro)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.ciano.opacity(acceso ? 0.18 : 0.04)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(acceso ? Color.ciano : Color.ciano.opacity(0.26), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel(t.capitalized)
        .accessibilityAddTraits(acceso ? .isSelected : [])
    }

    // STELLE, PIANETI, COSTELLAZIONI: tre per riga, con dove sono adesso
    private var griglia: some View {
        LazyVGrid(columns: colonne, spacing: 5) {
            ForEach(foglio.voci) { v in
                CellaCielo(voce: v, puntino: foglio.pieno != .costellazioni, scelta: v.astro != nil && v.astro == foglio.agganciato) { regia.vai(v) }
            }
        }
    }
    // SATELLITI, EVENTI: una riga ciascuno
    private var righe: some View {
        VStack(spacing: 5) {
            if foglio.pieno == .satelliti && foglio.voci.isEmpty { avviso("Le orbite di oggi non ci sono ancora.") }
            ForEach(foglio.voci) { v in
                if v.astro != nil {
                    Button { regia.vai(v) } label: { RigaCieloVista(voce: v, scelta: v.astro == foglio.agganciato) }
                        .buttonStyle(StileStark())
                } else {
                    RigaCieloVista(voce: v, scelta: false)
                }
            }
        }
    }

    @ViewBuilder private var posizione: some View {
        if let p = foglio.posizione {
            ArcoCielo(giro: p.giro, adesso: foglio.adesso, satellite: eSatellite)
                .frame(height: 78)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(p.righe, id: \.k) { r in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(r.k).font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(0.8).foregroundStyle(Color.ciano)
                            .frame(width: 82, alignment: .leading)
                        Text(r.v).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 2).padding(.bottom, 1)
        } else { vuoto }
    }
    private var eSatellite: Bool { if case .satellite? = foglio.agganciato { return true }; return false }

    /// Scritti come i messaggi della chat: il filo di luce a sinistra, l'etichetta, il testo.
    @ViewBuilder private var mito: some View {
        if let m = foglio.mito {
            VStack(alignment: .leading, spacing: 11) {
                testo(m.sopra, m.mito).id("mito")
                testo(m.sotto, m.senso).id("senso")
            }
            .padding(.horizontal, 4).padding(.top, 2).padding(.bottom, 3)
        } else { vuoto }
    }
    private func testo(_ sopra: String, _ t: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(sopra).font(.system(size: 8.5, weight: .bold, design: .monospaced)).tracking(1.4).foregroundStyle(Color.ciano)
            Text(t).font(.system(size: 13)).lineSpacing(2.4).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 14).padding(.vertical, 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(Color.ciano.opacity(0.9)).frame(width: 2) }
        .accessibilityElement(children: .combine)
    }

    private var vuoto: some View { avviso("Porti una stella al centro.") }
    private func avviso(_ t: String) -> some View {
        Text(t).font(.system(size: 13.5)).foregroundStyle(Color.white.opacity(0.75))
            .frame(maxWidth: .infinity).padding(.vertical, 18)
    }
}

/// Una voce della griglia: il puntino che brilla quanto l'astro, il nome, dove sta.
private struct CellaCielo: View {
    let voce: VoceCielo
    let puntino: Bool, scelta: Bool
    let azione: () -> Void

    var body: some View { let _ = RegistaTocco.conta("CellaCielo");
        let n = voce.nome.count, su = voce.su
        Button(action: azione) {
            HStack(spacing: 7) {
                if puntino {
                    Group {
                        if su { Circle().fill(Color.white).shadow(color: Color.ciano, radius: 4) } else { Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1) }
                    }
                    .frame(width: 8, height: 8)
                    .scaleEffect(voce.lume)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(voce.nome).font(.system(size: n > 14 ? 11.5 * 14.5 / CGFloat(n) : 11.5, weight: .semibold))
                        .foregroundStyle(su ? Color.white : Color.white.opacity(0.5)).minimumScaleFactor(0.7)
                    Text(voce.sotto).font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(0.5)
                        .foregroundStyle(Color.ciano.opacity(su ? 1 : 0.55)).minimumScaleFactor(0.75)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7).frame(height: 37)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.ciano.opacity(scelta ? 0.18 : su ? 0.04 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(scelta ? Color.ciano : su ? Color.ciano.opacity(0.26) : Color.white.opacity(0.1), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(StileStark())
        .accessibilityLabel("\(voce.nome), \(voce.sotto.lowercased())")
        .accessibilityAddTraits(scelta ? .isSelected : [])
    }
}

private struct RigaCieloVista: View {
    let voce: VoceCielo
    let scelta: Bool

    var body: some View { let _ = RegistaTocco.conta("RigaCieloVista");
        VStack(alignment: .leading, spacing: 1) {
            Text(voce.nome).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            Text(voce.sotto).font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(0.5).foregroundStyle(Color.ciano).lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10).padding(.vertical, 3)
        .frame(maxWidth: .infinity, minHeight: 37, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.ciano.opacity(scelta ? 0.18 : 0.04)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ciano.opacity(scelta ? 1 : voce.su ? 0.7 : voce.astro != nil ? 0.26 : 0.16), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}

/// La strada in cielo: dove sorge, quanto sale, dove tramonta; il punto è adesso.
private struct ArcoCielo: View {
    let giro: GiroCielo?
    let adesso: Double
    let satellite: Bool

    var body: some View { let _ = RegistaTocco.conta("ArcoCielo");
        Canvas { gc, size in
            let W = size.width, H = size.height, base = H - 25
            var terra = Path()
            terra.move(to: CGPoint(x: 4, y: base)); terra.addLine(to: CGPoint(x: W - 4, y: base))
            gc.stroke(terra, with: .color(Color.ciano.opacity(0.35)), lineWidth: 1)
            guard let g = giro, g.a > g.da, g.punti.count > 1 else {
                gc.draw(scritta(satellite ? "NEI PROSSIMI GIORNI NON SI VEDE" : "DA QUI NON SORGE MAI", false), at: CGPoint(x: W / 2, y: base - 27), anchor: .center)
                return
            }
            let m = max(g.max, 20)
            func x(_ t: Double) -> CGFloat { 14 + (W - 28) * CGFloat((t - g.da) / (g.a - g.da)) }
            func y(_ a: Double) -> CGFloat { base - (base - 20) * CGFloat(max(0, a) / m) }
            /// Quanto è alto a un certo istante.
            func alto(_ t: Double) -> Double {
                guard let i = g.punti.firstIndex(where: { $0.ms >= t }) else { return g.punti.last?.alt ?? 0 }
                guard i > 0 else { return g.punti[0].alt }
                let p = g.punti[i - 1], q = g.punti[i]
                return p.alt + (q.alt - p.alt) * (t - p.ms) / max(1, q.ms - p.ms)
            }
            func strada(_ fine: Double) -> Path {
                var p = Path()
                for (i, q) in g.punti.enumerated() where q.ms <= fine {
                    let v = CGPoint(x: x(q.ms), y: y(q.alt))
                    if i == 0 { p.move(to: v) } else { p.addLine(to: v) }
                }
                if let u = g.punti.last, fine < u.ms, !p.isEmpty { p.addLine(to: CGPoint(x: x(fine), y: y(alto(fine)))) }
                return p
            }
            gc.stroke(strada(g.a), with: .color(Color.ciano.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
            if adesso >= g.da, adesso <= g.a {
                gc.stroke(strada(adesso), with: .color(Color.ciano), lineWidth: 1.8)
                let c = CGPoint(x: x(adesso), y: y(alto(adesso)))
                gc.fill(Path(ellipseIn: CGRect(x: c.x - 8, y: c.y - 8, width: 16, height: 16)), with: .color(Color.ciano.opacity(0.25)))
                gc.fill(Path(ellipseIn: CGRect(x: c.x - 3.4, y: c.y - 3.4, width: 6.8, height: 6.8)), with: .color(Color.white))
            }
            gc.draw(scritta("\(ora(g.su)) · \(ParoleCielo.tondo(g.max))°", true), at: CGPoint(x: max(48, min(W - 48, x(g.su))), y: 8), anchor: .center)
            if g.sempre {
                gc.draw(scritta("NON TRAMONTA MAI", false), at: CGPoint(x: W / 2, y: base + 10), anchor: .center)
            } else {
                gc.draw(scritta(ora(g.da), true), at: CGPoint(x: 4, y: base + 9), anchor: .leading)
                gc.draw(scritta(ParoleCielo.verso(g.az0).uppercased(), false, 7), at: CGPoint(x: 4, y: base + 19.5), anchor: .leading)
                gc.draw(scritta(ora(g.a), true), at: CGPoint(x: W - 4, y: base + 9), anchor: .trailing)
                gc.draw(scritta(ParoleCielo.verso(g.az1).uppercased(), false, 7), at: CGPoint(x: W - 4, y: base + 19.5), anchor: .trailing)
            }
        }
    }
    private func scritta(_ t: String, _ forte: Bool, _ corpo: CGFloat = 9) -> Text {
        Text(t).font(.system(size: corpo, weight: .bold, design: .monospaced)).foregroundStyle(forte ? Color.white : Color.ciano.opacity(0.85))
    }
    private func ora(_ ms: Double) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: ms / 1000))
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
#endif
