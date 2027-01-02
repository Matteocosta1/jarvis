#if os(iOS)
import Foundation
import SwiftUI
import AVFoundation
import Speech
import UIKit
import Combine

/// WIRETAP (reparto INTELLIGENCE): l'iPhone ascolta una riunione e la trascrive mentre si parla,
/// tutto sul telefono. Alla fine JARVIS ne fa il verbale: di cosa si è parlato, cosa si è deciso, chi fa cosa.
/// L'audio non viene salvato: resta solo il testo. Buona educazione (e a volte la legge): avvisare i presenti.
@MainActor
final class Wiretap: ObservableObject {
    @Published private(set) var attivo = false
    @Published private(set) var confermato: [String] = []      // frasi già chiuse
    @Published private(set) var parziale = ""                 // la frase che si sta ancora riconoscendo
    @Published private(set) var livello: Float = 0            // 0…1, per l'onda sullo schermo
    @Published private(set) var inizio: Date?
    @Published var problema: String?
    /// 26 ott sera (REC nella Dynamic Island): in pausa il microfono resta aperto (da fuori iOS non lo lascia riaccendere) ma niente
    /// finisce nel testo; il tempo registrato non conta le pause.
    @Published private(set) var inPausa = false
    private var pausaDa: Date?
    private var pause: TimeInterval = 0
    /// 9 nov notte (il signore, video 02:07: fermata la registrazione «lui continua a scorrere il tempo»): quando si è fermata.
    private var fine: Date?
    /// Un comando detto durante la registrazione («Jarvis, torna», «Jarvis, apri la Sentinella»): non finisce nel verbale.
    var comando: ((ComandoVocale) -> Void)?
    /// MARK XI (4 nov, il signore): il Wiretap sta dietro un'altra sezione e registra ancora: «Jarvis, chiudi» vale per la sezione
    /// davanti e la registrazione continua (lo dice la vista, da `sezioneDietro`).
    var dietro = false

    /// 13.9 (3): «Jarvis, fai il verbale» detto al Wiretap: la trascrizione va a JARVIS (prima la chiudeva nell'Archivio, senza verbale).
    var verbaleAVoce: (() -> Void)?

    private var motore = AVAudioEngine()
    /// 1 gen 2027 (il robot, iOS 18.6): uno per tutta l'app. Ogni pagina con DETTA aveva il suo: chiusa la pagina, iOS lo liberava aspettando sul filo
    /// principale il suo servizio vocale, e il primo tocco dopo restava fermo (0,3–0,7 secondi, una volta 20).
    private static let italiano = SFSpeechRecognizer(locale: Locale(identifier: "it-IT"))
    private let riconoscitore = Wiretap.italiano
    private let presa = PresaRichiesta()
    private var compito: SFSpeechRecognitionTask?
    private var turno = 0
    /// 15.0 (4) (il signore, 11 dic 10:23: scartata la registrazione, il REC era ripartito da solo e la Dynamic Island segnava 2:44):
    /// ogni partenza ha il suo numero. Uno STOP, SCARTA o la chiusura mentre il microfono si sta ancora accendendo la annullano:
    /// prima la partenza in corso andava avanti lo stesso e registrava di nascosto.
    private var partenza = 0
    /// Il numero dell'ultima partenza annullata da uno STOP (se intanto ne è cominciata un'altra, il microfono resta a lei).
    private var fermataAlla = -1
    /// 13.9 (3) (il signore, 24 nov: «registra alcune parole, se faccio una pausa riprende perdendo il resto»): il microfono si
    /// riprende da solo. iOS lo ferma quando qualcun altro cambia o spegne l'audio dell'iPhone (un suono, la voce di JARVIS, una
    /// chiamata, le cuffie): prima il Wiretap restava acceso ma sordo. Ora se ne accorge (gli avvisi di iOS e un controllo ogni
    /// secondo) e riparte, tenendo il testo già scritto.
    private var osservatori: [NSObjectProtocol] = []
    private var guardia: Task<Void, Never>?
    private var ultimaRipartenza = Date.distantPast
    private var ripartenzeFallite = 0
    /// Quando è partita la frase in corso: una frase che il riconoscitore chiude subito (un errore) non riparte all'istante.
    private var inizioFrase = Date.distantPast

    /// 1 gen 2027: il Wiretap e ogni DETTA sono dello stesso tipo. Finché uno ascolta, il microfono non torna a JARVIS e l'audio non si spegne: un DETTA
    /// fermato mentre il Wiretap registra dietro gli fermava il microfono (ripartiva dopo un secondo, perdendo le parole), e JARVIS lo credeva libero.
    private final class Debole {
        weak var chi: Wiretap?
        init(_ w: Wiretap) { chi = w }
    }
    private static var accesi: [Debole] = []
    private var unAltroAscolta: Bool { Wiretap.accesi.contains { $0.chi !== self && $0.chi?.attivo == true } }

    var testo: String {
        (confermato + (parziale.isEmpty ? [] : [parziale])).joined(separator: " ")
    }
    var minuti: Int { inizio == nil ? 0 : max(1, Int(Double(secondi()) / 60 + 0.5)) }

    /// I secondi registrati fino a `adesso`, senza le pause.
    func secondi(_ adesso: Date = Date()) -> Int {
        guard let inizio else { return 0 }
        let adesso = fine.map { min($0, adesso) } ?? adesso          // fermata: il tempo resta quello registrato
        let fermo = pause + (pausaDa.map { adesso.timeIntervalSince($0) } ?? 0)
        return max(0, Int(adesso.timeIntervalSince(inizio) - fermo))
    }

    /// Pausa: la frase a metà si tiene, poi più niente nel testo finché non riprende.
    func pausa() {
        guard attivo, !inPausa else { return }
        inPausa = true
        pausaDa = Date()
        turno += 1
        let chiuso = parziale.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chiuso.isEmpty { confermato.append(chiuso) }
        parziale = ""
        presa.metti(nil)?.endAudio()
        compito?.finish()
        compito = nil
    }

    func riprendi() {
        guard attivo, inPausa else { return }
        if let p = pausaDa { pause += Date().timeIntervalSince(p) }
        pausaDa = nil
        inPausa = false
        if !motore.isRunning { riparti(); return }       // 13.9 (3): in pausa iOS gli ha fermato il microfono: riparte da capo
        nuovaFrase()
    }

    /// `origine` (15.0 (4)): da dove parte (tasto, scheda, nuova, voce), segnato nei dati (jarvis_fotogrammi, «rec-…»): se un REC
    /// partisse ancora da solo, si vede da dove.
    func avvia(da origine: String = "tasto") async {
        guard !attivo else { return }
        partenza += 1
        let mia = partenza
        let parlato = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { @Sendable s in c.resume(returning: s == .authorized) }
        }
        guard parlato, await AVAudioApplication.requestRecordPermission() else {
            problema = "Servono microfono e riconoscimento vocale: Impostazioni › Jarvis."
            return
        }
        guard let riconoscitore, riconoscitore.isAvailable else {
            problema = "Il riconoscimento vocale non è disponibile in questo momento."
            return
        }
        guard mia == partenza else { return }                                 // 15.0 (4): fermata mentre chiedeva i permessi
        // 14.0 (31): il microfono lo prende adesso che registra (aperto e fermo era di JARVIS): JARVIS glielo lascia, un attimo e parte
        WiretapAperto.microfono(true)
        try? await Task.sleep(for: .milliseconds(250))
        guard mia == partenza else { if !attivo && fermataAlla == partenza && !unAltroAscolta { WiretapAperto.microfono(false) }; return }   // 15.0 (4): fermata mentre partiva
        guard !attivo, WiretapAperto.inRegistrazione else { return }           // intanto chiuso (o già partito): niente
        // 14.0 (36) (il video delle 04:28: REC dalla scheda fermava lo schermo 1,1 s): la sessione audio si cambia fuori dal thread
        // dello schermo (setCategory e setActive possono aspettare l'hardware); qui resta solo l'accensione del motore
        try? await Task.detached(priority: .userInitiated) {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
            try s.setActive(true)
        }.value
        guard mia == partenza else {                                           // 15.0 (4): fermata mentre la sessione audio partiva
            if !attivo && fermataAlla == partenza && !unAltroAscolta {
                WiretapAperto.microfono(false)
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
            return
        }
        guard !attivo, WiretapAperto.inRegistrazione else { return }
        do {
            try accendiMicrofono(categoria: AVAudioSession.sharedInstance().category != .playAndRecord)
        } catch {
            problema = "Il microfono non parte, Sir: riprovi tra un momento."   // 15.0 (20): niente testo di iOS
            if !unAltroAscolta { WiretapAperto.microfono(false) }
            return
        }
        problema = nil
        ripartenzeFallite = 0
        confermato = []
        parziale = ""
        inizio = Date()
        fine = nil
        inPausa = false
        pausaDa = nil
        pause = 0
        attivo = true
        Wiretap.accesi.removeAll { $0.chi == nil || $0.chi === self }
        Wiretap.accesi.append(Debole(self))
        UIApplication.shared.isIdleTimerDisabled = true      // una riunione lunga: lo schermo resta acceso
        sorveglia()
        nuovaFrase()
        Fotogrammi.condiviso.segna("rec-\(origine)")
    }

    /// L'audio e il microfono. 13.9 (3): l'audio «suona e registra» (prima «solo registra»): così un suono dell'app o la voce di
    /// JARVIS suonano sopra senza cambiarlo, e il microfono non si ferma. `.measurement`: niente filtri sulla voce, sente tutta la
    /// stanza (come prima). `categoria` falso (ripartenza): se l'audio è già «suona e registra» non si tocca (cambiarlo fermerebbe
    /// il microfono di un'altra sezione aperta davanti, che a sua volta…).
    private func accendiMicrofono(categoria: Bool) throws {
        let s = AVAudioSession.sharedInstance()
        if categoria || s.category != .playAndRecord {
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
        }
        try s.setActive(true)
        if motore.isRunning { motore.stop() }
        try Wiretap.collega(motore.inputNode, presa: presa) { [weak self] l in
            let io = self
            Task { @MainActor in
                guard let io else { return }
                io.livello = io.livello * 0.6 + l * 0.4
            }
        }
        motore.prepare()
        try motore.start()
    }

    /// Gli avvisi di iOS (audio interrotto o ripreso, motore audio riconfigurato, servizi audio ripartiti) e un controllo ogni
    /// secondo: se il microfono si è fermato mentre registra, riparte.
    private func sorveglia() {
        smettiDiSorvegliare()
        let nc = NotificationCenter.default
        osservatori.append(nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            let io = self
            Task { @MainActor in io?.riparti() }
        })
        osservatori.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let finita = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
            let io = self
            Task { @MainActor in if finita { io?.riparti() } }      // iniziata: si aspetta la fine (o il controllo)
        })
        osservatori.append(nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            let io = self
            Task { @MainActor in io?.riparti(motoreNuovo: true) }
        })
        guardia = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, self.attivo else { return }
                if !self.inPausa, !self.motore.isRunning { self.riparti() }
            }
        }
    }

    private func smettiDiSorvegliare() {
        for o in osservatori { NotificationCenter.default.removeObserver(o) }
        osservatori = []
        guardia?.cancel()
        guardia = nil
    }

    /// Il microfono riparte: la frase a metà resta nel testo, poi una frase nuova. Al massimo una volta al secondo.
    private func riparti(motoreNuovo: Bool = false) {
        guard attivo, !inPausa else { return }
        if motore.isRunning && !motoreNuovo { return }              // un cambio che non l'ha fermato: niente da fare
        guard Date().timeIntervalSince(ultimaRipartenza) >= 1 else { return }
        ultimaRipartenza = Date()
        turno += 1
        let chiuso = parziale.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chiuso.isEmpty { confermato.append(chiuso) }
        parziale = ""
        presa.metti(nil)?.endAudio()
        compito?.cancel()
        compito = nil
        if motoreNuovo {
            if motore.isRunning { motore.stop() }
            motore.inputNode.removeTap(onBus: 0)
            motore = AVAudioEngine()
        }
        do {
            try accendiMicrofono(categoria: false)
            ripartenzeFallite = 0
            problema = nil
            nuovaFrase()
        } catch {
            // un'altra app ha il microfono (una telefonata): si riprova al prossimo controllo, il testo resta
            ripartenzeFallite += 1
            if ripartenzeFallite >= 3 { problema = "Il microfono è occupato: riprendo appena si libera." }
        }
    }

    /// Ogni tratto di parlato ha la sua richiesta: quando il riconoscitore chiude una frase (o dopo circa un minuto),
    /// si conferma il testo e se ne apre subito un'altra, così l'ascolto non ha limiti di durata.
    private func nuovaFrase() {
        guard attivo, let riconoscitore else { return }
        let r = SFSpeechAudioBufferRecognitionRequest()
        r.shouldReportPartialResults = true
        r.addsPunctuation = true
        r.contextualStrings = ["Discosizer", "Jarvis", "Matteo", "Pier", "Cristina", "Beatrice"]
        if riconoscitore.supportsOnDeviceRecognition, !ProcessInfo.processInfo.isiOSAppOnMac { r.requiresOnDeviceRecognition = true }   // sul Mac il motore locale non risponde (errore 1101): lì si usa quello di Apple   // tutto sul telefono
        presa.metti(r)
        turno += 1
        inizioFrase = Date()
        let mio = turno
        compito = Wiretap.riconosci(riconoscitore, r) { [weak self] testo, fine in
            let io = self
            Task { @MainActor in io?.risultato(testo, fine: fine, turno: mio) }
        }
    }

    private func risultato(_ testo: String?, fine: Bool, turno mio: Int) {
        guard attivo, mio == turno else { return }
        if let testo {
            // 13.9 (3): dopo una pausa il riconoscimento sul telefono a volte ricomincia la frase da capo senza chiuderla: il testo
            // nuovo prendeva il posto di quello di prima, che si perdeva. Ora quello di prima resta nel testo.
            if Wiretap.ricominciata(da: parziale, a: testo) {
                confermato.append(parziale.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            if !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || parziale.isEmpty { parziale = testo }
        }
        guard fine else { return }
        let chiuso = parziale.trimmingCharacters(in: .whitespacesAndNewlines)
        parziale = ""
        presa.metti(nil)
        compito = nil
        // 14.0 (31) (il signore, 9 dic 04:30: «quando sta registrando e qualcuno dice Jarvis, registra Jarvis; e Jarvis non deve
        // prendere il comando che parte da Wiretap»): mentre registra niente è un comando, tutto va nel testo. Si comanda coi tasti
        // (Stop, Verbale, Chiudi). Prima «Jarvis, fai il verbale», «Jarvis, apri…» detti nella stanza diventavano comandi.
        if !chiuso.isEmpty { confermato.append(chiuso) }
        // una frase chiusa appena aperta (un errore del riconoscimento, niente parlato): la prossima tra mezzo secondo, non a raffica
        if Date().timeIntervalSince(inizioFrase) < 0.5 {
            let atteso = turno
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, self.attivo, !self.inPausa, self.turno == atteso, self.compito == nil else { return }
                self.nuovaFrase()
            }
            return
        }
        nuovaFrase()
    }

    /// 13.9 (3): il testo nuovo non continua quello di prima (inizia in un altro modo ed è molto più corto): il riconoscimento ha
    /// ricominciato la frase da capo.
    nonisolated static func ricominciata(da vecchio: String, a nuovo: String) -> Bool {
        let v = vecchio.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let n = nuovo.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard v.count >= 12, !n.isEmpty, n.count < v.count / 2 else { return false }
        let testa = { (t: String) -> String in String(t.prefix(8)) }
        return !n.hasPrefix(testa(v)) && !v.hasPrefix(testa(n))
    }

    /// «Jarvis, fai il verbale», «Jarvis, il verbale»: il verbale, non la chiusura.
    nonisolated static func chiedeVerbale(_ frase: String) -> Bool {
        frase.lowercased().contains("verbale")
    }

    func ferma() {
        guard attivo else { partenza += 1; fermataAlla = partenza; return }  // 15.0 (4): annulla anche una partenza in corso
        smettiDiSorvegliare()
        if let p = pausaDa { pause += Date().timeIntervalSince(p) }
        pausaDa = nil
        inPausa = false
        attivo = false
        fine = Date()
        turno += 1
        presa.metti(nil)?.endAudio()
        compito?.finish()
        compito = nil
        if motore.isRunning { motore.stop() }
        motore.inputNode.removeTap(onBus: 0)
        let chiuso = parziale.trimmingCharacters(in: .whitespacesAndNewlines)
        if !chiuso.isEmpty { confermato.append(chiuso) }
        parziale = ""
        livello = 0
        guard !unAltroAscolta else { return }                 // 1 gen: il Wiretap registra ancora, dietro
        UIApplication.shared.isIdleTimerDisabled = false
        WiretapAperto.microfono(false)                        // 14.0 (31): fermato, il microfono torna a JARVIS
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func cancella() {
        ferma()
        confermato = []
        inizio = nil
    }

    // MARK: Fuori dal thread principale

    /// Il microfono versa l'audio nella richiesta del momento (che cambia a ogni frase) e misura il volume.
    nonisolated private static func collega(_ input: AVAudioInputNode, presa: PresaRichiesta,
                                            livello: @escaping @Sendable (Float) -> Void) throws {
        let formato = input.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else {
            throw NSError(domain: "Wiretap", code: 1, userInfo: [NSLocalizedDescriptionKey: "nessun ingresso audio"])
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: formato) { buffer, _ in
            presa.attuale()?.append(buffer)
            guard let canale = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            var somma: Float = 0
            for k in stride(from: 0, to: n, by: 8) { somma += canale[k] * canale[k] }
            let rms = sqrt(somma / Float(max(1, n / 8)))
            livello(min(1, rms * 12))
        }
    }

    nonisolated private static func riconosci(_ ric: SFSpeechRecognizer, _ r: SFSpeechAudioBufferRecognitionRequest,
                                              esito: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        ric.recognitionTask(with: r) { ris, err in
            esito(ris?.bestTranscription.formattedString, (ris?.isFinal ?? false) || err != nil)
        }
    }
}

/// La richiesta di riconoscimento in uso, condivisa tra il microfono (thread audio) e l'app.
nonisolated final class PresaRichiesta: @unchecked Sendable {
    private let lucchetto = NSLock()
    private var richiesta: SFSpeechAudioBufferRecognitionRequest?

    /// Mette la nuova richiesta e restituisce quella vecchia.
    @discardableResult
    func metti(_ r: SFSpeechAudioBufferRecognitionRequest?) -> SFSpeechAudioBufferRecognitionRequest? {
        lucchetto.lock(); defer { lucchetto.unlock() }
        let vecchia = richiesta
        richiesta = r
        return vecchia
    }

    func attuale() -> SFSpeechAudioBufferRecognitionRequest? {
        lucchetto.lock(); defer { lucchetto.unlock() }
        return richiesta
    }
}

// MARK: - La schermata

struct VistaWiretap: View {
    /// Il tasto «Il verbale, JARVIS»: la trascrizione a JARVIS per il verbale (chiude la pagina). Solo se lo si preme.
    let verbale: (String, Int) -> Void
    let chiudi: () -> Void
    /// Comandi a voce durante l'intercettazione: «Jarvis, torna» fa come «Chiudi» (con del testo chiede se salvarlo).
    var comando: (ComandoVocale) -> Void = { _ in }
    /// MARK XI: i comandi che valgono per JARVIS e la sezione davanti (li esegue la schermata principale): le sezioni aperte a
    /// voce, «Jarvis, apri…» (4 nov, il signore: davanti, il Wiretap va dietro) e, col Wiretap dietro, «Jarvis, chiudi».
    /// La registrazione continua.
    var aJarvis: (ComandoVocale) -> Void = { _ in }
    /// «Registra la riunione»: parte già registrando, come toccare REC (dopo il suono d'apertura).
    var avviaSubito = false
    /// 15.0 (4): la richiesta «registra la riunione» è stata usata (la schermata principale la spegne: non riparte più da sola).
    var consumaAvvio: () -> Void = {}
    @State private var partitoDaSolo = false
    @State private var chiusa = false              // chiusa prima che partisse: non registra più
    /// 9 nov notte (il signore: «quando chiudo chiede di salvare… niente testo automatico, se ho chiuso ci sarà stato un motivo»):
    /// «Chiudi» con del testo non manda più il verbale a JARVIS: chiede se salvare la registrazione nell'Archivio (cartella Wiretap),
    /// con la domanda «Salvare?» di Studio e LiDAR. Il verbale parte solo col suo tasto (o «Jarvis, fai il verbale»).
    @State private var chiediSalva = false
    @State private var nomeSalva = ""
    @State private var salvando = false
    /// 14.0 (37): fermata dalla 3V con del testo: la scheda chiede se salvarla nell'Archivio.
    @State private var chiedeArchivio = false
    /// 15.0 (3): il foglio «SALVARE LA REGISTRAZIONE?» è salito con lo STOP (salvata o scartata, il Wiretap resta aperto), non con «Chiudi».
    @State private var foglioDaStop = false

    @StateObject private var w = Wiretap()
    @State private var copiato = false
    @Environment(\.scenePhase) private var scena
    @Environment(\.sezioneDietro) private var dietro      // MARK XI: dietro registra ancora, e i comandi valgono per la sezione davanti

    var body: some View { let _ = RegistaTocco.conta("VistaWiretap");
        ZStack {
            SfondoSezione()   // 7 nov: lo sfondo di tutte le sezioni
            VStack(spacing: 14) {
                // durata e onda
                HStack(spacing: 10) {
                    if let i = w.inizio {
                        TimelineView(.periodic(from: i, by: 1)) { t in
                            let s = w.secondi(w.attivo ? t.date : Date())
                            Text(String(format: "%02d:%02d", s / 60, s % 60))
                                .font(.system(size: 28, weight: .light, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                    }
                    OndaWiretap(livello: w.livello, attivo: w.attivo)
                        .frame(height: 36)
                }
                .padding(.top, 4)

                // la trascrizione che scorre
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(w.testo.isEmpty ? (w.attivo ? "In ascolto…" : "Tocchi REC: trascrivo tutto quello che si dice nella stanza. L'audio non viene salvato, solo il testo.") : w.testo)
                            .font(.system(size: 15))
                            .foregroundStyle(w.testo.isEmpty ? Color.tenue : Color(red: 0.85, green: 0.93, blue: 0.97))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .id("fine")
                    }
                    .background(Color.ciano.opacity(0.05))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.3), lineWidth: 0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onChange(of: w.testo) { withAnimation { proxy.scrollTo("fine", anchor: .bottom) } }
                }

                if let p = w.problema { AvvisoJarvis(testo: p, errore: true) }   // 15.0 (20)

                if w.attivo || w.confermato.isEmpty {
                    Button {
                        Suoni.tocco()
                        Aptica.tocca(.rigid)
                        if w.attivo { w.ferma(); dopoLoStop() } else { Task { await w.avvia(da: "tasto") } }
                    } label: {
                        ZStack {
                            Circle().stroke(Color.red.opacity(0.9), lineWidth: 3).frame(width: 78, height: 78)
                            if w.attivo {
                                RoundedRectangle(cornerRadius: 6).fill(Color.red).frame(width: 30, height: 30)
                            } else {
                                Text("REC").font(.system(size: 16, weight: .bold, design: .monospaced)).foregroundStyle(.white)
                            }
                        }
                        .shadow(color: .red.opacity(w.attivo ? 0.7 : 0.3), radius: 12)
                    }
                    .buttonStyle(StileStark())
                    .accessibilityLabel(w.attivo ? "Ferma" : "Registra")
                    Text("Avvisi i presenti che sta registrando.")
                        .font(.footnote).foregroundStyle(Color.tenue)
                    // 11 nov (approvato il 10 nov): l'ARCHIVIO delle registrazioni salvate, quando il Wiretap è fermo e vuoto
                    if !w.attivo && w.testo.isEmpty { ArchivioWiretap() }
                } else {
                    Button {
                        Suoni.tocco()
                        verbale(w.testo, w.minuti)
                    } label: {
                        Label("Il verbale, JARVIS", systemImage: "doc.text.magnifyingglass")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundStyle(Color.fondo).background(Color.ciano2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(StileStark())
                    HStack(spacing: 12) {
                        Button {
                            UIPasteboard.general.string = w.testo
                            copiato = true
                        } label: {
                            Label(copiato ? "Copiato" : "Copia il testo", systemImage: copiato ? "checkmark" : "doc.on.doc")
                                .frame(maxWidth: .infinity).frame(height: 42)
                        }
                        Button { Task { await w.avvia(da: "nuova") } } label: {
                            Label("Nuova", systemImage: "record.circle").frame(maxWidth: .infinity).frame(height: 42)
                        }
                    }
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color.ciano)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.5), lineWidth: 0.8))
                }
            }
            .padding(16)
            // 7 nov sera: la testata nella riga di «Chiudi», come in tutte le sezioni
            .modifier(ConBarraChiudi(tinta: Color.ciano,
                                     testata: DatiTestata(titolo: "Wiretap",
                                                          sottotitolo: w.attivo ? "intercettazione in corso" : (w.confermato.isEmpty ? "pronto" : "registrazione chiusa"),
                                                          icona: "waveform.and.mic", tinta: w.attivo ? Color.red : Color.ciano)) {
                chiediChiusura()
            })
            if chiediSalva { foglioSalva }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            let registratore = w
            IsolaJarvis.rec = { [weak registratore] a in
                guard let w = registratore else { return }
                switch a {
                case "pausa": w.pausa()
                case "riprendi": w.riprendi()
                case "stoprec": w.ferma(); IsolaJarvis.fineRec(); return
                default: return
                }
                isolaRec(w)
            }
            // MARK XI (4 nov): chiuso da fuori (pagine olografiche, «chiudi tutto», «chiudi il Wiretap»): lì non si può chiedere,
            // quindi il testo si salva da solo nell'Archivio (niente si perde, niente verbale)
            let chiudi = self.chiudi
            WiretapAperto.registra(ObjectIdentifier(registratore)) { [weak registratore] in
                guard let w = registratore else { return }
                VistaWiretap.salvaEChiudi(w, chiudi: chiudi)
            }
            // 13.9 (3): «Jarvis, fai il verbale» (anche da dietro): la trascrizione a JARVIS, come il tasto
            let verbale = self.verbale
            w.verbaleAVoce = { [weak registratore] in
                guard let w = registratore else { return }
                w.ferma()
                guard !w.testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    w.problema = "Non c'è ancora niente da mettere nel verbale."
                    return
                }
                Aptica.tocca(.medium)
                verbale(w.testo, w.minuti)
            }
            w.comando = { c in
                // le sezioni aperte a voce («quella di prima», «mettila da parte», «chiudi il meteo», «fai il verbale»), «Jarvis,
                // apri…» (4 nov, il signore: il Wiretap va dietro e continua a registrare, come mandato dietro col dito) e, col
                // Wiretap dietro, «Jarvis, chiudi» per la sezione davanti: li esegue la schermata principale, la registrazione continua
                if c.navigaSezioni || VistaWiretap.apre(c) || (w.dietro && c == .torna) { aJarvis(c); return }
                if c == .torna { chiediChiusura(); return }                      // «Jarvis, chiudi»: come il tasto «Chiudi»
                w.ferma()
                comando(c)
            }
            // 15.0 (4) (il signore, 11 dic 10:23: dopo SCARTA il REC era ripartito da solo): «registra la riunione» fa partire il
            // Wiretap da solo una volta sola, all'apertura. Usata, la richiesta si consuma: se la schermata ricompare (dietro, nella
            // tab alta, di nuovo davanti) non riparte più, nemmeno vuota dopo SCARTA o SALVA
            if avviaSubito && !partitoDaSolo {
                partitoDaSolo = true
                consumaAvvio()
                Task {
                    try? await Task.sleep(for: .seconds(Apertura.orecchio))
                    if !chiusa && !w.attivo && w.confermato.isEmpty { await w.avvia(da: "voce") }
                }
            }
        }
        .onDisappear { chiusa = true; w.ferma(); w.comando = nil; IsolaJarvis.fineRec(); IsolaJarvis.rec = nil; WiretapAperto.lascia(ObjectIdentifier(w)) }
        // 14.0 (33): la scheda nella 3V (come la pagina di prova): REC/STOP come il tasto di qui, le ultime frasi trascritte
        // 14.0 (37) (il signore, 10 dic: «registra ma non salva niente… JARVIS ti dice: vuoi salvare nell'archivio?»): fermata con del
        // testo, JARVIS chiede e la scheda mostra SALVA · RIASSUMI · SCARTA
        .schedaTab("Wiretap", perLaTab) { id in
            switch id {
            case "rec":
                if w.attivo {
                    w.ferma()
                    dopoLoStop()
                } else {
                    chiedeArchivio = false
                    // 14.0 (41) (il signore, 08:44: «4 minuti che registravo» e STOP non fermava): l'avvio non tiene occupata la
                    // scheda (prima il tocco restava «in corso» e STOP veniva ignorato)
                    Task { await w.avvia(da: "scheda") }
                }
                return nil
            case "salva":
                // 15.0 (3): «sì» col foglio su (Wiretap davanti) salva col nome del foglio, e il foglio scende
                let testo = VistaWiretap.documento(w), nome = chiediSalva && !nomeSalva.isEmpty ? nomeSalva : VistaWiretap.nomePredefinito(w)
                if let errore = await VistaWiretap.salvaInArchivio(testo, nome: nome) { return "Non salvata: \(errore)" }
                chiedeArchivio = false
                if chiediSalva, foglioDaStop { withAnimation(.salitaFoglio) { chiediSalva = false }; foglioDaStop = false }
                w.cancella()
                return "Salvata nell'Archivio › Wiretap"
            case "riassumi":
                let testo = w.testo.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !testo.isEmpty else { return nil }
                MiniSezioni.chiedi?("Riassumimi in poche righe questa registrazione del Wiretap (chi ha detto cosa, cosa c'è da fare):\n\n\(testo.prefix(6000))")
                return "JARVIS la riassume a voce"
            case "scarta":
                chiedeArchivio = false
                if chiediSalva, foglioDaStop { withAnimation(.salitaFoglio) { chiediSalva = false }; foglioDaStop = false }
                w.cancella()
                return "Scartata"
            default:
                return nil
            }
        }
        .seCambia(dietro, initial: true) { _, d in w.dietro = d }
        // 26 ott sera: REC nella Dynamic Island. Fuori dall'app la registrazione continua e l'isola mostra il tempo, Pausa e Stop;
        // tornando in JARVIS l'isola si spegne (qui si vede tutto)
        .seCambia(scena) { _, f in
            if f == .background, w.attivo { isolaRec() } else if f == .active { IsolaJarvis.fineRec() }
        }
        .aperturaHUD("Wiretap", icona: "waveform.and.mic")
    }
}

extension VistaWiretap {
    /// «Chiudi» (il tasto o «Jarvis, chiudi»): senza testo chiude; con del testo chiede se salvarlo (sale «SALVARE LA REGISTRAZIONE?»).
    private var perLaTab: MiniSezioni.Dati {
        let s = w.secondi()
        let tempo = String(format: "%d:%02d", s / 60, s % 60)
        let righe: [String] = Array((w.confermato + (w.parziale.isEmpty ? [] : [w.parziale])).suffix(4))
        return MiniSezioni.Dati(grande: w.attivo ? (w.inPausa ? "IN PAUSA \(tempo)" : "REC \(tempo)") : (w.confermato.isEmpty ? "Pronto" : "Fermo \(tempo)"),
                                piccole: ["Trascrive la stanza · l'audio non si salva"],
                                voci: righe.enumerated().map { MiniSezioni.Voce(id: "riga\($0.offset)", testo: $0.element) },
                                tasti: chiedeArchivio && !w.attivo && !w.testo.isEmpty
                                    ? [MiniSezioni.Tasto(id: "salva", testo: "SALVA", frasi: ["salvala", "salva nell archivio", "si salvala",
                                                                                         // 15.0 (1) (il signore, 11:30: sì): la risposta alla domanda
                                                                                         "si", "si si", "certo", "salva"]),
                                       MiniSezioni.Tasto(id: "riassumi", testo: "RIASSUMI", frasi: ["riassumi", "fammi il riassunto"]),
                                       MiniSezioni.Tasto(id: "scarta", testo: "SCARTA", frasi: ["scartala", "buttala"])]
                                    : [MiniSezioni.Tasto(id: "rec", testo: w.attivo ? "STOP" : "REC", acceso: w.attivo, rosso: true,
                                                         frasi: w.attivo ? [] : ["registra", "rec", "avvia la registrazione", "inizia a registrare", "registra la stanza"])],
                                nota: chiedeArchivio && !w.attivo && !w.testo.isEmpty ? "JARVIS: «La salvo nell'Archivio?»" : nil)
    }

    /// 15.0 (3) (il signore, 11 dic 02:26: «premi REC, lasci registrare, dici la voce, poi stoppi, non succede niente, non va a Jarvis,
    /// non salva»; scelta «chiede di salvare»): fermata col suo tasto, qui o nella tab alta, JARVIS risponde sempre. Con del testo
    /// chiede «La salvo nell'Archivio, Sir?» e «sì» la salva; senza parole trascritte lo dice. Davanti sale anche il foglio con la
    /// domanda (SALVA · NON SALVARE · ANNULLA), scritta a schermo; dalla tab alta la scheda mostra SALVA · RIASSUMI · SCARTA.
    /// Esempio: REC, «domani consegna a Rozzano», STOP: «La salvo nell'Archivio, Sir?», «sì»: Archivio › Wiretap. Il Wiretap resta
    /// aperto, pronto per un'altra.
    fileprivate func dopoLoStop() {
        guard !w.testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            chiedeArchivio = false
            MiniSezioni.annuncia?("Non ho sentito parole, Sir.", false)
            return
        }
        chiedeArchivio = true
        MiniSezioni.annuncia?("La salvo nell'Archivio, Sir?", true)
        guard !dietro, !chiediSalva else { return }
        nomeSalva = VistaWiretap.nomePredefinito(w)
        foglioDaStop = true
        Suoni.schedaApre()
        withAnimation(.salitaFoglio) { chiediSalva = true }
    }

    fileprivate func chiediChiusura() {
        guard !salvando else { return }
        foglioDaStop = false
        w.ferma()
        guard !w.testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { w.cancella(); chiudi(); return }
        nomeSalva = VistaWiretap.nomePredefinito(w)
        Suoni.schedaApre()
        withAnimation(.salitaFoglio) { chiediSalva = true }
    }

    /// La domanda prima di chiudere, come LiDAR e lo Studio: SALVA · NON SALVARE · ANNULLA.
    private var foglioSalva: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.001).ignoresSafeArea()               // sotto il foglio non si tocca niente
            FoglioSalva(titolo: "SALVARE LA REGISTRAZIONE?",
                        sotto: salvando ? "Salvo nell'Archivio…"
                            : (foglioDaStop ? "Fermata · \(w.minuti) min, non salvata" : "Chiudo il Wiretap · \(w.minuti) min, non salvata"),
                        nome: $nomeSalva,
                        nota: "SALVA la mette nell'Archivio, cartella Wiretap. NON SALVARE butta il testo.",
                        salva: { salva() },
                        nonSalvare: {
                            guard !salvando else { return }
                            withAnimation(.salitaFoglio) { chiediSalva = false }
                            chiedeArchivio = false
                            w.cancella()
                            if foglioDaStop { foglioDaStop = false } else { chiudi() }   // 15.0 (3): dallo STOP resta aperto
                        },
                        annulla: {
                            guard !salvando else { return }
                            withAnimation(.salitaFoglio) { chiediSalva = false }
                            chiedeArchivio = false
                            foglioDaStop = false
                        })
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .transition(.move(edge: .bottom))
        .zIndex(10)
    }

    /// SALVA: il testo va nell'Archivio; salvato, il Wiretap si chiude. Se non riesce resta aperto e lo dice.
    private func salva() {
        guard !salvando else { return }
        salvando = true
        let testo = VistaWiretap.documento(w), nome = nomeSalva
        Task {
            let errore = await VistaWiretap.salvaInArchivio(testo, nome: nome)
            salvando = false
            withAnimation(.salitaFoglio) { chiediSalva = false }
            if let errore {
                w.problema = "Non salvata: \(errore)"
            } else {
                Suoni.riuscito()
                chiedeArchivio = false
                w.cancella()
                if foglioDaStop { foglioDaStop = false } else { chiudi() }   // 15.0 (3): dallo STOP resta aperto, pronto per un'altra
            }
        }
    }

    /// Chiuso da fuori: il testo si salva da solo nell'Archivio, poi chiude.
    static func salvaEChiudi(_ w: Wiretap, chiudi: () -> Void) {
        w.ferma()
        if !w.testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let testo = documento(w), nome = nomePredefinito(w)
            Task { _ = await salvaInArchivio(testo, nome: nome) }
        }
        chiudi()
    }

    /// «Wiretap 9 nov 02.07» (senza i due punti, che nei nomi dei file non vanno).
    static func nomePredefinito(_ w: Wiretap) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMM HH.mm"
        return "Wiretap \(f.string(from: w.inizio ?? Date()))"
    }

    /// Il file: quando, quanto è durata, poi la trascrizione.
    static func documento(_ w: Wiretap) -> String {
        let quando = (w.inizio ?? Date()).formatted(.dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
        return "WIRETAP · \(quando) · \(w.minuti) min\n\n\(w.testo)\n"
    }

    /// Il testo nell'Archivio (cartella Wiretap). Nil: salvato; altrimenti il perché no.
    static func salvaInArchivio(_ testo: String, nome: String) async -> String? {
        let pulito = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        let corpo: [String: Any] = ["archivio_carica": ["nome": pulito.isEmpty ? "Wiretap" : pulito, "cartella": "Wiretap",
                                                        "tipo": "text/plain", "testo": testo]]
        guard let o = await VistaVitals.chiama(corpo, attesa: 30) else { return "il cervello non risponde." }
        if let e = o["errore"] as? String { return e }
        return nil
    }

    /// «Jarvis, apri…» (anche Studio e Social), 4 nov, il signore: il Wiretap va dietro (o ci resta) e continua a registrare.
    /// «Traduci in…» no: il microfono serve all'Interprete e la registrazione si ferma (il testo resta).
    static func apre(_ c: ComandoVocale) -> Bool {
        switch c {
        case .apri, .pagina: return true
        default: return false
        }
    }


    /// L'isola REC: da quando conta (spostato delle pause) o, in pausa, i secondi registrati.
    fileprivate func isolaRec(_ r: Wiretap? = nil) {
        let w = r ?? self.w
        guard w.attivo else { IsolaJarvis.fineRec(); return }
        let s = w.secondi()
        IsolaJarvis.aggiornaRec(inizio: Date().addingTimeInterval(-Double(s)), pausaSecondi: w.inPausa ? s : nil)
    }
}

/// L'onda del Wiretap: barre che seguono il volume della stanza.
struct OndaWiretap: View {
    let livello: Float
    let attivo: Bool
    @Environment(\.sezioneDietro) private var dietro          // 4 nov: dietro (MARK XI) registra ancora, ma l'onda non si disegna
    var body: some View { let _ = RegistaTocco.conta("OndaWiretap");
        TimelineView(.animation(minimumInterval: nil, paused: !attivo || dietro)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in RegistaTocco.tela("Wiretap:795");
                let barre = 28
                let passo = size.width / CGFloat(barre)
                for k in 0..<barre {
                    let onda = (sin(t * 6 + Double(k) * 0.55) + 1) / 2
                    let h = max(2, size.height * CGFloat(Double(attivo ? livello : 0) * (0.35 + 0.65 * onda)))
                    let r = CGRect(x: CGFloat(k) * passo + passo * 0.2, y: (size.height - h) / 2, width: passo * 0.6, height: h)
                    gc.fill(Path(roundedRect: r, cornerRadius: 1.5), with: .color(attivo ? .red.opacity(0.85) : Color.ciano.opacity(0.3)))
                }
            }
        }
    }
}
#endif
