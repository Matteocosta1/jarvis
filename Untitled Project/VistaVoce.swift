#if os(iOS)
import SwiftUI
import AVFoundation

/// «La mia voce»: il signore legge qualche frase, JARVIS ne ricava l'impronta e la tiene sul telefono.
/// Serve in mezzo alla confusione: JARVIS risponde alla sua voce e non a quella degli altri.
struct VistaLaMiaVoce: View {
    @EnvironmentObject var jarvis: Jarvis           // qui il microfono serve a registrare l'impronta: il richiamo tace
    @AppStorage("riconosciVoce") private var riconosci = true
    @AppStorage("sogliaVoce") private var soglia = 0.80
    @State private var registrata = VoceDelSignore.registrata
    @State private var bassaRegistrata = VoceDelSignore.improntaBassa != nil
    @State private var aVoceBassa = false          // la registrazione in corso è quella a voce bassa
    @State private var fase: FaseVoce = .ferma
    @State private var secondi = 0.0
    @State private var esitoProva: String?
    @State private var registratore = Registratore()
    @State private var giro: Task<Void, Never>?            // la registrazione in corso

    enum FaseVoce { case ferma, registro, calcolo, prova }

    private static let frasiBasse = [
        "Jarvis, parlo piano perché c'è gente intorno. Mi senti lo stesso?",
        "Ricordami di richiamare Matteo appena esco da qui.",
        "Abbassa la musica e dimmi che ore sono, per favore.",
        "Uno, due, tre, quattro, cinque. Questa è la mia voce quando parlo piano.",
    ]

    private static let frasi = [
        "Buonasera Jarvis, sono io. Oggi è stata una giornata lunga, ma il lavoro è andato bene.",
        "Mi ricordi di chiamare Matteo domani mattina e di controllare i conti della serata.",
        "Metti un po' di musica, qualcosa di elettronico, e abbassa le luci in salotto.",
        "Che tempo farà questo fine settimana a Milano? Vorrei andare al mare se c'è il sole.",
        "Uno, due, tre, quattro, cinque. Prova, prova. Questa è la mia voce, Jarvis.",
    ]

    var body: some View { let _ = RegistaTocco.conta("FaseVoce");
        Form {
            Group {
                Section {
                    Label(registrata ? "Impronta registrata" : "Nessuna impronta", systemImage: registrata ? "checkmark.seal.fill" : "waveform")
                        .foregroundStyle(registrata ? Color.ciano : Color.secondary)
                    if registrata {
                        Toggle("Riconosci la mia voce nella confusione", isOn: $riconosci)
                    }
                } footer: {
                    Text("Quando intorno c'è folla, musica o TV, JARVIS risponde solo alla sua voce. Nella calma non controlla nulla. L'impronta resta su questo iPhone.")
                }

                Section {
                    if fase == .registro && !aVoceBassa {
                        ForEach(Self.frasi, id: \.self) { Text($0).font(.callout) }
                        ProgressView(value: min(secondi, 20), total: 20) { Text("Legga ad alta voce, con calma · \(Int(secondi)) s") }
                        Button("Ho finito") { Task { await fine() } }.disabled(secondi < 8)
                    } else if fase == .calcolo && !aVoceBassa {
                        HStack { ProgressView(); Text("Calcolo l'impronta…") }
                    } else {
                        Button(registrata ? "Registra di nuovo" : "Registra la mia voce") { aVoceBassa = false; avvia(prova: false) }
                            .disabled(fase != .ferma)
                    }
                } header: { Text("Registrazione") } footer: {
                    Text("Circa 20 secondi: legga le frasi che compaiono, con la voce di sempre, in un posto tranquillo.")
                }

                if registrata {
                    Section {
                        Label(bassaRegistrata ? "Voce bassa registrata" : "Voce bassa non ancora registrata",
                              systemImage: bassaRegistrata ? "checkmark.seal.fill" : "speaker.wave.1")
                            .foregroundStyle(bassaRegistrata ? Color.ciano : Color.secondary)
                        if fase == .registro && aVoceBassa {
                            ForEach(Self.frasiBasse, id: \.self) { Text($0).font(.callout) }
                            ProgressView(value: min(secondi, 20), total: 20) { Text("Legga a voce bassa, quasi sussurrando · \(Int(secondi)) s") }
                            Button("Ho finito") { Task { await fine() } }.disabled(secondi < 8)
                        } else if fase == .calcolo && aVoceBassa {
                            HStack { ProgressView(); Text("Calcolo l'impronta…") }
                        } else {
                            Button(bassaRegistrata ? "Registra di nuovo la voce bassa" : "Registra la voce bassa") { aVoceBassa = true; avvia(prova: false) }
                                .disabled(fase != .ferma)
                        }
                    } header: { Text("Voce bassa") } footer: {
                        Text("Facoltativa: le stesse frasi di sempre, ma a voce bassa, come quando parla piano in mezzo alla gente. Così la riconosce anche lì.")
                    }

                    Section {
                        if fase == .prova {
                            HStack { ProgressView(); Text("Parli per 3 secondi…") }
                        } else {
                            Button("Prova: parlo io") { avvia(prova: true) }
                        }
                        if let esitoProva { Text(esitoProva).font(.callout) }
                        if let ultimo = UserDefaults.standard.object(forKey: "ultimoControlloVoce") as? Double,
                           let quando = UserDefaults.standard.object(forKey: "ultimoControlloVoceQuando") as? Date {
                            Text("Ultimo controllo dal vivo: \(Int(ultimo * 100)) · \(quando.formatted(date: .omitted, time: .shortened))")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        VStack(alignment: .leading) {
                            Text("Severità: \(Int(soglia * 100))").font(.callout)
                            Slider(value: $soglia, in: 0.60...0.85, step: 0.01)
                        }
                    } header: { Text("Prova e taratura") } footer: {
                        Text("La prova mostra quanto la voce somiglia all'impronta. Se la riconosce poco, abbassi la severità; se risponde anche agli altri, la alzi.")
                    }
                    Section {
                        Button("Cancella l'impronta", role: .destructive) {
                            VoceDelSignore.impronta = nil
                            VoceDelSignore.improntaBassa = nil
                            registrata = false
                            bassaRegistrata = false
                            esitoProva = nil
                        }
                    }
                }
            }
            .listRowBackground(Color.ciano.opacity(0.06))
        }
        .modifier(PaginaDentroImpostazioni())
        .navigationTitle("La mia voce")
        .onAppear { jarvis.micOccupato = true }
        .onDisappear { lascia() }
        // 1 gen 2027: la pagina rimasta aperta dentro Impostazioni, con un'altra sezione davanti, teneva JARVIS senza microfono: il «Jarvis» in attesa
        // restava spento finché non si tornava qui
        .pausaDietro(ferma: { lascia() }, riprendi: { jarvis.micOccupato = true })
    }

    /// Via di qui: il microfono torna a JARVIS. 1 gen 2027: una registrazione lasciata a metà si butta (prima finiva da sola venti secondi dopo, e
    /// l'impronta fatta con quattro parole prendeva il posto di quella buona).
    private func lascia() {
        giro?.cancel()
        if fase == .registro || fase == .prova { fase = .ferma }
        registratore.ferma()
        jarvis.micOccupato = false
    }

    private func avvia(prova: Bool) {
        esitoProva = nil
        secondi = 0
        guard registratore.avvia() else { esitoProva = "Microfono non disponibile."; return }
        fase = prova ? .prova : .registro
        giro = Task {
            while fase == .registro || fase == .prova {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                secondi += 0.25
                if fase == .prova && secondi >= 3 { await fineProva(); return }
                if fase == .registro && secondi >= 20 { await fine(); return }
            }
        }
    }

    private func fine() async {
        guard fase == .registro else { return }
        fase = .calcolo
        let audio = registratore.ferma()
        let e = await Task.detached(priority: .userInitiated) { ModelloVoce.condiviso.impronta(audio) }.value
        if let e, aVoceBassa {
            VoceDelSignore.improntaBassa = e
            bassaRegistrata = true
            esitoProva = "Fatto: anche la sua voce bassa è registrata."
        } else if let e {
            VoceDelSignore.impronta = e
            registrata = true
            esitoProva = "Fatto: la sua voce è registrata."
        } else {
            esitoProva = "Non sono riuscito a ricavare l'impronta: riprovi parlando un po' più a lungo."
        }
        fase = .ferma
    }

    private func fineProva() async {
        fase = .calcolo
        let audio = registratore.ferma()
        let mia = VoceDelSignore.impronta
        let bassa = VoceDelSignore.improntaBassa
        let e = await Task.detached(priority: .userInitiated) { ModelloVoce.condiviso.impronta(audio) }.value
        if let e, let mia {
            let s = VoceDelSignore.punteggio(e, mia: mia, bassa: bassa)
            esitoProva = "Somiglianza \(Int(s * 100)) su 100 (soglia \(Int(soglia * 100))): " + (Double(s) >= soglia ? "è lei." : "non la riconosco.")
        } else {
            esitoProva = "Troppo corto o troppo silenzioso: riprovi."
        }
        fase = .ferma
    }
}

/// 30 dic (il signore: «fallo»): le pagine che si aprono dentro IMPOSTAZIONI hanno lo sfondo e i margini di IMPOSTAZIONI, non il grigio di iOS.
/// Le righe portano lo stesso velo ciano (`listRowBackground` sul gruppo delle righe). L'elenco comincia sotto la riga del titolo, come in
/// IMPOSTAZIONI sotto la testata: scorrendo ci sparisce sotto, senza la fascia grigia di iOS (il signore, 5 nov: «se scorro si vede quella
/// barra grigia»). Il punto di margine serve a questo: un elenco che tocca il titolo iOS lo fa passare dietro.
struct PaginaDentroImpostazioni: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .padding(.top, 1)
            .background { SfondoFoglio().ignoresSafeArea() }
            .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// La scelta della voce del cloud: un tocco la sceglie e torna indietro, come la pagina di iOS che c'era prima.
struct PaginaVoceCloud: View {
    let voci: [VoceRemota]
    @AppStorage("idVoceCloud") private var scelta = ""

    var body: some View { let _ = RegistaTocco.conta("PaginaVoceCloud");
        Form {
            Group {
                RigaVoceCloud(testo: "Predefinita", accesa: scelta.isEmpty) { scelta = "" }
                ForEach(voci) { v in
                    RigaVoceCloud(testo: v.scritta, accesa: scelta == v.id) { scelta = v.id }
                }
            }
            .listRowBackground(Color.ciano.opacity(0.06))
        }
        .modifier(PaginaDentroImpostazioni())
        .navigationTitle("Voce cloud")
    }
}

private struct RigaVoceCloud: View {
    let testo: String
    let accesa: Bool
    let scegli: () -> Void
    @Environment(\.dismiss) private var indietro          // letto dalla riga, non dalla pagina: cambia spesso, e la pagina non si rifà per questo

    var body: some View { let _ = RegistaTocco.conta("RigaVoceCloud");
        Button { scegli(); indietro() } label: {
            HStack(spacing: 10) {
                Text(testo).foregroundStyle(Color.primary)
                Spacer(minLength: 8)
                if accesa { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.ciano) }
            }
        }
        .accessibilityAddTraits(accesa ? .isSelected : [])
    }
}

/// Registra il microfono e restituisce il parlato a 16 kHz.
final class Registratore {
    private let motore = AVAudioEngine()
    private let registro = RegistroLungo()

    func avvia() -> Bool {
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
            try s.setActive(true)
            registro.svuota()
            try Registratore.collega(motore.inputNode, registro)
            motore.prepare()
            try motore.start()
            return true
        } catch { return false }
    }

    @discardableResult
    func ferma() -> [Float] {
        if motore.isRunning { motore.stop() }
        motore.inputNode.removeTap(onBus: 0)
        return registro.a16k()
    }

    nonisolated private static func collega(_ input: AVAudioInputNode, _ r: RegistroLungo) throws {
        let formato = input.outputFormat(forBus: 0)
        guard formato.sampleRate > 0 else { throw NSError(domain: "Voce", code: 1) }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: formato) { buffer, _ in r.scrivi(buffer) }
    }
}

/// Tutto il parlato della registrazione (fino a 30 s).
nonisolated final class RegistroLungo: @unchecked Sendable {
    private let lock = NSLock()
    private var campioni: [Float] = []
    private var frequenza: Double = 48_000

    func scrivi(_ buffer: AVAudioPCMBuffer) {
        guard let c = buffer.floatChannelData?[0] else { return }
        lock.lock()
        frequenza = buffer.format.sampleRate
        if campioni.count < Int(frequenza * 30) {
            campioni.append(contentsOf: UnsafeBufferPointer(start: c, count: Int(buffer.frameLength)))
        }
        lock.unlock()
    }

    func svuota() { lock.lock(); campioni.removeAll(); lock.unlock() }

    func a16k() -> [Float] {
        lock.lock(); let x = campioni, fr = frequenza; lock.unlock()
        return RegistroMicrofono.a16k(x, da: fr)
    }
}
#endif
