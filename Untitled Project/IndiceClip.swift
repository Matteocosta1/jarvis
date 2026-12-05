#if os(iOS)
import Foundation
import CoreML
import Vision
import Photos
import UIKit
import AVFoundation
import CoreMedia
import CoreGraphics

// 5 dic · RICERCA in tutto il rullino (punto 3; pagina «JARVIS · Video» v5, il signore alle 00:54: «produci la build con massima
// competenza»; scelte delle 00:33: il modello si scarica anche col cellulare, l'indice si fa con l'app aperta, il conto sta in Foto).
// Il modello è MobileCLIP-S0 di Apple (gratis, licenza di Apple): due pezzi, immagine (23 MB) e testo (85 MB), scaricati una volta
// sola da Hugging Face e compilati sul telefono. Ogni foto diventa un'impronta di 512 numeri; ogni video tre (inizio, metà, fine;
// quelli rimasti solo su iCloud: la copertina). Una frase in inglese diventa un'impronta dello stesso tipo: le foto più vicine sono
// quelle che la frase descrive. Tutto resta sul telefono: niente chiamate, costo 0. Le etichette di Apple (IndiceFoto) restano
// com'erano: questo indice si aggiunge, per le descrizioni e per i video.

/// Una scatola per i risultati che Photos consegna da un'altra coda (si legge solo dopo che la consegna è finita).
nonisolated final class Contenitore<T>: @unchecked Sendable {
    var valore: T?
    init() {}
}

/// Foto, video o tutti e due (la ricerca e i risultati).
nonisolated enum TipoMedia: String, Sendable {
    case foto, video, tutto
}

/// Un risultato della ricerca per descrizione: la foto (o il video) e quanto somiglia alla frase.
nonisolated struct TrovatoClip: Sendable {
    let id: String
    let punti: Float
}

/// A che punto è l'indice (per la sezione Foto e per «a che punto è l'indice?»).
nonisolated struct StatoClip: Sendable, Equatable {
    nonisolated enum Fase: Sendable, Equatable { case fermo, scarico, compilo, indice, completo, senzaRete }
    var fase: Fase = .fermo
    var scaricatiMB = 0.0
    var fatte = 0
    var totale = 0
    var video = 0
    var pronto: Bool { fase == .indice || fase == .completo }
}

actor IndiceClip {
    nonisolated static let condiviso = IndiceClip()

    nonisolated static let dimensione = 512
    nonisolated static let totaleMB = 108.0

    /// I sei file dei due pacchetti di Apple (verificati su Hugging Face il 5 dic: 22,9 MB e 84,9 MB).
    nonisolated private static let sorgente = "https://huggingface.co/apple/coreml-mobileclip/resolve/main/"
    nonisolated private static let pacchetti: [(nome: String, cartella: String)] = [(nome: "immagine", cartella: "mobileclip_s0_image.mlpackage"),
                                                                                    (nome: "testo", cartella: "mobileclip_s0_text.mlpackage")]
    nonisolated private static let fileDelPacchetto: [String] = ["Manifest.json", "Data/com.apple.CoreML/model.mlmodel",
                                                                 "Data/com.apple.CoreML/weights/weight.bin"]

    private var modelloImmagine: MLModel?
    private var modelloTesto: MLModel?
    private var tokenizzatore: TokenizzatoreClip?
    private var ingressoImmagine = "image"
    private var vincoloImmagine: MLImageConstraint?
    private var uscitaImmagine = "final_emb_1"
    private var ingressoTesto = "text"
    private var tipoTesto = MLMultiArrayDataType.int32
    private var uscitaTesto = "final_emb_1"

    private var voci: [String: [Float16]] = [:]     // id → 512 numeri (foto) o 512 × k (video, k fotogrammi)
    private var video = Set<String>()
    private var caricato = false
    private var daScrivere = Data()
    private var superati = 0                         // record vecchi nel file: oltre una certa quota il file si riscrive
    private var lavoro: Task<Void, Never>?
    private var fraPoco: Task<Void, Never>?
    private var stato = StatoClip()
    private var ultimoConto = Date.distantPast

    func statoAttuale() -> StatoClip { stato }

    /// I due modelli sono già sul telefono (scaricati e compilati una volta): manca solo caricarli.
    nonisolated static var modelloSulTelefono: Bool {
        pacchetti.allSatisfy { FileManager.default.fileExists(atPath: compilato($0.nome).path) }
    }

    /// 5 dic (test delle 08:25: appena aperta la build nuova «trovami la foto del treno coi graffiti» trovava zero e diceva «serve la
    /// rete», perché l'indice parte 20 secondi dopo l'apertura): col modello già sul telefono una ricerca per descrizione lo fa partire
    /// subito e aspetta che sia pronto, al massimo `secondi`. Falso se il modello non c'è (va scaricato) o non è pronto in tempo.
    func aspettaPronto(_ secondi: Double) async -> Bool {
        if stato.pronto, modelloImmagine != nil { return true }
        guard Self.modelloSulTelefono else { return false }
        fraPoco?.cancel()                                    // parte adesso, non fra 20 secondi
        avvia()
        let fine = Date().addingTimeInterval(secondi)
        while Date() < fine {
            if stato.pronto, modelloImmagine != nil { return true }
            try? await Task.sleep(for: .milliseconds(150))
        }
        return stato.pronto && modelloImmagine != nil
    }

    // MARK: l'avvio

    /// All'apertura dell'app (dopo l'avvio e la voce): parte l'indice, se il signore ha già dato l'accesso alle foto.
    func avviaFraPoco() {
        guard lavoro == nil, fraPoco == nil else { return }
        fraPoco = Task(priority: .utility) {
            try? await Task.sleep(for: .seconds(20))
            self.avviaDaAttesa()                 // il compito è dell'indice: la chiamata è diretta
        }
    }

    private func avviaDaAttesa() {
        fraPoco = nil
        avvia()
    }

    /// Parte (o continua) tutto: il modello se manca, poi le foto e i video non ancora letti. Senza rete si riprova la volta dopo.
    func avvia() {
        let permesso = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard lavoro == nil, permesso == .authorized || permesso == .limited else { return }
        lavoro = Task(priority: .utility) { await self.tutto() }
    }

    private func tutto() async {
        if await preparaModello() {
            carica()
            await indicizza()
        }
        lavoro = nil
    }

    // MARK: il modello

    nonisolated private static var cartella: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("IndiceClip", isDirectory: true)
        if !FileManager.default.fileExists(atPath: u.path) {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
            var v = URLResourceValues()
            v.isExcludedFromBackup = true                 // 130 MB che non servono nel backup: si rifanno da soli
            var c = u
            try? c.setResourceValues(v)
        }
        return u
    }
    nonisolated private static func compilato(_ nome: String) -> URL { cartella.appendingPathComponent("\(nome).mlmodelc", isDirectory: true) }
    nonisolated private static var fileImpronte: URL { cartella.appendingPathComponent("impronte.bin") }

    private func preparaModello() async -> Bool {
        if modelloImmagine != nil { return true }
        let fm = FileManager.default
        let mancano = Self.pacchetti.contains { !fm.fileExists(atPath: Self.compilato($0.nome).path) }
        if mancano {
            guard await scaricaECompila() else { return false }
        }
        do {
            let cfg = MLModelConfiguration()
            cfg.computeUnits = .all
            let m = try MLModel(contentsOf: Self.compilato("immagine"), configuration: cfg)
            let ingressi = m.modelDescription.inputDescriptionsByName
            if let e = ingressi.first(where: { $0.value.imageConstraint != nil }) {
                ingressoImmagine = e.key
                vincoloImmagine = e.value.imageConstraint
            }
            let uscite = m.modelDescription.outputDescriptionsByName
            if uscite["final_emb_1"] == nil, let prima = uscite.keys.sorted().first { uscitaImmagine = prima }
            modelloImmagine = m
        } catch {
            // un modello rovinato si butta: alla prossima apertura si riscarica
            for p in Self.pacchetti { try? fm.removeItem(at: Self.compilato(p.nome)) }
            stato.fase = .senzaRete
            await pubblica(true)
            return false
        }
        return vincoloImmagine != nil
    }

    /// Il modello del testo serve solo per cercare: si carica alla prima ricerca.
    private func preparaTesto() -> Bool {
        if modelloTesto != nil, tokenizzatore != nil { return true }
        if tokenizzatore == nil { tokenizzatore = TokenizzatoreClip() }
        guard tokenizzatore != nil, FileManager.default.fileExists(atPath: Self.compilato("testo").path) else { return false }
        do {
            let cfg = MLModelConfiguration()
            cfg.computeUnits = .all
            let m = try MLModel(contentsOf: Self.compilato("testo"), configuration: cfg)
            if let e = m.modelDescription.inputDescriptionsByName.first {
                ingressoTesto = e.key
                if let t = e.value.multiArrayConstraint?.dataType { tipoTesto = t }
            }
            let uscite = m.modelDescription.outputDescriptionsByName
            if uscite["final_emb_1"] == nil, let prima = uscite.keys.sorted().first { uscitaTesto = prima }
            modelloTesto = m
            return true
        } catch {
            return false
        }
    }

    /// I sei file da Hugging Face (anche col cellulare, scelta del signore), poi la compilazione sul telefono. Il conto in MB va a Foto.
    private func scaricaECompila() async -> Bool {
        let fm = FileManager.default
        let scarico = Self.cartella.appendingPathComponent("scarico", isDirectory: true)
        try? fm.removeItem(at: scarico)
        stato.fase = .scarico
        stato.scaricatiMB = 0
        await pubblica(true)
        var finora: Int64 = 0
        for p in Self.pacchetti {
            let radice = scarico.appendingPathComponent(p.cartella, isDirectory: true)
            for f in Self.fileDelPacchetto {
                let dest = radice.appendingPathComponent(f)
                try? fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                guard let u = URL(string: Self.sorgente + p.cartella + "/" + f) else { return fallito(scarico) }
                let base = finora
                let s = ScaricatoreClip(destinazione: dest) { scritti in
                    let mb = Double(base + scritti) / 1_000_000
                    Task { @MainActor in AvanzamentoFoto.condiviso.modello(mb: mb) }
                }
                guard let fatto = await s.scarica(u),
                      let byte = (try? fm.attributesOfItem(atPath: fatto.path))?[.size] as? NSNumber, byte.int64Value > 0
                else { return fallito(scarico) }
                finora += byte.int64Value
                stato.scaricatiMB = Double(finora) / 1_000_000
            }
        }
        stato.fase = .compilo
        await pubblica(true)
        for p in Self.pacchetti {
            do {
                let temporaneo = try await MLModel.compileModel(at: scarico.appendingPathComponent(p.cartella, isDirectory: true))
                let dest = Self.compilato(p.nome)
                try? fm.removeItem(at: dest)
                try fm.moveItem(at: temporaneo, to: dest)
            } catch {
                return fallito(scarico)
            }
        }
        try? fm.removeItem(at: scarico)
        return true
    }

    private func fallito(_ scarico: URL) -> Bool {
        try? FileManager.default.removeItem(at: scarico)
        stato.fase = .senzaRete
        Task { await self.pubblica(true) }
        return false
    }

    // MARK: l'indice

    /// Il file delle impronte: record uno dopo l'altro (tipo 1 foto, 2 video, 0 tolta · lunghezza dell'id · id · k · k × 512 numeri).
    /// Un record nuovo per la stessa foto vale sopra quello vecchio.
    private func carica() {
        guard !caricato else { return }
        caricato = true
        guard let d = try? Data(contentsOf: Self.fileImpronte) else { return }
        let n = d.count, dim = Self.dimensione
        var letti: [(id: String, tipo: UInt8, numeri: [Float16])] = []
        d.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            var i = 0
            while i + 4 <= n {
                let tipo = p[i]
                let l = Int(p[i + 1]) | (Int(p[i + 2]) << 8)
                i += 3
                guard i + l + 1 <= n else { break }
                let id = String(decoding: UnsafeRawBufferPointer(rebasing: p[i..<(i + l)]), as: UTF8.self)
                i += l
                let k = Int(p[i])
                i += 1
                let byte = k * dim * 2
                guard i + byte <= n else { break }                          // un record a metà (l'app chiusa mentre scriveva)
                var numeri = [Float16](repeating: 0, count: k * dim)
                numeri.withUnsafeMutableBytes { $0.copyMemory(from: UnsafeRawBufferPointer(rebasing: p[i..<(i + byte)])) }
                letti.append((id: id, tipo: tipo, numeri: numeri))
                i += byte
            }
        }
        for r in letti {
            if voci[r.id] != nil { superati += 1 }
            if r.tipo == 0 {
                voci.removeValue(forKey: r.id)
                video.remove(r.id)
                superati += 1
            } else {
                voci[r.id] = r.numeri
                if r.tipo == 2 { video.insert(r.id) } else { video.remove(r.id) }
            }
        }
    }

    nonisolated private static func record(_ id: String, tipo: UInt8, _ numeri: [Float16]) -> Data {
        let idb = Array(id.utf8.prefix(65_535))
        var r = Data(capacity: 4 + idb.count + numeri.count * 2)
        r.append(tipo)
        r.append(UInt8(idb.count & 0xff))
        r.append(UInt8((idb.count >> 8) & 0xff))
        r.append(contentsOf: idb)
        r.append(UInt8(min(255, numeri.count / dimensione)))
        numeri.withUnsafeBytes { r.append(contentsOf: $0) }
        return r
    }

    /// I record nuovi in fondo al file (ogni 200 foto e alla fine del giro).
    private func svuota() {
        guard !daScrivere.isEmpty else { return }
        let f = Self.fileImpronte
        if !FileManager.default.fileExists(atPath: f.path) { FileManager.default.createFile(atPath: f.path, contents: nil) }
        guard let h = try? FileHandle(forWritingTo: f) else { return }
        do {
            _ = try h.seekToEnd()
            try h.write(contentsOf: daScrivere)
            daScrivere.removeAll(keepingCapacity: true)
        } catch {}
        try? h.close()
    }

    /// Il file riscritto da capo, solo con le impronte che valgono (quando i record vecchi sono troppi).
    private func compatta() {
        var tutto = Data()
        tutto.reserveCapacity(voci.count * (Self.dimensione * 2 + 64))
        for (id, numeri) in voci { tutto.append(Self.record(id, tipo: video.contains(id) ? 2 : 1, numeri)) }
        if (try? tutto.write(to: Self.fileImpronte, options: .atomic)) != nil {
            superati = 0
            daScrivere.removeAll(keepingCapacity: true)
        }
    }

    /// Una volta sola tutto il rullino, dalle foto e dai video più recenti; poi solo i nuovi. Prima quello che è già sul telefono
    /// (veloce), poi quello che non si è aperto, anche da iCloud (per i video solo la copertina: mai scaricare un video intero).
    private func indicizza() async {
        let opzioni = PHFetchOptions()
        opzioni.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        opzioni.predicate = NSPredicate(format: "mediaType == %d OR mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        let tutte = PHAsset.fetchAssets(with: opzioni)
        var mancanti: [(id: String, video: Bool)] = []
        var presenti = Set<String>()
        presenti.reserveCapacity(tutte.count)
        var quantiVideo = 0
        for k in 0..<tutte.count {
            let f = tutte.object(at: k)
            let eVideo = f.mediaType == .video
            presenti.insert(f.localIdentifier)
            if eVideo { quantiVideo += 1 }
            if voci[f.localIdentifier] == nil { mancanti.append((id: f.localIdentifier, video: eVideo)) }
        }
        // le foto cancellate escono dall'indice
        let tolte = voci.keys.filter { !presenti.contains($0) }
        for id in tolte {
            voci.removeValue(forKey: id)
            video.remove(id)
        }
        superati += tolte.count
        if superati > max(500, voci.count / 5) { compatta() }
        stato.fase = mancanti.isEmpty ? .completo : .indice
        stato.totale = tutte.count
        stato.video = quantiVideo
        stato.fatte = tutte.count - mancanti.count
        await pubblica(true)

        var daRiprovare: [(id: String, video: Bool)] = []
        for m in mancanti {
            await rispetta()
            if voci[m.id] != nil { stato.fatte += 1 }
            else if await leggi(m.id, video: m.video, rete: false) { stato.fatte += 1 }
            else { daRiprovare.append(m) }
            await avanza()
        }
        var falliti = 0
        for m in daRiprovare {
            await rispetta()
            if voci[m.id] != nil { stato.fatte += 1 }
            else if await leggi(m.id, video: m.video, rete: true) { stato.fatte += 1 }
            else { falliti += 1 }                                           // si riprova all'apertura dopo
            await avanza()
        }
        svuota()
        if superati > max(500, voci.count / 5) { compatta() }
        stato.fase = .completo
        stato.fatte = stato.totale - falliti
        await pubblica(true)
    }

    /// Una foto o un video nell'indice. Falso se non si è aperto (non si segna niente: si riprova).
    private func leggi(_ id: String, video eVideo: Bool, rete: Bool) async -> Bool {
        let immagini = await RullinoClip.immagini(id, video: eVideo, rete: rete)
        guard !immagini.isEmpty else { return false }
        var numeri: [Float16] = []
        for cg in immagini {
            if let v = vettore(cg) { numeri.append(contentsOf: v) }
        }
        guard !numeri.isEmpty else { return false }
        voci[id] = numeri
        if eVideo { video.insert(id) }
        daScrivere.append(Self.record(id, tipo: eVideo ? 2 : 1, numeri))
        return true
    }

    /// L'impronta di un'immagine: il modello la ritaglia al centro e la porta a 256 × 256 da solo.
    private func vettore(_ cg: CGImage) -> [Float16]? {
        guard let m = modelloImmagine, let vincolo = vincoloImmagine else { return nil }
        do {
            let valore = try MLFeatureValue(cgImage: cg, constraint: vincolo,
                                            options: [.cropAndScale: VNImageCropAndScaleOption.centerCrop.rawValue])
            let uscita = try m.prediction(from: MLDictionaryFeatureProvider(dictionary: [ingressoImmagine: valore]))
            guard let f = Self.normalizzato(uscita.featureValue(for: uscitaImmagine)?.multiArrayValue) else { return nil }
            return f.map { Float16($0) }
        } catch {
            return nil
        }
    }

    /// I 512 numeri dell'uscita, portati a lunghezza 1 (così il confronto è un prodotto scalare).
    nonisolated private static func normalizzato(_ a: MLMultiArray?) -> [Float]? {
        guard let a, a.count >= dimensione else { return nil }
        var f = [Float](repeating: 0, count: dimensione)
        switch a.dataType {
        case .float32: a.withUnsafeBufferPointer(ofType: Float.self) { p in for i in 0..<dimensione { f[i] = p[i] } }
        case .float16: a.withUnsafeBufferPointer(ofType: Float16.self) { p in for i in 0..<dimensione { f[i] = Float(p[i]) } }
        case .double: a.withUnsafeBufferPointer(ofType: Double.self) { p in for i in 0..<dimensione { f[i] = Float(p[i]) } }
        default: for i in 0..<dimensione { f[i] = a[i].floatValue }
        }
        var somma: Float = 0
        for x in f { somma += x * x }
        let norma = somma.squareRoot()
        guard norma > 0, norma.isFinite else { return nil }
        return f.map { $0 / norma }
    }

    /// Caldo o risparmio energetico: si rallenta (l'indice non deve scaldare il telefono né scaricarlo).
    private func rispetta() async {
        let p = ProcessInfo.processInfo
        if p.thermalState == .serious || p.thermalState == .critical {
            try? await Task.sleep(for: .seconds(8))
        } else if p.isLowPowerModeEnabled {
            try? await Task.sleep(for: .milliseconds(80))
        }
    }

    /// Dopo ogni foto: il file ogni 200 record, il conto a schermo 4 volte al secondo, e spazio alle ricerche.
    private func avanza() async {
        if daScrivere.count > 200 * (Self.dimensione * 2 + 64) { svuota() }
        if Date().timeIntervalSince(ultimoConto) > 0.25 {
            ultimoConto = Date()
            await pubblica(false)
        }
        await Task.yield()
    }

    private func pubblica(_ sempre: Bool) async {
        if sempre { ultimoConto = Date() }
        let s = stato
        await MainActor.run { AvanzamentoFoto.condiviso.aggiornaClip(s) }
    }

    // MARK: la ricerca

    /// Le foto e i video più vicini alla frase (in inglese), dal più simile. nil: il modello non c'è ancora (intanto parte).
    /// `tra`: se c'è, la somiglianza si calcola solo su quelle foto (le foto di una data o di un album: 5 dic, test delle 21:54).
    func cerca(_ frase: String, tipo: TipoMedia, quante: Int, tra: Set<String>? = nil) -> [TrovatoClip]? {
        guard stato.pronto, modelloImmagine != nil else {
            avvia()
            return nil
        }
        carica()
        guard let q = vettoreTesto(frase) else { return nil }
        let dim = Self.dimensione
        var tutti: [TrovatoClip] = []
        tutti.reserveCapacity(voci.count)
        for (id, numeri) in voci {
            if let tra, !tra.contains(id) { continue }
            let eVideo = video.contains(id)
            if tipo == .foto && eVideo || tipo == .video && !eVideo { continue }
            var migliore: Float = -1
            numeri.withUnsafeBufferPointer { p in
                var o = 0
                while o + dim <= p.count {
                    var s: Float = 0
                    for i in 0..<dim { s += Float(p[o + i]) * q[i] }
                    if s > migliore { migliore = s }
                    o += dim
                }
            }
            tutti.append(TrovatoClip(id: id, punti: migliore))
        }
        tutti.sort { $0.punti > $1.punti }
        guard let primo = tutti.first else { return [] }
        // le più vicine: fino a un quinto sotto la migliore (CLIP dà somiglianze fra 0,1 e 0,35: conta la distanza dalla prima)
        let soglia = max(0.12, primo.punti * 0.8)
        return Array(tutti.prefix { $0.punti >= soglia }.prefix(max(1, quante)))
    }

    private func vettoreTesto(_ frase: String) -> [Float]? {
        guard preparaTesto(), let m = modelloTesto, let tok = tokenizzatore else { return nil }
        let gettoni = tok.codifica(frase)
        do {
            let arr = try MLMultiArray(shape: [1, NSNumber(value: TokenizzatoreClip.lunghezza)], dataType: tipoTesto)
            for (k, g) in gettoni.enumerated() { arr[k] = NSNumber(value: g) }
            let uscita = try m.prediction(from: MLDictionaryFeatureProvider(dictionary: [ingressoTesto: MLFeatureValue(multiArray: arr)]))
            return Self.normalizzato(uscita.featureValue(for: uscitaTesto)?.multiArrayValue)
        } catch {
            return nil
        }
    }

    /// Se l'id è un video dell'indice.
    func eVideo(_ id: String) -> Bool { video.contains(id) }
}

/// Le immagini per l'indice e i video da guardare, presi da Photos fuori dal thread principale.
nonisolated enum RullinoClip {

    /// Una foto: l'anteprima di Photos (lato 384). Un video: tre fotogrammi se è sul telefono, se no la copertina.
    @concurrent static func immagini(_ id: String, video: Bool, rete: Bool) async -> [CGImage] {
        guard let a = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return [] }
        if video, !rete, let asset = await videoSulTelefono(a) {
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 384, height: 384)
            let tolleranza = CMTime(seconds: 1, preferredTimescale: 600)
            gen.requestedTimeToleranceBefore = tolleranza
            gen.requestedTimeToleranceAfter = tolleranza
            var fotogrammi: [CGImage] = []
            for quota in [0.1, 0.5, 0.9] {
                let t = CMTime(seconds: max(0, a.duration * quota), preferredTimescale: 600)
                if let r = try? await gen.image(at: t) { fotogrammi.append(r.image) }
            }
            if !fotogrammi.isEmpty { return fotogrammi }
        }
        return anteprima(a, rete: rete).map { [$0] } ?? []
    }

    /// L'anteprima di Photos (per i video è la copertina). `rete`: anche da iCloud (piccola).
    static func anteprima(_ a: PHAsset, rete: Bool) -> CGImage? {
        let o = PHImageRequestOptions()
        o.isSynchronous = true
        o.deliveryMode = .highQualityFormat
        o.resizeMode = .fast
        o.isNetworkAccessAllowed = rete
        let scatola = Contenitore<UIImage>()
        PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: 384, height: 384), contentMode: .aspectFill, options: o) { img, _ in
            scatola.valore = img
        }
        return scatola.valore?.cgImage
    }

    /// Il video, solo se è già sul telefono (per l'indice non si scarica mai un video da iCloud).
    static func videoSulTelefono(_ a: PHAsset) async -> AVAsset? {
        let o = PHVideoRequestOptions()
        o.isNetworkAccessAllowed = false
        o.deliveryMode = .fastFormat
        let scatola = Contenitore<AVAsset>()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            PHImageManager.default().requestAVAsset(forVideo: a, options: o) { asset, _, _ in
                scatola.valore = asset
                c.resume()
            }
        }
        return scatola.valore
    }

    /// Un video del rullino da far guardare a JARVIS («guarda l'ultimo video»): fotogrammi e parlato come un video mandato in chat.
    /// Da iCloud si scarica la versione media (al massimo 40 secondi di attesa). nil: non si apre.
    @concurrent static func guarda(_ id: String) async -> VideoBreve.Letto? {
        guard let a = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject, a.mediaType == .video else { return nil }
        let o = PHVideoRequestOptions()
        o.isNetworkAccessAllowed = true
        o.deliveryMode = .mediumQualityFormat
        o.version = .original
        let scatola = Contenitore<URL>()
        let fine = AttesaUnaVolta()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            fine.inizia(c)
            PHImageManager.default().requestAVAsset(forVideo: a, options: o) { asset, _, _ in
                scatola.valore = (asset as? AVURLAsset)?.url
                fine.finisci()
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 40) { fine.finisci() }
        }
        guard let sorgente = scatola.valore else { return nil }
        // una copia (sullo stesso disco è immediata): il file di Photos resta com'è
        let copia = FileManager.default.temporaryDirectory.appendingPathComponent("rullino-\(UUID().uuidString).\(sorgente.pathExtension.isEmpty ? "mov" : sorgente.pathExtension)")
        let url = (try? FileManager.default.copyItem(at: sorgente, to: copia)) != nil ? copia : sorgente
        defer { if url == copia { try? FileManager.default.removeItem(at: copia) } }
        return await VideoBreve.leggi(url)
    }

    /// Il video per il lettore a tutto schermo (anche da iCloud, in streaming).
    @MainActor static func elemento(_ id: String) async -> AVPlayerItem? {
        guard let a = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
        let o = PHVideoRequestOptions()
        o.isNetworkAccessAllowed = true
        o.deliveryMode = .automatic
        let scatola = Contenitore<AVPlayerItem>()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            PHImageManager.default().requestPlayerItem(forVideo: a, options: o) { item, _ in
                scatola.valore = item
                c.resume()
            }
        }
        return scatola.valore
    }
}

/// Fa finire un'attesa una volta sola (il primo fra risultato e tempo scaduto).
nonisolated final class AttesaUnaVolta: @unchecked Sendable {
    private let lucchetto = NSLock()
    private var continuazione: CheckedContinuation<Void, Never>?
    private var finita = false

    func inizia(_ c: CheckedContinuation<Void, Never>) {
        lucchetto.lock()
        if finita {
            lucchetto.unlock()
            c.resume()
            return
        }
        continuazione = c
        lucchetto.unlock()
    }

    func finisci() {
        lucchetto.lock()
        guard !finita else { lucchetto.unlock(); return }
        finita = true
        let c = continuazione
        continuazione = nil
        lucchetto.unlock()
        c?.resume()
    }
}

/// Lo scaricamento di un file con il conto dei byte (per «MODELLO · 69 / 108 MB»).
nonisolated final class ScaricatoreClip: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let destinazione: URL
    private let avanza: @Sendable (Int64) -> Void
    private let lucchetto = NSLock()
    private var continuazione: CheckedContinuation<URL?, Never>?
    private var ultimo = Date.distantPast

    init(destinazione: URL, avanza: @escaping @Sendable (Int64) -> Void) {
        self.destinazione = destinazione
        self.avanza = avanza
        super.init()
    }

    func scarica(_ url: URL) async -> URL? {
        await withCheckedContinuation { (c: CheckedContinuation<URL?, Never>) in
            lucchetto.lock()
            continuazione = c
            lucchetto.unlock()
            let cfg = URLSessionConfiguration.default
            cfg.allowsCellularAccess = true                       // scelta del signore (5 dic, 00:33): anche col cellulare
            cfg.timeoutIntervalForRequest = 60
            let sessione = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
            sessione.downloadTask(with: url).resume()
            sessione.finishTasksAndInvalidate()
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        lucchetto.lock()
        let ora = Date()
        let tocca = ora.timeIntervalSince(ultimo) > 0.25
        if tocca { ultimo = ora }
        lucchetto.unlock()
        if tocca { avanza(totalBytesWritten) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let h = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            finisci(nil)
            return
        }
        try? FileManager.default.removeItem(at: destinazione)
        finisci((try? FileManager.default.moveItem(at: location, to: destinazione)) != nil ? destinazione : nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        finisci(nil)          // dopo un arrivo buono non cambia niente: la continuazione è già stata usata
    }

    private func finisci(_ u: URL?) {
        lucchetto.lock()
        let c = continuazione
        continuazione = nil
        lucchetto.unlock()
        c?.resume(returning: u)
    }
}
#endif
