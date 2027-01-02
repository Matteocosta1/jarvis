#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import Combine
import CoreText

// MARK: - La chat che si carica e si svuota, come le schede
// All'avvio, se la chat ha già dei messaggi: caricamento HUD (barra a linea unica, percentuale, voci), poi la chat
// si «stampa» dall'alto con la riga ciano e i caratteri si decodificano al passaggio. Chat vuota: niente.
// Pulendo la chat: settore per settore, dal basso, ogni messaggio si ritira verso sinistra dietro una riga verticale,
// i caratteri si sciolgono in simboli e in fondo una barra si svuota fino a 0%.

enum FaseChat: Equatable {
    case normale
    case nascosta                 // avvio in corso: la chat aspetta la fine delle icone
    case carica                   // caricamento HUD
    case stampa(Date)             // la chat si stampa dall'alto
    case svuota(Date)             // la chat si ritira verso sinistra
}

/// Cosa sta facendo la chat. 2 gen 2027: la guardano le sue righe e i suoi effetti, non la schermata: un passaggio (caricamento, stampa, chat ferma) non
/// rifà più tutto lo schermo mentre le animazioni corrono.
final class RegiaChat: ObservableObject {
    @Published var fase: FaseChat = .normale
    /// Lo spazio della chat. Lo leggono la stampa e lo svuotamento mentre corrono: da solo non ridisegna niente.
    var altezza: CGFloat = 1
    /// 13.9 (15) · chat TAB: quando è nata la cornice (l'inizio della stampa). nil = già nata (nessuna stampa: chat vuota all'avvio).
    var nata: Date? = nil
    /// Si sta stampando: la maschera è quella della riga che scende, niente sfumature.
    var inStampa: Bool { if case .stampa = fase { return true } else { return false } }

    /// 2 gen 2027 (fluidità): all'avvio si vedono solo gli ultimi messaggi. Quelli più su, scorsi via (fino a 52), si disegnano finita la stampa, uno dopo l'altro
    /// dal più vicino, a schermo fermo: prima si disegnavano tutti nell'istante in cui la chat compariva. Per ognuno, quanto aspetta (secondi).
    private(set) var piuSu: [UUID: Double] = [:]
    @Published private(set) var soloUltimi = false
    static let ultimi = 8

    /// L'avvio comincia: la chat aspetta la fine delle icone. È già scritta, ma non si vede: quando tocca a lei si accende e basta.
    func aspetta(_ messaggi: [Messaggio]) {
        piuSu = [:]
        for (k, m) in messaggi.dropLast(RegiaChat.ultimi).reversed().enumerated() { piuSu[m.id] = 0.012 * Double(k + 1) }
        soloUltimi = true
        fase = .nascosta
    }
    /// Ci sono tutti.
    func tutti() { if soloUltimi { soloUltimi = false } }
}

extension Double {
    /// Un'opacità che non si vede, ma iOS disegna lo stesso: con lo zero una vista si butta, e riaccenderla vuol dire ridisegnarla in quell'istante.
    nonisolated static let quasiNiente = 0.0002
}

/// I numeri dell'avvio, in un posto solo (20 ott: +60%, SINCRO 110 ms, scelti dal signore sul mock).
enum Avvio {
    /// Quanto è più svelto l'avvio rispetto all'originale: la traccia «avvio» è rimontata a questa velocità.
    static let velocita = 1.6
    /// Quando la musica d'avvio chiude (secondi, tempo di base): lì arriva «SISTEMI IN LINEA».
    static let chiusuraMusica = 4.35
    /// Da Interprete in poi (la raffica finale) ogni icona parte prima del suo colpo, così la molla arriva sul beep.
    static let anticipoCoda = 0.110
    /// La molla delle icone della coda: la stessa, più svelta.
    static let mollaCoda = 0.12
    /// L'indice della prima icona della coda: da Ricordi (tutte le icone dello scarico).
    static func inizioCoda(_ nomi: [String]) -> Int { nomi.firstIndex(of: "Ricordi") ?? nomi.count }
    /// La partitura dell'iPhone (secondi a velocità normale, 27 icone dalla build 23, con SATELLITE): è quella con cui è montata
    /// «avvio». Le prime 16 al passo di sempre (SENSI chiude sul colpo forte di 2,5 s); STRUMENTI e INTELLIGENCE (11 icone,
    /// prima 10) distribuite su tutto lo SCARICO della musica, 2,885 → 3,724 s; Bea sull'ultimo colpo (scelto sul mock, «Dopo»).
    static let colpi: [Double] = [0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.01, 1.16, 1.31, 1.46, 1.61, 1.87, 2.02, 2.17, 2.32, 2.47,
                                  2.885, 2.969, 3.053, 3.137, 3.220, 3.304, 3.388, 3.472, 3.556, 3.640, 3.724]
    /// 12.0 (14) · l'avvio è JARVIS II (versione SFUMATA, scelta dal signore il 13 nov): le icone in alto non arrivano più con la corona
    /// ma coi suoni di caricamento del finale, una alla volta da Social a Impostazioni, ognuna su un suono. Secondi dall'inizio del file
    /// (il file non è accelerato: niente ÷ velocità), misurati sull'attacco: click d'inizio · tick · bip · bip · bip · bip (passo ~0,5 s,
    /// mezzo ciclo dei bip). Il bagliore del titolo arriva con l'ultima. Stessi tempi del mockup (`TESTA_VOCE`).
    /// 15.0 (10) (12 dic, il signore: «App per prima»): sette icone, App sul primo click (11,738 s) e le altre a seguire; Impostazioni
    /// sul passo dopo l'ultimo bip (14,306 + 0,485 = 14,791 s: lì la traccia non ha un suono suo, è il ritmo dei bip), come il mockup.
    /// 15.0 (35) (21 dic, il signore: «testata e avvio identici all'app»): otto icone, Obiettivi seconda. L'ottava sul giro dopo, stesso
    /// punto di 14,306 (il trillo, 14,791 + 0,485 = 15,276 s): tutte sui suoni della traccia, niente suoni aggiunti; il bagliore con
    /// l'ultima. Stessi tempi del mockup (`TESTA_VOCE`).
    static let testaVoce: [Double] = [11.738, 12.287, 12.821, 13.334, 13.821, 14.306, 14.791, 15.276]
}

enum TempiChat {
    // il caricamento all'avvio va alla velocità dell'avvio (+60%): tutto in proporzione, suono «chatcarica» compreso
    static let carica = 1.0 / Avvio.velocita           // il caricamento HUD (un secondo a velocità normale)
    static let stampa = 1.1 / Avvio.velocita           // la riga che scende
    static let decodifica = 0.42 / Avvio.velocita      // ogni riga torna leggibile
    static let svuotaRiga = 0.38      // quanto ci mette un messaggio a ritirarsi
    static let svuotaScala = 0.75     // ritardo fra il messaggio più in basso e quello più in alto
    static var totaleSvuota: Double { svuotaScala + svuotaRiga + 0.25 }

    /// Quando la riga di stampa passa sopra un messaggio (secondi dall'inizio della stampa).
    static func passaggioStampa(alto: CGFloat, altezza: CGFloat) -> Double {
        let r = Double(min(1, max(0, alto / max(altezza, 1))))
        return stampa * (1 - pow(1 - r, 1 / 2.2))
    }
    /// Quando un messaggio comincia a ritirarsi: prima quelli in basso, poi a salire.
    static func avvioSvuota(fondo: CGFloat, altezza: CGFloat) -> Double {
        svuotaScala * (1 - Double(min(1, max(0, fondo / max(altezza, 1)))))
    }
    /// Curva della stampa (veloce all'inizio, rallenta in fondo).
    static func curvaStampa(_ p: Double) -> Double { 1 - pow(1 - min(1, max(0, p)), 2.2) }
    static func morbido(_ p: Double) -> Double { let x = min(1, max(0, p)); return x * x * (3 - 2 * x) }
}

/// I caratteri «da computer» che prendono il posto del testo mentre carica o si cancella.
enum Glifi {
    nonisolated static let insieme = Array("ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&*+=<>/\\|▪▫░▒")
    /// `quanto`: 0 = testo vero, 1 = tutti simboli.
    static func rimescola(_ s: String, _ quanto: Double) -> String {
        guard quanto > 0 else { return s }
        return String(s.map { c in
            (c == " " || c == "\n" || Double.random(in: 0..<1) > quanto) ? c : (insieme.randomElement() ?? c)
        })
    }
    /// 2 gen 2027 (fluidità): gli ultimi quattro simboli non stanno nei caratteri della chat, e la prima volta iOS li cerca fra tutti gli altri; le scritte che si
    /// accendono lettera per lettera (SISTEMI IN LINEA) usano attributi che iOS prepara al primo uso. Erano due fermi a metà dell'avvio: si fa prima, da dietro.
    nonisolated static func scalda() {
        Task.detached(priority: .userInitiated) {
            for f in [UIFont.systemFont(ofSize: 14), UIFont.monospacedSystemFont(ofSize: 9, weight: .medium)] {
                let riga = CTLineCreateWithAttributedString(NSAttributedString(string: String(insieme), attributes: [.font: f]))
                _ = CTLineGetBoundsWithOptions(riga, .useGlyphPathBounds)
            }
            _ = try? NSAttributedString(AttributedString("J"), including: \.swiftUI)
        }
    }
}

/// 15.0 (22) (debug della fluidità): dove sta una riga della chat. Una scatola, non uno stato (come PosizioniRighe della posta):
/// scorrendo la chat la posizione di ogni riga cambia a ogni fotogramma e, da stato, ridisegnava tutte le righe (fino a 60) a ogni
/// fotogramma. La leggono solo la stampa e lo svuotamento, che si ridisegnano da soli a ogni fotogramma (TimelineView).
/// 2 gen 2027 (fluidità): qui c'è anche il tempo della riga mentre si stampa o si svuota. Lo guardano solo i caratteri che girano (Rimescolato) e il taglio
/// (Ritirata): prima a ogni fotogramma si rifacevano le righe in vista, e con loro si rimisurava tutta la chat.
final class TempoRiga {
    fileprivate var rett: CGRect = .zero
    fileprivate var fase: FaseChat = .normale
    fileprivate weak var regia: RegiaChat?
    private var altezza: CGFloat { regia?.altezza ?? 1 }

    fileprivate var inVista: Bool { rett.maxY > -40 && rett.minY < altezza + 40 }

    /// Quanto è rimescolata e quanto si è ritirata, in quell'istante.
    func momento(_ ora: Date) -> (rimescola: Double, ritira: Double?) {
        switch fase {
        case .stampa(let t0):
            let t = ora.timeIntervalSince(t0) - TempiChat.passaggioStampa(alto: rett.minY, altezza: altezza)
            return (rimescola: t < 0 ? 0 : max(0, 1 - t / TempiChat.decodifica), ritira: nil)          // prima che arrivi la riga non si vede: resta ferma
        case .svuota(let t0):
            let p = min(1, max(0, (ora.timeIntervalSince(t0) - TempiChat.avvioSvuota(fondo: rett.maxY, altezza: altezza)) / TempiChat.svuotaRiga))
            return (rimescola: min(1, p * 2.2), ritira: p)
        case .normale, .nascosta, .carica:
            return (rimescola: 0, ritira: nil)
        }
    }
}
private struct ChiaveTempoRiga: EnvironmentKey { static let defaultValue: TempoRiga? = nil }
extension EnvironmentValues {
    /// La riga della chat si sta stampando o svuotando: i suoi caratteri girano. nil: il testo vero, fermo.
    var tempoRiga: TempoRiga? {
        get { self[ChiaveTempoRiga.self] }
        set { self[ChiaveTempoRiga.self] = newValue }
    }
}

/// Avvolge una riga della chat: decide quanto è «rimescolata» e, nello svuotamento, quanto si è ritirata verso sinistra.
/// 2 gen 2027 (il signore: «voglio che l'avvio e tutte le sue animazioni sia fluidissimo»): la riga è sempre la stessa vista, in ogni fase. Prima a ogni
/// passaggio (caricamento, stampa, chat ferma) si buttavano e si rifacevano tutte, fino a 60, e durante la stampa si riscrivevano tutte a ogni fotogramma,
/// anche quelle scorse via: nel suo video lo schermo si fermava 0,33 secondi. Adesso si muovono solo quelle che si vedono; il disegno è lo stesso.
struct RigaAnimata<Contenuto: View>: View {
    /// Non la si osserva: a ogni passaggio si rifarebbero tutte le righe, anche quelle scorse via. Chi si vede se ne accorge da sé (`fase`).
    let regia: RegiaChat
    let id: UUID
    let contenuto: Contenuto
    @State private var tempo = TempoRiga()
    /// La stampa o lo svuotamento, se la riga è (o sta per essere) sullo schermo; le altre restano come sono, non le vede nessuno.
    @State private var fase: FaseChat = .normale
    private var siRitira: Bool { if case .svuota = fase { return true } else { return false } }

    var body: some View { let _ = RegistaTocco.conta("RigaAnimata");
        contenuto
            .environment(\.tempoRiga, fase == .normale ? nil : tempo)
            .modifier(Ritirata(tempo: siRitira ? tempo : nil))
            .modifier(ScorsaVia(regia: regia, id: id))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("chat")) } action: { tempo.rett = $0 }
            .onReceive(regia.$fase) { f in
                tempo.regia = regia
                let nuova: FaseChat
                switch f {
                case .stampa, .svuota: nuova = tempo.inVista ? f : .normale
                case .normale, .nascosta, .carica: nuova = .normale
                }
                tempo.fase = nuova
                if nuova != fase { fase = nuova }
            }
    }
}

/// All'avvio una riga scorsa via si disegna dopo la stampa (RegiaChat.piuSu). Sta fuori dalla riga: accendendosi non fa rimisurare la chat.
private struct ScorsaVia: ViewModifier {
    let regia: RegiaChat
    let id: UUID
    @State private var spenta = false
    func body(content: Content) -> some View {
        content
            .opacity(spenta ? 0 : 1)
            .onReceive(regia.$soloUltimi) { si in
                guard let attesa = regia.piuSu[id], spenta != si else { return }
                if si { spenta = true; return }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(attesa))
                    spenta = false
                }
            }
    }
}

/// Lo svuotamento: il messaggio si ritira verso sinistra dietro una riga verticale. Senza `tempo` non taglia e non disegna niente.
private struct Ritirata: ViewModifier {
    let tempo: TempoRiga?
    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: tempo == nil)) { ctx in
            let quanto = tempo?.momento(ctx.date).ritira
            let e = quanto.map { TempiChat.morbido($0) } ?? 0
            content
                .clipShape(TaglioRiga(quanto: e, attivo: quanto != nil))
                .overlay(alignment: .leading) {
                    if let p = quanto {
                        GeometryReader { g in
                            Rectangle().fill(Color.ciano).frame(width: 2).frame(maxHeight: .infinity)
                                .shadow(color: .ciano, radius: 6)
                                .offset(x: g.size.width * (1 - e) - 1)
                                .opacity(p > 0 && p < 1 ? 1 : 0)
                        }
                    }
                }
        }
    }
}

/// Tiene la parte a sinistra; spento è così largo da non tagliare niente (le ombre delle scritte escono dal riquadro).
private struct TaglioRiga: Shape {
    let quanto: Double, attivo: Bool
    func path(in r: CGRect) -> Path {
        attivo ? Path(CGRect(x: r.minX, y: r.minY, width: r.width * (1 - quanto), height: r.height)) : Path(r.insetBy(dx: -2000, dy: -2000))
    }
}

/// La riga che scende stampa la chat: tiene la parte sopra. Spento non taglia niente.
private struct TaglioChat: Shape {
    let quanto: Double?
    func path(in r: CGRect) -> Path {
        guard let quanto else { return Path(r.insetBy(dx: -2000, dy: -2000)) }
        return Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * quanto))
    }
}

/// 23 dic (MARK XVI) · una riga della chat riceve solo quello che le serve, così SwiftUI vede da sé che non è cambiata. Prima le due funzioni scritte
/// nella schermata la facevano sembrare sempre nuova: a ogni parola sentita e a ogni pezzo di risposta si rifacevano tutte (fino a 60), gesti compresi.
/// Adesso si rifà solo quella che cambia. Disegno, stampa, svuotamento e swipe restano identici.
struct RigaChat: View {
    let m: Messaggio
    /// Solo a chat ferma il messaggio si può togliere dallo schermo: si chiede quando il dito si muove.
    let regia: RegiaChat
    /// Serve solo per togliere il messaggio: qui non si osserva.
    let jarvis: Jarvis

    var body: some View { let _ = RegistaTocco.conta("RigaChat");
        RigaAnimata(regia: regia, id: m.id, contenuto: RigaMessaggio(m: m))
            .modifier(ScivolaVia(attivo: { [regia] in regia.fase == .normale }) {                             // 13.9 (16): via dallo schermo
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.22)) { jarvis.togliDalloSchermo(m.id) }
            })
    }
}

/// Gli effetti sulla chat intera: nascosta all'avvio, caricamento HUD, stampa con la riga ciano, barra dello svuotamento.
/// 2 gen 2027: la chat sotto è sempre la stessa (prima a ogni fase si rifaceva da capo, con tutte le sue righe).
struct EffettiChat: ViewModifier {
    @ObservedObject var regia: RegiaChat

    private var nascosta: Bool { regia.fase == .nascosta || regia.fase == .carica }
    private var stampa: Date? { if case .stampa(let t0) = regia.fase { return t0 } else { return nil } }
    private var svuota: Date? { if case .svuota(let t0) = regia.fase { return t0 } else { return nil } }

    func body(content: Content) -> some View {
        let stampa = stampa
        TimelineView(.animation(minimumInterval: nil, paused: stampa == nil)) { ctx in
            let e = stampa.map { TempiChat.curvaStampa(ctx.date.timeIntervalSince($0) / TempiChat.stampa) }
            content
                .clipShape(TaglioChat(quanto: e))
                .overlay(alignment: .top) {
                    if let e {
                        GeometryReader { g in
                            Rectangle().fill(Color.ciano).frame(height: 2)
                                .shadow(color: .ciano, radius: 6)
                                .offset(y: g.size.height * e)
                                .opacity(e < 1 ? 1 : 0)
                        }
                        .allowsHitTesting(false)
                    }
                }
        }
        .opacity(nascosta ? .quasiNiente : 1)                                // già disegnata: quando tocca a lei si accende e basta
        .allowsHitTesting(svuota == nil && !nascosta)
        .accessibilityHidden(nascosta)
        .overlay { if regia.fase == .carica { CaricamentoChat().transition(.opacity).allowsHitTesting(false) } }
        .overlay(alignment: .bottom) { if let t0 = svuota { BarraSvuota(inizio: t0) } }
    }
}

/// Il caricamento della chat: due anelli piccoli, la barra che si riempie in una linea sola, la percentuale e le voci.
struct CaricamentoChat: View {
    private let voci = ["COLLEGAMENTO AL CERVELLO", "RECUPERO CONVERSAZIONE", "DECODIFICA"]
    @State private var inizio = Date()

    var body: some View { let _ = RegistaTocco.conta("CaricamentoChat");
        TimelineView(.animation(minimumInterval: nil)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let passato = max(0, ctx.date.timeIntervalSince(inizio))        // il primo fotogramma può essere un attimo prima: mai «-7%»
            let av = min(0.92, 1 - exp(-passato / (0.6 / Avvio.velocita)))   // in proporzione all'avvio
            let voce = min(voci.count - 1, Int(av * Double(voci.count) / 0.92))
            VStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Color.ciano.opacity(0.18), lineWidth: 1).frame(width: 64, height: 64)
                    Circle().trim(from: 0, to: 0.28).stroke(Color.ciano, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .frame(width: 64, height: 64).rotationEffect(.radians(t * 2.2))
                    Circle().trim(from: 0, to: 0.18).stroke(Color.ciano.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .frame(width: 48, height: 48).rotationEffect(.radians(-t * 3.1))
                    Text("CHAT").font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1.5).foregroundStyle(Color.ciano)
                }
                .shadow(color: .ciano.opacity(0.5), radius: 12)
                VStack(spacing: 6) {
                    LineaProgresso(valore: av).frame(width: 190)
                    Text("\(Int(av * 100))%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced)).monospacedDigit()
                        .foregroundStyle(Color.ciano)
                }
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(voci.enumerated()), id: \.offset) { k, s in
                        HStack(spacing: 7) {
                            Rectangle().frame(width: 5, height: 5)
                            Text(s).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.5)
                        }
                        .foregroundStyle(Color.ciano.opacity(k <= voce ? 0.95 : 0.3))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { inizio = Date() }
    }
}

/// La barra in fondo mentre la chat si svuota: da 100% a 0%, con le voci della pulizia.
struct BarraSvuota: View {
    let inizio: Date
    private let voci = ["ARCHIVIO CONVERSAZIONE", "PULIZIA SCHERMO", "MEMORIA LIBERA"]

    var body: some View { let _ = RegistaTocco.conta("BarraSvuota");
        TimelineView(.animation(minimumInterval: nil)) { ctx in
            let q = max(0, min(1, ctx.date.timeIntervalSince(inizio) / (TempiChat.svuotaScala + TempiChat.svuotaRiga)))
            VStack(spacing: 6) {
                HStack {
                    Text(voci[min(2, Int(q * 3))])
                    Spacer()
                    Text("\(Int(((1 - q) * 100).rounded()))%").monospacedDigit()
                }
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.5)
                .foregroundStyle(Color.ciano)
                LineaProgresso(valore: 1 - q)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(LinearGradient(colors: [.clear, Color.fondo], startPoint: .top, endPoint: .center))
        }
        .allowsHitTesting(false)
    }
}

/// Barra di avanzamento in una linea sola, senza tacche.
struct LineaProgresso: View {
    let valore: Double
    var body: some View { let _ = RegistaTocco.conta("LineaProgresso");
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.ciano.opacity(0.15))
                Capsule().fill(Color.ciano).frame(width: g.size.width * min(1, max(0, valore)))
                    .shadow(color: .ciano, radius: 4)
            }
        }
        .frame(height: 3)
    }
}

// MARK: - 13.9 (15) · la chat TAB (scelta dal signore il 27 nov, mockup «JARVIS Telefono» v7 / Mark XIII v121)
// La chat come le due tab piccole (PAGINE e FILO): il loro vetro (13.9 (18): identico, bordo di luce compreso), senza sfocatura di Apple; il punto di luce che
// pulsa in alto a sinistra, il filo che corre sopra la scheda, i quattro angoli di luce. Nasce sul suono della chat, quando parte
// la stampa (stessi tempi di prima: nessun tempo in più); durante il cerchio di caricamento non c'è. Le scritte scorrono dentro.

/// 13.9 (18) · ISSUE 22 (il signore, 28 nov 02:08: «se è un vetro trasparente, come fa a rimanere celeste se dietro c'è
/// l'arancione?»). Quando JARVIS pensa e parla lo sfondo si scalda (SfondoHUD, 0,9 s): il fondo dei vetri (chat, campo di testo,
/// FILO, PAGINE) lo lascia passare e si scalda insieme. La luce dell'ologramma (bordo, bagliore, luce dall'alto, punto di luce, filo,
/// angoli), le scritte e le icone restano ciano: sono luce proiettata, non vetro. Come il mockup (Telefono v14, Mark XIII v128).
@MainActor
final class CaloreVetro: ObservableObject {
    static let condiviso = CaloreVetro()
    @Published private(set) var caldo = false
    private var da: Double = 0
    private var t0: Date = .distantPast

    /// Dalla fase di JARVIS (ContentView): caldo mentre pensa e parla.
    func imposta(_ nuovo: Bool) {
        guard nuovo != caldo else { return }
        let adesso = Date()
        da = valore(adesso)                      // riparte da dove si trova (anche a metà di un cambio)
        t0 = adesso
        caldo = nuovo
    }

    /// Quanto è caldo adesso (0 ciano, 1 caldo): la stessa dissolvenza dello sfondo (0,9 s, morbida ai due capi).
    func valore(_ adesso: Date) -> Double {
        let p = min(1, max(0, adesso.timeIntervalSince(t0) / 0.9))
        return da + ((caldo ? 1 : 0) - da) * (p * p * (3 - 2 * p))
    }

    /// Il colore del fondo del vetro: lo scuro-ciano di sempre (3, 12, 16) o lo scuro-caldo (16, 7, 2), come lo sfondo.
    nonisolated static func fondo(_ k: Double) -> Color {
        Color(red: (3 + 13 * k) / 255, green: (12 - 5 * k) / 255, blue: (16 - 14 * k) / 255)
    }
}

enum CorniceChat {
    /// Dove sta la scheda dentro lo spazio della chat (inset 26 · 12 · 6 · 12 del mockup).
    static let scheda = EdgeInsets(top: 26, leading: 12, bottom: 6, trailing: 12)
    /// Il margine delle scritte dentro la scheda (16 · 18 · 16 · 18 del mockup).
    static let margine = EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)
    /// Quanto la tela esce dallo spazio della chat, così il punto di luce e il suo anello non si tagliano (come FILO).
    static let sporge: CGFloat = 12
    static let luce = Color(red: 72 / 255, green: 226 / 255, blue: 232 / 255)          // #4fe3ff
    static let chiaro = Color(red: 192 / 255, green: 250 / 255, blue: 250 / 255)       // #bff6ff

    /// La curva con cui la scheda si apre da sinistra (1 − (1 − u)³).
    static func apre(_ t: Double) -> Double { let u = min(1, max(0, t / 0.45)); return 1 - pow(1 - u, 3) }

    /// I quattro angoli del vetro (MARK XVI: niente punto di luce e niente filo). `size` è lo spazio della chat, senza la parte che sporge.
    static func disegna(_ gc: inout GraphicsContext, _ size: CGSize, t: Double) {
        let W = Double(size.width), H = Double(size.height)
        let u0 = min(1, t / 0.5)
        gc.opacity = u0 < 1 ? (sin(u0 * 40) > -0.2 ? u0 : u0 * 0.3) : 1           // si accende sfarfallando
        let u = apre(t)
        let bx = 12.0, by = 26.0, bw = W - 24, bh = H - by - 6
        var ang = Path()
        let k = 9.0
        let angoli: [(x: Double, y: Double, sx: Double, sy: Double)] = [(x: bx, y: by, sx: 1, sy: 1), (x: bx + bw * u, y: by, sx: -1, sy: 1),
                                                                         (x: bx, y: by + bh, sx: 1, sy: -1), (x: bx + bw * u, y: by + bh, sx: -1, sy: -1)]
        for (px, py, sx, sy) in angoli {
            ang.move(to: CGPoint(x: px + sx * k, y: py)); ang.addLine(to: CGPoint(x: px, y: py)); ang.addLine(to: CGPoint(x: px, y: py + sy * k))
        }
        gc.stroke(ang, with: .color(chiaro.opacity(0.9)), lineWidth: 1.5)
    }
}

/// Il vetro e la cornice dietro le scritte. Non c'è mentre la chat aspetta l'avvio e durante il cerchio di caricamento.
/// `fermo`: una sezione copre tutto, il punto di luce smette di pulsare (niente lavoro inutile).
struct SfondoChatTab: View {
    @ObservedObject var regia: RegiaChat
    var fermo = false
    @ObservedObject private var calore = CaloreVetro.condiviso
    /// MARK XVI: aperta la scheda e fermo il colore, qui non si muove più niente: la tela smette di ridisegnarsi.
    @State private var quieta = false
    @State private var caldoVisto = false
    private struct Momento: Equatable { let ferma: Bool, nata: Date?, caldo: Bool }

    var body: some View { let _ = RegistaTocco.conta("Momento");
        vetro
            .compitoPer(Momento(ferma: regia.fase == .nascosta || regia.fase == .carica, nata: regia.nata, caldo: calore.caldo)) {
                quieta = false
                let caldo = calore.caldo
                try? await Task.sleep(for: .milliseconds(caldo == caldoVisto ? 650 : 1300))     // la scheda si apre in mezzo secondo, il colore cambia in nove decimi
                guard !Task.isCancelled else { return }
                caldoVisto = caldo
                quieta = true
            }
    }

    @ViewBuilder private var vetro: some View {
        switch regia.fase {
        case .nascosta, .carica:
            Color.clear
        case .normale, .stampa, .svuota:
            TimelineView(.animation(minimumInterval: nil, paused: fermo || quieta)) { tl in
                // nata all'inizio della stampa; senza stampa è già nata (il tempo grande tiene il pulsare continuo)
                let ora: Date = quieta ? .distantFuture : tl.date                                   // quieta: tutto arrivato
                let t = regia.nata.map { ora.timeIntervalSince($0) } ?? ora.timeIntervalSinceReferenceDate
                let u = CorniceChat.apre(t)
                let k = CaloreVetro.condiviso.valore(ora)
                ZStack {
                    // il vetro delle tab (lo stesso di FILO e PAGINE, senza sfocatura di Apple); si apre da sinistra
                    ZStack {
                        Rectangle().fill(CaloreVetro.fondo(k).opacity(TintaTab.vetroPiccola))   // 13.9 (18): si scalda con lo sfondo
                        LuceOlografica()                                            // luce dall'alto, bordo di luce, bagliore dai bordi
                    }
                        .mask(alignment: .leading) {
                            GeometryReader { g in Rectangle().frame(width: g.size.width * u) }
                        }
                        .padding(CorniceChat.scheda)
                    Canvas(rendersAsynchronously: false) { gc, size in RegistaTocco.tela("ChatAnimata:481");
                        gc.translateBy(x: CorniceChat.sporge, y: CorniceChat.sporge)
                        CorniceChat.disegna(&gc, CGSize(width: max(0, size.width - 2 * CorniceChat.sporge),
                                                        height: max(0, size.height - 2 * CorniceChat.sporge)), t: t)
                    }
                    .padding(-CorniceChat.sporge)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// 13.9 (16) · lo swipe verso sinistra toglie un messaggio dallo schermo (il signore, 28 nov 00:21–00:27: «senza X», «senza
/// click», «un aiuto in più nell'eliminare i messaggi, ma solo esteticamente»: il cervello lo legge ancora). Il messaggio segue il
/// dito; lasciato oltre il 40 % della sua larghezza esce a sinistra col suono (e il tocco) della tab mandata via e lo spazio si
/// chiude; prima di lì torna a posto, in silenzio. Il gesto si decide al primo movimento, come le righe di FILO: chiaramente di
/// lato e verso sinistra (il doppio del verticale) scivola il messaggio; altrimenti la chat scorre come sempre.
struct ScivolaVia: ViewModifier {
    let attivo: () -> Bool                // solo a chat ferma (non mentre si carica, si stampa o si svuota): si chiede quando serve
    let via: () -> Void
    @State private var dx: CGFloat = 0
    @State private var asse: Bool?        // true: di lato verso sinistra · false: in su o in giù (deciso al primo movimento)
    @State private var seguito = false    // in questo gesto il messaggio ha seguito il dito
    @State private var esce = false
    @State private var larghezza: CGFloat = 1
    @GestureState private var tocca = false

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 18.0, *) {
                // 1 gen (il robot). Su iOS 27 un colpo svelto cominciato su un messaggio non faceva scorrere la chat (vedi SwipeSinistra, in GestoFasce); su iOS 18,
                // scorrendo le foto di una risposta, il messaggio si toglieva
                riga(content)
                    .gesture(SwipeSinistra(attivo: !esce) { x in
                        guard attivo(), !esce else { if dx != 0, !esce { dx = 0 }; return }
                        dx = min(0, x)
                    } fine: { s in
                        guard !esce else { return }
                        if let s, attivo(), -s.x > larghezza * 0.4 { manda() }
                        else if dx != 0 { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { dx = 0 } }
                    })
            } else {
                conTrascinamento(riga(content))
            }
        }
        .accessibilityAction(named: Text("Togli dallo schermo")) { if attivo(), !esce { manda() } }
    }

    private func riga(_ content: Content) -> some View {
        content
            // 13.9 (17) (il signore, 01:13: «posso cancellare solo i messaggi di JARVIS e non i miei»): una riga corta (le sue
            // risposte brevi) era larga solo quanto il testo e lo spazio a destra non si poteva prendere col dito. Ora ogni
            // messaggio occupa tutta la riga, come nel mockup, e si prende ovunque
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .offset(x: dx)
            .opacity(esce ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { larghezza = max(1, $0) }
    }

    /// Fino a iOS 17.
    private func conTrascinamento(_ riga: some View) -> some View {
        riga
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)                              // come le righe di FILO: lo scorrimento resta libero
                    .updating($tocca) { _, stato, _ in stato = true }
                    .onChanged { v in
                        guard attivo(), !esce else { if dx != 0, !esce { dx = 0 }; return }
                        if asse == nil {
                            asse = v.translation.width < 0 && -v.translation.width > abs(v.translation.height) * 2
                            seguito = false
                        }
                        guard asse == true else { return }
                        seguito = true
                        dx = min(0, v.translation.width)
                    }
                    .onEnded { v in
                        // deciso da quello che il messaggio ha fatto (non da `asse`, che il fine del gesto azzera)
                        guard seguito, !esce else { return }
                        seguito = false
                        if attivo(), -v.translation.width > larghezza * 0.4 { manda() }
                        else { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { dx = 0 } }
                    }
            )
            // finito o interrotto (lo scorrimento si è preso il dito): si decide di nuovo al prossimo; se non è uscito torna a posto
            .onChange(of: tocca) { _, v in
                guard !v else { return }
                asse = nil
                if !esce, dx != 0 { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { dx = 0 } }
            }
    }

    private func manda() {
        esce = true
        Suoni.filoVia()                                                    // suono e tocco insieme (Aptica.tabVia), come FILO
        withAnimation(.timingCurve(0.4, 0, 1, 1, duration: 0.22)) {
            dx = -larghezza * 1.1
        } completion: {
            via()
        }
    }
}

/// Le scritte sfumano in basso (16 punti) e, solo quando la chat è scorsa in su, anche in alto (22 punti). Durante la stampa
/// niente sfumature: la maschera è quella della riga che scende (come il mockup).
struct SfumaChat: ViewModifier {
    @ObservedObject var regia: RegiaChat
    @State private var sopra = false

    func body(content: Content) -> some View {
        let attiva = !regia.inStampa
        Group {
            if #available(iOS 18.0, *) {
                content
                    .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 2 } action: { _, v in sopra = v }
            } else {
                content
            }
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [attiva && sopra ? .clear : .black, .black], startPoint: .top, endPoint: .bottom).frame(height: 22)
                Color.black
                LinearGradient(colors: [.black, attiva ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
            }
        }
    }
}
#endif
