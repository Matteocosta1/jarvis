#if os(iOS)
import Foundation
import AVFoundation
import Speech
import UIKit
import CoreGraphics
import Photos
import CoreMedia

/// 4 dic · VIDEO (il signore: «per essere più alla Tony Stark… vorrei poterli anche caricare, magari video piccoli, perché frame per
/// frame sarebbe pesante»; scelte delle 23:27: anteprima col primo fotogramma e la durata, in Occhi tenuto premuto = video, salvato
/// sempre nel rullino). Il cervello (Claude) i video non li legge: qui, sul telefono, un video breve diventa quello che JARVIS può
/// guardare. Pochi fotogrammi scelti dove la scena cambia (non uno per uno) e il parlato trascritto dal riconoscimento di Apple,
/// sul telefono quando lo sa fare. Niente chiamate: il costo è solo quello dei fotogrammi che vanno al cervello (circa 1 centesimo).
nonisolated enum VideoBreve {

    nonisolated struct Letto: Sendable {
        var fotogrammi: [Data] = []        // JPEG, lato lungo 768 pixel, in ordine di tempo
        var istanti: [Double] = []         // il secondo di ogni fotogramma
        var secondi: Double = 0            // la durata del video
        var parlato: String? = nil         // quello che si dice nel video, se c'è audio e il riconoscimento ci riesce
        var tagliato = false               // più lungo del massimo: JARVIS ne vede l'inizio
        var copertina: Data? { fotogrammi.first }

        /// La durata come la vede il signore: «0:42», «1:05».
        var durata: String { VideoBreve.durata(secondi) }

        /// La riga che accompagna i fotogrammi al cervello.
        var nota: String {
            let tempi = istanti.map { VideoBreve.durata($0) }.joined(separator: ", ")
            var r = "video di \(durata)\(tagliato ? " (ne vedi i primi \(Int(VideoBreve.massimoSecondi)) secondi)" : ""): \(fotogrammi.count) fotogrammi in ordine di tempo (\(tempi))"
            if let p = parlato, !p.isEmpty { r += "; nel video si sente: «\(p)»" } else { r += "; parlato: nessuno o non si capisce" }
            return r
        }
    }

    static let massimoSecondi: Double = 120
    static let massimoFotogrammi = 8

    static func durata(_ s: Double) -> String {
        let t = max(0, Int(s.rounded()))
        return "\(t / 60):" + String(format: "%02d", t % 60)
    }

    /// Subito, mentre il resto si prepara: il primo fotogramma (piccolo, per l'anteprima sopra il campo) e la durata.
    @concurrent static func copertina(_ url: URL) async -> (Data, Double)? {
        let asset = AVURLAsset(url: url)
        guard let d = try? await asset.load(.duration) else { return nil }
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 240, height: 240)
        guard let r = try? await gen.image(at: .zero), let jpeg = UIImage(cgImage: r.image).jpegData(compressionQuality: 0.7) else { return nil }
        return (jpeg, CMTimeGetSeconds(d))
    }

    /// I fotogrammi da rimettere nella storia nei turni dopo (la foto «di cui si parla», per 10 minuti): al massimo 4, sparsi.
    static func perStoria(_ f: [Data]) -> [Data] {
        guard f.count > 4 else { return f }
        return (0..<4).map { f[min(f.count - 1, Int((Double($0) + 0.5) * Double(f.count) / 4))] }
    }

    /// Salva un video nel rullino (i video di Occhi, scelta del signore). Torna vero se è andato.
    @concurrent static func salvaNelRullino(_ url: URL) async -> Bool {
        // lettura e scrittura: è il permesso che JARVIS ha già (Foto); solo «aggiunta» vorrebbe una voce in più in Info
        let stato = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard stato == .authorized || stato == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            return true
        } catch { return false }
    }

    /// Legge un video (dalla libreria o da Occhi). Nil se non si apre o se dura meno di un attimo.
    @concurrent static func leggi(_ url: URL) async -> Letto? {
        let asset = AVURLAsset(url: url)
        guard let d = try? await asset.load(.duration) else { return nil }
        let secondi = CMTimeGetSeconds(d)
        guard secondi.isFinite, secondi > 0.3 else { return nil }
        var letto = Letto()
        letto.secondi = secondi
        letto.tagliato = secondi > massimoSecondi
        let finestra = min(secondi, massimoSecondi)
        async let parlato = trascrivi(url: url)

        // i candidati: un fotogramma ogni mezzo secondo circa, al massimo 48, piccoli; poi si tengono quelli dove la scena cambia
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 768, height: 768)
        let tolleranza = CMTime(seconds: 0.15, preferredTimescale: 600)
        gen.requestedTimeToleranceBefore = tolleranza
        gen.requestedTimeToleranceAfter = tolleranza
        let quanti = min(48, max(6, Int(finestra / 0.5)))
        let passo = finestra / Double(quanti)
        var immagini: [CGImage] = [], tempi: [Double] = [], firme: [[UInt8]] = []
        for k in 0..<quanti {
            let t = min(finestra - 0.05, (Double(k) + 0.5) * passo)
            guard let r = try? await gen.image(at: CMTime(seconds: max(0, t), preferredTimescale: 600)) else { continue }
            immagini.append(r.image); tempi.append(CMTimeGetSeconds(r.actualTime)); firme.append(firma(r.image))
        }
        guard !immagini.isEmpty else { return nil }
        // quanti fotogrammi: pochi per un video corto (5 s → 3), fino a 8 per uno di mezzo minuto o più
        let massimo = min(massimoFotogrammi, immagini.count, max(3, Int(finestra / 4) + 2))
        for k in scegli(firme: firme, quanti: massimo) {
            guard let jpeg = UIImage(cgImage: immagini[k]).jpegData(compressionQuality: 0.7) else { continue }
            letto.fotogrammi.append(jpeg); letto.istanti.append(tempi[k])
        }
        guard !letto.fotogrammi.isEmpty else { return nil }
        letto.parlato = await parlato
        return letto
    }

    /// I fotogrammi da tenere: il primo, poi ogni volta che la scena cambia davvero; se sono troppi si diradano in modo uniforme,
    /// se sono pochi (una scena sola) si aggiungono distribuiti lungo il video.
    static func scegli(firme: [[UInt8]], quanti: Int) -> [Int] {
        guard !firme.isEmpty, quanti > 0 else { return [] }
        var scelti: [Int] = [0]
        for i in 1..<firme.count where distanza(firme[i], firme[scelti[scelti.count - 1]]) > 18 { scelti.append(i) }
        if scelti.count > quanti {
            let tutti = scelti
            scelti = (0..<quanti).map { tutti[min(tutti.count - 1, Int((Double($0) + 0.5) * Double(tutti.count) / Double(quanti)))] }
        }
        var k = 0
        while scelti.count < min(quanti, firme.count) && k < quanti * 2 {
            let i = min(firme.count - 1, Int((Double(k % quanti) + 0.5) * Double(firme.count) / Double(quanti)))
            if !scelti.contains(i) { scelti.append(i) }
            k += 1
        }
        return Array(Set(scelti)).sorted()
    }

    /// L'impronta di un fotogramma: 16×16 grigi. Basta per capire se la scena è cambiata.
    static func firma(_ img: CGImage) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: 256)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 16,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .low
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: 16, height: 16))
            return true
        }
        return ok ? px : []
    }

    static func distanza(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 255 }
        var s = 0
        for i in a.indices { s += abs(Int(a[i]) - Int(b[i])) }
        return Double(s) / Double(a.count)
    }

    /// Il parlato del video con il riconoscimento di Apple (italiano; sul telefono se lo sa fare). Nil senza audio, senza permesso
    /// o se in 25 secondi non ha finito.
    @concurrent static func trascrivi(url: URL) async -> String? {
        let asset = AVURLAsset(url: url)
        guard let tracce = try? await asset.loadTracks(withMediaType: .audio), !tracce.isEmpty else { return nil }
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
              let r = SFSpeechRecognizer(locale: Locale(identifier: "it-IT")), r.isAvailable else { return nil }
        let richiesta = SFSpeechURLRecognitionRequest(url: url)
        richiesta.shouldReportPartialResults = false
        if r.supportsOnDeviceRecognition { richiesta.requiresOnDeviceRecognition = true }
        let attesa = Attesa()
        return await withCheckedContinuation { (c: CheckedContinuation<String?, Never>) in
            attesa.inizia(c)
            attesa.compito(r.recognitionTask(with: richiesta) { risultato, errore in
                if let risultato, risultato.isFinal {
                    let testo = risultato.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    attesa.finisci(testo.isEmpty ? nil : String(testo.prefix(1500)))
                } else if errore != nil {
                    attesa.finisci(nil)
                }
            })
            Task { try? await Task.sleep(for: .seconds(25)); attesa.finisci(nil) }
        }
    }

    /// Fa finire l'attesa del riconoscimento una volta sola (risultato, errore o tempo scaduto), e ferma il compito se serve.
    nonisolated final class Attesa: @unchecked Sendable {
        private let lucchetto = NSLock()
        private var continuazione: CheckedContinuation<String?, Never>?
        private var lavoro: SFSpeechRecognitionTask?
        private var finita = false

        func inizia(_ c: CheckedContinuation<String?, Never>) { lucchetto.lock(); continuazione = c; lucchetto.unlock() }
        func compito(_ t: SFSpeechRecognitionTask) {
            lucchetto.lock(); let gia = finita; if !gia { lavoro = t }; lucchetto.unlock()
            if gia { t.cancel() }
        }
        func finisci(_ testo: String?) {
            lucchetto.lock()
            guard !finita else { lucchetto.unlock(); return }
            finita = true
            let c = continuazione, t = lavoro
            continuazione = nil; lavoro = nil
            lucchetto.unlock()
            if testo == nil { t?.cancel() }
            c?.resume(returning: testo)
        }
    }
}
#endif
