#if os(iOS)
import SwiftUI
import Combine
import UIKit
import ImageIO
import QuartzCore
import AVFoundation
import AVKit
import CoreMedia

// MARK: - 13.9 (22) · FOTO di Occhi (il signore, 28 nov 06:04–06:27, mockup Telefono approvato)
// Negli Occhi manuali (dall'icona o a voce) ogni scatto va a JARVIS e la fotocamera resta aperta. Lo scatto diventa una FOTO da
// scegliere: la miniatura sopra CERCA (l'ultima; con più foto la pila e il numero), la foto vera in chat sotto la domanda. Un tocco
// apre FOTO, il cover flow (come Digging di Vinyl Hustler e la tab PAGINE): di lato una foto alla volta; sulla foto al centro su →
// ARCHIVIO (l'Archivio di JARVIS, cartella «occhi»), giù → SCARTA; un tocco sulla foto la apre a tutto schermo. A voce «salvala» e
// «scartala». Le foto stanno sul telefono (Application Support/FotoOcchi) finché sono da scegliere o si vedono in chat.

/// Da scegliere (nella miniatura e in FOTO) o già nell'Archivio (resta in chat col bordo acceso).
/// 13.9 (28): `chat` = una foto scelta dalla libreria e mandata in chat (il signore, 30 nov: «io non posso rivedere le vecchie foto»):
/// resta sul telefono finché il suo messaggio è in chat, si rivede in FOTO, non va nell'Archivio e non si sceglie.
nonisolated enum StatoFotoOcchi: String, Codable, Sendable { case attesa, archivio, chat }

nonisolated struct ScattoOcchi: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let quando: Date
    var stato: StatoFotoOcchi
    /// 1 la foto; 4 i fotogrammi del giro (REC).
    let fotogrammi: Int
    /// Già mandata a JARVIS (con le altre del suo messaggio).
    var inviata: Bool = false
    /// Il nome con cui è andata nell'Archivio: cancellata lì, sparisce anche dal telefono e dalla chat.
    var nomeArchivio: String? = nil
    /// 4 dic · VIDEO (pagina «JARVIS · Video» v3, approvata dal signore alle 23:58): un video di Occhi è uno scatto come le foto.
    /// `secondi` la durata (nil: una foto o un giro), `parlato` quello che si sente; i suoi `fotogrammi` sono quelli scelti per JARVIS
    /// e il filmato sta accanto (`<id>.mov`).
    var secondi: Double? = nil
    var parlato: String? = nil
    /// 5 dic: salvata, aspetta che JARVIS l'abbia guardata per andare nell'Archivio (resta sul telefono finché non ci va).
    var daCopiare: Bool? = nil
    var eVideo: Bool { secondi != nil }
}

@MainActor
final class FotoOcchi: ObservableObject {
    static let condivise = FotoOcchi()
    typealias Scatto = ScattoOcchi

    @Published private(set) var scatti: [Scatto] = []
    /// FOTO aperto dalla chat (sopra la chat): da questo scatto, con le foto di quel messaggio.
    @Published var dallaChat: (id: UUID, ids: [UUID])?
    /// FOTO aperto: «salvala» / «scartala» a voce sulla foto al centro, con lo stesso volo dello swipe (-1 su, +1 giù).
    var flusso: ((Int) -> Bool)?
    /// La descrizione per l'Archivio (la prima frase della risposta di JARVIS): la dà Jarvis.
    var descrizione: ((UUID) -> String?)?
    /// 5 dic: una carta salvata che JARVIS non ha ancora visto: prima la guarda (e dice cos'è), poi va nell'Archivio con la sua frase
    /// (`copiaInArchivio`, la chiama Jarvis). Lo imposta Jarvis.
    var guardaPrima: ((UUID) -> Void)?

    var inAttesa: [Scatto] { scatti.filter { $0.stato == .attesa } }

    /// 06:54 (il signore): le foto scelte e quelle non ancora scelte, non scartate, partono insieme a JARVIS quando in FOTO sono state
    /// scelte tutte (lo fa Jarvis: `sceltaFinita`), quando gli Occhi si chiudono, o con una domanda detta insieme allo scatto.
    var sceltaFinita: (() -> Void)?

    /// Quello che parte a JARVIS: gli id per il messaggio in chat, le immagini per il cervello e, se ci sono video, la `nota` che
    /// dice quali immagini sono di un video (durata e parlato); `soloVideo`: un video da solo (va come un giro, non come foto
    /// diverse); `etichetta` per la chat («2 foto e 1 video»), `durata` del video da solo.
    struct DaMandare {
        var ids: [UUID] = []
        var dati: [Data] = []
        var nota: String?
        var soloVideo = false
        var etichetta: String?
        var durata: String?
    }

    /// Le foto e i video non scartati e non ancora mandati (al massimo `massimo` immagini; un giro conta i suoi fotogrammi, un video
    /// i suoi, 4 se parte insieme ad altro), segnati come mandati.
    /// 5 dic: `soli`: solo queste carte (lo scatto con la domanda, la carta appena salvata).
    func prendiDaMandare(massimo: Int, soli: Set<UUID>? = nil) -> DaMandare {
        var r = DaMandare()
        let pronti = scatti.indices.filter { !scatti[$0].inviata && (soli?.contains(scatti[$0].id) ?? true) }
        let insieme = pronti.count > 1
        var righe: [String] = [], nFoto = 0, nVideo = 0
        for i in pronti {
            let s = scatti[i]
            var fotogrammi = (0..<s.fotogrammi).compactMap { try? Data(contentsOf: file(s.id, $0)) }
            if s.eVideo && insieme { fotogrammi = VideoBreve.perStoria(fotogrammi) }
            guard !fotogrammi.isEmpty, r.dati.count + fotogrammi.count <= massimo else { continue }
            let primo = r.dati.count + 1, ultimo = r.dati.count + fotogrammi.count
            if let sec = s.secondi {
                let si = s.parlato.map { "nel video si sente «\($0)»" } ?? "parlato: nessuno o non si capisce"
                righe.append("immagini \(primo)-\(ultimo): un video di \(VideoBreve.durata(sec)), fotogrammi in ordine di tempo; \(si)")
                nVideo += 1
                r.durata = VideoBreve.durata(sec)
            } else if fotogrammi.count > 1 {
                righe.append("immagini \(primo)-\(ultimo): un giro di pochi secondi con gli occhi")
                nFoto += 1
            } else {
                righe.append("immagine \(primo): una foto")
                nFoto += 1
            }
            r.dati += fotogrammi
            r.ids.append(s.id)
            scatti[i].inviata = true
        }
        if !r.ids.isEmpty { salvaIndice() }
        if nVideo > 0 {
            r.soloVideo = r.ids.count == 1
            if r.soloVideo, let s = scatti.first(where: { $0.id == r.ids[0] }), let sec = s.secondi {
                r.nota = "video di \(VideoBreve.durata(sec)): \(r.dati.count) fotogrammi in ordine di tempo; "
                    + (s.parlato.map { "nel video si sente «\($0)»" } ?? "parlato: nessuno o non si capisce")
            } else {
                r.nota = righe.joined(separator: "; ")
                r.etichetta = [nFoto > 0 ? "\(nFoto) foto" : nil, nVideo == 1 ? "1 video" : "\(nVideo) video"].compactMap { $0 }.joined(separator: " e ")
            }
        }
        if !r.soloVideo { r.durata = nil }
        return r
    }

    /// 4 dic · VIDEO: il filmato di uno scatto video (sul telefono finché si sceglie).
    func filmato(_ id: UUID) -> URL? {
        let u = cartella.appendingPathComponent("\(id.uuidString).mov")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    /// 4 dic · VIDEO: un video registrato con Occhi diventa una carta da scegliere: il filmato si sposta qui, i fotogrammi per JARVIS
    /// accanto (il primo fa da anteprima ferma).
    func aggiungiVideo(_ url: URL, letto: VideoBreve.Letto) -> UUID? {
        guard !letto.fotogrammi.isEmpty else { return nil }
        let id = UUID()
        let dest = cartella.appendingPathComponent("\(id.uuidString).mov")
        do { try FileManager.default.moveItem(at: url, to: dest) } catch { return nil }
        for (k, d) in letto.fotogrammi.enumerated() {
            guard (try? d.write(to: file(id, k), options: .atomic)) != nil else { try? FileManager.default.removeItem(at: dest); return nil }
        }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2)) {
            scatti.append(Scatto(id: id, quando: Date(), stato: .attesa, fotogrammi: letto.fotogrammi.count, secondi: letto.secondi, parlato: letto.parlato))
        }
        salvaIndice()
        return id
    }

    /// 4 dic · VIDEO: «il prossimo», «quello prima» (-1/+1), «fammelo vedere», «fermalo» con FOTO aperto (li imposta FOTO).
    var muovi: ((Int) -> Bool)?
    var mostraGrande: ((Bool) -> Bool)?

    /// La testata di FOTO: «3 FOTO E 1 VIDEO».
    func conteggio(_ ids: [UUID]) -> String {
        let v = ids.filter { scatto($0)?.eVideo == true }.count, f = ids.count - v
        return [f > 0 ? "\(f) FOTO" : nil, v > 0 ? "\(v) VIDEO" : nil].compactMap { $0 }.joined(separator: " E ")
    }

    private var anteprime: [UUID: UIImage] = [:]
    private let cartella: URL

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        cartella = base.appendingPathComponent("FotoOcchi", isDirectory: true)
        try? FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: indice), let s = try? JSONDecoder().decode([Scatto].self, from: d) {
            scatti = s.filter { FileManager.default.fileExists(atPath: file($0.id, 0).path) }
        }
    }

    private var indice: URL { cartella.appendingPathComponent("indice.json") }
    private func file(_ id: UUID, _ k: Int) -> URL { cartella.appendingPathComponent("\(id.uuidString)-\(k).jpg") }

    private func salvaIndice() {
        if let d = try? JSONEncoder().encode(scatti) { try? d.write(to: indice, options: .atomic) }
    }

    /// Uno scatto nuovo (la foto, o i fotogrammi del giro): fra le FOTO da scegliere. Il suo id va al messaggio in chat.
    func aggiungi(_ dati: [Data]) -> UUID? {
        guard !dati.isEmpty else { return nil }
        let id = UUID()
        for (k, d) in dati.enumerated() {
            guard (try? d.write(to: file(id, k), options: .atomic)) != nil else { return nil }
        }
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2)) {
            scatti.append(Scatto(id: id, quando: Date(), stato: .attesa, fotogrammi: dati.count))
        }
        salvaIndice()
        return id
    }

    func scatto(_ id: UUID) -> Scatto? { scatti.first { $0.id == id } }

    /// 13.9 (28): le foto della libreria mandate in chat: una per foto, già mandate, da rivedere (non da scegliere). Gli id vanno al messaggio.
    func aggiungiChat(_ dati: [Data]) -> [UUID] {
        var ids: [UUID] = []
        for d in dati {
            let id = UUID()
            guard (try? d.write(to: file(id, 0), options: .atomic)) != nil else { continue }
            scatti.append(Scatto(id: id, quando: Date(), stato: .chat, fotogrammi: 1, inviata: true))
            ids.append(id)
        }
        if !ids.isEmpty { salvaIndice() }
        return ids
    }

    /// La foto piccola (lato 720) per la miniatura, il cover flow e la chat: letta una volta e tenuta.
    func anteprima(_ id: UUID) -> UIImage? {
        if let a = anteprime[id] { return a }
        guard let s = CGImageSourceCreateWithURL(file(id, 0) as CFURL, nil) else { return nil }
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                  kCGImageSourceThumbnailMaxPixelSize: 720]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(s, 0, o as CFDictionary) else { return nil }
        let a = UIImage(cgImage: cg)
        anteprime[id] = a
        return a
    }

    /// La foto intera (a tutto schermo), letta solo quando serve.
    func immagine(_ id: UUID) -> UIImage? { UIImage(contentsOfFile: file(id, 0).path) }

    /// Su: nell'Archivio di JARVIS (cartella «occhi»), con la coda sicura dell'Archivio (riparte da sola se manca la rete).
    /// Esce dalle FOTO da scegliere; in chat resta, col bordo acceso.
    /// 5 dic: una carta che JARVIS non ha ancora visto prima la guarda lui (`guardaPrima`): esce subito dalle FOTO, nell'Archivio
    /// va quando ha risposto, con la sua frase.
    @discardableResult
    func archivia(_ id: UUID, muto: Bool = false) -> Bool {
        guard let i = scatti.firstIndex(where: { $0.id == id }), scatti[i].stato == .attesa else { return false }
        let s = scatti[i]
        let nome = "Occhi " + FotoOcchi.quando(s.quando)          // coi secondi: due foto dello stesso minuto non si sovrascrivono
        let primaGuarda = !s.inviata && guardaPrima != nil
        if !primaGuarda {
            guard copia(s, nome: nome) else { return false }      // già vista da JARVIS: nell'Archivio adesso, con la sua frase
        }
        scatti[i].stato = .archivio
        scatti[i].nomeArchivio = nome
        if primaGuarda { scatti[i].daCopiare = true }
        salvaIndice()
        if !muto { Suoni.pronto() }
        if primaGuarda { guardaPrima?(id) }
        return true
    }

    /// 5 dic: la carta salvata, guardata da JARVIS: adesso va nell'Archivio, con la sua frase.
    func copiaInArchivio(_ id: UUID) {
        guard let i = scatti.firstIndex(where: { $0.id == id }), scatti[i].stato == .archivio, scatti[i].daCopiare == true,
              let nome = scatti[i].nomeArchivio else { return }
        scatti[i].daCopiare = nil
        salvaIndice()
        _ = copia(scatti[i], nome: nome)
    }

    /// 5 dic: all'avvio, le carte salvate che non sono arrivate nell'Archivio (l'app chiusa mentre JARVIS le guardava): ci vanno adesso.
    func copiaRimaste() {
        for s in scatti where s.stato == .archivio && s.daCopiare == true { copiaInArchivio(s.id) }
    }

    /// La copia nell'Archivio (cartella «occhi»): la foto o i fotogrammi del giro; il video ricompresso, e anche nel rullino.
    private func copia(_ s: Scatto, nome: String) -> Bool {
        let id = s.id
        let detto = descrizione?(id)
        if s.eVideo {
            // 4 dic · VIDEO: su = Archivio (ricompresso a 1280 px, sotto i 50 MB dell'Archivio) e rullino. Si lavora su una copia,
            // così il filmato può uscire dal telefono quando vuole
            guard let f = filmato(id) else { return false }
            let copia = FileManager.default.temporaryDirectory.appendingPathComponent("archivio-\(id.uuidString).mov")
            try? FileManager.default.removeItem(at: copia)
            guard (try? FileManager.default.copyItem(at: f, to: copia)) != nil else { return false }
            Task {
                _ = await VideoBreve.salvaNelRullino(copia)
                if let piccolo = try? await VideoSocial.comprimi(copia) {
                    if let d = try? Data(contentsOf: piccolo), d.count <= ArchivioCentrale.limite {
                        ArchivioCentrale.copia(nome: nome, cartella: "occhi", tipo: "video/mp4", dati: d,
                                               descrizione: detto.map { "Occhi · \($0)" } ?? "Occhi · video")
                    }
                    try? FileManager.default.removeItem(at: piccolo)
                }
                try? FileManager.default.removeItem(at: copia)
            }
            return true
        }
        let gruppo = s.fotogrammi > 1 ? "occhi-\(id.uuidString)" : nil
        for k in 0..<s.fotogrammi {
            guard let d = try? Data(contentsOf: file(id, k)) else { continue }
            ArchivioCentrale.copia(nome: s.fotogrammi > 1 ? "\(nome) · giro \(k + 1)" : nome, cartella: "occhi", tipo: "image/jpeg", dati: d,
                                   descrizione: detto.map { "Occhi · \($0)" } ?? "Occhi", gruppo: gruppo)
        }
        return true
    }

    /// «5 DIC 03.19.10»: giorno e ora coi secondi, per la riga sotto FOTO.
    nonisolated static func breve(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMM HH.mm.ss"
        return f.string(from: d).uppercased()
    }

    /// «28 nov 2026 06.10.23»: data e ora coi secondi per il nome nell'Archivio.
    nonisolated static func quando(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMM yyyy HH.mm.ss"
        return f.string(from: d)
    }

    /// 07:13 (il signore: «cancellando dall'archivio sparisca anche dalla chat, senza Pulisci»): il file `nome` della cartella «occhi»
    /// è stato cancellato dall'Archivio: la sua foto sparisce dal telefono e dalla pila in chat.
    func toltaDallArchivio(nome: String) {
        func base(_ n: String) -> String {
            var t = n.replacingOccurrences(of: #"\.[A-Za-z]{2,5}$"#, with: "", options: .regularExpression)
            t = t.replacingOccurrences(of: #"\s*·?\s*giro\s*\d+$"#, with: "", options: [.regularExpression, .caseInsensitive])
            return t.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let b = base(nome)
        guard !b.isEmpty else { return }
        let via = scatti.filter { $0.stato == .archivio && $0.nomeArchivio.map(base) == b }
        guard !via.isEmpty else { return }
        via.forEach(togliFile)
        scatti.removeAll { s in via.contains { $0.id == s.id } }
        salvaIndice()
    }

    /// Gli Occhi si sono chiusi: le foto non scartate e non ancora scelte vanno tutte nell'Archivio (un suono solo).
    func archiviaTutte() {
        let ids = inAttesa.map(\.id)
        guard !ids.isEmpty else { return }
        for id in ids { archivia(id, muto: true) }
        Suoni.pronto()
    }

    /// Giù: via dal telefono (le FOTO da scegliere e la chat). Al cervello era già arrivata con la domanda.
    @discardableResult
    func scarta(_ id: UUID) -> Bool {
        guard let i = scatti.firstIndex(where: { $0.id == id }), scatti[i].stato == .attesa else { return false }
        let s = scatti.remove(at: i)
        togliFile(s)
        salvaIndice()
        Suoni.filoVia()
        return true
    }

    /// Restano le foto da scegliere e quelle ancora in chat (`legate`); le altre (archiviate, uscite dalla chat) si tolgono dal telefono.
    func tieni(_ legate: Set<UUID>) {
        let via = scatti.filter { $0.stato != .attesa && !legate.contains($0.id) && $0.daCopiare != true }
        guard !via.isEmpty else { return }
        via.forEach(togliFile)
        scatti.removeAll { s in via.contains { $0.id == s.id } }
        salvaIndice()
    }

    private func togliFile(_ s: Scatto) {
        for k in 0..<s.fotogrammi { try? FileManager.default.removeItem(at: file(s.id, k)) }
        if let f = filmato(s.id) { try? FileManager.default.removeItem(at: f) }
        anteprime[s.id] = nil
    }
}

// MARK: - La miniatura sopra CERCA

/// L'ultimo scatto da scegliere, 38 punti; con 2 foto un bordo dietro, con 3 o più due bordi e il numero (che continua a salire).
struct MiniaturaFoto: View {
    let apri: () -> Void
    @ObservedObject private var foto = FotoOcchi.condivise

    var body: some View { let _ = RegistaTocco.conta("MiniaturaFoto");
        let lista = foto.inAttesa
        if let ultima = lista.last {
            Button(action: apri) {
                ZStack {
                    if lista.count >= 3 { bordoDietro.offset(x: 8, y: -8).opacity(0.55) }
                    if lista.count >= 2 { bordoDietro.offset(x: 4, y: -4) }
                    Group {
                        if ultima.eVideo, let f = foto.filmato(ultima.id) {          // 4 dic · VIDEO: i primi 3 s in loop, muti
                            AnteprimaVideo(url: f, secondi: ultima.secondi ?? 3)
                                .overlay(alignment: .bottomTrailing) { DurataVideo(secondi: ultima.secondi ?? 0, misura: 8) }
                        } else if let a = foto.anteprima(ultima.id) { Image(uiImage: a).resizable().scaledToFill() } else { Color.black }
                    }
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.ciano.opacity(0.6), lineWidth: 1))
                    .shadow(color: Color.ciano.opacity(0.35), radius: 4)
                    .id(ultima.id)
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
                .frame(width: 38, height: 38)
                .overlay(alignment: .topTrailing) {
                    if lista.count > 1 {
                        Text("\(lista.count)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Color.ciano)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Capsule().fill(Color(red: 0.01, green: 0.06, blue: 0.09)))
                            .overlay(Capsule().stroke(Color.ciano, lineWidth: 1))
                            .offset(x: 17, y: -15)
                            .contentTransition(.numericText())
                    }
                }
                .frame(width: 60, height: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(StileStark())
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2), value: lista.map(\.id))
            .accessibilityLabel(lista.count > 1 ? "\(lista.count) da scegliere" : (ultima.eVideo ? "Un video da scegliere" : "Una foto da scegliere"))
            .transition(.scale(scale: 0.5).combined(with: .opacity))
        }
    }

    private var bordoDietro: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(Color(red: 0.016, green: 0.07, blue: 0.1))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.ciano.opacity(0.45), lineWidth: 1))
            .frame(width: 38, height: 38)
    }
}

// MARK: - Le foto in chat: la pila del messaggio

/// 06:54 (il signore: «se ho scattato 4 foto e ne ho scartata una, gli arriva l'icona con 3 foto e ne legge 3»): sotto la domanda la
/// pila delle foto mandate con lei (quelle scartate dopo escono): l'ultima davanti, dietro un bordo per foto fino a tre, il numero dalla
/// seconda. Un tocco apre FOTO con quelle ancora da scegliere; tutte archiviate: il bordo è acceso e il tocco dice dove sono.
struct FotoInChat: View {
    let ids: [UUID]
    @ObservedObject private var foto = FotoOcchi.condivise

    var body: some View { let _ = RegistaTocco.conta("FotoInChat");
        let gruppo = ids.compactMap { foto.scatto($0) }
        if let ultima = gruppo.last, let a = foto.anteprima(ultima.id) {
            let archivio = gruppo.allSatisfy { $0.stato == .archivio }
            let forma = RoundedRectangle(cornerRadius: 11, style: .continuous)
            ZStack {
                if gruppo.count >= 3 { dietro(forma).offset(x: 10, y: -10).opacity(0.55) }
                if gruppo.count >= 2 { dietro(forma).offset(x: 5, y: -5) }
                Image(uiImage: a)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(forma)
                    .overlay(forma.stroke(Color.ciano.opacity(archivio ? 1 : 0.6), lineWidth: 1))
                    .shadow(color: Color.ciano.opacity(0.3), radius: 4)
            }
            .frame(width: 56, height: 56)
            .overlay(alignment: .topTrailing) {
                if gruppo.count > 1 {
                    Text("\(gruppo.count)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.ciano)
                        .padding(.horizontal, 4)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(Capsule().fill(Color(red: 0.01, green: 0.06, blue: 0.09)))
                        .overlay(Capsule().stroke(Color.ciano, lineWidth: 1))
                        .offset(x: 20, y: -17)
                }
            }
            .padding(.top, 14)
            .padding(.trailing, 22)
            .contentShape(Rectangle())
            .onTapGesture {
                Suoni.tocco()
                if let prima = gruppo.first(where: { $0.stato == .attesa }) {
                    withAnimation(.easeOut(duration: 0.22)) { foto.dallaChat = (prima.id, gruppo.map(\.id)) }
                } else if let prima = gruppo.first(where: { $0.stato == .chat }) {    // 13.9 (28): le foto mandate dalla libreria si rivedono
                    withAnimation(.easeOut(duration: 0.22)) { foto.dallaChat = (prima.id, gruppo.filter { $0.stato == .chat }.map(\.id)) }
                } else {
                    OcchiAperti.parla?("Sono nell'archivio, Sir: Sistemi, Archivio, cartella occhi.")
                }
            }
            .accessibilityLabel(gruppo.allSatisfy { $0.stato == .chat } ? (gruppo.count > 1 ? "\(gruppo.count) foto mandate" : "Foto mandata")
                                : (gruppo.count > 1 ? "\(gruppo.count) foto di Occhi" : "Foto di Occhi"))
            .accessibilityAddTraits(.isButton)
        }
    }

    private func dietro(_ forma: RoundedRectangle) -> some View {
        forma.fill(Color(red: 0.016, green: 0.07, blue: 0.1))
            .overlay(forma.stroke(Color.ciano.opacity(0.45), lineWidth: 1))
            .frame(width: 56, height: 56)
    }
}

/// FOTO aperto dalla chat: sopra la schermata, si chiude con «Chiudi» (qui non c'è la fotocamera).
struct FotoDallaChat: View {
    @ObservedObject private var foto = FotoOcchi.condivise
    var body: some View { let _ = RegistaTocco.conta("FotoDallaChat");
        if let k = foto.dallaChat {
            // 13.9 (28): le foto mandate dalla libreria si guardano soltanto (niente archivio né scarta)
            let vedi = k.ids.allSatisfy { foto.scatto($0)?.stato == .chat }
            FlussoFoto(conCamera: false, inizio: k.id, solo: k.ids, vedi: vedi) { withAnimation(.easeIn(duration: 0.16)) { foto.dallaChat = nil } }
                .transition(.opacity)
        }
    }
}

// MARK: - FOTO, il cover flow

struct FlussoFoto: View {
    /// Aperto dagli Occhi (sopra la fotocamera: finite le scelte le foto partono a JARVIS) o dalla chat: stesso FOTO, si torna con un
    /// tocco fuori dalla foto.
    let conCamera: Bool
    let inizio: UUID?
    /// Dalla chat: solo le foto di quel messaggio.
    var solo: [UUID]? = nil
    /// 13.9 (28): solo da guardare (le foto mandate dalla libreria): niente ↑ ARCHIVIO / ↓ SCARTA, di lato e il tocco come sempre.
    var vedi: Bool = false
    let chiudi: () -> Void

    @ObservedObject private var foto = FotoOcchi.condivise
    /// Le foto nel flusso: quelle da scegliere quando si apre (una che vola via resta qui finché il volo finisce).
    @State private var lista: [UUID] = []
    @State private var off: Double = 0
    @State private var off0: Double = 0
    @State private var asse: Asse = .nessuno
    @State private var dy: CGFloat = 0
    @State private var cartaSu: UUID?
    @State private var vola: (id: UUID, verso: CGFloat)?
    @State private var piena = false
    @State private var grande: UIImage?
    @State private var avviso: String?
    @State private var giroAvviso = 0
    @State private var aperto = false

    private enum Asse { case nessuno, lato, su, nulla }

    var body: some View { let _ = RegistaTocco.conta("Asse");
        VStack(spacing: 0) {
            testata
            Text("↑ ARCHIVIO")
                .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(3)
                .foregroundStyle(Color.ciano)
                .opacity(vedi ? 0 : guida(su: true))
                .padding(.top, 10)
            GeometryReader { g in palco(g.size) }
            Text("↓ SCARTA")
                .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(3)
                .foregroundStyle(Color(red: 1, green: 0.42, blue: 0.38))
                .opacity(vedi ? 0 : guida(su: false))
                .padding(.bottom, 6)
            Text(avviso ?? conto)
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.5)
                .foregroundStyle(Color.tenue)
                .lineLimit(1)
                .minimumScaleFactor(0.75)                               // 5 dic: sugli iPhone piccoli si stringe invece di tagliarsi
                .frame(minHeight: 14)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .contentTransition(.opacity)
        }
        .background(Color(red: 0.008, green: 0.03, blue: 0.047).opacity(0.95).ignoresSafeArea())
        .contentShape(Rectangle())
        // 06:48 (il signore: «quella X sembra che chiuda l'app»): niente X né «Chiudi»; il tocco fuori dalla foto (testata, scritte,
        // il vuoto intorno) torna dov'era, negli Occhi o in chat. Sulle foto decidono le foto (lì sopra c'è il loro gesto)
        .onTapGesture { Suoni.tocco(); chiudi() }
        .accessibilityAction(named: "Torna indietro") { chiudi() }
        .onAppear {
            lista = daScegliere
            guard !lista.isEmpty else { chiudi(); return }
            off = Double(inizio.flatMap { lista.firstIndex(of: $0) } ?? 0)
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.24)) { aperto = true }
            guard !vedi else { return }                    // da guardare: «salvala» / «scartala» a voce non valgono qui
            foto.flusso = { verso in
                guard lista.indices.contains(Int(off.rounded())), vola == nil else { return false }
                via(lista[Int(off.rounded())], verso: verso)
                return true
            }
            foto.muovi = { verso in                            // 4 dic: «il prossimo» (+1), «quello prima» (-1)
                guard vola == nil, !lista.isEmpty else { return false }
                piena = false
                vaiA(Int(off.rounded()) + verso)
                return true
            }
            foto.mostraGrande = { apri in                       // 4 dic: «fammelo vedere» (a tutto schermo), «fermalo» (torna)
                guard lista.indices.contains(Int(off.rounded())), vola == nil else { return false }
                if apri && !piena { caricaGrande(lista[Int(off.rounded())]) }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { piena = apri }
                return true
            }
        }
        .onDisappear { foto.flusso = nil; foto.muovi = nil; foto.mostraGrande = nil }
        // archiviata o scartata a voce da fuori (FOTO chiuso non succede; qui per sicurezza): esce anche dal flusso
        .onChange(of: daScegliere) { _, ids in
            let restano = lista.filter { ids.contains($0) || $0 == vola?.id }
            if restano.count != lista.count { lista = restano; off = min(off, Double(max(0, restano.count - 1))) }
            if lista.isEmpty { chiudi() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Foto")
    }

    /// Le foto da scegliere (dalla chat solo quelle di quel messaggio).
    private var daScegliere: [UUID] {
        if vedi { return (solo ?? []).filter { foto.scatto($0) != nil } }   // 13.9 (28): le foto mandate, nell'ordine del messaggio
        return foto.inAttesa.map(\.id).filter { solo?.contains($0) ?? true }
    }

    private var testata: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("FOTO").font(.system(size: 16, weight: .bold, design: .monospaced)).tracking(4)
                Text(vedi ? "CHAT · \(foto.conteggio(lista))" : "OCCHI · \(foto.conteggio(lista)) DA SCEGLIERE")
                    .font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(2)
                    .opacity(0.7)
                    .contentTransition(.numericText())
            }
            .foregroundStyle(Color.ciano)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var conto: String {
        lista.isEmpty ? "" : "\(min(lista.count - 1, max(0, Int(off.rounded()))) + 1) / \(lista.count)"
    }

    /// «↑ ARCHIVIO» / «↓ SCARTA»: tenui, si accendono mentre il dito porta la foto da quella parte.
    private func guida(su: Bool) -> Double {
        guard cartaSu != nil, su ? dy < 0 : dy > 0 else { return 0.35 }
        return 0.35 + 0.65 * min(1, Double(abs(dy)) / 140)
    }

    // MARK: le foto

    private func misure(_ s: CGSize) -> (w: Double, h: Double) {
        let W = Double(s.width), H = Double(s.height)
        let h = max(140, min(H * 0.7, W * 0.62 * 4 / 3, 420))
        return (h * 0.75, h)
    }

    private func palco(_ size: CGSize) -> some View {
        let (w, h) = misure(size)
        let W = Double(size.width), H = Double(size.height)
        let centro = Int(off.rounded())
        return ZStack(alignment: .topLeading) {
            // la riga di luce sotto le foto, come il Cover Flow di Digging
            LinearGradient(stops: [.init(color: Color.ciano.opacity(0), location: 0), .init(color: Color.ciano.opacity(0.75), location: 0.3),
                                   .init(color: Color.ciano.opacity(0.75), location: 0.7), .init(color: Color.ciano.opacity(0), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: max(0, W - 36), height: 1)
                .shadow(color: Color.ciano, radius: 3)
                .offset(x: 18, y: H / 2 + h / 2 + 6)
                .opacity(piena ? 0 : 1)
                .allowsHitTesting(false)
            ForEach(Array(lista.enumerated()), id: \.element) { i, id in
                let d = Double(i) - off, ad = abs(d)
                if ad <= 3.6 {
                    let alCentro = i == centro
                    let tutta = piena && alCentro
                    let ww = tutta ? W - 24 : w, hh = tutta ? H - 12 : h
                    let su = cartaSu == id ? dy : 0
                    let u = min(1, Double(abs(su)) / (h * 1.1))
                    let voloVia = vola?.id == id
                    carta(id, w: ww, h: hh, scuro: 0.45 * min(1, ad), tutta: tutta, alCentro: alCentro && vola?.id != id)
                        .modifier(EffettoFlussoFoto(d: d, cw: w))
                        .scaleEffect(CGFloat(voloVia ? 0.82 : 1 - 0.18 * u))
                        .rotationEffect(.degrees(voloVia && (vola?.verso ?? 0) > 0 ? 6 : 0))
                        .offset(y: voloVia ? (vola?.verso ?? 0) * CGFloat(h * 1.4) : su)
                        .opacity(voloVia ? 0 : (ad > 3.2 ? 0 : min(1, 3.6 - ad)) * (1 - 0.75 * u) * (piena && !alCentro ? 0 : 1))
                        .offset(x: W / 2 - ww / 2, y: H / 2 - hh / 2)
                        .zIndex(200 - (ad * 10).rounded())
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .scaleEffect(aperto ? 1 : 0.96)
        .opacity(aperto ? 1 : 0)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { segue($0, W: W, H: H, w: w, h: h) }
                .onEnded { fine($0, W: W, H: H, w: w, h: h) }
        )
        .clipped()
    }

    private func carta(_ id: UUID, w: Double, h: Double, scuro: Double, tutta: Bool, alCentro: Bool) -> some View {
        let forma = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let img = (tutta ? grande : nil) ?? foto.anteprima(id)
        let s = foto.scatto(id)
        let film = s?.eVideo == true ? foto.filmato(id) : nil
        let vista = Group {
            if let film, tutta {
                VideoIntero(url: film)                                        // 4 dic · VIDEO: a tutto schermo, con l'audio
            } else if let film, alCentro {
                AnteprimaVideo(url: film, secondi: s?.secondi ?? 3)           // al centro: i primi 3 secondi in loop, muti
            } else if let img {
                if tutta { Image(uiImage: img).resizable().scaledToFit() } else { Image(uiImage: img).resizable().scaledToFill() }
            } else { Color.black }
        }
        return vista
            .frame(width: w, height: h)
            .overlay(alignment: .bottomTrailing) {                        // 4 dic · VIDEO: la durata in ciano
                if let sec = s?.secondi, !tutta { DurataVideo(secondi: sec, misura: 13).padding(4) }
            }
            .background(Color.black)
            .overlay(Color.black.opacity(scuro))
            .clipShape(forma)
            .shadow(color: .black.opacity(0.65), radius: 18, y: 9)
            .overlay(alignment: .top) {
                if !tutta {                                           // il riflesso sotto, che sfuma
                    Group { if let img { Image(uiImage: img).resizable().scaledToFill() } else { Color.black } }
                        .frame(width: w, height: h)
                        .overlay(Color.black.opacity(scuro))
                        .clipShape(forma)
                        .scaleEffect(x: 1, y: -1)
                        .mask(LinearGradient(stops: [.init(color: .black.opacity(0.22), location: 0), .init(color: .clear, location: 0.28)],
                                             startPoint: .top, endPoint: .bottom))
                        .offset(y: h + 3)
                        .allowsHitTesting(false)
                }
            }
    }

    /// La foto sotto il dito (la più davanti fra quelle che lo contengono, anche in altezza): fuori dalle foto, niente.
    private func cartaSotto(_ p: CGPoint, W: Double, H: Double, w: Double, h: Double) -> UUID? {
        let centro = Int(off.rounded())
        var meglio: (i: Int, z: Double)?
        let P = w * 2.3
        for i in lista.indices {
            let d = Double(i) - off, ad = abs(d)
            guard ad <= 3.2 else { continue }
            if piena && i != centro { continue }
            let a = min(1, ad), sg: Double = d < 0 ? -1 : (d > 0 ? 1 : 0)
            let px = sg * (a * w * 0.64 + max(0, ad - 1) * w * 0.26), z = -(a * 0.34 + max(0, ad - 1) * 0.06) * w
            let k = P / (P - z)
            let mezzoW = piena && i == centro ? (W - 24) / 2 : w / 2 * cos(a * 62 * .pi / 180) * k
            let mezzoH = piena && i == centro ? (H - 12) / 2 : h / 2 * k
            let cx = W / 2 + px * k
            if abs(Double(p.x) - cx) <= max(6, mezzoW), abs(Double(p.y) - H / 2) <= mezzoH,
               meglio.map({ 200 - ad * 10 > $0.z }) ?? true { meglio = (i, 200 - ad * 10) }
        }
        return meglio.map { lista[$0.i] }
    }

    private func segue(_ v: DragGesture.Value, W: Double, H: Double, w: Double, h: Double) {
        guard vola == nil, !lista.isEmpty else { return }
        let dx = Double(v.translation.width), dyy = v.translation.height
        if asse == .nessuno {
            guard hypot(dx, Double(dyy)) >= 6 else { return }
            off0 = off.rounded()
            let sopra = cartaSotto(v.startLocation, W: W, H: H, w: w, h: h)
            let alCentro = sopra != nil && sopra == lista[min(lista.count - 1, Int(off.rounded()))]
            asse = abs(dx) >= abs(Double(dyy)) ? (piena ? .nulla : .lato) : (alCentro && !vedi ? .su : .nulla)
            cartaSu = asse == .su ? sopra : nil
        }
        switch asse {
        case .lato:
            // una foto alla volta («tac»): il dito sposta al massimo di una foto, qualunque sia la spinta
            let n = Double(lista.count - 1)
            let o = min(off0 + 1, max(off0 - 1, off0 - dx / (w * 0.32)))
            off = o < 0 ? o * 0.35 : (o > n ? n + (o - n) * 0.35 : o)
        case .su:
            dy = dyy
        default:
            break
        }
    }

    private func fine(_ v: DragGesture.Value, W: Double, H: Double, w: Double, h: Double) {
        defer { asse = .nessuno }
        guard vola == nil, !lista.isEmpty else { return }
        switch asse {
        case .nessuno:
            // un tocco: su una foto di lato la porta al centro; sulla foto al centro la apre a tutto schermo (un altro tocco torna);
            // fuori dalle foto torna dov'era (negli Occhi o in chat)
            guard let s = cartaSotto(v.startLocation, W: W, H: H, w: w, h: h), let i = lista.firstIndex(of: s) else { Suoni.tocco(); chiudi(); return }
            Suoni.tocco()
            if i != Int(off.rounded()) { piena = false; vaiA(i) }
            else {
                if !piena { caricaGrande(s) }
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { piena.toggle() }
            }
        case .lato:
            let dx = Double(v.translation.width), vx = Double(v.velocity.width)
            let colpo = abs(dx) > 10 && abs(vx) > 300                       // un colpetto breve vale come uno lungo
            let k0 = Int(off0)
            if dx < -w * 0.12 || (colpo && vx < 0) { vaiA(k0 + 1) }
            else if dx > w * 0.12 || (colpo && vx > 0) { vaiA(k0 - 1) }
            else { vaiA(k0) }
        case .su:
            guard let s = cartaSu else { dy = 0; return }
            let d = Double(v.translation.height), vy = Double(v.velocity.height)
            if d < -h * 0.35 || vy < -500 { via(s, verso: -1) }
            else if d > h * 0.35 || vy > 500 { via(s, verso: 1) }
            else {
                withAnimation(.spring(duration: 0.26, bounce: 0.35)) { dy = 0 }
                Task { @MainActor in try? await Task.sleep(for: .milliseconds(270)); if dy == 0 { cartaSu = nil } }
            }
        case .nulla:
            break
        }
    }

    /// 24 dic: la foto intera si decodifica fuori dallo schermo (prima nel primo fotogramma dell'apertura); intanto si apre quella piccola.
    private func caricaGrande(_ id: UUID) {
        grande = nil
        Task { @MainActor in
            let img = await foto.immagine(id)?.byPreparingForDisplay()
            let k = Int(off.rounded())
            guard piena, vola == nil, lista.indices.contains(k), lista[k] == id else { return }
            grande = img
        }
    }

    /// Porta la foto `k` al centro con la curva della tab PAGINE; quando si ferma, «tac».
    private func vaiA(_ k: Int) {
        guard !lista.isEmpty else { return }
        let a = Double(min(max(0, k), lista.count - 1))
        let cambia = abs(a - off.rounded()) > 0.01
        let durata = min(0.52, 0.22 + abs(a - off) * 0.15)
        withAnimation(.timingCurve(0.215, 0.61, 0.355, 1, duration: durata)) { off = a }
        if cambia {
            Task { @MainActor in try? await Task.sleep(for: .seconds(durata)); Suoni.tocco() }
        }
    }

    /// La foto va via: su nell'Archivio (vola in alto), giù scartata (cade). Poi le altre si stringono; finite, FOTO si chiude.
    private func via(_ id: UUID, verso: Int) {
        let ok = verso < 0 ? foto.archivia(id) : foto.scarta(id)
        guard ok else {
            withAnimation(.spring(duration: 0.26, bounce: 0.35)) { dy = 0 }
            cartaSu = nil
            return
        }
        Aptica.tocca(verso < 0 ? .medium : .light)
        // 5 dic (il signore, 03:19: «non ci viene scritto nel rullino»): la riga era lunga (col nome intero e l'anno) e si tagliava
        // proprio su «E NEL RULLINO». Ora come nel mockup: «ARCHIVIO › OCCHI · 5 DIC 03.19.10 · E NEL RULLINO»
        let nome = foto.scatto(id).map { FotoOcchi.breve($0.quando) }
        let video = foto.scatto(id)?.eVideo == true
        mostra(verso < 0 ? "ARCHIVIO › OCCHI · \(nome ?? "")\(video ? " · E NEL RULLINO" : "")" : (video ? "SCARTATO" : "SCARTATA"))
        withAnimation(.timingCurve(0.4, 0, 0.6, 1, duration: 0.26)) { vola = (id, CGFloat(verso)) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(270))
            let i = lista.firstIndex(of: id) ?? 0
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                lista.removeAll { $0 == id }
                vola = nil; dy = 0; cartaSu = nil; piena = false; grande = nil
                off = min(off, Double(max(0, lista.count - 1)))
            }
            if lista.isEmpty {
                // scelte tutte: quelle non scartate partono adesso a JARVIS, in un solo messaggio (dalla chat erano già partite)
                if conCamera { foto.sceltaFinita?() }
                try? await Task.sleep(for: .milliseconds(200))
                chiudi()
                return
            }
            vaiA(min(i, lista.count - 1))
        }
    }

    private func mostra(_ t: String) {
        giroAvviso += 1
        let mio = giroAvviso
        withAnimation(.easeOut(duration: 0.2)) { avviso = t }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            guard mio == giroAvviso else { return }
            withAnimation(.easeOut(duration: 0.2)) { avviso = nil }
        }
    }
}

// MARK: - 4 dic · VIDEO: l'anteprima che gira, la durata, il video intero

/// I primi 3 secondi (o meno, se il video è più corto) in loop, senza audio: nella pila sopra CERCA e sulla carta al centro di FOTO.
struct AnteprimaVideo: UIViewRepresentable {
    let url: URL
    let secondi: Double
    func makeUIView(context: Context) -> VistaGiraVideo { VistaGiraVideo(url: url, secondi: min(3, max(0.5, secondi))) }
    func updateUIView(_ v: VistaGiraVideo, context: Context) {}
    static func dismantleUIView(_ v: VistaGiraVideo, coordinator: ()) { v.ferma() }
}

final class VistaGiraVideo: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private let lettore = AVQueuePlayer()
    private var giro: AVPlayerLooper?

    init(url: URL, secondi: Double) {
        super.init(frame: .zero)
        let strato = layer as? AVPlayerLayer
        strato?.player = lettore
        strato?.videoGravity = .resizeAspectFill
        lettore.isMuted = true
        lettore.preventsDisplaySleepDuringVideoPlayback = false
        giro = AVPlayerLooper(player: lettore, templateItem: AVPlayerItem(url: url),
                              timeRange: CMTimeRange(start: .zero, duration: CMTime(seconds: secondi, preferredTimescale: 600)))
        lettore.play()
    }
    required init?(coder: NSCoder) { nil }
    func ferma() { lettore.pause(); giro?.disableLooping(); giro = nil }
}

/// Il video a tutto schermo in FOTO, con l'audio (un tocco torna alla carta).
struct VideoIntero: View {
    let url: URL
    @State private var lettore: AVPlayer?
    var body: some View { let _ = RegistaTocco.conta("VideoIntero");
        VideoPlayer(player: lettore)
            .onAppear { let p = AVPlayer(url: url); lettore = p; p.play() }
            .onDisappear { lettore?.pause(); lettore = nil }
    }
}

/// La durata del video in ciano, in basso a destra (come nell'anteprima della chat).
struct DurataVideo: View {
    let secondi: Double
    let misura: CGFloat
    var body: some View { let _ = RegistaTocco.conta("DurataVideo");
        Text(VideoBreve.durata(secondi))
            .font(.system(size: misura, weight: .bold, design: .monospaced))
            .foregroundStyle(Color.ciano)
            .shadow(color: .black, radius: 2)
            .padding(.trailing, 2).padding(.bottom, 1)
    }
}

/// Il Cover Flow di FOTO (come Digging di Vinyl Hustler): la foto `d` posti dal centro va di lato, indietro e gira di 62° attorno
/// al suo asse, con la prospettiva centrata sulla foto. `d` si anima: lo scorrimento è fluido.
nonisolated private struct EffettoFlussoFoto: GeometryEffect {
    var d: Double
    let cw: Double

    var animatableData: Double {
        get { d }
        set { d = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let ad = abs(d), a = min(1, ad), sg: Double = d < 0 ? -1 : (d > 0 ? 1 : 0)
        let x = sg * (a * cw * 0.64 + max(0, ad - 1) * cw * 0.26)
        let rot = -sg * a * 62 * .pi / 180
        let z = -(a * 0.34 + max(0, ad - 1) * 0.06) * cw
        let mx = Double(size.width) / 2, my = Double(size.height) / 2
        var m = CATransform3DMakeTranslation(-mx, -my, 0)
        m = CATransform3DConcat(m, CATransform3DMakeRotation(rot, 0, 1, 0))
        m = CATransform3DConcat(m, CATransform3DMakeTranslation(x, 0, z))
        var prospettiva = CATransform3DIdentity
        prospettiva.m34 = -1 / (cw * 2.3)
        m = CATransform3DConcat(m, prospettiva)
        m = CATransform3DConcat(m, CATransform3DMakeTranslation(mx, my, 0))
        return ProjectionTransform(m)
    }
}
#endif
