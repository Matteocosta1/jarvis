#if os(iOS)
import Foundation
import CoreGraphics
import SwiftUI
import UIKit
import Combine
import Photos
import WebKit
import MusicKit
import CoreLocation
import MapKit

// MARK: - 14.0 (29) · IL TRASCINAMENTO DALLA TAB BASSA ALLA 3V (8 dic, il signore: «tengo premuto sulle sezioni della tab bassa e le
// trascino nella tab alta… la solita cosa olografica»; «rimane della stessa dimensione… quando è zoomata è della dimensione della tab
// zoomata»; «permettimi di lanciarla… fluida, reattiva, col feedback aptico quando la prendo e quando la lancio»; «dove la lascio lì si
// apre, non attirata in alto a sinistra»). Come la pagina di prova «JARVIS · Trascina» (mockup approvato, versione 1796717055-a29d).
// Una carta tenuta ferma 0,45 s si aggancia (due colpi) e diventa un ologramma grande quanto la carta, sotto il dito; la 3V si accende
// (se non c'era compare); lasciata sopra si scioglie lì, lanciata prosegue con la velocità del dito e rallenta: se la corsa incrocia la
// 3V ci entra, se no torna alla carta. Entrata: la sezione si chiude e la sua scheda (il piccolo ologramma e i dati) resta nella 3V,
// fissata. Tenuta ferma e lasciata: fissa la tab bassa, come prima.

/// La scheda di una sezione nella 3V: il piccolo ologramma (ritaglio della sua miniatura) e i dati che la sezione dice a JARVIS.
struct SchedaTab: Equatable {
    let sezione: String
    /// 14.0 (31): la sezione aperta di cui è la scheda (resta aperta dietro: si riapre, torna carta, si chiude da qui).
    var voce: UUID? = nil
    let immagine: UIImage?
    /// La pagina intera della sezione (la sua miniatura): l'ologramma del ritorno nella tab bassa.
    var pagina: UIImage? = nil
    let grande: String
    let piccole: [String]
    /// 14.0 (31) · FOTO: le ultime foto e gli ultimi video del rullino (un tocco: il visore; i video si guardano lì).
    var media: [MediaFilo] = []
    /// 14.0 (31) · BROWSER: il video di YouTube che stava guardando, da dove era arrivato.
    var youtube: VideoTab? = nil

    /// I testi della scheda dalla riga che la sezione manda alla regia: il primo grande, fino a tre sotto. Nil: non ne manda.
    static func testi(_ stato: String?) -> (grande: String, piccole: [String])? {
        var t = (stato ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("Sezione ") {
            if let punto = t.range(of: ". ") { t = String(t[punto.upperBound...]) } else { t = "" }
        }
        let pezzi: [String] = t.components(separatedBy: " · ")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.lowercased().hasPrefix("scheda ") }
            .map { (p: String) -> String in p.prefix(1).uppercased() + p.dropFirst() }
        guard let primo = pezzi.first else { return nil }
        return (String(primo.prefix(90)), pezzi.dropFirst().prefix(3).map { String($0.prefix(140)) })
    }

    /// Dalla riga che la sezione manda alla regia («Sezione Meteo. luogo: Milano · adesso 14°…»): il primo pezzo grande, i
    /// successivi sotto. Le sezioni che non la mandano mostrano il loro ologramma e il nome.
    static func di(sezione: String, voce: UUID?, immagine: UIImage?, stato: String?) -> SchedaTab {
        let mini: UIImage? = immagine.map { ritaglio($0, sezione: sezione) }
        guard let t = testi(stato) else {
            // 14.0 (36) (il signore, 10 dic: «non capisco perché ci sia scritto sta roba»): era un testo provvisorio; senza dati la
            // scheda ha il suo nome e basta
            return SchedaTab(sezione: sezione, voce: voce, immagine: mini, pagina: immagine, grande: sezione, piccole: [])
        }
        return SchedaTab(sezione: sezione, voce: voce, immagine: mini, pagina: immagine, grande: t.grande, piccole: t.piccole)
    }

    /// 14.0 (31) · FOTO: le ultime `n` del rullino (foto e video, dalla più recente). Vuoto senza il permesso delle foto.
    static func ultimeDelRullino(_ n: Int) -> [MediaFilo] {
        let stato = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard stato == .authorized || stato == .limited else { return [] }
        let o = PHFetchOptions()
        o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        o.fetchLimit = n
        o.predicate = NSPredicate(format: "mediaType == %d || mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
        var out: [MediaFilo] = []
        PHAsset.fetchAssets(with: o).enumerateObjects { a, _, _ in
            out.append(MediaFilo(id: a.localIdentifier, secondi: a.mediaType == .video ? a.duration : nil))
        }
        return out
    }

    /// Dove sta l'ologramma dentro la miniatura (240 × 519) di ogni sezione: gli stessi ritagli della pagina di prova.
    private static let ritagli: [String: CGRect] = [
        "foto": CGRect(x: 16, y: 142, width: 208, height: 108), "serata": CGRect(x: 12, y: 262, width: 220, height: 150),
        "bea": CGRect(x: 16, y: 100, width: 208, height: 130), "browser": CGRect(x: 20, y: 190, width: 200, height: 130),
        "confidente": CGRect(x: 16, y: 128, width: 208, height: 130), "cucina": CGRect(x: 16, y: 150, width: 208, height: 130),
        "impostazioni": CGRect(x: 10, y: 150, width: 220, height: 90), "lidar": CGRect(x: 16, y: 140, width: 208, height: 82),
        "profiler": CGRect(x: 16, y: 150, width: 208, height: 150), "ricordi": CGRect(x: 16, y: 100, width: 208, height: 150),
        "satellite": CGRect(x: 16, y: 92, width: 208, height: 148), "scanner": CGRect(x: 10, y: 160, width: 220, height: 170),
        "sentinella": CGRect(x: 10, y: 400, width: 220, height: 100), "shazam": CGRect(x: 16, y: 80, width: 208, height: 170),
        "social": CGRect(x: 10, y: 170, width: 220, height: 80), "studio": CGRect(x: 16, y: 200, width: 208, height: 130),
        "trainer": CGRect(x: 40, y: 165, width: 160, height: 165), "travel": CGRect(x: 10, y: 160, width: 220, height: 90),
        "wiretap": CGRect(x: 40, y: 235, width: 160, height: 80), "occhi": CGRect(x: 16, y: 380, width: 208, height: 120),
        "messaggi": CGRect(x: 118, y: 128, width: 114, height: 80),
        // 24 dic: qui l'ologramma è più basso e sotto ha subito i suoi tre tasti: il ritaglio di riserva li prendeva dentro
        "workshop": CGRect(x: 44, y: 77, width: 152, height: 105), "obiettivi": CGRect(x: 50, y: 86, width: 139, height: 97),
    ]

    /// La chiave della sua riga nella 3V (Filo.mostraScheda).
    var chiave: String { "scheda:" + Regia.chiave(sezione) }

    static func ritaglio(_ img: UIImage, sezione: String) -> UIImage {
        guard let cg = img.cgImage else { return img }
        let r: CGRect = ritagli[sezione.lowercased()] ?? CGRect(x: 16, y: 86, width: 208, height: 130)
        let k = CGFloat(cg.width) / 240
        guard let c = cg.cropping(to: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k)) else { return img }
        return UIImage(cgImage: c, scale: img.scale, orientation: img.imageOrientation)
    }
}

/// 14.0 (31) · BROWSER: il video di YouTube che stava guardando (e da che secondo riprende nella 3V).
struct VideoTab: Equatable {
    let id: String
    let titolo: String
    let da: Double
}

/// 14.0 (31) · il video di YouTube aperto adesso nel Browser (il suo lettore): quando il Browser va nella 3V, il video riparte lì da
/// dove era (il signore, 8 dic: «mi riparte dal video di YouTube e io lo posso cliccare e andare avanti»).
@MainActor
final class VideoInCorso {
    static let condiviso = VideoInCorso()
    private(set) var id: String?
    private(set) var titolo = ""
    private weak var web: WKWebView?

    func segna(id: String, titolo: String, web: WKWebView) {
        self.id = id; self.titolo = titolo; self.web = web
        VideoInCorso.ricorda(VideoTab(id: id, titolo: titolo, da: 0))           // 15.0 (3): l'ultimo guardato
    }

    /// Il video e il secondo a cui è arrivato; il lettore del Browser si ferma (riparte nella 3V).
    func prendi() async -> VideoTab? {
        guard let id, let web else { return nil }
        let t = (try? await web.evaluateJavaScript("(player && player.getCurrentTime) ? player.getCurrentTime() : 0")) as? Double ?? 0
        _ = try? await web.evaluateJavaScript("cmd('pausa')")
        let v = VideoTab(id: id, titolo: titolo, da: max(0, t))
        VideoInCorso.ricorda(v)                                                 // 15.0 (3): RIPRENDI riparte da qui
        return v
    }

    /// 15.0 (3) (il signore, 11 dic 02:49: «il browser è vuoto… metterei di guardare qualcosa su YouTube»; scelta «YouTube»): l'ultimo
    /// video guardato nel Browser, per la sua scheda nella tab alta (titolo, quando, RIPRENDI). Sta sul telefono: nessuna chiamata.
    /// Il secondo da cui riprende si segna quando il video passa nella tab alta; aperto e chiuso nel Browser, riparte dall'inizio.
    struct Ultimo {
        let video: VideoTab
        let quando: Date
    }
    private static let chiaveUltimo = "browserUltimoVideo"
    static func ricorda(_ v: VideoTab) {
        UserDefaults.standard.set(["id": v.id, "titolo": v.titolo, "da": v.da, "quando": Date().timeIntervalSince1970], forKey: chiaveUltimo)
    }
    static var ultimo: Ultimo? {
        guard let d = UserDefaults.standard.dictionary(forKey: chiaveUltimo), let id = d["id"] as? String, !id.isEmpty else { return nil }
        let video = VideoTab(id: id, titolo: (d["titolo"] as? String) ?? "", da: (d["da"] as? Double) ?? 0)
        return Ultimo(video: video, quando: Date(timeIntervalSince1970: (d["quando"] as? Double) ?? 0))
    }
}

/// 15.0 (3) (il signore, 11 dic 02:52: «Studio e Social… non ci possiamo inventare niente, neanche dei dati?»; scelte «Progetti» e
/// «Numeri»): le righe delle loro schede nella tab alta, lette dai file che le due pagine salvano già sull'iPhone. Nessuna chiamata,
/// nessun costo. Esempio: Studio «Portachiavi KR» · «4 progetti · ultimo ieri 22:40»; Social «12,4K follower» · «@kingrusto · +38 in
/// 7 giorni» · «Ultimo post · ♥ 1.240 · 86 commenti». I numeri sono quelli dell'ultima apertura di Social.
nonisolated enum SchedeLocali {
    struct Riga: Equatable, Sendable {
        let grande: String
        let piccole: [String]
    }

    private static func file(_ nome: String) -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent(nome)
    }

    /// Studio: il progetto salvato per ultimo e quanti sono (l'archivio dello Studio, studio-archivio.json).
    static func studio() -> Riga {
        guard let u = file("studio-archivio.json"), let d = try? Data(contentsOf: u),
              let archivio = try? JSONDecoder().decode([String: String].self, from: d),
              let j = archivio["jarvisStudioArchivio1"]?.data(using: .utf8),
              let o = (try? JSONSerialization.jsonObject(with: j)) as? [String: Any],
              let progetti = o["progetti"] as? [[String: Any]], !progetti.isEmpty else { return Riga(grande: "Nessun progetto", piccole: []) }
        let data = { (p: [String: Any]) -> Double in (p["data"] as? NSNumber)?.doubleValue ?? 0 }
        let ultimo = progetti.max { data($0) < data($1) } ?? progetti[0]
        let nome = (ultimo["nome"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Progetto"
        var riga = progetti.count == 1 ? "1 progetto" : "\(progetti.count) progetti"
        let t = data(ultimo)
        if t > 0 { riga += " · ultimo " + quando(Date(timeIntervalSince1970: t > 1e11 ? t / 1000 : t)) }   // la pagina li data in millisecondi
        return Riga(grande: nome, piccole: [riga])
    }

    /// Social: i follower, i nuovi in 7 giorni e l'ultimo post, dall'ultimo stato buono di Instagram (social-stato.json).
    static func social() -> Riga {
        guard let u = file("social-stato.json"), let d = try? Data(contentsOf: u),
              let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let p = o["profilo"] as? [String: Any] else { return Riga(grande: "Instagram", piccole: ["I numeri arrivano aprendo Social"]) }
        var prima = (p["username"] as? String).map { "@" + $0 } ?? ""
        if let numeri = (o["report"] as? [String: Any])?["numeri"] as? [[Any]], let f = numeri.first, f.count > 2,
           let nuovi = f[2] as? String, nuovi.hasSuffix("in 7 giorni") {
            prima += prima.isEmpty ? nuovi : " · " + nuovi
        }
        var piccole: [String] = prima.isEmpty ? [] : [prima]
        if let m = (o["media"] as? [[String: Any]])?.first {                   // il più recente (Instagram li dà dal più nuovo)
            let like = (m["like"] as? NSNumber)?.intValue ?? 0, comm = (m["comm"] as? NSNumber)?.intValue ?? 0
            piccole.append("Ultimo post · ♥ \(numero(like)) · \(numero(comm)) \(comm == 1 ? "commento" : "commenti")")
        }
        return Riga(grande: "\((p["followerTesto"] as? String) ?? "—") follower", piccole: piccole)
    }

    /// Social, COM'È ANDATA (scelta del signore, 11 dic 03:21): il riassunto dei 7 giorni dell'ultimo stato salvato (lo scrive la
    /// funzione «social» del cervello: copertura, follower, interazioni, il post più visto). Nessuna chiamata.
    static func riassuntoSocial() -> String? {
        guard let u = file("social-stato.json"), let d = try? Data(contentsOf: u),
              let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let r = (o["report"] as? [String: Any])?["riassunto"] as? String, !r.isEmpty else { return nil }
        return r
    }

    /// «oggi 14:20», «ieri 22:40», «10 dic».
    static func quando(_ d: Date) -> String {
        let c = Calendar.current, f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = c.isDateInToday(d) || c.isDateInYesterday(d) ? "HH:mm" : "d MMM"
        return (c.isDateInToday(d) ? "oggi " : c.isDateInYesterday(d) ? "ieri " : "") + f.string(from: d)
    }

    private static func numero(_ n: Int) -> String {
        n.formatted(.number.locale(Locale(identifier: "it_IT")))
    }
}

/// La pagina presa: dove sta, cosa fa, dove va. Lo strato (StratoTrascina) la disegna a ogni fotogramma.
@MainActor
final class Trascina: ObservableObject {
    static let condiviso = Trascina()

    /// C'è una pagina in mano (o in volo): lo strato disegna.
    @Published private(set) var attiva = false
    /// La carta che è diventata ologramma: nella tab bassa resta un'ombra.
    @Published private(set) var fantasma: UUID?
    private(set) var immagine: UIImage?
    private(set) var misura: CGSize = .zero
    /// 14.0 (30) (il signore, 17:11: «cerca di fluidificarlo il più possibile»): il bordo di luce e il bagliore, fotografati una volta
    /// quando la pagina si prende (per misura): in volo si sposta una foto, non si ridisegnano ombra e sfocatura a ogni fotogramma.
    private(set) var alone: UIImage?
    private var aloni: [String: UIImage] = [:]
    static let margineAlone: CGFloat = 26

    /// 14.0 (31): su (dalla tab bassa alla 3V) o giù (il ritorno: dalla 3V alla tab bassa, la scheda torna carta).
    enum Verso { case su, giu }
    private(set) var verso: Verso = .su
    /// Le sezioni che stanno nella 3V e la chiave della loro riga (per toglierle quando si aprono, si chiudono o tornano giù).
    private(set) var in3V: [UUID: String] = [:]
    /// Dove stanno le loro schede nella 3V (le misura la 3V): da lì parte il ritorno a voce («giù il meteo»).
    var rettSchede: [UUID: CGRect] = [:]

    private var nome = ""
    private var voce: UUID?
    private var indice = 0
    private var totale = 0
    private var chiudiSezione: ((UUID) -> Void)?
    private var dito: CGPoint = .zero
    private var inizio: CGPoint = .zero
    private var scarto: CGSize = .zero
    private var casa: CGPoint = .zero
    private var nata = Date()
    private var mosso = false
    private var sopra = false
    private var eraAperta = false
    /// 14.0 (31): il ritorno col dito parte senza sapere dov'è il dito (la pressione lunga non lo dice): al primo movimento
    /// l'ologramma si aggancia al dito lì dove si trova, senza saltare.
    private var agganciaAlDito = false

    private enum Fase {
        case dito
        case vola(da: CGPoint, a: CGPoint, t0: Date, durata: Double)
        case scioglie(da: CGPoint, t0: Date)
        case torna(da: CGPoint, a: CGPoint, t0: Date)
    }
    private var fase: Fase = .dito

    struct Vista {
        var pos: CGPoint
        var scala: CGFloat
        var luce: Double
        var opacita: Double
    }

    /// Agganciata: la carta `centro` (coordinate della finestra, già della misura della tab, anche ingrandita) sotto il `dito`.
    func prendi(voce v: UUID, nome n: String, immagine im: UIImage?, centro: CGPoint, misura m: CGSize, dito d: CGPoint,
                indice i: Int, totale t: Int, chiudi: @escaping (UUID) -> Void) {
        guard !attiva else { return }
        voce = v
        nome = n
        immagine = im
        misura = m
        alone = aloneDi(m)
        dito = d
        inizio = d
        scarto = CGSize(width: centro.x - d.x, height: centro.y - d.y)
        casa = centro
        indice = i
        totale = t
        chiudiSezione = chiudi
        nata = Date()
        mosso = false
        sopra = false
        fase = .dito
        verso = .su
        agganciaAlDito = false
        let filo = Filo.condiviso
        eraAperta = filo.aperta
        if !eraAperta { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita)) { _ = filo.richiama(muto: true) } }
        filo.bersaglio = 1
        fantasma = v
        attiva = true
        Aptica.presaTab()
    }

    /// 14.0 (31) · IL RITORNO (il signore, 8 dic 17:27: «le tieni premute, le prendi e le lanci nella tab bassa e ritornano
    /// miniature»): la scheda `s` della 3V tenuta ferma 0,35 s diventa l'ologramma della sua pagina, grande quanto una carta della
    /// tab bassa (anche pizzicata), sotto il dito; la tab bassa si apre (se non c'era) e si accende.
    func prendiGiu(_ s: SchedaTab, centro: CGPoint, dito d: CGPoint?) {
        guard !attiva, let v = s.voce else { return }
        let p = Pagine.condivisa
        verso = .giu
        voce = v
        nome = s.sezione
        immagine = s.pagina ?? s.immagine
        misura = p.misuraCarta
        alone = aloneDi(misura)
        dito = d ?? centro
        inizio = dito
        scarto = .zero
        agganciaAlDito = d == nil
        casa = centro
        nata = Date()
        mosso = false
        sopra = false
        fase = .dito
        eraAperta = p.su
        if !eraAperta { Task { _ = await Regia.condivisa.esegui(["azione": "pagineapri"]) } }
        p.bersaglio = 1
        fantasma = v
        attiva = true
        Aptica.presaTab()
    }

    /// Il dito si muove: l'ologramma lo segue uno a uno; sopra la tab d'arrivo lei si accende di più (e un tocco leggero).
    func segui(_ p: CGPoint) {
        guard attiva, case .dito = fase else { return }
        if agganciaAlDito {                                                // resta dov'è: da qui in poi segue il dito
            agganciaAlDito = false
            scarto = CGSize(width: dito.x + scarto.width - p.x, height: dito.y + scarto.height - p.y)
            inizio = p
        }
        dito = p
        if hypot(p.x - inizio.x, p.y - inizio.y) > 10 { mosso = true }
        let s = sopraArrivo(p)
        guard s != sopra else { return }
        sopra = s
        accendi(s ? 2 : 1)
        if s { Aptica.sopraTab() }
    }

    /// La tab d'arrivo: si accende (1), di più (2), il lampo dell'arrivo (3), spenta (0).
    private func accendi(_ n: Int) {
        if verso == .su { Filo.condiviso.bersaglio = n } else { Pagine.condivisa.bersaglio = n }
    }

    /// Il dito si alza (`velocita` in punti al secondo, nella finestra).
    func lascia(dito p: CGPoint, velocita v: CGSize) {
        guard attiva, case .dito = fase else { return }
        dito = p
        let pos = CGPoint(x: p.x + scarto.width, y: p.y + scarto.height)
        let sp = Double(hypot(v.width, v.height)) / 1000                     // punti al millisecondo
        let dentro = sopraArrivo(p)
        if !mosso && !dentro { torna(da: pos, fissa: verso == .su); return }   // tenuta ferma: fissa la tab bassa, come prima
        if sp > 0.4 { Aptica.lancioTab(); lancia(da: pos, v: v, sp: sp, dentro: dentro); return }
        if dentro { sciogli(da: pos) } else { torna(da: pos, fissa: false) }
    }

    /// 14.0 (30) · «lanciala nella tab»: appena agganciata (il lampo si vede), parte verso il centro della 3V alla velocità di un
    /// lancio deciso, e ci entra come lanciata col dito. La 3V appena richiamata: si aspetta che abbia il suo posto.
    func lanciaVerso3V() {
        guard attiva, case .dito = fase else { return }
        let da = CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height)
        let filo = Filo.condiviso
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(filo.rettScheda.width > 20 ? 180 : 420))
            guard self.attiva, case .dito = self.fase else { return }
            let r = filo.rettScheda
            guard filo.aperta, r.width > 20 else { self.torna(da: da, fissa: false); return }
            let verso = CGPoint(x: r.midX - da.x, y: r.midY - da.y)
            let n = max(1, hypot(verso.x, verso.y))
            Aptica.lancioTab()
            self.lancia(da: da, v: CGSize(width: verso.x / n * 2400, height: verso.y / n * 2400), sp: 2.4, dentro: false)
        }
    }

    /// Interrotta (il pizzico): torna alla sua carta.
    func annulla() {
        guard attiva, case .dito = fase else { return }
        torna(da: CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height), fissa: false)
    }

    /// Dove sta adesso (lo legge lo strato a ogni fotogramma).
    func vista(_ ora: Date) -> Vista {
        switch fase {
        case .dito:
            let colpo = 1 - Trascina.esce(min(1, ora.timeIntervalSince(nata) / 0.22))     // l'aggancio: un lampo che si spegne
            return Vista(pos: CGPoint(x: dito.x + scarto.width, y: dito.y + scarto.height), scala: 1 + 0.05 * CGFloat(colpo), luce: 0.4 * colpo, opacita: 1)
        case let .vola(da, a, t0, durata):
            let e = Trascina.esce(min(1, ora.timeIntervalSince(t0) / durata))
            return Vista(pos: Trascina.fra(da, a, e), scala: 1, luce: 0, opacita: 1)
        case let .scioglie(da, t0):
            let u = min(1, ora.timeIntervalSince(t0) / 0.19), e = 1 - (1 - u) * (1 - u)
            return Vista(pos: da, scala: 1 + 0.07 * CGFloat(e), luce: 0.5 * e, opacita: 1 - e)
        case let .torna(da, a, t0):
            let u = min(1, ora.timeIntervalSince(t0) / 0.26)
            return Vista(pos: Trascina.fra(da, a, Trascina.esce(u)), scala: 1, luce: 0, opacita: u < 0.7 ? 1 : 1 - (u - 0.7) / 0.3)
        }
    }

    // MARK: le sezioni nella 3V (14.0 (31): restano aperte; una sezione sta in un posto solo)

    /// Tocco sull'ologramma della scheda: la sezione si apre davanti e la scheda lascia la 3V.
    func apriDalla3V(_ s: SchedaTab) {
        guard let v = s.voce else { return }
        Suoni.tocco()                                                      // come il tocco su una riga della 3V
        if let voce = Regia.condivisa.pila?.voci.first(where: { $0.id == v }) { MiniSezioni.partitaDallaTabAlta(voce) }   // 15.0 (2)
        lascia3V(v)
        Pagine.condivisa.apriPagina?(v)
    }

    /// Swipe a sinistra sulla scheda (il signore, 9 dic 03:57): via dalla 3V e la sezione si chiude. La carta non torna nella tab
    /// bassa (la sezione esce dall'elenco e basta).
    func chiudiDalla3V(_ v: UUID) {
        if let voce = Regia.condivisa.pila?.voci.first(where: { $0.id == v }) {
            MiniSezioni.condivise.dallaTabAlta.remove(Regia.chiave(voce.nomeVisto))   // 15.0 (2): chiusa davvero, non torna
        }
        let k = in3V[v]
        siChiudono([v])
        if let k { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { _ = Filo.condiviso.togli(k) } }
        Pagine.condivisa.chiudiPagina?(v)
    }

    /// Le sezioni `voci` si chiudono con la loro scheda (lo swipe sull'argomento): la 3V le lascia, ma non tornano carte.
    func siChiudono(_ voci: [UUID]) {
        for v in voci { in3V[v] = nil; rettSchede[v] = nil }
    }

    /// La scheda della sezione `v` lascia la 3V (la carta torna nella tab bassa, se la sezione è ancora aperta).
    func lascia3V(_ v: UUID) {
        if let k = in3V[v] { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { _ = Filo.condiviso.togli(k) } }
        dimentica(v)
    }

    /// Le schede ancora nella 3V sono `qui` (lo dice la 3V a ogni cambio): le altre sono state tolte (a voce, svuotata, mandata
    /// via) e le loro sezioni tornano carte.
    func restano(_ qui: Set<UUID>) {
        for v in Array(in3V.keys) where !qui.contains(v) { dimentica(v) }
    }

    private func dimentica(_ v: UUID) {
        guard in3V[v] != nil else { return }
        in3V[v] = nil
        rettSchede[v] = nil
        Pagine.condivisa.in3V.remove(v)
    }

    /// Tutte le sezioni della 3V la lasciano: tornano carte (la 3V va via o si svuota) o si chiudono («chiudi la tab»).
    func liberaTutte(chiudendo: Bool) {
        for v in Array(in3V.keys) { if chiudendo { chiudiDalla3V(v) } else { lascia3V(v) } }
    }

    /// Le sezioni aperte e quella davanti sono cambiate (aperta a voce, chiusa altrove): chi non è più aperta, o è venuta davanti,
    /// lascia la 3V. Così «apri il meteo» e «chiudi il meteo» valgono anche quando il Meteo è nella 3V.
    func allinea(aperte: Set<UUID>, davanti: UUID?) {
        // 15.0 (2): venuta davanti dalla 3V (un tasto della scheda, «apri»): con la fotocamera, quando la si lascia ci torna
        if let d = davanti, in3V[d] != nil, let voce = Regia.condivisa.pila?.voci.first(where: { $0.id == d }) {
            MiniSezioni.partitaDallaTabAlta(voce)
        }
        for v in Array(in3V.keys) where !aperte.contains(v) || davanti == v { lascia3V(v) }
        let p = Pagine.condivisa
        if !p.in3V.isSubset(of: aperte) { p.in3V.formIntersection(aperte) }   // le chiuse dalla 3V: via anche da qui
    }

    /// 14.0 (31) · «giù il meteo» (o «rimandalo giù»: l'ultima arrivata): la scheda parte dalla 3V e vola nella tab bassa.
    func giuAVoce(_ nome: String) -> Bool {
        guard !attiva else { return false }
        let filo = Filo.condiviso
        let schede: [SchedaTab] = filo.argomenti.filter { !$0.nascosto }.flatMap(\.righe).compactMap(\.scheda).filter { $0.voce != nil }
        let k = Regia.chiave(nome)
        guard let s = k.isEmpty ? schede.first : schede.first(where: { Regia.chiave($0.sezione) == k }), let v = s.voce,
              let r = rettSchede[v] else { return false }
        prendiGiu(s, centro: CGPoint(x: r.midX, y: r.midY), dito: CGPoint(x: r.midX, y: r.midY))
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Pagine.condivisa.rett.width > 20 ? 200 : 460))
            guard self.attiva, case .dito = self.fase else { return }
            let t = Pagine.condivisa.rett
            guard Pagine.condivisa.su, t.width > 20 else { self.torna(da: CGPoint(x: r.midX, y: r.midY), fissa: false); return }
            let da = CGPoint(x: r.midX, y: r.midY), dir = CGPoint(x: t.midX - da.x, y: t.midY - da.y)
            let n = max(1, hypot(dir.x, dir.y))
            Aptica.lancioTab()
            self.lancia(da: da, v: CGSize(width: dir.x / n * 2400, height: dir.y / n * 2400), sp: 2.4, dentro: false)
        }
        return true
    }

    // MARK: dentro

    /// Il dito è sopra la tab d'arrivo (la 3V all'andata, la tab bassa al ritorno).
    private func sopraArrivo(_ p: CGPoint) -> Bool {
        guard verso == .giu else { return sopra3V(p) }
        let pg = Pagine.condivisa, r = pg.rett
        guard pg.su, r.width > 20 else { return false }
        return r.insetBy(dx: -18, dy: -18).contains(p)
    }

    private func sopra3V(_ p: CGPoint) -> Bool {
        let filo = Filo.condiviso, r = filo.rettScheda
        guard filo.aperta, r.width > 20 else { return false }
        let alta = max(r.height, 120 * filo.scalaVista)
        return CGRect(x: r.minX - 18, y: r.minY - 18, width: r.width + 36, height: alta + 42).contains(p)
    }

    /// Lanciata: prosegue con la velocità del dito e rallenta. Se la corsa incrocia la 3V ci entra (e si scioglie dove arriva).
    private func lancia(da: CGPoint, v: CGSize, sp: Double, dentro: Bool) {
        let n = max(0.001, hypot(v.width, v.height))
        let dir = CGPoint(x: v.width / n, y: v.height / n)
        let filo = Filo.condiviso
        let r = (verso == .su ? filo.rettScheda : Pagine.condivisa.rett).insetBy(dx: 18, dy: 18)
        let aperta = verso == .su ? filo.aperta : Pagine.condivisa.su
        var arrivo: CGPoint?
        if dentro {
            let k = CGFloat(min(30, sp * 40))
            arrivo = CGPoint(x: da.x + dir.x * k, y: da.y + dir.y * k)
        } else if aperta, !r.isNull, r.width > 0, r.height > 0 {
            var k: CGFloat = 0
            while k <= 760 {
                let q = CGPoint(x: da.x + dir.x * k, y: da.y + dir.y * k)
                if r.contains(q) { arrivo = CGPoint(x: q.x + dir.x * 22, y: q.y + dir.y * 22); break }
                k += 4
            }
        }
        let entra = arrivo != nil
        if entra { accendi(2) }
        let schermo: CGRect = FasciaAlta.finestra?.bounds ?? CGRect(x: 0, y: 0, width: 390, height: 844)
        let libera = CGFloat(min(520, sp * 300))
        let a: CGPoint = arrivo ?? CGPoint(x: max(20, min(schermo.width - 20, da.x + dir.x * libera)),
                                          y: max(70, min(schermo.height - 50, da.y + dir.y * libera)))
        let dist = Double(hypot(a.x - da.x, a.y - da.y))
        let durata = max(0.14, min(0.43, 3 * dist / max(0.3, sp) / 1000))   // parte alla velocità del dito
        fase = .vola(da: da, a: a, t0: Date(), durata: durata)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(durata * 1000)))
            guard self.attiva else { return }
            if entra { self.sciogli(da: a) } else { self.torna(da: a, fissa: false) }
        }
    }

    /// Si scioglie nella luce dove si trova ed entra nella 3V.
    private func sciogli(da: CGPoint) {
        fase = .scioglie(da: da, t0: Date())
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(190))
            if self.verso == .giu { self.arrivataGiu() } else { self.arrivata() }
        }
    }

    /// Dentro: la scheda della sezione nella 3V (fissata); la sezione resta aperta e la sua carta lascia la tab bassa (14.0 (31)).
    private func arrivata() {
        guard attiva, let id = voce else { return }
        var nuova = SchedaTab.di(sezione: nome, voce: id, immagine: immagine, stato: Regia.condivisa.statoPerTab(nome))
        let k = Regia.chiave(nome)
        if k == "foto" { nuova.media = SchedaTab.ultimeDelRullino(4) }
        let filo = Filo.condiviso
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)) { filo.mostraScheda(nuova) }
        in3V[id] = nuova.chiave
        // il Browser col video di YouTube aperto: il video riparte nella 3V da dove era
        if k == "browser" {
            let base = nuova
            Task { @MainActor in
                guard let video = await VideoInCorso.condiviso.prendi(), self.in3V[id] != nil else { return }
                var conVideo = base
                conVideo.youtube = video
                filo.mostraScheda(conVideo)
            }
        }
        filo.bersaglio = 3                                                 // il lampo dell'arrivo nella cornice
        Aptica.arrivoTab()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(520))
            if filo.bersaglio == 3 { filo.bersaglio = 0 }
        }
        let i = indice, n = totale
        fine()
        Pagine.condivisa.in3V.insert(id)
        Pagine.condivisa.vaiA(min(i, max(0, n - 2)), totale: max(1, n - 1))
    }

    /// Il ritorno, dentro la tab bassa: la scheda lascia la 3V e la sezione torna carta, al centro (la 3V resta, anche vuota).
    private func arrivataGiu() {
        guard attiva, let v = voce else { return }
        let p = Pagine.condivisa
        p.bersaglio = 3                                                    // il lampo dell'arrivo nella cornice della tab bassa
        Aptica.arrivoTab()
        fine()
        lascia3V(v)
        Filo.condiviso.restaAccesaVuota()
        Task { @MainActor in
            await Task.yield()
            try? await Task.sleep(for: .milliseconds(60))                  // la carta è tornata tra le pagine: va al centro
            if let i = p.ordine.firstIndex(of: v) { p.vaiA(i, totale: p.ordine.count) }
            try? await Task.sleep(for: .milliseconds(460))
            if p.bersaglio == 3 { p.bersaglio = 0 }
        }
    }

    /// Altrove: torna alla sua carta (tenuta ferma: in più fissa la tab bassa). La 3V, se non c'era, se ne va di nuovo.
    private func torna(da: CGPoint, fissa: Bool) {
        fase = .torna(da: da, a: casa, t0: Date())
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard self.attiva else { return }
            let filo = Filo.condiviso
            if self.verso == .giu {
                Pagine.condivisa.bersaglio = 0
                if !self.eraAperta { Pagine.condivisa.chiudi(muto: true) }
                self.fine()
                return
            }
            filo.bersaglio = 0
            if !self.eraAperta { withAnimation(.timingCurve(0.4, 0, 0.8, 0.4, duration: TempiTab.via)) { filo.rimandaVia(daLui: false) } }
            self.fine()
            if fissa { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.22)) { Pagine.condivisa.fissaOSgancia() } }
        }
    }

    private func fine() {
        agganciaAlDito = false
        attiva = false
        fantasma = nil
        fase = .dito
        voce = nil
        chiudiSezione = nil
        verso = .su
    }

    /// Il bordo di luce e il bagliore della pagina presa, grande `m`, fotografati (uno per misura, poi si riusano).
    private func aloneDi(_ m: CGSize) -> UIImage? {
        let chiave = "\(Int(m.width.rounded()))x\(Int(m.height.rounded()))"
        if let a = aloni[chiave] { return a }
        let forma = RoundedRectangle(cornerRadius: 4)
        let vista = ZStack {
            forma.stroke(Olo.azzurro.opacity(0.3), lineWidth: 6).blur(radius: 5).clipShape(forma)
            forma.strokeBorder(TintaTab.chiaro.opacity(0.85), lineWidth: 1)
        }
        .frame(width: m.width, height: m.height)
        .shadow(color: Olo.azzurro.opacity(0.45), radius: 12)
        .padding(Trascina.margineAlone)
        let foto = ImageRenderer(content: vista)
        foto.scale = FasciaAlta.finestra?.traitCollection.displayScale ?? 3
        guard let a = foto.uiImage else { return nil }
        if aloni.count > 12 { aloni.removeAll() }
        aloni[chiave] = a
        return a
    }

    private static func esce(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
    private static func fra(_ a: CGPoint, _ b: CGPoint, _ e: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * CGFloat(e), y: a.y + (b.y - a.y) * CGFloat(e))
    }
}

/// Lo strato sopra tutto (le due tab comprese) dove vola l'ologramma: non prende mai il dito.
struct StratoTrascina: View {
    @ObservedObject private var t = Trascina.condiviso

    var body: some View { let _ = RegistaTocco.conta("StratoTrascina");
        GeometryReader { geo in
            let o = geo.frame(in: .global).origin
            if t.attiva {
                TimelineView(.animation(minimumInterval: nil, paused: !t.attiva)) { tl in
                    let v = t.vista(tl.date)
                    OlografiaPresa(immagine: t.immagine, alone: t.alone, misura: t.misura)
                        .scaleEffect(v.scala)
                        .brightness(v.luce)
                        .opacity(v.opacita)
                        .position(x: v.pos.x - o.x, y: v.pos.y - o.y)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// L'ologramma: la pagina vera, trasparente (si riconosce), velata di ciano, col bordo di luce. Niente altro.
/// 14.0 (30): il bordo e il bagliore sono una foto (`alone`), fatta quando la pagina si prende.
private struct OlografiaPresa: View {
    let immagine: UIImage?
    let alone: UIImage?
    let misura: CGSize

    var body: some View { let _ = RegistaTocco.conta("OlografiaPresa");
        let forma = RoundedRectangle(cornerRadius: 4)
        ZStack {
            if let immagine {
                Image(uiImage: immagine)
                    .resizable()
                    .scaledToFill()
                    .frame(width: misura.width, height: misura.height, alignment: .top)
                    .clipped()
                    .saturation(0.6)
                    .contrast(1.1)
                    .brightness(0.1)
                    .opacity(0.52)
                    .blendMode(.screen)
            }
            LinearGradient(colors: [Olo.azzurro.opacity(0.22), Olo.azzurro.opacity(0.06), Olo.azzurro.opacity(0.16)], startPoint: .top, endPoint: .bottom)
                .blendMode(.screen)
        }
        .frame(width: misura.width, height: misura.height)
        .clipShape(forma)
        .overlay {
            if let alone {
                Image(uiImage: alone)
                    .resizable()
                    .frame(width: misura.width + 2 * Trascina.margineAlone, height: misura.height + 2 * Trascina.margineAlone)
            } else {
                forma.strokeBorder(TintaTab.chiaro.opacity(0.85), lineWidth: 1)
            }
        }
    }
}

/// La scheda nella 3V: il piccolo ologramma della sezione e i suoi dati (il primo grande, gli altri sotto). Come la pagina di prova.
/// 14.0 (31): i dati sono vivi (la sezione è rimasta aperta: si rileggono ogni secondo); un tocco sull'ologramma apre la sezione;
/// in mano (il ritorno) resta un'ombra. Le mini sezioni: Musica col suo lettore, Foto con le ultime del rullino, Browser col video.
struct SchedaTabVista: View {
    let s: SchedaTab
    @ObservedObject private var trascina = Trascina.condiviso
    @ObservedObject private var mini = MiniSezioni.condivise
    /// 14.0 (43) (il signore, 10 dic: «voglio che si vedano le foto e che ci sia l'animazione»): l'ora vera in cui le foto sono
    /// arrivate nella scheda, per la nascita di sempre (prima una data finta le lasciava trasparenti)
    @State private var natoFoto = Date()
    private static let testo = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("SchedaTabVista");
        let k = Regia.chiave(s.sezione)
        VStack(alignment: .leading, spacing: 6) {
            if k == "musica" {
                MiniMusica(apri: apri)
            } else if s.voce != nil, k == "lidar", let stanza = ArchivioLidar.condiviso.scansioni.first {
                MiniLidar(stanza: stanza, apri: apri)
            } else if s.voce != nil, k == "ricordi" {
                MiniRicordi(mini: mini, bussola: mini.bussola)
            } else if s.voce != nil, k == "spesa", let lista = mini.spesa {
                miniSpesa(lista)
            } else if s.voce != nil, k == "briefing", let agenda = mini.agenda {
                miniAgenda(agenda)
            } else if s.voce != nil, k == "browser" {
                miniBrowser()
            } else if s.voce != nil, k == "studio" || k == "social" {
                RigaLocale(k: k) { r in riga(grande: r?.grande ?? "", piccole: r?.piccole ?? []) }
                HStack(spacing: 6) {
                    if k == "studio" {
                        TastoScheda(testo: "CREA") { creaNelloStudio() }
                    } else {
                        TastoScheda(testo: "COM'È ANDATA") { comEAndata() }
                    }
                }
            } else if s.voce != nil, let d = mini.schede[k] {
                miniGenerica(d, k)
            } else {
                TestiVivi(s: s, vivi: s.voce != nil) { g, p in riga(grande: g, piccole: p) }
            }
            if s.voce != nil, k == "meteo" { TastoPioggia() }
            if !s.media.isEmpty {
                BloccoMediaFilo(media: s.media, totale: s.media.count, nato: natoFoto, suoi: true)
                    .onChange(of: s.media.map(\.id)) { natoFoto = Date() }
            }
            if let v = s.youtube {
                MiniVideo(video: v)
            }
        }
        .padding(.top, 5)
        .padding(.bottom, 2)
        .opacity(s.voce != nil && trascina.fantasma == s.voce ? 0.16 : 1)
    }

    private func apri() { Trascina.condiviso.apriDalla3V(s) }

    private func riga(grande: String, piccole: [String]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            OloScheda(immagine: s.immagine)
                .contentShape(Rectangle())
                .onTapGesture { apri() }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Apri \(s.sezione)")
            VStack(alignment: .leading, spacing: 1) {
                Text(grande)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SchedaTabVista.testo)
                    .lineLimit(2)
                ForEach(Array(piccole.enumerated()), id: \.offset) { voce in
                    Text(voce.element)
                        .font(.system(size: 10))
                        .foregroundStyle(SchedaTabVista.testo.opacity(0.72))
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    /// Quante voci si vedono nella scheda (le altre restano nella sezione).
    private static let voci = 8

    /// I tasti in file che entrano nella scheda (le lingue dell'Interprete vanno a capo, come la pagina di prova): la larghezza di
    /// ogni tasto stimata dalle lettere (scritta a spaziatura fissa).
    private static func righe(_ tasti: [MiniSezioni.Tasto]) -> [[MiniSezioni.Tasto]] {
        var file: [[MiniSezioni.Tasto]] = [[]]
        var usato: CGFloat = 0
        for t in tasti {
            let largo = CGFloat(t.testo.count) * 6.6 + 24
            if !(file.last ?? []).isEmpty, usato + largo > 190 {
                file.append([])
                usato = 0
            }
            file[file.count - 1].append(t)
            usato += largo
        }
        return file
    }

    /// 14.0 (32) · SPESA nella 3V (come la pagina di prova): quante restano e quante sono prese; un tocco su una voce la spunta o la
    /// rimette in lista, come nella sezione.
    @ViewBuilder private func miniSpesa(_ lista: [MiniSezioni.VoceSpesa]) -> some View {
        let prese = lista.filter(\.presa).count
        riga(grande: lista.isEmpty ? "Lista vuota" : "\(lista.count - prese) da comprare",
             piccole: lista.isEmpty ? [] : ["Prese \(prese) su \(lista.count)"])
        if !lista.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(lista.prefix(SchedaTabVista.voci)) { v in
                    VoceScheda(testo: v.testo, coda: nil, spunta: v.presa) { mini.toccaSpesa?(v.id) }
                }
                if lista.count > SchedaTabVista.voci { CodaScheda(testo: "Altre \(lista.count - SchedaTabVista.voci) nella Spesa") }
            }
        }
        // 14.0 (37): AGGIUNGI (a voce), PULISCI (via le prese), A BEA (la lista su WhatsApp, l'invio lo tocca lui: limite di iOS)
        HStack(spacing: 6) {
            TastoScheda(testo: "AGGIUNGI") { mini.chiediSpesa() }
            if prese > 0 { TastoScheda(testo: "PULISCI") { _ = mini.aVoce("pulisci la lista") } }
            if !lista.isEmpty { TastoScheda(testo: "A BEA") { _ = mini.aVoce("mandala a bea") } }
        }
        if let e = mini.esitoSpesa { EsitoScheda(testo: e) }
    }

    /// 14.0 (33) · le altre sezioni nella 3V, tutte con la stessa forma (come la pagina di prova): la testata (quella della sezione o il
    /// testo vivo di sempre), l'elenco che si tocca, i tasti, la risposta dell'ultimo tocco sotto quello che si è toccato.
    @ViewBuilder private func miniGenerica(_ d: MiniSezioni.Dati, _ k: String) -> some View {
        if d.grande != nil || d.piccole != nil {
            riga(grande: d.grande ?? s.grande, piccole: d.piccole ?? s.piccole)
        } else {
            TestiVivi(s: s, vivi: true) { g, p in riga(grande: g, piccole: p) }
        }
        let esito = mini.esiti[k]
        let occupata = mini.inCorso.contains(k)
        if !d.voci.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(d.voci.prefix(SchedaTabVista.voci)) { v in
                    VoceScheda(testo: v.testo, coda: v.coda, spunta: v.spunta) { mini.tocca(s.sezione, v.id) }
                    if let esito, esito.id == v.id { EsitoScheda(testo: esito.testo) }
                }
                if d.voci.count > SchedaTabVista.voci { CodaScheda(testo: "Altre \(d.voci.count - SchedaTabVista.voci) nella sezione") }
            }
        }
        if !d.tasti.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(SchedaTabVista.righe(d.tasti).enumerated()), id: \.offset) { _, fila in
                    HStack(spacing: 6) {
                        ForEach(fila) { t in
                            TastoScheda(testo: t.testo, acceso: t.acceso, rosso: t.rosso) { mini.tocca(s.sezione, t.id) }
                        }
                    }
                }
            }
            .opacity(occupata ? 0.5 : 1)
        }
        if let esito, !d.voci.contains(where: { $0.id == esito.id }) { EsitoScheda(testo: esito.testo) }
        if let n = d.nota { EsitoScheda(testo: n) }
    }

    /// 15.0 (3) (il signore, 11 dic 02:49; scelta «YouTube»): l'ultimo video guardato nel Browser; RIPRENDI lo fa ripartire qui nella
    /// scheda (il lettore di sempre, MiniVideo), dal secondo in cui era passato nella tab alta.
    /// 15.0 (3) (03:19–03:21, scelta «scrive nella scheda»; «la ricerca YouTube non metterla»): sopra, sempre, il box di ricerca:
    /// scrive lì, Invio, e il Browser viene davanti coi risultati di Google (come «Jarvis, cerca su Google …»).
    @ViewBuilder private func miniBrowser() -> some View {
        BoxCercaWeb { q in cercaWeb(q) }
        if let u = VideoInCorso.ultimo {
            riga(grande: u.video.titolo.isEmpty ? "YouTube" : u.video.titolo, piccole: ["YouTube · \(SchedeLocali.quando(u.quando))"])
            if s.youtube == nil {
                HStack(spacing: 6) {
                    TastoScheda(testo: "RIPRENDI") { riprendi(u.video) }
                }
            }
        }
    }

    /// La ricerca va al Browser (vivo dietro: cerca subito; chiuso col Face ID: la prende lo sblocco, entro 8 secondi) e il Browser
    /// viene davanti, come col tocco sull'ologramma (con «Chiudi» torna nella tab alta).
    private func cercaWeb(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        CercaWeb.richiesta = (t, Date())
        NotificationCenter.default.post(name: .jarvisRichiestaSezione, object: nil,
                                        userInfo: ["reparto": Reparto.browser.rawValue, "guida": false, "salva": false])
        Trascina.condiviso.apriDalla3V(s)
    }

    /// Studio, CREA a voce (scelta del signore, 03:21): JARVIS chiede cosa creare e lo mette sul banco, come «Jarvis, crea …».
    /// Usa il cervello: qualche risposta a pezzo creato (crediti API).
    private func creaNelloStudio() {
        MiniSezioni.chiedi?("Voglio creare un pezzo nuovo sul banco dello Studio: chiedimi cosa e poi crealo.")
    }

    /// Social, COM'È ANDATA (03:21): JARVIS dice il riassunto della settimana dall'ultimo stato salvato, senza cervello.
    private func comEAndata() {
        Task {
            let r = await Task.detached(priority: .userInitiated) { SchedeLocali.riassuntoSocial() }.value
            MiniSezioni.annuncia?(r ?? "Non ho ancora i numeri della settimana, Sir: li prendo alla prossima apertura di Social.", false)
        }
    }

    private func riprendi(_ v: VideoTab) {                                   // il suono del tocco lo dà il tasto
        var c = s
        c.youtube = v
        Filo.condiviso.mostraScheda(c)
    }

    /// 14.0 (32) · AGENDA nella 3V (la scheda del Briefing, come la pagina di prova): gli impegni di oggi; un tocco su uno dice quando
    /// uscire e mette l'avviso.
    @ViewBuilder private func miniAgenda(_ a: MiniSezioni.Agenda) -> some View {
        if a.negato {
            riga(grande: "Agenda", piccole: ["Serve il calendario: Impostazioni › JARVIS › Calendari"])
        } else if a.impegni.isEmpty {
            riga(grande: "Nessun impegno oggi", piccole: [])
        } else {
            riga(grande: a.impegni.count == 1 ? "1 impegno oggi" : "\(a.impegni.count) impegni oggi", piccole: ["Un tocco: quando uscire"])
            VStack(alignment: .leading, spacing: 0) {
                ForEach(a.impegni.prefix(SchedaTabVista.voci)) { e in
                    VoceScheda(testo: e.titolo, coda: e.tuttoIlGiorno ? "GIORNO" : DatiTravel.ora(e.inizio), spunta: nil) { mini.quandoUscire(e) }
                    if mini.inCalcolo == e.id {
                        EsitoScheda(testo: "Calcolo il percorso…")
                    } else if let u = mini.uscite[e.id] {
                        EsitoScheda(testo: u)
                    }
                }
                if a.impegni.count > SchedaTabVista.voci { CodaScheda(testo: "Altri \(a.impegni.count - SchedaTabVista.voci) nel Briefing") }
            }
        }
    }
}

// MARK: - 14.0 (32) · LE MINI SEZIONI, GRUPPO 2 (il signore, 9 dic 12:30: «la tab alta è un visualizzatore… anche interattivo»: ogni
// scheda ha il comando più tipico della sua sezione). Quello che le sezioni aperte danno alla loro scheda nella 3V lo mettono loro
// stesse, e un tocco nella scheda fa quello che fa il tocco nella sezione.

@MainActor
final class MiniSezioni: ObservableObject {
    static let condivise = MiniSezioni()

    struct VoceSpesa: Identifiable, Equatable {
        let id: Int
        let testo: String
        let presa: Bool
    }
    /// SPESA: le cose da comprare, poi quelle spuntate (nil: la sezione non c'è o si sta caricando).
    @Published var spesa: [VoceSpesa]?
    /// Un tocco su una voce (la mette la Spesa: spunta o rimette, come il tocco nella lista).
    var toccaSpesa: ((Int) -> Void)?
    /// 14.0 (37) · i tasti della Spesa nella 3V (li mette la Spesa): metti in lista, togli le prese, la lista a Bea su WhatsApp.
    var aggiungiSpesa: ((String) -> Void)?
    var pulisciSpesa: (() -> Void)?
    var spesaABea: (() -> Void)?
    /// AGGIUNGI: JARVIS chiede «Cosa aggiungo?» e la frase che arriva subito dopo (entro 12 s) va in lista, senza il cervello.
    private var spesaInAscolto: Date?
    @Published var esitoSpesa: String?

    // MARK: 14.0 (37) · EMAIL nella 3V: la mail si legge in un ologramma sopra la tab alta (la scheda resta dov'è)

    struct LetturaMail: Equatable {
        let chiave: String
        let nome: String
        let oggetto: String
        let data: String
        var testo: String?
        var errore: String?
        var esito: String?
    }
    @Published var lettura: LetturaMail?

    func leggiMail(chiave: String, nome: String, oggetto: String, data: String) {
        lettura = LetturaMail(chiave: chiave, nome: nome, oggetto: oggetto, data: data)
        guard !chiave.isEmpty else { lettura?.errore = "Questa mail non ha il suo testo qui"; return }
        Task {
            let o = await VistaVitals.chiama(["posta_testo": chiave], attesa: 30)
            guard lettura?.chiave == chiave else { return }
            if let e = o?["errore"] as? String { lettura?.errore = e; return }
            guard let o else { lettura?.errore = "Non raggiungo la posta, Sir"; return }
            lettura?.testo = (o["testo"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    // MARK: 14.0 (37) · RICORDI nella 3V: il luogo salvato più recente, la freccia e i metri qui (PORTAMI LÌ), SALVA QUI

    struct PostoTab: Equatable {
        let nome: String
        let quando: String
        let lat: Double
        let lon: Double
    }
    /// Lo mette Ricordi quando carica i suoi luoghi; SALVA QUI lo cambia.
    @Published var posto: PostoTab?
    @Published private(set) var guidaRicordi = false
    @Published var esitoRicordi: String?
    let bussola = Bussola()
    private var salvaInCorso = false

    func guidaTab() {
        guard posto != nil else { esitoRicordi = "Nessun luogo salvato: prima SALVA QUI"; return }
        guidaRicordi.toggle()
        esitoRicordi = nil
        if guidaRicordi { bussola.accendi() } else { bussola.spegni() }
    }

    func salvaQui() {
        guard !salvaInCorso else { return }
        salvaInCorso = true
        esitoRicordi = "Prendo la posizione…"
        bussola.accendi()
        Task {
            defer { salvaInCorso = false; if !guidaRicordi { bussola.spegni() } }
            for _ in 0..<40 where bussola.lat == nil { try? await Task.sleep(for: .milliseconds(200)) }
            guard let la = bussola.lat, let lo = bussola.lon else { esitoRicordi = "Non ho la sua posizione, Sir: riprovi"; return }
            guard let o = await VistaVitals.chiama(["luogo_salva": ["lat": la, "lon": lo] as [String: Any]], attesa: 15),
                  let riga = o["luogo"] as? [String: Any] else { esitoRicordi = "Il luogo non si è salvato: riprovi"; return }
            let via = (riga["luogo"] as? String) ?? (riga["testo"] as? String) ?? "Posizione salvata"
            posto = PostoTab(nome: via, quando: "adesso", lat: la, lon: lo)
            esitoRicordi = "Salvato qui: \(via)"
        }
    }
    func chiediSpesa() {
        spesaInAscolto = Date()
        esitoSpesa = "Mi dica cosa aggiungo…"
        MiniSezioni.annuncia?("Cosa aggiungo, Sir?", true)
    }

    struct Impegno: Identifiable, Equatable {
        let id: String
        let titolo: String
        let inizio: Date
        let tuttoIlGiorno: Bool
        let luogo: String
        let lat: Double?
        let lon: Double?
    }
    struct Agenda: Equatable {
        let negato: Bool
        let impegni: [Impegno]
    }
    /// BRIEFING: l'agenda di oggi (nil: la sezione non c'è o si sta caricando).
    @Published var agenda: Agenda?
    /// «Quando uscire»: la risposta del tocco, per impegno, e quello che si sta calcolando.
    @Published private(set) var uscite: [String: String] = [:]
    @Published private(set) var inCalcolo: String?

    /// La sezione si è chiusa: la sua scheda torna al testo di sempre.
    func lasciaSpesa() {
        spesa = nil
        toccaSpesa = nil
        aggiungiSpesa = nil
        pulisciSpesa = nil
        spesaABea = nil
        spesaInAscolto = nil
        esitoSpesa = nil
    }

    func lasciaAgenda() {
        agenda = nil
        uscite = [:]
    }

    // MARK: 14.0 (33) · le altre sezioni: una forma sola (testata, elenco, tasti, risposta), come la pagina di prova

    /// Quello che una sezione aperta mette nella sua scheda della 3V. `grande`/`piccole` nil: il testo vivo di sempre (la regia).
    struct Dati: Equatable {
        var grande: String?
        var piccole: [String]?
        var voci: [Voce] = []
        var tasti: [Tasto] = []
        /// Un dato che resta scritto sotto (la risposta dell'ultimo tocco la mette `tocca`).
        var nota: String?
    }
    struct Voce: Identifiable, Equatable {
        let id: String
        let testo: String
        var coda: String?
        var spunta: Bool?
    }
    struct Tasto: Identifiable, Equatable {
        let id: String
        let testo: String
        var acceso = false
        var rosso = false
        /// 14.0 (34): le frasi che lo premono a voce (solo con la sua scheda nella 3V sullo schermo).
        var frasi: [String] = []
    }
    /// Il tocco su una voce o un tasto (l'id): fa quello che fa la sezione e dice com'è andata (nil: niente da scrivere).
    typealias Tocco = @MainActor (String) async -> String?

    /// Una domanda a JARVIS da un tasto della 3V, come i tasti «Chieda a JARVIS» delle sezioni (una risposta del cervello: la mette
    /// ContentView; senza toccare le sezioni aperte).
    static var chiedi: ((String) -> Void)?
    /// 14.0 (36): JARVIS chiede com'è andata la giornata e poi ascolta (la pagina del Diario), dalla 3V senza chiudere il Diario.
    static var chiediDiario: ((String) -> Void)?
    /// 14.0 (37): una frase fissa di JARVIS da un tasto della 3V (niente cervello: «La salvo nell'Archivio?»).
    static var annuncia: ((String, _ seguito: Bool) -> Void)?

    @Published private(set) var schede: [String: Dati] = [:]
    /// La risposta dell'ultimo tocco, per scheda: sotto la voce toccata o sotto i tasti.
    @Published private(set) var esiti: [String: (id: String, testo: String)] = [:]
    @Published private(set) var inCorso: Set<String> = []
    private var tocchi: [String: Tocco] = [:]
    /// 14.0 (36): quando è stata toccata l'ultima volta ogni scheda (una domanda a JARVIS partita da lì non sposta la sezione).
    private var toccataAlle: [String: Date] = [:]
    func appenaToccata(_ sezione: String) -> Bool {
        Date().timeIntervalSince(toccataAlle[Regia.chiave(sezione)] ?? .distantPast) < 120
    }

    /// Le cose che si fanno con la sezione davanti (la fotocamera, la mappa): la sezione viene davanti (la sua scheda lascia la 3V,
    /// come col tocco sull'ologramma) e fa l'azione del suo tasto, senza cervello.
    static func apriEFai(_ sezione: String, _ azione: String, valori: [String: String] = [:]) async {
        Suoni.tocco()
        let passi: [[String: Any]] = [["sezione": sezione, "azione": "apri"], ["sezione": sezione, "azione": azione, "valori": valori]]
        _ = await Regia.condivisa.esegui(["passi": passi])
    }

    /// 14.0 (44) (il signore, 10 dic 10:19: «conferma e crea»): le sezioni con la fotocamera lavorano a tutto schermo. Il tasto della
    /// scheda (SCANSIONA, GUARDA…) le porta davanti; col risultato tornano da sole nella tab alta, come «su lo Scanner» a voce.
    /// 15.0 (2) (il signore, 10 dic 13:10, scelta «tornano nella tab alta»: «sparisce dalla tab… ma non torna neanche nell'altra»):
    /// una sezione con la fotocamera partita dalla tab alta (il tasto della scheda, il tocco sull'ologramma, «apri» con la scheda lì)
    /// ci torna comunque la si lasci (15.0 (3): tutte le sezioni, non solo quelle con la fotocamera): la X, «chiudi», dopo lo scatto, verso JARVIS o un'altra sezione. Prima la X la chiudeva del
    /// tutto e spariva da tutte e due le tab. Si chiude davvero con lo swipe a sinistra sulla sua scheda nella tab alta, buttando via
    /// la sua carta (tab bassa o PILA), con «chiudi tutto» e col Profiler dopo PROFILA (approvato il 10 dic 10:49). Il nome che si
    /// vede (Occhi e Cucina sono la stessa sezione), come le schede della 3V.
    /// 15.0 (3) (il signore, 11 dic 02:40: «esatto, penso sia il più logico»): se la tab alta la manda via lui (swipe, X, «chiudi la
    /// tab», «nascondila») il legame si scioglie e la sezione con «Chiudi» si chiude davvero; nascosta da sola (10 secondi) resta.
    var dallaTabAlta: Set<String> = []
    /// Manda dietro la sezione davanti (ContentView: come «mettila da parte», senza il volo nel reattore).
    static var mandaDietro: (() -> Void)?

    /// La sezione partita dalla tab alta ci torna: davanti, prima va dietro (scende come alla chiusura e da lì ci pensa ContentView,
    /// `rientra`); già dietro, la sua carta vola nella 3V.
    static func tornaNellaTab(_ nome: String) {
        guard let pila = Regia.condivisa.pila,
              let v = pila.voci.first(where: { Regia.chiave($0.nomeVisto) == Regia.chiave(nome) }) else { return }
        if pila.davanti == v.id {
            condivise.dallaTabAlta.insert(Regia.chiave(v.nomeVisto))
            mandaDietro?()
            return
        }
        rientra(v.id)
    }

    /// Una sezione è uscita dalla 3V per venire davanti: quando la si lascia, ci torna.
    /// 15.0 (3) (il signore, 11 dic 02:35, scelta «tornano tutte su»: «tutte le altre che fanno? Chiudi, si chiude e la tab alta rimane
    /// vuota?»): tutte, con o senza fotocamera (nella 15.0 (2) solo quelle con la fotocamera; il Meteo con «Chiudi» si chiudeva del tutto).
    static func partitaDallaTabAlta(_ v: PilaSezioni.Voce) {
        condivise.dallaTabAlta.insert(Regia.chiave(v.nomeVisto))
    }

    /// La sezione `s` sta lasciando il posto davanti (la X, «chiudi», verso JARVIS…): se era partita dalla tab alta, il segno si
    /// consuma e torna la sua voce (va dietro invece di chiudersi, poi `rientra`). Nil: niente da fare, la sezione fa come sempre.
    func torna(_ s: Sezione, pila: PilaSezioni) -> UUID? {
        guard let v = pila.voce(s), dallaTabAlta.remove(Regia.chiave(v.nomeVisto)) != nil else { return nil }
        return v.id
    }

    /// La sezione `id` (aperta, dietro) torna nella 3V, dopo `attesa` secondi. Con la tab bassa già su, la sua carta va al centro e
    /// vola su da lì.
    /// 15.0 (3) (il signore, 11 dic 02:47, lo Scanner con la X: «fa il saltino che torna nella tab bassa e poi il saltino in quella
    /// alta… la logica è sbagliata, adattiamoci alle logiche di ora»): la tab bassa non si apre più apposta. La carta della sezione
    /// nasce al centro dello schermo, mentre la pagina se ne va, e vola dritta nella 3V, come «lanciala nella tab». Esempio: Scanner
    /// aperto dalla tab alta, X: la pagina scende e la sua carta sale nella tab alta, un solo volo.
    static func rientra(_ id: UUID, attesa: Double = 0) {
        Task { @MainActor in
            if attesa > 0 { try? await Task.sleep(for: .seconds(attesa)) }
            let p = Pagine.condivisa
            guard let v = Regia.condivisa.pila?.voci.first(where: { $0.id == id }), !p.in3V.contains(id) else { return }
            // 15.0 (3): la tab alta si era nascosta da sola (i 10 secondi): torna com'era, con tutto dentro, e accoglie la sezione
            if !Filo.condiviso.aperta { _ = Filo.condiviso.richiama(muto: true) }
            if p.su {
                if !p.lancia(id: id) { Suoni.errore() }
                return
            }
            let t = Trascina.condiviso
            guard !t.attiva else { Suoni.errore(); return }
            let schermo = FasciaAlta.finestra?.bounds ?? CGRect(x: 0, y: 0, width: 390, height: 844)
            let centro = CGPoint(x: schermo.midX, y: schermo.midY)
            t.prendi(voce: id, nome: v.nomeVisto, immagine: Pagine.miniatura(v), centro: centro, misura: p.misuraCarta, dito: centro,
                     indice: p.ordine.firstIndex(of: id) ?? 0, totale: max(1, p.ordine.count), chiudi: { _ in })
            t.lanciaVerso3V()
        }
    }

    /// La sezione mette (o aggiorna) la sua scheda.
    func pubblica(_ sezione: String, _ d: Dati, tocco: @escaping Tocco) {
        let k = Regia.chiave(sezione)
        if schede[k] != d { schede[k] = d }
        tocchi[k] = tocco
    }

    /// La sezione si è chiusa: la sua scheda torna al testo di sempre.
    func lascia(_ sezione: String) {
        let k = Regia.chiave(sezione)
        schede[k] = nil
        tocchi[k] = nil
        esiti[k] = nil
    }

    /// 14.0 (36): la vista della sezione non si vede più. Se la sezione è ancora aperta (dietro: quelle con la fotocamera, spente, non
    /// si disegnano) la scheda tiene dati e tasti, che prima sparivano (Occhi vuoto nel video delle 04:35); chiusa, torna al testo di sempre.
    func forseLascia(_ sezione: String) {
        let k = Regia.chiave(sezione)
        if Regia.condivisa.pila?.voci.contains(where: { Regia.chiave($0.nomeVisto) == k }) == true { return }
        lascia(sezione)
    }

    /// 14.0 (36): le sezioni aperte sono cambiate: le schede di quelle chiuse (anche mentre non si disegnavano) tornano al testo di sempre.
    func tieniSolo(_ aperte: Set<String>) {
        if !aperte.contains("ricordi"), posto != nil || guidaRicordi {         // 14.0 (37): Ricordi chiuso, la guida si spegne
            guidaRicordi = false
            bussola.spegni()
            posto = nil
            esitoRicordi = nil
        }
        for k in Array(schede.keys) where !aperte.contains(k) {
            schede[k] = nil
            tocchi[k] = nil
            esiti[k] = nil
        }
    }

    // MARK: 14.0 (34) · A VOCE (il signore, 13:51: «comandi vocali compresi, valuta conflitti»)
    // La frase di un tasto vale solo con la sua scheda nella 3V sullo schermo, e detta intera (niente pezzi dentro altre frasi): così
    // fuori dalla 3V le stesse parole restano quelle di prima (il cervello, gli altri comandi). Si prova dopo i comandi delle tab.

    /// Le sezioni con la scheda nella 3V che si vede adesso.
    /// 15.0 (3) (scelta del signore, 11 dic: «chiede di salvare»): più il Wiretap davanti quando, fermato, chiede «La salvo
    /// nell'Archivio?»: lì «sì» salva come il tasto SALVA. Solo in quel momento: gli altri suoi tasti a voce restano della 3V.
    private var nella3V: [PilaSezioni.Voce] {
        guard let pila = Regia.condivisa.pila else { return [] }
        var davanti: [PilaSezioni.Voce] = []
        if let d = pila.voceDavanti, d.sezione == .wiretap, schede["wiretap"]?.tasti.contains(where: { $0.id == "salva" }) == true {
            davanti = [d]
        }
        guard Filo.condiviso.aperta else { return davanti }
        let in3V = Pagine.condivisa.in3V
        return pila.voci.filter { in3V.contains($0.id) && $0.id != davanti.first?.id } + davanti
    }

    /// Cosa farebbe la frase (senza farlo): la sezione e il tasto.
    private func perFrase(_ frase: String) -> (sezione: String, id: String)? {
        let t = ComandoTab.pulisci(frase)
        guard !t.isEmpty else { return nil }
        for v in nella3V {
            let nome = v.nomeVisto                                     // 14.0 (36): gli Occhi della cucina sono «Cucina»
            let k = Regia.chiave(nome)
            if k == "spesa", let id = spuntaDetta(t) { return (nome, "spesa:\(id)") }
            if k == "ricordi", ["portami li", "guidami", "accendi la guida", "portami al luogo", "ferma la guida", "spegni la guida"].contains(t) { return (nome, "ricordi-guida") }
            if k == "ricordi", ["salva questo posto", "ricordati questo posto", "salva qui", "ricorda questo luogo"].contains(t) { return (nome, "ricordi-salva") }
            if k == "spesa", let d = spesaInAscolto, Date().timeIntervalSince(d) < 12 { return (nome, "spesa+" + frase) }   // 14.0 (37)
            if k == "spesa", ["togli le prese", "pulisci la lista"].contains(t) { return (nome, "spesa-pulisci") }
            if k == "spesa", ["mandala a bea", "manda la spesa a bea"].contains(t) { return (nome, "spesa-bea") }
            if k == "meteo", ["avvisami quando piove", "avvisami se piove", "avviso pioggia", "accendi l avviso pioggia"].contains(t),
               !PosizioneSfondo.condiviso.sempre { return (nome, "pioggia") }
            guard let d = schede[k] else { continue }
            if let tasto = d.tasti.first(where: { $0.frasi.contains { ComandoTab.pulisci($0) == t } }) { return (nome, tasto.id) }
        }
        return nil
    }

    /// «spunta il latte», «ho preso il latte», «preso il pane»: la voce della lista nella scheda della Spesa.
    private func spuntaDetta(_ t: String) -> Int? {
        guard let lista = spesa,
              let r = t.range(of: #"^(spunta|spuntami|ho preso|preso|rimetti) (il |la |lo |l |i |le |gli |un |una |del |della |dei |delle )?"#,
                              options: .regularExpression) else { return nil }
        let k = Regia.chiave(String(t[r.upperBound...]))
        guard !k.isEmpty else { return nil }
        let rimetti = t.hasPrefix("rimetti")
        let tra = lista.filter { $0.presa == rimetti }
        return (tra.first { Regia.chiave($0.testo) == k } ?? tra.first { Regia.chiave($0.testo).hasPrefix(k) }
                ?? tra.first { Regia.chiave($0.testo).contains(k) })?.id
    }

    /// La frase è per un tasto di una scheda della 3V (per non far partire la risposta anticipata del cervello).
    func riconosce(_ frase: String) -> Bool { perFrase(frase) != nil }

    /// La frase preme il tasto della scheda nella 3V. Vero: fatta.
    func aVoce(_ frase: String) -> Bool {
        guard let p = perFrase(frase) else { return false }
        if p.id == "pioggia" { Suoni.tocco(); PosizioneSfondo.condiviso.chiediSempre(); return true }
        if p.id.hasPrefix("spesa:"), let n = Int(p.id.dropFirst(6)) { toccaSpesa?(n); return true }
        if p.id.hasPrefix("spesa+") {
            spesaInAscolto = nil
            let cosa = String(p.id.dropFirst(6))
            aggiungiSpesa?(cosa)
            esitoSpesa = "Aggiunte: \(cosa)"
            return true
        }
        if p.id == "ricordi-guida" { guidaTab(); return true }
        if p.id == "ricordi-salva" { salvaQui(); return true }
        if p.id == "spesa-pulisci" { pulisciSpesa?(); esitoSpesa = "Tolte le prese"; return true }
        if p.id == "spesa-bea" { spesaABea?(); esitoSpesa = "La lista per Bea è su WhatsApp: tocchi Invia"; return true }
        Suoni.tocco()
        tocca(p.sezione, p.id)
        return true
    }

    /// Un tocco nella scheda: una volta sola finché non ha finito.
    func tocca(_ sezione: String, _ id: String) {
        let k = Regia.chiave(sezione)
        // 14.0 (36): FERMA vale anche mentre il tocco di prima è in corso (Shazam che ascolta)
        if id == "ferma", let t = tocchi[k] {
            toccataAlle[k] = Date()
            Task { if let r = await t(id) { esiti[k] = (id, r) } }
            return
        }
        guard let t = tocchi[k], !inCorso.contains(k) else { return }
        toccataAlle[k] = Date()
        inCorso.insert(k)
        Task {
            let r = await t(id)
            if let r { esiti[k] = (id, r) } else { esiti[k] = nil }
            inCorso.remove(k)
        }
    }

    /// Un tocco su un impegno: quando uscire per arrivare in tempo (a piedi fino a 20 minuti, se no coi mezzi, come TRAVEL) e
    /// l'avviso di TRAVEL 5 minuti prima (notifica e Dynamic Island).
    func quandoUscire(_ e: Impegno) {
        guard inCalcolo == nil else { return }
        Suoni.tocco()
        if e.tuttoIlGiorno { uscite[e.id] = "Tutto il giorno: nessun orario da rispettare"; return }
        if e.inizio <= Date() { uscite[e.id] = "È iniziato alle \(DatiTravel.ora(e.inizio))"; return }
        inCalcolo = e.id
        Task {
            let t = await MiniSezioni.uscita(e)
            uscite[e.id] = t
            inCalcolo = nil
        }
    }

    private static func uscita(_ e: Impegno) async -> String {
        guard let meta = await dove(e) else { return e.luogo.isEmpty ? "Nell'impegno manca il luogo" : "Non trovo «\(e.luogo)» sulla mappa" }
        guard let p = await Posizione.attuale(), let la = p["lat"] as? Double, let lo = p["lon"] as? Double else { return "Mi serve la sua posizione, Sir" }
        let lei = CLLocationCoordinate2D(latitude: la, longitude: lo)
        var trovato: PercorsoTravel?
        if let piedi = await DatiTravel.aPiedi(da: lei, a: meta), piedi.secondi <= 1200 {
            trovato = PercorsoTravel(esci: e.inizio.addingTimeInterval(-piedi.secondi), arrivo: e.inizio, cambi: 0, tratte: [],
                                     primaLinea: nil, primaFermata: nil, lineaIsola: nil, tempoVero: false)
        } else {
            trovato = await DatiTravel.percorso(da: lei, a: meta, meta: e.titolo, arrivoEntro: e.inizio)
        }
        guard let percorso = trovato else { return "Nessun percorso con i mezzi trovato adesso" }
        let minuti = max(1, Int((percorso.arrivo.timeIntervalSince(percorso.esci) / 60).rounded()))
        let come = "\(percorso.primaLinea ?? "a piedi"), \(minuti) min"
        guard percorso.esci > Date() else { return "Doveva uscire alle \(DatiTravel.ora(percorso.esci)) · \(come)" }
        AvvisoTravel.accendi(percorso, meta: e.titolo)
        return "Esca alle \(DatiTravel.ora(percorso.esci)) · \(come) · avviso messo"
    }

    /// Dove va l'impegno: le coordinate del calendario se ci sono, se no l'indirizzo cercato in Apple Mappe (come l'Iniziativa).
    private static func dove(_ e: Impegno) async -> CLLocationCoordinate2D? {
        if let la = e.lat, let lo = e.lon { return CLLocationCoordinate2D(latitude: la, longitude: lo) }
        let testo = e.luogo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard testo.count >= 4 else { return nil }
        let q = MKLocalSearch.Request()
        q.naturalLanguageQuery = testo
        return try? await MKLocalSearch(request: q).start().mapItems.first?.placemark.coordinate
    }
}

extension View {
    /// 14.0 (33) · la sezione dà alla sua scheda della 3V quello che mostra (`d`) e cosa fa un tocco lì; chiusa, la scheda torna al
    /// testo di sempre.
    func schedaTab(_ sezione: String, _ d: MiniSezioni.Dati, tocco: @escaping MiniSezioni.Tocco) -> some View {
        onChange(of: d, initial: true) { MiniSezioni.condivise.pubblica(sezione, d, tocco: tocco) }
            .onDisappear { MiniSezioni.condivise.forseLascia(sezione) }      // 14.0 (36): dietro la scheda resta piena
    }
}

/// 14.0 (32) · METEO nella 3V: «AVVISAMI QUANDO PIOVE» è l'avviso del RADAR della sezione (con la posizione «Sempre» il cervello
/// manda la notifica quando sta per piovere dove si trova lui); acceso, il tasto lo dice. Si spegne da Impostazioni, come nel Meteo.
private struct TastoPioggia: View {
    @ObservedObject private var posizione = PosizioneSfondo.condiviso

    var body: some View { let _ = RegistaTocco.conta("TastoPioggia");
        VStack(alignment: .leading, spacing: 0) {
            TastoScheda(testo: posizione.sempre ? "AVVISO PIOGGIA ACCESO" : "AVVISAMI QUANDO PIOVE", acceso: posizione.sempre) {
                guard !posizione.sempre else { return }
                if posizione.negato, let u = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(u)
                } else {
                    posizione.chiediSempre()
                }
            }
            if posizione.negato && !posizione.sempre {
                EsitoScheda(testo: "iOS non ha dato la posizione «Sempre»: un tocco e la attiva in Impostazioni")
            }
        }
    }
}

/// Il tasto della scheda (come la pagina di prova): solo bordo e scritta, acceso più chiaro e con la luce.
/// 14.0 (37) · il lettore della posta della 3V (come la pagina di prova): un ologramma sopra la tab alta con chi, quando, oggetto e
/// testo; LEGGI (JARVIS la legge, senza cervello), RISPONDI (la risposta dettata a JARVIS, «la mando?» come sempre), «Chiudi».
struct LettorePosta: View {
    @ObservedObject private var mini = MiniSezioni.condivise
    private static let chiaro = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("LettorePosta");
        ZStack {
            if let l = mini.lettura {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .onTapGesture { chiudi() }
                    .transition(.opacity)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        Text("\(l.nome) · \(l.data)".uppercased())
                            .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.6)
                            .foregroundStyle(Olo.azzurro.opacity(0.85)).lineLimit(1)
                        Spacer(minLength: 8)
                        Button("Chiudi") { Suoni.tocco(); chiudi() }
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(Olo.azzurro)
                    }
                    Text(l.oggetto)
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(LettorePosta.chiaro)
                        .padding(.top, 4).padding(.bottom, 8)
                    ScrollView(.vertical) {
                        Group {
                            if let e = l.errore { AvvisoJarvis(testo: e, errore: true) }   // 15.0 (20): l'errore nel riquadro JARVIS
                            else if let testo = l.testo { Text(testo.isEmpty ? "(mail senza testo)" : testo) } else { Text("Apro la mail…") }
                        }
                        .font(.system(size: 12)).foregroundStyle(LettorePosta.chiaro.opacity(0.86))
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    }
                    .frame(maxHeight: 260)
                    .scrollBounceBehavior(.basedOnSize)
                    HStack(spacing: 6) {
                        TastoScheda(testo: "LEGGI") {
                            MiniSezioni.annuncia?("\(l.nome) scrive: \(l.oggetto). \(String((l.testo ?? "").prefix(700)))", false)
                        }
                        TastoScheda(testo: "RISPONDI") {
                            MiniSezioni.chiedi?("Jarvis, voglio rispondere alla mail di \(l.nome) («\(l.oggetto)»): chiedimi cosa scrivere, poi mandala.")
                            mini.lettura?.esito = "Mi detti la risposta…"
                        }
                    }
                    .padding(.top, 12)
                    if let e = l.esito { EsitoScheda(testo: e).padding(.top, 6) }
                }
                .padding(EdgeInsets(top: 12, leading: 14, bottom: 14, trailing: 14))
                .frame(maxWidth: 360)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 3 / 255, green: 12 / 255, blue: 16 / 255).opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Olo.azzurro.opacity(0.55), lineWidth: 1))
                .shadow(color: Olo.azzurro.opacity(0.2), radius: 13)
                .padding(.horizontal, 18)
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
            }
        }
        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: TempiTab.nascita), value: mini.lettura?.chiave)
    }

    private func chiudi() {
        mini.lettura = nil
    }
}

/// 14.0 (37) · RICORDI nella 3V (come la pagina di prova): il luogo più recente; con PORTAMI LÌ la freccia verso il luogo e i metri
/// che scendono, qui, senza aprire Ricordi (FERMA spegne la guida e la bussola); SALVA QUI salva il posto dove si trova.
private struct MiniRicordi: View {
    @ObservedObject var mini: MiniSezioni
    @ObservedObject var bussola: Bussola
    private static let chiaro = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("MiniRicordi");
        let p = mini.posto
        let rotta = p.flatMap { bussola.verso(lat: $0.lat, lon: $0.lon) }
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(p?.nome ?? "Nessun luogo")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(MiniRicordi.chiaro).lineLimit(1)
                HStack(spacing: 4) {
                    if mini.guidaRicordi, let r = rotta {
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Olo.azzurro)
                            .rotationEffect(.degrees(Rotta.relativa(rilevamento: r.rilevamento, direzione: bussola.direzione ?? 0)))
                            .animation(.easeOut(duration: 0.2), value: bussola.direzione)
                    }
                    Text(riga(p, rotta))
                        .font(.system(size: 10)).foregroundStyle(MiniRicordi.chiaro.opacity(0.72)).lineLimit(1)
                }
            }
            HStack(spacing: 6) {
                TastoScheda(testo: "SALVA QUI") { mini.salvaQui() }
                TastoScheda(testo: mini.guidaRicordi ? "FERMA" : "PORTAMI LÌ", rosso: mini.guidaRicordi) { mini.guidaTab() }
            }
            if let e = mini.esitoRicordi { EsitoScheda(testo: e) }
        }
    }

    private func riga(_ p: MiniSezioni.PostoTab?, _ r: (rilevamento: Double, metri: Double)?) -> String {
        guard let p else { return "SALVA QUI ricorda il posto dove si trova" }
        if mini.guidaRicordi {
            guard let r else { return "Cerco la posizione…" }
            return r.metri < 15 ? "Arrivato" : "\(MiniRicordi.metri(r.metri)) · \(MiniRicordi.verso(r.rilevamento))"
        }
        return "Salvato \(p.quando)" + (r.map { " · \(MiniRicordi.metri($0.metri))" } ?? "")
    }

    static func verso(_ g: Double) -> String {
        let nomi = ["a nord", "a nord-est", "a est", "a sud-est", "a sud", "a sud-ovest", "a ovest", "a nord-ovest"]
        let k = Int(((g.truncatingRemainder(dividingBy: 360) + 360 + 22.5) / 45).rounded(.down)) % 8
        return nomi[k]
    }

    static func metri(_ m: Double) -> String { m < 1000 ? "\(Int(m.rounded())) m" : String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",") }
}

struct TastoScheda: View {
    let testo: String
    var acceso = false
    var rosso = false
    let fai: () -> Void
    private static let rossoChiaro = Color(red: 1, green: 107 / 255, blue: 122 / 255)

    var body: some View { let _ = RegistaTocco.conta("TastoScheda");
        Button {
            Suoni.tocco()
            fai()
        } label: {
            Text(testo)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(rosso ? TastoScheda.rossoChiaro : (acceso ? TintaTab.chiaro : Olo.ciano))
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .stroke(rosso ? TastoScheda.rossoChiaro.opacity(acceso ? 1 : 0.75) : (acceso ? TintaTab.chiaro : Olo.azzurro.opacity(0.65)), lineWidth: 1))
                .shadow(color: acceso ? (rosso ? TastoScheda.rossoChiaro.opacity(0.45) : Olo.azzurro.opacity(0.45)) : .clear, radius: 4)
                .areaDito(3)                                       // i 6 punti fra un tasto e l'altro sono metà per uno: niente vuoti
        }
        .buttonStyle(.plain)
        .padding(.top, 1)
    }
}

/// Una voce dell'elenco della scheda: il quadratino da spuntare (Spesa), il testo e il dato a destra (l'ora); un tocco la usa.
private struct VoceScheda: View {
    let testo: String
    let coda: String?
    let spunta: Bool?
    let fai: () -> Void
    private static let colore = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("VoceScheda");
        Button(action: fai) {
            HStack(spacing: 7) {
                if let spunta {
                    Text(spunta ? "✓" : "")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(TintaTab.chiaro)
                        .frame(width: 11, height: 11)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Olo.azzurro.opacity(0.7), lineWidth: 1))
                }
                Text(testo)
                    .font(.system(size: 10.5))
                    .foregroundStyle(VoceScheda.colore)
                    .strikethrough(spunta == true)
                    .opacity(spunta == true ? 0.45 : 1)
                    .lineLimit(1)
                Spacer(minLength: 6)
                if let coda {
                    Text(coda)
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Olo.ciano.opacity(0.85))
                }
            }
            .frame(minHeight: 21)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(spunta == true ? .isSelected : [])
    }
}

/// La risposta di un tocco nella scheda (come la pagina di prova).
private struct EsitoScheda: View {
    let testo: String

    var body: some View { let _ = RegistaTocco.conta("EsitoScheda");
        Text(testo)
            .font(.system(size: 10))
            .foregroundStyle(Olo.ciano)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 4)
    }
}

/// Quante altre voci restano nella sezione.
private struct CodaScheda: View {
    let testo: String

    var body: some View { let _ = RegistaTocco.conta("CodaScheda");
        Text(testo)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(Olo.ciano.opacity(0.6))
            .padding(.top, 2)
    }
}

/// 15.0 (22): la scatola col riquadro di una scheda della 3V (PresaScheda).
private final class RettScheda {
    var r: CGRect = .zero
}

/// 14.0 (31) · IL RITORNO col dito (il signore, 8 dic 17:27: «le tieni premute, le prendi e le lanci nella tab bassa»): la scheda di
/// una sezione tenuta ferma 0,35 s diventa l'ologramma della sua pagina e segue il dito; lasciata sulla tab bassa (o lanciata verso
/// di lei) torna carta; altrove torna al suo posto. Misura anche dove sta (per «giù il meteo»).
struct PresaScheda: ViewModifier {
    let s: SchedaTab
    /// 15.0 (22) (debug della fluidità): dove sta la scheda, in una scatola e non in uno stato: scorrendo la 3V (e mentre la tab entra
    /// ed esce) cambia a ogni fotogramma e, da stato, ridisegnava ogni scheda a ogni fotogramma. Serve solo quando il dito la prende.
    @State private var rett = RettScheda()
    @State private var presa = false
    /// Il dito è giù: se il gesto viene interrotto (lo prende altro) l'ologramma torna al suo posto.
    @GestureState private var tenuta = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
                rett.r = r
                if let v = s.voce { Trascina.condiviso.rettSchede[v] = r }
            }
            // 14.0 (36) (il signore, 10 dic: «lo scorrimento è tremendo nella tab alta… solo in pochi punti lo prende»): la presa era un
            // gesto esclusivo, e dentro la lista che scorre tratteneva il dito: sopra una scheda la 3V non scorreva (solo nei margini).
            // Ora lavora insieme allo scorrimento, come la pressione sull'argomento (20 nov): il dito che si muove entro 0,35 s scorre
            // (la pressione si annulla oltre 10 punti), quello fermo prende la scheda e da lì la lista si ferma (scrollDisabled).
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.35, maximumDistance: 10)
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                    .updating($tenuta) { _, stato, _ in stato = true }
                    .onChanged { v in
                        guard case .second(true, let d) = v else { return }
                        if !presa {
                            // 15.0 (3): mentre si scrive nel box del Browser la pressione è di iOS (incolla), non prende la scheda
                            guard !ZoomTab.tocchiFermi, !Trascina.condiviso.attiva, !Filo.condiviso.scrive else { return }
                            presa = true
                            Trascina.condiviso.prendiGiu(s, centro: CGPoint(x: rett.r.midX, y: rett.r.midY), dito: nil)
                        }
                        if let d { Trascina.condiviso.segui(d.location) }
                    }
                    .onEnded { v in
                        guard presa else { return }
                        presa = false
                        if case .second(true, let d?) = v {
                            Trascina.condiviso.lascia(dito: d.location, velocita: d.velocity)
                        } else {
                            Trascina.condiviso.annulla()
                        }
                    }
            )
            .seCambia(tenuta) { _, giu in
                if !giu, presa { presa = false; Trascina.condiviso.annulla() }
            }
    }
}

/// 15.0 (3) · il box di ricerca della scheda del Browser: scritto e Invio, cerca su Google. Finché si scrive la tab non si nasconde.
private struct BoxCercaWeb: View {
    let cerca: (String) -> Void
    @State private var testo = ""
    @FocusState private var attivo: Bool

    var body: some View { let _ = RegistaTocco.conta("BoxCercaWeb");
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Olo.ciano.opacity(0.75))
            TextField("", text: $testo, prompt: Text("Cerca su Google").foregroundStyle(Olo.ciano.opacity(0.45)))
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255))
                .tint(Olo.ciano)
                .focused($attivo)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityLabel("Cerca su Google")
                .onSubmit {
                    let q = testo
                    testo = ""
                    attivo = false
                    cerca(q)
                }
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Olo.azzurro.opacity(0.65), lineWidth: 1))
        .seCambia(attivo) { _, su in Filo.condiviso.scrive = su }
        .onDisappear { if Filo.condiviso.scrive { Filo.condiviso.scrive = false } }
    }
}

/// 15.0 (3): la riga di Studio o Social, letta fuori dal thread dello schermo quando la scheda arriva (il file dello Studio contiene
/// anche le anteprime dei progetti: letto a ogni disegno fermerebbe le animazioni).
private struct RigaLocale<Contenuto: View>: View {
    let k: String
    @ViewBuilder let contenuto: (SchedeLocali.Riga?) -> Contenuto
    @State private var r: SchedeLocali.Riga?

    var body: some View { let _ = RegistaTocco.conta("RigaLocale");
        contenuto(r)
            .task(id: k) {
                let chiave = k
                r = await Task.detached(priority: .utility) { chiave == "studio" ? SchedeLocali.studio() : SchedeLocali.social() }.value
            }
    }
}

/// 14.0 (36) (il video delle 04:28: con le schede nella 3V uno scatto ogni secondo): i testi vivi di una scheda si rileggono ogni
/// secondo come prima, ma la scheda si ridisegna solo quando cambiano (prima si ricostruiva ogni secondo anche coi testi uguali).
private struct TestiVivi<Contenuto: View>: View {
    let s: SchedaTab
    let vivi: Bool
    @ViewBuilder let contenuto: (String, [String]) -> Contenuto
    @State private var grande: String?
    @State private var piccole: [String]?

    var body: some View { let _ = RegistaTocco.conta("TestiVivi");
        contenuto(grande ?? s.grande, piccole ?? s.piccole)
            .task(id: s.sezione) {
                guard vivi else { return }
                while !Task.isCancelled {
                    if let t = SchedaTab.testi(Regia.condivisa.statoPerTab(s.sezione)) {
                        if t.grande != grande { grande = t.grande }
                        if t.piccole != piccole { piccole = t.piccole }
                    }
                    try? await Task.sleep(for: .seconds(1))
                }
            }
    }
}


/// Il piccolo ologramma di una scheda (il ritaglio della pagina della sezione), 66 × 46.
private struct OloScheda: View {
    let immagine: UIImage?

    var body: some View { let _ = RegistaTocco.conta("OloScheda");
        Group {
            if let immagine {
                Image(uiImage: immagine).resizable().scaledToFill()
            } else {
                Color.clear
            }
        }
        .frame(width: 66, height: 46)
        .brightness(0.12)
        .contrast(1.15)
        .background(Color(red: 2 / 255, green: 9 / 255, blue: 11 / 255))
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Olo.azzurro.opacity(0.38), lineWidth: 1))
        .shadow(color: Olo.azzurro.opacity(0.18), radius: 4)
    }
}
/// 14.0 (31) · MUSICA nella 3V: il suo lettore in piccolo. La copertina è l'ologramma (un tocco apre Musica), titolo e artista, la
/// barra del tempo (un tocco ci salta), i tre tasti col bordo (indietro, play/pausa, avanti). Tutto vivo: la barra si rilegge quattro
/// volte al secondo mentre suona (ferma in pausa).
private struct MiniMusica: View {
    let apri: () -> Void
    @ObservedObject private var lettore = LettoreMusica.condiviso
    private static let testo = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("MiniMusica");
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                CopertinaMusica(artwork: lettore.copertina, lato: 46, raggio: 3, nome: lettore.voce == nil ? "Musica" : lettore.titolo)
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Olo.azzurro.opacity(0.38), lineWidth: 1))
                    .shadow(color: Olo.azzurro.opacity(0.18), radius: 4)
                    .contentShape(Rectangle())
                    .onTapGesture { apri() }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Apri Musica")
                VStack(alignment: .leading, spacing: 1) {
                    Text(lettore.voce == nil ? "Niente in riproduzione" : lettore.titolo)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(MiniMusica.testo)
                        .lineLimit(1)
                    Text(lettore.voce == nil ? "Play riparte dagli ascolti recenti" : lettore.artista)
                        .font(.system(size: 10))
                        .foregroundStyle(MiniMusica.testo.opacity(0.72))
                        .lineLimit(1)
                    if lettore.voce != nil {
                        Text(lettore.suona ? "IN RIPRODUZIONE" : "IN PAUSA")
                            .font(.system(size: 10))
                            .foregroundStyle(MiniMusica.testo.opacity(0.72))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if lettore.voce != nil { barra }
            // come la pagina di prova: tre tondi col bordo, quello in mezzo più grande e più chiaro
            HStack(spacing: 12) {
                tasto("backward.end.fill", "Indietro", forte: false) { Task { await LettoreMusica.condiviso.indietro() } }
                tasto(lettore.suona ? "pause.fill" : "play.fill", lettore.suona ? "Pausa" : "Play", forte: true) { Task { await LettoreMusica.condiviso.playPausa() } }
                tasto("forward.end.fill", "Avanti", forte: false) { Task { await LettoreMusica.condiviso.avanti() } }
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// La barra del tempo con i minuti ai lati (scritti a schermo); un tocco ci salta.
    private var barra: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !lettore.suona)) { _ in
            let d = lettore.durata ?? 0, t = min(lettore.tempo, d)
            let f = d > 0 ? t / d : 0
            HStack(spacing: 6) {
                Text(MiniMusica.minuti(t))
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Olo.azzurro.opacity(0.2))
                        Rectangle().fill(Olo.ciano).frame(width: max(2, g.size.width * f)).shadow(color: Olo.ciano, radius: 2)
                    }
                    .frame(height: 2)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { p in
                        guard g.size.width > 0 else { return }
                        Suoni.tocco()
                        LettoreMusica.condiviso.vaiA(Double(p.x / g.size.width))
                    }
                }
                .frame(height: 14)
                Text(MiniMusica.minuti(d))
            }
            .font(.system(size: 8, weight: .semibold, design: .monospaced))
            .foregroundStyle(Olo.ciano.opacity(0.75))
        }
    }

    private static let chiaro = Color(red: 192 / 255, green: 250 / 255, blue: 250 / 255)     // #bff6ff

    private func tasto(_ icona: String, _ nome: String, forte: Bool, _ fai: @escaping () -> Void) -> some View {
        let lato: CGFloat = forte ? 32 : 26
        return Button {
            Suoni.tocco()
            fai()
        } label: {
            Image(systemName: icona)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(MiniMusica.chiaro)
                .frame(width: lato, height: lato)
                .overlay(Circle().stroke(forte ? MiniMusica.chiaro : Olo.azzurro.opacity(0.7), lineWidth: 1))
                .shadow(color: forte ? Olo.azzurro.opacity(0.35) : .clear, radius: 4)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nome)
    }

    private static func minuti(_ s: Double) -> String {
        let n = max(0, Int(s.rounded(.down)))
        return String(format: "%d:%02d", n / 60, n % 60)
    }
}

/// 14.0 (36) · il dito sta girando il modellino di LiDAR nella 3V: per un attimo dopo l'ultimo movimento lo swipe che chiude l'argomento
/// e quello che manda via la tab non valgono (le loro fini possono arrivare prima o dopo quella del giro: per questo un tempo, non un sì/no).
enum GiraModello {
    private static var ultimo = Date.distantPast
    static func segna() { ultimo = Date() }
    static var attivo: Bool { Date().timeIntervalSince(ultimo) < 0.35 }
}

/// 14.0 (34) · LIDAR nella 3V (come la pagina di prova): l'ultima stanza scansionata in fil di ferro olografico (pareti, porte,
/// finestre), girata col dito di lato; un tocco senza girarla apre LiDAR.
private struct MiniLidar: View {
    let stanza: ScansioneLidar
    let apri: () -> Void
    @State private var giro: Double = -0.6
    @GestureState private var gira: Double = 0
    @State private var giraOra: Double = 0                  // dopo iOS 18 (TrascinaDiLato)
    private static let testo = Color(red: 230 / 255, green: 244 / 255, blue: 248 / 255)

    var body: some View { let _ = RegistaTocco.conta("MiniLidar");
        // 14.0 (36) (il signore, 10 dic: «il modellino è veramente troppo grande… fallo più piccolo che lo possiamo girare, ma non va a
        // dare noia ad altre cose e non rischia di far chiudere la sezione con un movimento sbagliato»): come le altre schede, la stanza
        // al posto dell'ologramma (66 × 46) e i dati accanto. Si gira col dito di lato; in su e in giù la lista scorre; mentre gira, lo
        // swipe che chiude l'argomento e quello che manda via la tab non valgono (GiraModello); un tocco apre LiDAR.
        HStack(alignment: .top, spacing: 8) {
            Canvas { ctx, size in RegistaTocco.tela("TrascinaTab:1916"); MiniLidar.disegna(stanza, angolo: giro + gira + giraOra, in: &ctx, size: size) }
                .frame(width: 66, height: 46)
                .background(Color(red: 2 / 255, green: 9 / 255, blue: 11 / 255))
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Olo.azzurro.opacity(0.38), lineWidth: 1))
                .shadow(color: Olo.azzurro.opacity(0.18), radius: 4)
                .contentShape(Rectangle())
                .modifier(TrascinaDiLato(verso: 0, rapporto: 1, diSempre:
                    DragGesture(minimumDistance: 4)
                        .updating($gira) { v, stato, _ in
                            guard abs(v.translation.width) > abs(v.translation.height) else { return }
                            stato = Double(v.translation.width) * MiniLidar.passo
                        }
                        .onChanged { v in if abs(v.translation.width) > abs(v.translation.height) { GiraModello.segna() } }
                        .onEnded { v in
                            guard abs(v.translation.width) > abs(v.translation.height) else { return }
                            GiraModello.segna()
                            giro += Double(v.translation.width) * MiniLidar.passo
                        },
                    muove: { s in
                        GiraModello.segna()
                        giraOra = Double(s.x) * MiniLidar.passo
                    },
                    fine: { s, _ in
                        GiraModello.segna()
                        giro += Double(s?.x ?? 0) * MiniLidar.passo
                        giraOra = 0
                    }))
                .onTapGesture { apri() }
                .accessibilityLabel("La stanza \(stanza.nome) in 3D: un tocco apre LiDAR")
            VStack(alignment: .leading, spacing: 1) {
                Text("\(stanza.nome) · \(LidarFormato.m2(stanza.area))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(MiniLidar.testo)
                    .lineLimit(1)
                Text("Altezza \(LidarFormato.m(stanza.altezza, 2)) · \(MiniLidar.conta(stanza.porte.count, "porta", "porte")), \(MiniLidar.conta(stanza.finestre.count, "finestra", "finestre"))")
                    .font(.system(size: 10))
                    .foregroundStyle(MiniLidar.testo.opacity(0.72))
                    .lineLimit(2)
                Text("La giri col dito di lato")
                    .font(.system(size: 10))
                    .foregroundStyle(MiniLidar.testo.opacity(0.72))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Quanto gira per punto di dito (radianti): nel riquadro piccolo un passaggio da un lato all'altro è circa mezzo giro.
    private static let passo: Double = 0.045

    private static func conta(_ n: Int, _ una: String, _ tante: String) -> String { n == 1 ? "1 \(una)" : "\(n) \(tante)" }

    /// Le linee della stanza (in metri): pavimento e soffitto di ogni parete, gli spigoli, porte e finestre (come il mockup).
    private static func linee(_ s: ScansioneLidar) -> [(SIMD3<Double>, SIMD3<Double>, Double)] {
        let h = max(s.altezza, 2)
        var l: [(SIMD3<Double>, SIMD3<Double>, Double)] = []
        for p in s.pareti {
            let a0 = SIMD3(p.ax, 0, p.az), b0 = SIMD3(p.bx, 0, p.bz), a1 = SIMD3(p.ax, h, p.az), b1 = SIMD3(p.bx, h, p.bz)
            l += [(a0, b0, 1), (a1, b1, 1), (a0, a1, 1), (b0, b1, 1)]
        }
        func rettangolo(_ t: TrattoPianta, _ basso: Double, _ alto: Double) {
            let a0 = SIMD3(t.ax, basso, t.az), b0 = SIMD3(t.bx, basso, t.bz), a1 = SIMD3(t.ax, alto, t.az), b1 = SIMD3(t.bx, alto, t.bz)
            l += [(a0, b0, 0.8), (a1, b1, 0.8), (a0, a1, 0.8), (b0, b1, 0.8)]
        }
        for p in s.porte { rettangolo(p, p.basso ?? 0, p.alto ?? min(2.1, h)) }
        for f in s.finestre { rettangolo(f, f.basso ?? 1, f.alto ?? min(2.2, h)) }
        return l
    }

    private static func disegna(_ s: ScansioneLidar, angolo: Double, in ctx: inout GraphicsContext, size: CGSize) {
        let tutte = linee(s)
        guard !tutte.isEmpty, size.width > 0 else { return }
        let punti = tutte.flatMap { [$0.0, $0.1] }
        let cx = (punti.map(\.x).min()! + punti.map(\.x).max()!) / 2, cz = (punti.map(\.z).min()! + punti.map(\.z).max()!) / 2
        let cy = max(s.altezza, 2) / 2
        let raggio = punti.map { hypot($0.x - cx, $0.z - cz) }.max() ?? 1
        let ca = cos(angolo), sa = sin(angolo), b = -0.42, cb = cos(b), sb = sin(b)
        let k = min(Double(size.width) * 0.88 / (2 * max(raggio, 0.5)), Double(size.height) * 0.86 / (2 * (cy * cb + raggio * abs(sb))))
        func proietta(_ q: SIMD3<Double>) -> (CGPoint, Double) {
            let x = q.x - cx, y = q.y - cy, z = q.z - cz
            let rx = x * ca + z * sa, rz = -x * sa + z * ca, ry = y * cb - rz * sb, rz2 = y * sb + rz * cb, f = 6 / (6 + rz2)
            return (CGPoint(x: Double(size.width) / 2 + rx * k * f, y: Double(size.height) / 2 - ry * k * f), rz2)
        }
        ctx.addFilter(.shadow(color: Olo.azzurro.opacity(0.8), radius: 2))
        for (a, c, forza) in tutte {
            let (p, za) = proietta(a), (q, zc) = proietta(c)
            let alfa = forza * max(0.25, min(1, 0.75 - (za + zc) / 2 * 0.18))
            var tratto = Path()
            tratto.move(to: p)
            tratto.addLine(to: q)
            ctx.stroke(tratto, with: .color(Olo.ciano.opacity(alfa)), lineWidth: forza < 1 ? 0.8 : 1.1)
        }
    }
}

/// 14.0 (31) · BROWSER nella 3V: il video di YouTube che stava guardando riparte da dove era; si tocca e si usa come sempre.
private struct MiniVideo: View {
    let video: VideoTab

    var body: some View { let _ = RegistaTocco.conta("MiniVideo");
        VStack(alignment: .leading, spacing: 4) {
            LettoreYouTube(id: video.id, inizio: video.da)
                .frame(width: BloccoMediaFilo.largo, height: (BloccoMediaFilo.largo * 9 / 16).rounded())
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Olo.ciano.opacity(0.38), lineWidth: 1))
                .id(video.id)
            if !video.titolo.isEmpty {
                Text(video.titolo)
                    .font(.system(size: 10))
                    .foregroundStyle(TintaTab.chiaro.opacity(0.8))
                    .lineLimit(2)
            }
        }
        .padding(.top, 2)
    }
}
#endif
