#if os(iOS)
import SwiftUI
import AVFoundation
import UIKit

/// INTELLIGENCE · Profiler: la sua schermata, diversa dagli Occhi.
/// Toni ambra da archivio dei servizi, mirino a ovale per il soggetto, letture che scorrono ai lati.
/// Si scatta con la fotocamera dietro oppure con quella davanti (selfie), poi si compila la scheda
/// (nome e ruolo, facoltativi) senza uscire: il Profiler manda tutto a JARVIS, che risponde con il dossier.
struct VistaProfiler: View {
    /// Foto (vuoto = chiuso senza profilare) e il nome con il ruolo, così come lo legge JARVIS.
    let fine: ([Data], String) -> Void

    static let ambra = Color.ciano
    private var ambra: Color { VistaProfiler.ambra }

    @State private var motore = MotoreOcchi()
    @State private var davanti = false
    @State private var agganciato = false
    @State private var cambiando = false
    @State private var scattando = false
    @State private var foto: Data?
    @State private var nome = ""
    @State private var chi = ""
    @State private var lampo = false
    @State private var chiuso = false
    @State private var stato = "AVVIO OTTICHE"
    @FocusState private var campo: Bool
    @Environment(\.sezioneAperta) private var io
    @State private var orecchio = OrecchioComandi()   // «Jarvis, scatta», «Jarvis, si chiama Marco Rossi», «Jarvis, profila»

    var body: some View { let _ = RegistaTocco.conta("VistaProfiler");
        ZStack {
            Color.black.ignoresSafeArea()
            if let foto {
                // 7 nov (il signore: «dopo l'acquisizione sborda»): la foto riempita era più larga dello schermo e allargava tutta la
                // pagina (testata, X e scheda uscivano ai lati). Ora riempie lo spazio che c'è e il resto si taglia.
                Color.clear
                    .overlay { FotoDaDati(dati: foto) }
                    .clipped()
                    .overlay(Color.black.opacity(0.45))
                    .ignoresSafeArea()
                    .transition(.opacity)
            } else {
                AnteprimaOcchi(sessione: motore.sessione)
                    .ignoresSafeArea()
                    .opacity(agganciato && !cambiando ? 1 : 0)
                    .animation(.easeOut(duration: 0.35), value: agganciato && !cambiando)
            }
            MirinoProfiler(agganciato: agganciato, acquisito: foto != nil)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            Color.white.opacity(lampo ? 0.85 : 0).ignoresSafeArea().allowsHitTesting(false)

            VStack(spacing: 14) {
                intestazione
                    .padding(.horizontal, -4)      // 7 nov sera: la riga della X e la testata come tutte le sezioni (16 punti dai bordi)
                    .padding(.top, -12)
                Spacer()
                if foto == nil { comandi } else { scheda }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .statusBarHidden()
        .task { await avvia() }
        .onDisappear { orecchio.congeda(); motore.ferma() }
        .pausaDietro(ferma: { orecchio.vaDietro(); motore.ferma() }, riprendi: { orecchio.tornaDavanti(); Task { await avvia() } })   // MARK XI: dietro in pausa
        // 14.0 (44) (il signore, 10 dic 10:49: «il Profiler della tab alta va fatto»): la scheda nella tab alta. CHI È? porta il
        // Profiler davanti con la fotocamera a tutto schermo; dopo PROFILA si chiude come sempre e JARVIS risponde
        .schedaTab("Profiler", MiniSezioni.Dati(grande: "Profiler", piccole: ["CHI È? apre la fotocamera"],
                                                tasti: [MiniSezioni.Tasto(id: "chi", testo: "CHI È?", frasi: ["chi e", "chi e questo", "chi e questa"])])) { id in
            guard id == "chi" else { return nil }
            _ = await Regia.condivisa.esegui(["sezione": "Profiler", "azione": "apri"])
            return nil
        }
    }

    // MARK: Pezzi

    /// 7 nov sera (il signore: «metti icona, titolo e sottotitolo nel frame dove c'è Chiudi»): la testata nella riga della X,
    /// come tutte le sezioni (BarraSezione).
    private var intestazione: some View {
        HStack(spacing: 0) {
            testata.padding(.trailing, 12)
            Button { Suoni.tocco(); chiudi([]) } label: { TondoX(tinta: ambra) }
            .accessibilityLabel("Chiudi")
        }
        .frame(minHeight: 44)
    }

    private var testata: some View {
        HStack(spacing: 12) {
            IconaProfiler()
                .foregroundStyle(ambra)
                .frame(width: 34, height: 34)
                .overlay(Circle().stroke(ambra.opacity(0.5), lineWidth: 1))
            AnelloOcchi(icona: "person.text.rectangle", tinta: Color.ciano)     // 26 ott notte: l'icona animata come le altre sezioni
            VStack(alignment: .leading, spacing: 2) {
                Text("PROFILER")                                   // 27 ott: il nome della sezione, niente J.A.R.V.I.S.
                    .font(.system(size: 17, weight: .bold, design: .monospaced)).tracking(3)   // 8 nov: 17 come il mockup
                Text(foto != nil ? "SCHEDA SOGGETTO" : davanti ? "SELFIE" : "SOGGETTO")
                    .font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(2).opacity(0.75)
            }
            .foregroundStyle(ambra)                                // 27 ott: niente bagliore sul titolo, come le altre sezioni
            Spacer(minLength: 0)
        }
    }

    private var comandi: some View {
        VStack(spacing: 16) {
            Text(stato)
                .font(.system(size: 12, weight: .semibold, design: .monospaced)).tracking(3)
                .foregroundStyle(ambra)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Color.black.opacity(0.45))
                .clipShape(Capsule())
                .contentTransition(.opacity)
            HStack(spacing: 34) {
                // fotocamera davanti / dietro
                Button { Task { await giraFotocamera() } } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(ambra)
                        .frame(width: 54, height: 54)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(ambra.opacity(0.6), lineWidth: 1.5))
                        .symbolEffect(.bounce, value: davanti)
                }
                .buttonStyle(StileStark())
                .disabled(!agganciato || cambiando || scattando)
                .accessibilityLabel(davanti ? "Fotocamera posteriore" : "Selfie")

                Button { scatta() } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18).stroke(ambra, lineWidth: 3).frame(width: 74, height: 74)
                        RoundedRectangle(cornerRadius: 13).fill(ambra.opacity(scattando ? 0.9 : 0.22)).frame(width: 60, height: 60)
                        IconaProfiler().foregroundStyle(.white).scaleEffect(1.3)
                    }
                    .shadow(color: ambra.opacity(0.6), radius: 10)
                }
                .buttonStyle(StileStark())
                .disabled(!agganciato || cambiando || scattando)
                .accessibilityLabel("Scatta")

                Color.clear.frame(width: 54, height: 54)
            }
        }
    }

    /// Dopo lo scatto: la scheda da compilare, sopra la foto ferma.
    private var scheda: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SCHEDA SOGGETTO").font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2.5)
                Spacer()
                Text(Date.now.formatted(date: .numeric, time: .shortened))
                    .font(.system(size: 9, design: .monospaced)).opacity(0.7)
            }
            .foregroundStyle(ambra)
            campoScheda("NOME E COGNOME", "Facoltativo", testo: $nome)
            campoScheda("CHI È", "Es. fornitore audio, gestore del locale", testo: $chi)
            Text("Con il nome confronto le schede passate e, se è un contatto di lavoro, cerco in rete. Senza nome: solo lettura e stile.")
                .font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
            HStack(spacing: 10) {
                Button { rifai() } label: {
                    Label("Rifai", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .foregroundStyle(ambra)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(ambra.opacity(0.6), lineWidth: 1))
                        .contentShape(Rectangle())                                         // tutto il tasto, non solo la scritta
                }
                Button { profila() } label: {
                    Label("Profila", systemImage: "doc.text.magnifyingglass")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .foregroundStyle(.black)
                        .background(ambra)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .buttonStyle(StileStark())
        }
        .padding(16)
        .background(VetroTab().opacity(0.6))                  // 13.8 (4), 12:26 (il signore): sfocatura senza la tinta di iOS
        .background(Color.black.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(ambra.opacity(0.45), lineWidth: 1))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func campoScheda(_ titolo: String, _ suggerimento: String, testo: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titolo).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(2).foregroundStyle(ambra.opacity(0.8))
            TextField(suggerimento, text: testo)
                .focused($campo)
                .font(.system(size: 16))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Color.white.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .submitLabel(.done)
        }
    }

    // MARK: Lavoro

    private func avvia() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            stato = "ACCESSO NEGATO · IMPOSTAZIONI › JARVIS › FOTOCAMERA"
            Suoni.errore()
            try? await Task.sleep(for: .seconds(2.5))
            chiudi([])
            return
        }
        let inizio = Date()
        guard await monta(davanti ? .front : .back) else {
            stato = "FOTOCAMERA NON DISPONIBILE"
            Suoni.errore()
            try? await Task.sleep(for: .seconds(2))
            chiudi([])
            return
        }
        let resta = Apertura.caricamento - Date().timeIntervalSince(inizio)          // 26 ott notte: sotto c'è il caricamento delle schede (AperturaHUD)
        if resta > 0 { try? await Task.sleep(for: .seconds(resta)) }
        guard !chiuso, !Task.isCancelled else { return }           // 1 gen 2027: chiuso mentre la fotocamera partiva: niente suono da qui (come gli Occhi)
        agganciato = true
        Suoni.aperturaCamera()
        stato = "INQUADRI IL SOGGETTO"
        // i comandi a voce: l'ascolto cambia la sessione audio, quindi parte a suono d'apertura finito (come nella Sentinella)
        orecchio.sezione = io
        orecchio.dentro = .profiler
        orecchio.comando = { c in voce(c) }
        try? await Task.sleep(for: .seconds(1.5))
        guard !chiuso, !Task.isCancelled else { return }
        orecchio.avvia()
    }

    /// Un comando detto a voce, come il tasto corrispondente.
    private func voce(_ c: ComandoVocale) {
        switch c {
        case .torna: Suoni.tocco(); chiudi([])
        case .profiler(.scatta): if foto == nil { scatta() }
        case .profiler(.gira): if foto == nil, agganciato, !scattando { Task { await giraFotocamera() } }
        case .profiler(.rifai): if foto != nil { rifai() }
        case .profiler(.profila): if foto != nil { profila() } else { scatta() }   // «vai», «procedi»: il passo successivo
        case .profiler(.nome(let n)): if foto != nil { nome = n; Suoni.tocco() }
        case .profiler(.ruolo(let r)): if foto != nil { chi = r; Suoni.tocco() }
        default: break
        }
    }

    private func rifai() {
        Suoni.tocco()
        withAnimation(.easeOut(duration: 0.25)) { foto = nil }
        stato = "INQUADRI IL SOGGETTO"
    }

    private func monta(_ p: AVCaptureDevice.Position) async -> Bool {
        let m = motore
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            m.avvia(posizione: p) { ok in c.resume(returning: ok) }
        }
    }

    private func giraFotocamera() async {
        guard !cambiando else { return }
        Suoni.tocco()
        cambiando = true
        let nuova = !davanti
        if await monta(nuova ? .front : .back) {
            davanti = nuova
            stato = nuova ? "SELFIE · SI METTA IN POSA" : "INQUADRI IL SOGGETTO"
        }
        try? await Task.sleep(for: .milliseconds(250))     // il tempo che l'immagine si assesti
        cambiando = false
    }

    private func scatta() {
        guard agganciato, !scattando, !chiuso else { return }
        scattando = true
        stato = "ACQUISIZIONE"
        Aptica.tocca(.rigid)
        Suoni.tocco()
        // 8 nov (controllo): acceso e spento nello stesso istante SwiftUI non disegnava il lampo: si spegne quando è acceso
        withAnimation(.easeOut(duration: 0.06)) { lampo = true } completion: {
            withAnimation(.easeIn(duration: 0.45)) { lampo = false }
        }
        motore.scatta(veloce: false) { dati in
            let jpeg = dati.flatMap { Occhi.riduci($0) }
            Task { @MainActor in
                scattando = false
                guard let jpeg else { stato = "SCATTO NON RIUSCITO · RIPROVI"; return }
                Suoni.pronto()
                withAnimation(.spring(duration: 0.45)) { foto = jpeg }
            }
        }
    }

    private func profila() {
        guard let foto else { return }
        campo = false
        let n = nome.trimmingCharacters(in: .whitespaces)
        let c = chi.trimmingCharacters(in: .whitespaces)
        let completo = n.isEmpty ? "" : (c.isEmpty ? n : "\(n) (\(c))")
        Suoni.tocco()
        MiniSezioni.condivise.dallaTabAlta.remove("profiler")   // 15.0 (2): dopo PROFILA si chiude davvero (10 dic 10:49), non torna
        chiudi([foto], completo)
    }

    private func chiudi(_ dati: [Data], _ nome: String = "") {
        guard !chiuso else { return }
        chiuso = true
        orecchio.ferma()
        motore.ferma()
        fine(dati, nome)
    }
}

// MARK: - Mirino del Profiler: ovale per il volto, cornice da fascicolo, letture ai lati

struct MirinoProfiler: View {
    let agganciato: Bool
    let acquisito: Bool
    @Environment(\.sezioneDietro) private var dietro          // 4 nov: dietro (MARK XI) il mirino si ferma

    var body: some View { let _ = RegistaTocco.conta("MirinoProfiler");
        TimelineView(.animation(minimumInterval: nil, paused: dietro)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in RegistaTocco.tela("Profiler:332");
                let ambra = VistaProfiler.ambra
                let w = Double(size.width), h = Double(size.height)
                let larg = min(w * 0.62, 300.0), alt = larg * 1.3
                let c = CGPoint(x: w / 2, y: h * 0.42)
                let ovale = CGRect(x: c.x - larg / 2, y: c.y - alt / 2, width: larg, height: alt)

                // l'ovale del soggetto, tratteggiato, che gira lento
                gc.stroke(Path(ellipseIn: ovale), with: .color(ambra.opacity(acquisito ? 0.9 : 0.55)),
                          style: StrokeStyle(lineWidth: 1.5, dash: [6, 7], dashPhase: acquisito ? 0 : t * 14))

                // cornice da fascicolo attorno all'ovale
                let m = 22.0
                let cornice = ovale.insetBy(dx: -m, dy: -m)
                let braccio = 26.0
                var angoli = Path()
                for (ax, ay, dx, dy) in [(cornice.minX, cornice.minY, 1.0, 1.0), (cornice.maxX, cornice.minY, -1.0, 1.0),
                                         (cornice.minX, cornice.maxY, 1.0, -1.0), (cornice.maxX, cornice.maxY, -1.0, -1.0)] {
                    angoli.move(to: CGPoint(x: ax, y: ay + dy * braccio))
                    angoli.addLine(to: CGPoint(x: ax, y: ay))
                    angoli.addLine(to: CGPoint(x: ax + dx * braccio, y: ay))
                }
                gc.stroke(angoli, with: .color(ambra.opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                // la riga di scansione che percorre l'ovale (si ferma quando la foto è presa)
                if agganciato && !acquisito {
                    let p = 0.5 + 0.5 * sin(t * 1.6)
                    let y = ovale.minY + alt * p
                    let dy = (y - c.y) / (alt / 2)
                    let mezza = larg / 2 * (1 - dy * dy).squareRoot()
                    gc.fill(Path(CGRect(x: c.x - mezza, y: y - 1, width: mezza * 2, height: 2)), with: .color(ambra.opacity(0.7)))
                }

                // letture ai lati: si accendono una alla volta, come un analista che compila
                let voci = ["ESPRESSIONE", "SGUARDO", "POSTURA", "STILE", "CONTESTO"]
                for (k, v) in voci.enumerated() {
                    let fase = (t * 0.7 + Double(k) * 0.37).truncatingRemainder(dividingBy: 1)
                    let acceso = acquisito || fase < 0.55
                    let y = cornice.minY + 14 + Double(k) * 22
                    let sinistra = k % 2 == 0
                    let x: CGFloat = sinistra ? max(8, cornice.minX - 8) : min(CGFloat(w) - 8, cornice.maxX + 8)
                    let testo = Text(v + (acquisito ? " ✓" : ""))
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ambra.opacity(acceso ? 0.85 : 0.25))
                    gc.draw(testo, at: CGPoint(x: x, y: y), anchor: sinistra ? .trailing : .leading)
                }

                // timbro quando la foto è acquisita
                if acquisito {
                    let timbro = Text("ACQUISITO")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .foregroundStyle(ambra)
                    var g = gc
                    g.translateBy(x: c.x, y: ovale.minY - 6)
                    g.rotate(by: .degrees(-4))
                    g.draw(timbro, at: .zero, anchor: .bottom)
                }
            }
        }
    }
}
#endif
