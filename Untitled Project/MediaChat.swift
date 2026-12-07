#if os(iOS)
import Foundation
import AVFoundation
import AudioToolbox      // 14.0 (23): ExtAudioFile (i vocali)
import CoreAudioTypes    // AudioStreamBasicDescription
import Speech
import Vision
import ImageIO
import CoreGraphics

// MARK: - 14.0 (18) · I MEDIA DELLA CHAT (il signore, 6 dic 08:08: «integra i file multimedia in WhatsApp»)
// Da WhatsApp › Esporta chat › «Allega media» lo zip porta, oltre a _chat.txt, i vocali (.opus), le foto (.jpg) e i video (.mp4).
// Tutto sul telefono, senza rete e senza costi in più:
// - i vocali (gli ultimi 20 della parte tenuta) diventano testo con il riconoscimento di Apple: «<vocale 0:42: «…»>»;
// - le foto: le ultime 6 vanno al cervello con la domanda («<foto 1>»…«<foto 6>» nel testo, le immagini allegate, ≈0,0012 $ l'una);
//   delle altre (fino a 24) una riga con le cose che Vision riconosce: «<foto: spiaggia, persona>»;
// - i video (gli ultimi 3): durata, cosa si vede nel primo fotogramma e cosa si sente: «<video 0:12 · si vede: auto · si sente: «…»>».
// Il tetto di tempo (90 s) vale per tutto: quello che non si fa in tempo resta un segno semplice («<vocale 0:42>»).
// I vocali di WhatsApp sono Opus dentro Ogg, che iOS non apre: si travasano (gli stessi pacchetti, nessuna ricompressione) in un CAF,
// che AudioToolbox legge (Opus in CAF, come i messaggi audio di iMessage); da lì un CAF semplice (PCM, 16 kHz) per il riconoscimento.
nonisolated enum MediaChat {
    static let massimoFoto = 6          // al cervello (come le foto insieme)
    static let massimoEtichette = 24    // le altre foto più recenti: una riga con le cose che si vedono
    static let massimoVocali = 20
    static let massimoVideo = 3
    static let tempoMassimo: TimeInterval = 90
    /// Con i vocali la chat tenuta parte più corta, così c'è posto per quello che dicono (resta comunque sotto il massimo).
    static let riservaVocali = 14_000

    /// Un media della chat tenuta, preso dallo zip mentre il file era accessibile.
    nonisolated struct Estratto: Sendable {
        let tipo: String                // "foto", "vocale", "video"
        let nome: String                // il nome del file nello zip (nel testo: «<foto|nome>»)
        var dati: Data? = nil           // foto e vocali
        var url: URL? = nil             // i video, in un file temporaneo
        var manda = false               // foto: va al cervello
    }

    private static func segni() -> NSRegularExpression? { try? NSRegularExpression(pattern: #"<(foto|video|vocale)\|([^>]*)>"#) }

    /// Senza media letti: i segni tornano «<foto>», «<vocale>», «<video>».
    static func senzaSegni(_ testo: String) -> String {
        guard let re = segni() else { return testo }
        return re.stringByReplacingMatches(in: testo, range: NSRange(location: 0, length: (testo as NSString).length), withTemplate: "<$1>")
    }

    /// I media da leggere nella parte tenuta della chat: i più recenti di ogni tipo (le foto da mandare sono le ultime).
    static func estrai(_ testo: String, dati: Data, voci: [ZipLeggero.Voce]) -> [Estratto] {
        guard let re = segni() else { return [] }
        let ns = testo as NSString
        var perTipo: [String: [String]] = [:]
        for m in re.matches(in: testo, range: NSRange(location: 0, length: ns.length)) {
            perTipo[ns.substring(with: m.range(at: 1)), default: []].append(ns.substring(with: m.range(at: 2)))
        }
        var perNome: [String: ZipLeggero.Voce] = [:]
        for v in voci { perNome[v.base] = v }
        func voce(_ nome: String) -> ZipLeggero.Voce? { perNome[(nome as NSString).lastPathComponent.lowercased()] }
        var out: [Estratto] = []
        let foto = Array((perTipo["foto"] ?? []).suffix(massimoFoto + massimoEtichette))
        for (k, nome) in foto.enumerated() {
            guard let v = voce(nome), let d = ZipLeggero.estrai(dati, v, massimo: 40_000_000) else { continue }
            out.append(Estratto(tipo: "foto", nome: nome, dati: d, manda: k >= foto.count - massimoFoto))
        }
        for nome in (perTipo["vocale"] ?? []).suffix(massimoVocali) {
            guard let v = voce(nome), let d = ZipLeggero.estrai(dati, v, massimo: 25_000_000) else { continue }
            out.append(Estratto(tipo: "vocale", nome: nome, dati: d))
        }
        for nome in (perTipo["video"] ?? []).suffix(massimoVideo) {
            guard let v = voce(nome), let d = ZipLeggero.estrai(dati, v, massimo: 80_000_000) else { continue }
            let estensione = (nome as NSString).pathExtension.isEmpty ? "mp4" : (nome as NSString).pathExtension
            let u = FileManager.default.temporaryDirectory.appendingPathComponent("chat-video-\(UUID().uuidString).\(estensione)")
            guard (try? d.write(to: u)) != nil else { continue }
            out.append(Estratto(tipo: "video", nome: nome, url: u))
        }
        return out
    }

    /// Legge i media (vocali, video, foto) e mette nel testo quello che contengono. Torna il file aggiornato, il testo e le foto da
    /// mandare al cervello (lato lungo 768, JPEG).
    @concurrent static func completa(_ aperta: LettoreFile.ChatAperta, avanzamento: @escaping @Sendable (String) -> Void) async -> (FileAllegato, String, [Data]) {
        let inizio = Date()
        func inTempo() -> Bool { Date().timeIntervalSince(inizio) < tempoMassimo && !Task.isCancelled }
        var sostituti: [String: String] = [:]      // nome del file → il segno con quello che c'è dentro
        var trascritti = 0, videoLetti = 0
        // i vocali
        let vocali = aperta.media.filter { $0.tipo == "vocale" }
        for (k, e) in vocali.enumerated() {
            guard let d = e.dati else { continue }
            if !inTempo() {
                if let s = OggOpus.secondi(d) { sostituti[e.nome] = "<vocale \(durata(s))>" }
                continue
            }
            avanzamento("Trascrivo i vocali… \(k + 1) di \(vocali.count)")
            let (testo, secondi) = await OggOpus.trascrivi(d)
            let quanto = secondi.map { " " + durata($0) } ?? ""
            if let testo, !testo.isEmpty { sostituti[e.nome] = "<vocale\(quanto): «\(pulito(testo))»>"; trascritti += 1 }
            else { sostituti[e.nome] = "<vocale\(quanto)>" }
        }
        // i video: la durata, cosa si vede all'inizio, cosa si sente
        let video = aperta.media.filter { $0.tipo == "video" }
        for (k, e) in video.enumerated() {
            guard let u = e.url else { continue }
            defer { try? FileManager.default.removeItem(at: u) }
            guard inTempo() else { continue }
            avanzamento(video.count == 1 ? "Guardo il video…" : "Guardo i video… \(k + 1) di \(video.count)")
            guard let copertina = await VideoBreve.copertina(u) else { continue }
            let vede = immagine(copertina.0).flatMap { etichetta($0) }
            let sente = await VideoBreve.trascrivi(url: u)
            var segno = "<video \(durata(copertina.1))"
            if let vede { segno += " · si vede: \(vede)" }
            if let sente, !sente.isEmpty { segno += " · si sente: «\(pulito(sente))»" }
            sostituti[e.nome] = segno + ">"
            videoLetti += 1
        }
        // le foto: le ultime vanno al cervello, delle altre una riga
        var daMandare: [Data] = []
        let foto = aperta.media.filter { $0.tipo == "foto" }
        if !foto.isEmpty { avanzamento("Guardo le foto…") }
        for e in foto {
            guard let d = e.dati else { continue }
            if e.manda, let piccola = riduci(d, lato: 768) {
                daMandare.append(piccola)
                sostituti[e.nome] = "<foto \(daMandare.count)>"
            } else if inTempo(), let cg = miniatura(d, lato: 360), let cose = etichetta(cg) {
                sostituti[e.nome] = "<foto: \(cose)>"
            }
        }
        // il testo: ogni segno con quello che c'è dentro (o il segno semplice), poi di nuovo sotto il massimo
        var testo = aperta.testo
        if let re = segni() {
            let ns = testo as NSString
            var pezzi: [String] = []
            var da = 0
            for m in re.matches(in: testo, range: NSRange(location: 0, length: ns.length)) {
                pezzi.append(ns.substring(with: NSRange(location: da, length: m.range.location - da)))
                let tipo = ns.substring(with: m.range(at: 1)), nome = ns.substring(with: m.range(at: 2))
                pezzi.append(sostituti[nome] ?? "<\(tipo)>")
                da = m.range.location + m.range.length
            }
            pezzi.append(ns.substring(from: da))
            testo = pezzi.joined()
        }
        var file = aperta.file
        if let messaggio = LettoreFile.inizioMessaggio(), testo.count > LettoreFile.massimo {
            testo = LettoreFile.tagliaInizio(testo, limite: LettoreFile.massimo, messaggio: messaggio)
        }
        file.caratteri = testo.count
        file.vocali = trascritti
        file.foto = daMandare.count
        file.video = videoLetti
        return (file, testo, daMandare)
    }

    /// «0:42», «1:05».
    static func durata(_ s: Double) -> String {
        let t = max(0, Int(s.rounded()))
        return "\(t / 60):" + String(format: "%02d", t % 60)
    }

    /// Quello che dice un vocale, dentro un segno: senza a capo e senza le parentesi dei segni.
    private static func pulito(_ t: String) -> String {
        String(t.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "<", with: "‹").replacingOccurrences(of: ">", with: "›")
            .replacingOccurrences(of: "«", with: "\"").replacingOccurrences(of: "»", with: "\"").prefix(1200))
    }

    // MARK: le immagini (ImageIO e Vision: niente UIKit, fuori dal thread principale)

    private static func immagine(_ d: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    /// La foto girata giusta e col lato lungo al massimo `lato` pixel.
    private static func miniatura(_ d: Data, lato: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
        let opzioni: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: lato,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opzioni as CFDictionary)
    }

    /// Lato lungo `lato` pixel, JPEG al 70%: come le foto che il cervello vede di solito.
    static func riduci(_ d: Data, lato: Int) -> Data? {
        guard let cg = miniatura(d, lato: lato) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out as CFMutableData, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    /// Le cose che Vision riconosce (fino a tre, in italiano col dizionario delle categorie di Apple): «spiaggia, mare, persona».
    static func etichetta(_ cg: CGImage) -> String? {
        let richiesta = VNClassifyImageRequest()
        do { try VNImageRequestHandler(cgImage: cg, options: [:]).perform([richiesta]) } catch { return nil }
        var nomi: [String] = []
        for r in (richiesta.results ?? []).filter({ $0.confidence >= 0.3 }).sorted(by: { $0.confidence > $1.confidence }) {
            guard let k = DizionarioFoto.posizione[r.identifier] else { continue }
            let n = DizionarioFoto.nome(k)
            if n != "?", !nomi.contains(n) { nomi.append(n) }
            if nomi.count == 3 { break }
        }
        return nomi.isEmpty ? nil : nomi.joined(separator: ", ")
    }
}

// MARK: - I vocali di WhatsApp: Opus dentro Ogg → CAF → testo

/// Un vocale di WhatsApp è Opus dentro Ogg (RFC 7845), che iOS non apre. Qui si leggono le pagine Ogg, si rimettono insieme i
/// pacchetti Opus e si travasano così come sono in un CAF (Core Audio Format, che per l'Opus vuole la tabella dei pacchetti):
/// AudioToolbox (ExtAudioFile) lo apre e lo decodifica. Nessuna ricompressione, nessuna libreria.
nonisolated enum OggOpus {
    nonisolated struct Letto: Sendable {
        var canali: Int
        var preSkip: Int
        var pacchetti: [Data]
        var ultimoGranulo: Int64
    }

    /// Le pagine Ogg (una sola sequenza: quella del vocale) → i pacchetti; il primo è «OpusHead», il secondo «OpusTags».
    static func leggi(_ d: Data) -> Letto? {
        var pacchetti: [Data] = []
        var corrente = Data()
        var granulo: Int64 = 0
        var p = d.startIndex
        let fine = d.endIndex
        while p + 27 <= fine {
            guard d[p] == 0x4F, d[p + 1] == 0x67, d[p + 2] == 0x67, d[p + 3] == 0x53 else { return nil }     // «OggS»
            var g: Int64 = 0
            for k in 0..<8 { g |= Int64(d[p + 6 + k]) << Int64(8 * k) }
            let segmenti = Int(d[p + 26])
            guard p + 27 + segmenti <= fine else { return nil }
            var q = p + 27 + segmenti
            for s in 0..<segmenti {
                let lunghezza = Int(d[p + 27 + s])
                guard q + lunghezza <= fine else { return nil }
                corrente.append(d[q..<(q + lunghezza)])
                q += lunghezza
                if lunghezza < 255 { pacchetti.append(corrente); corrente = Data() }
            }
            if g >= 0 { granulo = g }               // −1: nessun pacchetto finisce in questa pagina
            p = q
        }
        guard pacchetti.count > 2, pacchetti[0].count >= 19,
              String(decoding: pacchetti[0].prefix(8), as: UTF8.self) == "OpusHead" else { return nil }
        let h = pacchetti[0], h0 = h.startIndex
        let canali = Int(h[h0 + 9])
        let preSkip = Int(h[h0 + 10]) | Int(h[h0 + 11]) << 8
        guard canali == 1 || canali == 2 else { return nil }
        return Letto(canali: canali, preSkip: preSkip, pacchetti: Array(pacchetti.dropFirst(2)).filter { !$0.isEmpty }, ultimoGranulo: granulo)
    }

    /// Quanto dura (dalla posizione dell'ultima pagina, a 48 kHz).
    static func secondi(_ d: Data) -> Double? {
        guard let l = leggi(d) else { return nil }
        let s = Double(max(0, Int(l.ultimoGranulo) - l.preSkip)) / 48_000
        return s > 0 ? s : nil
    }

    /// Quanti campioni (a 48 kHz) ha un pacchetto Opus, dal suo primo byte (RFC 6716, 3.1).
    static func campioni(_ pacchetto: Data) -> Int {
        guard let toc = pacchetto.first else { return 0 }
        let configurazione = Int(toc >> 3)
        let quadro: Int
        if configurazione < 12 { quadro = [480, 960, 1920, 2880][configurazione & 3] }        // SILK: 10, 20, 40, 60 ms
        else if configurazione < 16 { quadro = [480, 960][configurazione & 1] }               // ibrido: 10, 20 ms
        else { quadro = [120, 240, 480, 960][configurazione & 3] }                            // CELT: 2,5, 5, 10, 20 ms
        let quanti: Int
        switch toc & 3 {
        case 0: quanti = 1
        case 1, 2: quanti = 2
        default: quanti = pacchetto.count > 1 ? Int(pacchetto[pacchetto.startIndex + 1] & 0x3F) : 0
        }
        return quadro * quanti
    }

    /// Il CAF con gli stessi pacchetti: «desc» (Opus, 48 kHz), «pakt» (quanti byte, e quanti campioni se cambiano), «data».
    static func caf(_ l: Letto) -> Data? {
        let pacchetti = l.pacchetti
        guard !pacchetti.isEmpty else { return nil }
        let campioniDi = pacchetti.map(campioni)
        guard !campioniDi.contains(0) else { return nil }
        let totale = campioniDi.reduce(0, +)
        let costante = Set(campioniDi).count == 1 ? campioniDi[0] : 0
        let fineValida = l.ultimoGranulo > 0 ? min(totale, Int(l.ultimoGranulo)) : totale
        let validi = max(0, fineValida - l.preSkip)
        let resto = max(0, totale - l.preSkip - validi)
        var out = Data()
        out.append(contentsOf: Array("caff".utf8)); be16(1, &out); be16(0, &out)
        out.append(contentsOf: Array("desc".utf8)); be64(32, &out)
        be64(Double(48_000).bitPattern, &out)
        be32(0x6F70_7573, &out)                  // 'opus'
        be32(0, &out); be32(0, &out)             // flags, byte per pacchetto (variabili)
        be32(UInt32(costante), &out)             // campioni per pacchetto (0 = nella tabella)
        be32(UInt32(l.canali), &out); be32(0, &out)
        var tabella = Data()
        for (k, pacchetto) in pacchetti.enumerated() {
            vlq(pacchetto.count, &tabella)
            if costante == 0 { vlq(campioniDi[k], &tabella) }
        }
        out.append(contentsOf: Array("pakt".utf8)); be64(UInt64(24 + tabella.count), &out)
        be64(UInt64(pacchetti.count), &out); be64(UInt64(validi), &out)
        be32(UInt32(truncatingIfNeeded: l.preSkip), &out); be32(UInt32(truncatingIfNeeded: resto), &out)
        out.append(tabella)
        let audio = pacchetti.reduce(0) { $0 + $1.count }
        out.append(contentsOf: Array("data".utf8)); be64(UInt64(4 + audio), &out); be32(0, &out)
        for pacchetto in pacchetti { out.append(pacchetto) }
        return out
    }

    /// Il testo del vocale (riconoscimento di Apple, sul telefono se lo sa fare) e quanto dura. (nil, nil) se non si apre.
    @concurrent static func trascrivi(_ ogg: Data) async -> (String?, Double?) {
        guard let l = leggi(ogg), let dati = caf(l) else { return (nil, nil) }
        let s = Double(max(0, Int(l.ultimoGranulo) - l.preSkip)) / 48_000
        let quanto: Double? = s > 0 ? s : nil
        let cartella = FileManager.default.temporaryDirectory
        let opus = cartella.appendingPathComponent("vocale-\(UUID().uuidString).caf")
        let pcm = cartella.appendingPathComponent("vocale-\(UUID().uuidString)-pcm.caf")
        defer {
            try? FileManager.default.removeItem(at: opus)
            try? FileManager.default.removeItem(at: pcm)
        }
        guard (try? dati.write(to: opus)) != nil, decodifica(opus, in: pcm) else { return (nil, quanto) }
        return (await VideoBreve.trascrivi(url: pcm), quanto)
    }

    /// Il vocale più lungo che si trascrive: oltre, il riconoscimento non finirebbe comunque nei suoi 25 secondi.
    static let massimoSecondi = 300

    /// Dal CAF Opus a un CAF PCM a 16 kHz mono (il formato del riconoscimento vocale). Falso se non si legge.
    /// 14.0 (23), 7 dic (crash delle 18:21 sulla chat con Matteo: `-[AVAudioFile framePosition]` → eccezione Objective-C, che Swift
    /// non può prendere, e l'app chiusa): qui solo ExtAudioFile di AudioToolbox, che a ogni passo risponde con un codice d'errore e
    /// non lancia mai eccezioni. Si legge finché il vocale finisce, senza chiedere a che punto si è.
    private static func decodifica(_ da: URL, in a: URL) -> Bool {
        var aperto: ExtAudioFileRef?
        guard ExtAudioFileOpenURL(da as CFURL, &aperto) == 0, let entrata = aperto else { return false }
        defer { ExtAudioFileDispose(entrata) }
        var pcm = AudioStreamBasicDescription(mSampleRate: 16_000, mFormatID: kAudioFormatLinearPCM,
                                              mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
                                              mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1,
                                              mBitsPerChannel: 16, mReserved: 0)
        let misura = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard ExtAudioFileSetProperty(entrata, kExtAudioFileProperty_ClientDataFormat, misura, &pcm) == 0 else { return false }
        var creato: ExtAudioFileRef?
        guard ExtAudioFileCreateWithURL(a as CFURL, kAudioFileCAFType, &pcm, nil, AudioFileFlags.eraseFile.rawValue, &creato) == 0,
              let uscita = creato else { return false }
        defer { ExtAudioFileDispose(uscita) }
        let quadri: UInt32 = 4_096
        var campioni = [Int16](repeating: 0, count: Int(quadri))
        var scritti = 0
        while scritti < massimoSecondi * 16_000 {
            var letti = quadri
            let stato: OSStatus = campioni.withUnsafeMutableBytes { byte in
                var lista = AudioBufferList(mNumberBuffers: 1,
                                            mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(byte.count), mData: byte.baseAddress))
                let s = ExtAudioFileRead(entrata, &letti, &lista)
                guard s == 0, letti > 0 else { return s }
                lista.mBuffers.mDataByteSize = letti * 2
                return ExtAudioFileWrite(uscita, letti, &lista)
            }
            if stato != 0 || letti == 0 { break }
            scritti += Int(letti)
        }
        return scritti > 0
    }

    // numeri big-endian e lunghezze variabili del CAF
    private static func be16(_ v: UInt16, _ d: inout Data) { d.append(contentsOf: [UInt8(v >> 8), UInt8(v & 0xFF)]) }
    private static func be32(_ v: UInt32, _ d: inout Data) { d.append(contentsOf: [UInt8(v >> 24), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]) }
    private static func be64(_ v: UInt64, _ d: inout Data) { be32(UInt32(v >> 32), &d); be32(UInt32(v & 0xFFFF_FFFF), &d) }
    private static func vlq(_ v: Int, _ d: inout Data) {
        var x = UInt64(max(0, v))
        var pezzi: [UInt8] = [UInt8(x & 0x7F)]
        x >>= 7
        while x > 0 { pezzi.append(UInt8(x & 0x7F) | 0x80); x >>= 7 }
        d.append(contentsOf: pezzi.reversed())
    }
}
#endif
