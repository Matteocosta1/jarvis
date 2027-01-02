#if os(iOS)
import Foundation
import SwiftUI
import Combine
import QuartzCore
import UIKit

// MARK: - MARK XVI · LA REGIA DEL PALCO
// Un posto solo per il tempo, le dita e chi si sposta: le icone attorno al reattore, i cinque cerchi, la ruota grande, le due tab.
// (il signore, 23 dic 05:19: «molto fluido, molto omogeneo… sfruttare tutto l'hardware… fai sì che non ci siano conflitti»)
//  · un solo orologio a 120 Hz (CADisplayLink), che si ferma da solo quando non si muove niente;
//  · un solo riconoscitore per tutte le dita, sulla finestra: decide lui se è un tocco, la ruota, un pizzico; SwiftUI non fa a gara;
//  · la schermata di JARVIS non si ridisegna mai: si ridisegnano solo l'anello o i cerchi, e solo quando cambiano.

/// Il battito di una sola vista: la fa ridisegnare, e nessun'altra.
final class BattitoPalco: ObservableObject {
    @Published private(set) var n = 0
    func batti() { n &+= 1 }
}

final class PalcoIcone: NSObject {
    /// Quello della schermata (uno solo): lo svegliano le tab quando si aprono o si spostano.
    private(set) static weak var attuale: PalcoIcone?
    let ruota = RuotaCorona()
    private(set) var fisica = FisicaCerchi(gruppi: [], angoli: [])
    private(set) var gruppi: [GruppoAnello] = []
    private(set) var angoli: [Double] = []
    private(set) var nomi: [String] = []
    private(set) var passo: Double = 0.2
    private(set) var figure = FigurePalco()
    private(set) var stato = StatoAnello()
    /// L'icona sotto il dito, dentro un cerchio aperto (−1 nessuna).
    private(set) var premuta = -1
    /// Adesso, con lo stesso orologio delle dita.
    private(set) var ora: Double = CACurrentMediaTime()

    let anello = BattitoPalco()
    let cerchi = BattitoPalco()
    /// Quello che segue i cerchi da fuori: il tasto VISTA, le scritte sotto il reattore, le coordinate della ghiera.
    let intorno = BattitoPalco()

    /// Si è toccata l'icona `k`: apre la sua sezione.
    var apri: (Int) -> Void = { _ in }
    /// Le dita sono del palco: JARVIS davanti, niente tastiera, tendina o menu sopra (lo dice la schermata).
    private(set) var libero = false
    /// Quello che ha detto la schermata: niente sezione, tastiera, tendina o menu sopra JARVIS.
    private var schermataLibera = false
    func libera(_ si: Bool) {
        schermataLibera = si
        aggiornaLibero()
    }
    /// Le pagine olografiche sono sopra JARVIS (lo dice il contenitore). Le dita del palco stanno sulla finestra e da sole non lo vedono: senza,
    /// un tocco su una pagina apriva anche l'icona che c'era sotto, e scorrendole girava la ruota.
    static var pagineSopra = false { didSet { if pagineSopra != oldValue { attuale?.aggiornaLibero() } } }
    /// Le foto della chat o la mail della 3V aperte sopra a tutto: le dita sono loro, anche ai bordi e nel pizzico della tab alta.
    static var sottoUnFoglio: Bool { FotoOcchi.condivise.dallaChat != nil || MiniSezioni.condivise.lettura != nil }
    /// Stanno sopra anche alle sezioni: aperta una sezione a voce restavano davanti loro, e «Jarvis, chiudi» non le chiudeva.
    static func chiudiFogli() {
        if FotoOcchi.condivise.dallaChat != nil { withAnimation(.easeIn(duration: 0.16)) { FotoOcchi.condivise.dallaChat = nil } }
        if MiniSezioni.condivise.lettura != nil { MiniSezioni.condivise.lettura = nil }
    }

    private func aggiornaLibero() {
        let si = schermataLibera && !PalcoIcone.pagineSopra
        guard si != libero else { return }
        libero = si
        if !si, dita > 0 { perse() }
        if si, let c = inAttesa { inAttesa = nil; if CACurrentMediaTime() < attesaFino { esegui(c) } }
    }
    /// Un comando a voce detto con una sezione (o la tastiera, la tendina) davanti: la schermata si libera e poi si fa.
    var sgombra: () -> Void = {}
    private var inAttesa: ComandoPalco?
    private var attesaFino: Double = 0
    /// Un pizzico comincia: la tendina tirata a metà risale.
    var pizzicoIniziato: () -> Void = {}
    /// La corona sullo schermo (coordinate della finestra) e il suo lato: da lì il centro e la misura vera.
    var rett: CGRect = .zero
    var lato: CGFloat = 372
    /// Una sezione copre JARVIS del tutto: il tempo si ferma.
    var coperto = false {
        didSet {
            guard coperto != oldValue else { return }
            if coperto {                                               // coperto, il tempo si ferma: niente resta a metà strada
                fisica.posa(CACurrentMediaTime())
                daParte(alta: 0, bassa: 0, viaBassa: 0)
                fermaOrologio()
                anello.batti()
                cerchi.batti()
                intorno.batti()
            } else {
                sveglia(per: 0.8)
            }
        }
    }
    /// Si scrive: i cerchi rientrano nel reattore che vola.
    var chat = false { didSet { if chat != oldValue { fisica.intorno.chat = chat; if chat { ruota.spegni() }; sveglia() } } }
    /// JARVIS ascolta, pensa o parla.
    var voce = false { didSet { if voce != oldValue { fisica.intorno.voce = voce; sveglia() } } }
    /// Occhi o Cucina al lavoro: la loro icona resta accesa.
    var alLavoro = -1 { didSet { if alLavoro != oldValue { stato.alLavoro = alLavoro; anello.batti(); sveglia() } } }

    private var orologio: CADisplayLink?
    private var veloce = true
    private var prima: Double = 0
    private var giroPrima: Double = 0
    private var veloDa: Double = -9
    private var ultimoSuono: [String: Double] = [:]
    private let colpo = UIImpactFeedbackGenerator(style: .soft)
    private(set) var installato = false
    private var trackpadMac: AnyObject?

    // MARK: si prepara una volta

    /// Le icone della corona, nell'ordine: gruppo, simbolo, nome; e i loro angoli.
    func prepara(_ voci: [(gruppo: String, icona: String, nome: String)], angoli a: [Double]) {
        defer { disegnaSeDavanti() }
        guard angoli.isEmpty, voci.count == a.count, a.count > 1 else { return }
        simboli = voci.map(\.icona)
        angoli = a
        nomi = voci.map(\.nome)
        passo = abs(a[1] - a[0])
        var g: [GruppoAnello] = []
        for (k, v) in voci.enumerated() {
            if let u = g.last, u.nome == v.gruppo { g[g.count - 1] = GruppoAnello(nome: u.nome, da: u.da, a: k) } else { g.append(GruppoAnello(nome: v.gruppo, da: k, a: k)) }
        }
        gruppi = g
        let f = FisicaCerchi(gruppi: voci.map(\.gruppo), angoli: a)
        f.suona = { [weak self] s in self?.suona(s) }
        f.vibra = { [weak self] in self?.vibra() }
        f.arrivati = { [weak self] in self?.ruota.azzera() }
        fisica = f
    }
    private var simboli: [String] = []
    private var disegnate = false

    /// Le figure si fanno solo con l'app davanti: svegliata da dietro (l'orologio, la chiamata di JARVIS) iOS può restituirle vuote, e le icone
    /// resterebbero invisibili finché l'app non si riapre da capo. Chiamata all'avvio e a ogni ritorno davanti: fatte una volta, non fa niente.
    func disegnaSeDavanti() {
        guard !disegnate, !simboli.isEmpty, UIApplication.shared.applicationState != .background else { return }
        disegnate = true
        disegna()
    }

    /// Le figure ferme che servono subito: il vetro e i 27 disegni delle icone, prima che all'avvio si muova qualcosa. 2 gen 2027 (fluidità): i disegni si facevano
    /// uno alla volta proprio mentre le icone si accendevano, e ognuno costava un fotogramma. Il resto si fa a avvio fermo (`disegnaIlResto`): JARVIS compare prima.
    private func disegna() {
        figure.disco = PalcoIcone.figura(34, 34, scala: 4.5) { g in DisegnoPalco.vetro(g, 17, 17, 15.2, 1) }
        if figure.disegni.count != simboli.count || figure.disegni.contains(where: { $0 == nil }) { figure.disegni = PalcoIcone.disegni(simboli) }
        // l'app è uscita proprio adesso e qualcuna manca: si rifanno al ritorno
        if figure.disegni.contains(where: { $0 == nil }) { disegnate = false }
        anello.batti()
    }

    /// I vetri dei cinque cerchi, i numeri della ghiera, le lettere del rullo e le icone vive: una cosa alla volta, a corona e chat finite, quando non si muove
    /// niente. Chi le chiede prima le vede lo stesso, disegnate dal vivo.
    func disegnaIlResto() async {
        let a = angoli
        var lavori: [() -> Void] = [
            { [self] in figure.cerchio = PalcoIcone.figura(264, 264, scala: 1.5) { g in DisegnoPalco.vetroCerchio(g, 132, denso: false) } },
            { [self] in figure.denso = PalcoIcone.figura(264, 264, scala: 1.5) { g in DisegnoPalco.vetroCerchio(g, 132, denso: true) } },
            { [self] in figure.numeri = PalcoIcone.figura(240, 240, scala: 3) { g in DisegnoPalco.numeriGhiera(g, angoli: a) } },
            { LettereRullo.prepara(RulloNomi.nomi) },
        ]
        for n in Vive.nomi { lavori.append { _ = Vive.parti(n) } }
        for fai in lavori {
            while UIApplication.shared.applicationState == .background { try? await Task.sleep(for: .seconds(1)) }      // da dietro iOS può darle vuote
            fai()
            try? await Task.sleep(for: .milliseconds(12))
        }
    }

    private static func figura(_ w: CGFloat, _ h: CGFloat, scala: CGFloat, _ disegno: @escaping (GraphicsContext) -> Void) -> Image? {
        let r = ImageRenderer(content: Canvas { gc, _ in RegistaTocco.tela("PalcoIcone:168"); disegno(gc) }.frame(width: w, height: h))
        r.scale = scala
        guard let cg = r.cgImage, !vuota(cg) else { return nil }
        return Image(decorative: cg, scale: scala)
    }

    /// I simboli delle icone, ognuno nel riquadro di 30 × 30, lo stesso disegno di sempre: una striscia sola, poi ritagliata (come le lettere del rullo).
    private static func disegni(_ simboli: [String]) -> [Image?] {
        let lato: CGFloat = 30, scala: CGFloat = 4.5                   // nitida anche con la lente (×1,5 su uno schermo ×3)
        let striscia = HStack(spacing: 0) {
            ForEach(Array(simboli.enumerated()), id: \.offset) { _, s in
                Group {
                    if s == "profiler" { IconaProfiler() } else if s == "satellite" { IconaSatellite(lato: 18) } else { Image(systemName: s) }
                }
                .frame(width: lato, height: lato)
                .clipped()
            }
        }
        .font(.system(size: 15))
        .symbolRenderingMode(.monochrome)
        .foregroundStyle(Tinta.c)
        let r = ImageRenderer(content: striscia), largo = lato * scala
        r.scale = scala
        guard let cg = r.cgImage.map(inMemoria), cg.width == Int(largo.rounded()) * simboli.count else { return simboli.map { _ in nil } }
        return simboli.indices.map { (k: Int) -> Image? in
            guard let q = cg.cropping(to: CGRect(x: CGFloat(k) * largo, y: 0, width: largo, height: CGFloat(cg.height))), !vuota(q) else { return nil }
            return Image(decorative: q, scale: scala)
        }
    }

    /// Una striscia letta dalla scheda grafica una volta sola: se no ogni suo ritaglio la rilegge, quando si controlla e la prima volta che si vede.
    nonisolated static func inMemoria(_ cg: CGImage) -> CGImage {
        guard let c = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0, space: cg.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return cg }
        c.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return c.makeImage() ?? cg
    }

    /// Una figura uscita trasparente non si usa: si disegna dal vivo.
    static func vuota(_ cg: CGImage) -> Bool {
        var punto: [UInt8] = [0, 0, 0, 0]
        punto.withUnsafeMutableBytes { b in
            guard let c = CGContext(data: b.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            c.interpolationQuality = .high
            c.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return punto[3] == 0
    }

    // MARK: l'orologio

    /// Qualcosa sta per muoversi (una tab che si apre: il suo posto arriva un attimo dopo): il tempo resta acceso per `quanto` secondi.
    func sveglia(per quanto: Double) {
        svegliaFino = max(svegliaFino, CACurrentMediaTime() + quanto)
        sveglia()
    }
    private var svegliaFino: Double = 0

    /// Qualcosa si muove: il tempo riparte.
    func sveglia() {
        guard orologio == nil, !coperto, !angoli.isEmpty else { return }
        let l = CADisplayLink(target: self, selector: #selector(scandisci(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        orologio = l
        veloce = true
        prima = 0
    }

    private func fermaOrologio() {
        orologio?.invalidate()
        orologio = nil
        if misurata != nil { misurata = nil; Fotogrammi.condiviso.palco(nil) }
    }

    /// La misura dei fotogrammi persi di ogni movimento. La ruota che scatta da un'icona all'altra è un movimento solo.
    private func misura(_ scena: String?) {
        if scena != nil { misuraDa = ora } else if misurata != nil, ora - misuraDa < 0.15 { return }
        guard scena != misurata else { return }
        misurata = scena
        Fotogrammi.condiviso.palco(scena)
    }
    private var misurata: String?
    private var misuraDa: Double = 0

    @objc private func scandisci(_ l: CADisplayLink) {
        ora = l.targetTimestamp
        let dt = prima == 0 ? 1.0 / 120 : min(0.05, max(0.001, ora - prima))
        prima = ora
        let f = fisica
        f.intorno.giroRuota = ruota.giro
        f.intorno.ruotaViva = ruota.vivo
        guardaTab()
        let mosso = f.passo(dt, ora), ruotaMossa = passoRuota(dt)
        aggiornaTab()
        if mosso || ruotaMossa || stato.alLavoro >= 0 {
            stato.t = ora
            anello.batti()
        }
        if f.attiva { cerchi.batti() } else if eraAttiva { cerchi.batti() }          // l'ultimo fotogramma li toglie
        if mosso || eraAttiva != f.attiva { intorno.batti() }
        eraAttiva = f.attiva
        misura(f.scena ?? (ruotaMossa && ruota.vivo && !f.attiva ? "palco-ruota" : nil))
        // fermi, i cinque segni respirano: 60 fotogrammi bastano, i 120 tornano al primo movimento
        cambiaRitmo(mosso || ruotaMossa || dita > 0)
        if !f.attiva, !ruotaMossa, !mosso, stato.alLavoro < 0, dita == 0, ora > svegliaFino, f.riposa(ora) { fermaOrologio() }
    }
    private var eraAttiva = false

    private func cambiaRitmo(_ v: Bool) {
        guard v != veloce, let l = orologio else { return }
        veloce = v
        l.preferredFrameRateRange = v ? CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120) : CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    }

    /// La GHIERA 3 cresce e si ritira, l'onda segue il giro, il velo passa da un gruppo all'altro.
    private func passoRuota(_ dt: Double) -> Bool {
        let vecchio = stato, viva = ruota.vivo
        stato.giro = ruota.giro
        stato.lente = ruota.lente
        stato.scelta = viva ? ruota.scelta : -1
        stato.nata = viva && ruota.creataDa != nil
        let v = (ruota.giro - giroPrima) / dt
        giroPrima = ruota.giro
        stato.velocita += (v - stato.velocita) * (1 - exp(-dt / 0.058))
        if abs(stato.velocita) < 0.002 { stato.velocita = 0 }
        stato.onda += stato.velocita * dt * 1.4
        let meta: Double = viva ? 1 : 0
        stato.ghiera = abs(stato.ghiera - meta) < 0.004 ? meta : stato.ghiera + (meta - stato.ghiera) * (1 - exp(-dt / (viva ? 0.17 : 0.09)))
        guard stato.ghiera > 0 else { stato.onda = 0; return vecchio != stato }
        var g = stato.gruppo, m = Double.infinity
        for (i, q) in gruppi.enumerated() {
            for k in q.da...q.a {
                let d = DisegnoPalco.distanza(angoli[k] + ruota.giro, DisegnoPalco.cima)
                if d < m { m = d; g = i }
            }
        }
        if g != stato.gruppo { stato.gruppo = g; veloDa = ora }
        stato.velo = min(1, (ora - veloDa) / 0.22)
        return vecchio != stato                                       // ferma su un'icona non si ridisegna
    }

    // MARK: le tab

    /// Dove sono le due tab aperte (coordinate della finestra), al loro posto e alla loro misura; nil: chiuse.
    private(set) var tabAlta: CGRect?
    private(set) var tabBassa: CGRect?

    /// Le tab si guardano a ogni passo del tempo: una riga di conti, nessun avviso da mandare in giro. 26 dic: e a ogni dito che si appoggia. A riposo
    /// il tempo è fermo: una tab ingrandita, ridotta o con una riga in più valeva ancora com'era prima, e il dito finiva anche alle icone lì sotto.
    fileprivate func guardaTab() {
        let filo = Filo.condiviso, pagine = Pagine.condivisa
        let a: CGRect? = schermataLibera && !filo.daParte && (!filo.visti.isEmpty || filo.vuota) && filo.rettScheda.height > 8 ? filo.rettScheda : nil
        let b: CGRect? = schermataLibera && pagine.su && pagine.avvio == nil && pagine.chiusura == nil && pagine.rett.height > 8 ? pagine.rett : nil
        // mentre si fa da parte il suo riquadro si sposta un poco: vale quello di quando era al suo posto
        if a == nil || tabAlta == nil || fisica.premeAlta < 0.01 { tabAlta = a }
        tabBassa = b
        fisica.intorno.alta = riquadro(tabAlta)
        fisica.intorno.bassa = riquadro(tabBassa)
    }

    private func riquadro(_ r: CGRect?) -> FisicaCerchi.Riquadro? {
        guard let r, r.height > 8, rett.height > 0 else { return nil }
        let k = r.height > 100 ? 24.0 : 16.0                              // sopra il vetro ci sono 24 punti vuoti
        let a = punto(CGPoint(x: r.minX, y: r.minY + k)), b = punto(CGPoint(x: r.maxX, y: r.maxY))
        return FisicaCerchi.Riquadro(x0: a.x, y0: a.y, x1: b.x, y1: b.y)
    }

    private func aggiornaTab() { daParte(alta: fisica.premeAlta, bassa: fisica.premeBassa, viaBassa: fisica.viaBassa) }

    /// Quanto le tab si fanno da parte. Tornata al suo posto, i suoi 10 secondi ripartono da lì, come nel mockup: prima (28 dic) il conto era quello
    /// di quando si era aperta, e poteva riapparire e andarsene dopo un attimo.
    private func daParte(alta a: Double, bassa b: Double, viaBassa v: Double) {
        let tab = TabDaParte.condivise, eraAlta = tab.alta > 0.5, eraBassa = max(tab.bassa, tab.viaBassa) > 0.5
        tab.metti(alta: a, bassa: b, viaBassa: v)
        if eraAlta, a <= 0.5 { Filo.condiviso.programmaNascondi() }
        if eraBassa, max(b, v) <= 0.5 { Pagine.condivisa.programmaNascondi() }
    }

    // MARK: i suoni e le vibrazioni

    /// Un gesto, un suono: mai due volte lo stesso insieme (più cerchi aperti in fila: entro 180 ms ne suona uno).
    private func suona(_ s: FisicaCerchi.Suono) {
        if s == .scatto { Suoni.scattoRuota(); return }
        let chi = "\(s)", adesso = CACurrentMediaTime()
        guard adesso - (ultimoSuono[chi] ?? -9) > 0.18 else { return }
        ultimoSuono[chi] = adesso
        switch s {
        case .scatto: break
        case .tocco, .cerchiVia: Suoni.tocco()
        case .cerchi: Suoni.tonoOlo()
        case .iconeFuori: Suoni.icone(fuori: true)
        case .iconeDentro: Suoni.icone(fuori: false)
        case .apre: Suoni.cerchio(aperto: true)
        case .chiude: Suoni.cerchio(aperto: false)
        }
    }

    private func vibra() {
        let c = colpo
        SuoniTab.condivisi.colPermesso { c.impactOccurred(intensity: 0.5); c.prepare() }      // 24 dic: l'audio si guarda dalla coda, non a dita sullo schermo
    }

    // MARK: l'avvio

    func avvioInizia() { fisica.azzeraAvvio(CACurrentMediaTime()); sveglia() }
    /// Il click dell'icona numero `n` (1…27): si accende lei (e quelle prima, se un click è saltato).
    func avvioAccese(_ n: Int) {
        let adesso = CACurrentMediaTime()
        for k in 0..<min(n, angoli.count) { fisica.accendi(k, adesso) }
        sveglia()
    }
    func avvioFinito() { if !fisica.avviata { fisica.avvioFinito(); anello.batti() }; sveglia() }

    // MARK: i comandi

    /// Il tasto VISTA: il gradino dopo.
    func vista() {
        guard fisica.avviata else { return }
        esegui(.vista)
    }
    /// I comandi a voce (ComandoPalco): la stessa scala delle dita. Con una sezione davanti prima va da parte (resta aperta).
    /// Falso: adesso non si può (l'avvio, o con una sezione davanti è una frase sua): la frase va avanti. Niente da chiudere: il suono dell'errore.
    func comando(_ c: ComandoPalco) -> Bool {
        guard fisica.avviata, !angoli.isEmpty else { return false }
        if libero { if !esegui(c) { Suoni.errore() }; return true }
        switch c {
        case .vista, .chiudi: return false                             // con una sezione davanti queste frasi sono sue
        default: break
        }
        inAttesa = c
        attesaFino = CACurrentMediaTime() + 3
        sgombra()
        Task { @MainActor [weak self] in                               // non si è liberata (un allarme davanti): lo dice il suono, mai il silenzio
            try? await Task.sleep(for: .seconds(3.2))
            guard let self, self.inAttesa != nil, CACurrentMediaTime() >= self.attesaFino else { return }
            self.inAttesa = nil
            Suoni.errore()
        }
        return true
    }
    @discardableResult private func esegui(_ c: ComandoPalco) -> Bool {
        let adesso = CACurrentMediaTime(), f = fisica
        func quale(_ nome: String) -> Int? { f.cerchi.firstIndex { $0.nome == nome } }
        var fatto = true
        ruota.spegni()
        switch c {
        case .icone: f.mostraIcone(adesso)
        case .reattore: f.soloReattore(adesso)
        case .cerchi: f.mostraCerchi(adesso)
        case .vista: f.cambiaVista(adesso)
        case .apri(let nome): if let i = quale(nome) { f.apriCerchio(i, adesso) } else { fatto = false }
        case .chiudi(let nome):
            if let nome { fatto = quale(nome).map { f.chiudiCerchio($0, adesso) } ?? false } else { fatto = f.chiudiCerchio(nil, adesso) }
        }
        sveglia()
        return fatto
    }
    /// «Chiudi», «indietro» detti da soli con JARVIS davanti: un gradino indietro, se i cerchi sono in scena. `tutto`: fino alle icone.
    func unPassoIndietro(tutto: Bool = false) -> Bool {
        guard libero, fisica.attiva else { return false }
        return esegui(tutto ? .icone : .chiudi(nil))
    }

    /// Toccata la tab bassa ripiegata: chi arriva dopo vince, la ruota torna a posto e i cerchi aperti si chiudono.
    func lasciaIlPosto() {
        ruota.spegni()
        if fisica.inMano { fisica.chiudiTutti(CACurrentMediaTime()); Suoni.cerchio(aperto: false) }
        sveglia()
    }
    /// Una tab richiamata da lui (dal bordo o a voce) con la ruota ancora accesa: chi arriva dopo vince, la ruota torna a posto e la tab si vede
    /// subito, come nel mockup. Prima (28 dic, misurato) la alta restava nascosta fino a 3 secondi. Col dito sulla ruota, no.
    func ruotaAPosto() {
        guard ruota.vivo, !alLavoroColDito else { return }
        ruota.spegni()
        sveglia()
    }
    /// Una sezione si apre: la ruota torna a posto, i cerchi aperti si richiudono (la vista resta dov'è).
    func sezioneAperta() {
        ruota.spegni()
        fisica.chiudiTutti(CACurrentMediaTime())
        sveglia()
    }

    // MARK: le dita

    /// Quante dita sono sul palco adesso.
    private(set) var dita = 0
    /// Il dito giù è del palco (un'icona, l'anello, un cerchio, un pizzico): la tendina e il reattore sotto non lo prendono.
    private(set) var tiene = false
    private var tieneFino: Double = 0
    var occupato: Bool { tiene || CACurrentMediaTime() < tieneFino }
    /// Un pizzico o una ruota che gira: gli swipe dai bordi che richiamano le tab non partono.
    var alLavoroColDito: Bool { dita > 0 && (fisica.pizzico || fisica.gira || modo.values.contains { if case .gira = $0 { return true } else { return false } }) }
    private var modo: [Int: Modo] = [:]
    private enum Modo { case icona(Int), anello(CGPoint), gira, cerchi, altro }

    /// Un punto della finestra, dal centro del reattore, alla misura del disegno.
    func punto(_ p: CGPoint) -> CGPoint {
        let k = max(0.1, rett.height / max(1, lato))
        return CGPoint(x: (p.x - rett.midX) / k, y: (p.y - rett.midY) / k)
    }
    /// Il palco: largo quanto lo schermo, da sopra le icone a sotto l'ultimo cerchio.
    func dentro(_ p: CGPoint) -> Bool {
        let q = punto(p)
        return abs(q.x) < 215 && q.y > -205 && q.y < 250
    }

    /// L'icona dell'anello sotto un punto (`m` punti di margine attorno al vetro).
    private func icona(_ p: CGPoint, _ m: Double = 7) -> Int? {
        guard fisica.anelloPronto else { return nil }
        var k0: Int?, d0 = 15.2 + m
        for (k, a) in angoli.enumerated() {
            let t = a + ruota.giro, d = hypot(Double(p.x) - DisegnoPalco.anello * cos(t), Double(p.y) - DisegnoPalco.anello * sin(t))
            if d < d0 { d0 = d; k0 = k }
        }
        return k0
    }

    func giu(_ id: Int, _ p0: CGPoint) {
        dita += 1
        let p = punto(p0), adesso = CACurrentMediaTime()
        fisica.intorno.giraAnello = modo.values.contains { if case .gira = $0 { return true } else { return false } }
        if fisica.dito(giu: id, p.x, p.y, adesso) {                                   // il secondo dito: è un pizzico
            tiene = true
            premi(-1)
            ruota.spegni()
            for k in modo.keys { modo[k] = .cerchi }
            modo[id] = .cerchi
            pizzicoIniziato()
        } else if fisica.prende(p.x, p.y) {
            tiene = true
            modo[id] = .cerchi
            if dita == 1 { premi(inCerchio(p)) }
        } else if dita == 1, let k = icona(p) {
            tiene = true
            modo[id] = .icona(k)
            premi(k)
        } else if dita == 1, fisica.anelloPronto, hypot(p.x, p.y) >= DisegnoPalco.anello - 24, hypot(p.x, p.y) <= DisegnoPalco.anello + 44 {
            tiene = true
            modo[id] = .anello(p)
        } else {
            modo[id] = .altro
        }
        inizi[id] = p
        iniziFinestra[id] = p0
        sveglia()
    }
    private var inizi: [Int: CGPoint] = [:]
    private var iniziFinestra: [Int: CGPoint] = [:]

    func muove(_ id: Int, _ p0: CGPoint) {
        let p = punto(p0), adesso = CACurrentMediaTime(), da = inizi[id] ?? p, lungo = hypot(p.x - da.x, p.y - da.y)
        if fisica.dito(muove: id, p.x, p.y, adesso) { premi(-1); sveglia(); return }
        switch modo[id] {
        case .icona, .anello:
            // oltre i 10 punti il dito gira la ruota; meno, è ancora un tocco (la misura di iOS: con 7 il pollice che scivola perdeva il tocco)
            guard lungo >= FisicaCerchi.tocco, fisica.anelloPronto else { return }
            if let q = iniziFinestra[id], GestoFascia.versoUnaTab(da: q, p0.x - q.x, p0.y - q.y) {     // dal bordo verso l'interno: richiama la tab
                modo[id] = .altro
                premi(-1)
                return
            }
            modo[id] = .gira
            premi(-1)
            ruota.inizia(base: angoli, angolo: atan2(da.y, da.x))
            ruota.trascina(angolo: atan2(p.y, p.x))
        case .gira: ruota.trascina(angolo: atan2(p.y, p.x))
        case .cerchi: if lungo >= 12 { premi(-1) }
        default: return
        }
        sveglia()
    }

    func su(_ id: Int, _ p0: CGPoint, annullato: Bool = false) {
        guard inizi.removeValue(forKey: id) != nil else { return }                 // già lasciato (`perse`): non toglie il posto a un dito nuovo
        dita = max(0, dita - 1)
        let adesso = CACurrentMediaTime(), m = modo.removeValue(forKey: id)
        iniziFinestra[id] = nil
        premi(-1)
        let esito = fisica.dito(su: id, adesso, annullato: annullato)
        if case .apri(let k) = esito {
            apri(k)                                                                // aperta la sezione, i cerchi si richiudono (`sezioneAperta`)
        } else if case .gira = m {
            ruota.lascia()
        } else if case .icona(let k) = m, !annullato, esito == .niente {
            apri(k)
        }
        if dita == 0 {
            if tiene { tieneFino = adesso + 0.12 }                                    // i gesti di SwiftUI chiudono un attimo dopo
            tiene = false
            modo = [:]
            inizi = [:]
            iniziFinestra = [:]
        }
        sveglia()
    }

    /// Tutte le dita perse (una notifica di iOS, l'app che esce, il pizzico della tab alta): si lascia tutto, senza aprire niente.
    func perse() {
        for id in Array(inizi.keys) { su(id, .zero, annullato: true) }
        dita = 0
        tiene = false
        premi(-1)
    }

    private func inCerchio(_ p: CGPoint) -> Int {
        var k0 = -1, d0 = 24.0
        for g in fisica.cerchi where g.e > 0.6 {
            for (j, k) in g.icone.enumerated() {
                let q = fisica.nelCerchio(g, j), d = hypot(q.x - p.x, q.y - p.y)
                if d < d0 { d0 = d; k0 = k }
            }
        }
        return k0
    }

    private func premi(_ k: Int) {
        guard k != stato.premuta || k != premuta else { return }
        stato.premuta = k
        premuta = k
        anello.batti()
    }

    // MARK: il trackpad del Mac

    func trackpad(_ p0: CGPoint, scala: Double) {
        let p = punto(p0)
        ruota.spegni()
        tiene = true
        fisica.trackpad(p.x, p.y, scala: scala, CACurrentMediaTime())
        sveglia()
    }
    func trackpadFine() {
        fisica.trackpadFine(CACurrentMediaTime())
        tiene = false
        tieneFino = CACurrentMediaTime() + 0.12
        sveglia()
    }
}

// MARK: - LE DITA SULLA FINESTRA

/// Guarda tutte le dita che partono dal palco e le passa alla regia. Non riconosce mai niente e non toglie niente a nessuno (come
/// OsservaTocchi): chi sta sotto chiede alla regia se il dito è già suo (`occupato`).
private final class DitaPalco: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private weak var palco: PalcoIcone?
    private var numeri: [ObjectIdentifier: Int] = [:]
    private var prossimo = 1

    init(_ palco: PalcoIcone) {
        self.palco = palco
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive tocco: UITouch) -> Bool {
        guard let palco, let w = view as? UIWindow, w.rootViewController?.presentedViewController == nil, palco.libero, !PalcoIcone.sottoUnFoglio else { return false }
        // un menu di iOS aperto (la fotocamera) sta fuori dalla schermata: toccare fuori lo chiude e basta
        if let mia = w.rootViewController?.view, let v = tocco.view, !v.isDescendant(of: mia) { return false }
        let p = tocco.location(in: nil)
        if ManoRullo.prende(p) { return false }                                           // 2 gen 2027: il rullo aperto sta sopra le icone di PERCEPTION
        palco.guardaTab()
        // sopra una tab aperta il dito è della tab (sparita con la ruota in mano, no)
        if let r = palco.tabAlta, TabDaParte.condivise.alta < 0.5, r.contains(p) { return false }
        if PizzicoAlta.condiviso.aspetta(p) { return false }                              // il secondo dito del pizzico della tab alta
        if let r = palco.tabBassa, TabDaParte.condivise.viaBassa < 0.5, r.contains(p), !(TabDaParte.condivise.bassa > 0.5 && palco.prendeCerchio(p)) { return false }
        return palco.dentro(p)
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches {
            let n = prossimo
            prossimo += 1
            numeri[ObjectIdentifier(t)] = n
            palco?.giu(n, t.location(in: nil))
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        for t in touches { if let n = numeri[ObjectIdentifier(t)] { palco?.muove(n, t.location(in: nil)) } }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lascia(touches, annullate: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lascia(touches, annullate: true) }

    private func lascia(_ touches: Set<UITouch>, annullate: Bool) {
        for t in touches { if let n = numeri.removeValue(forKey: ObjectIdentifier(t)) { palco?.su(n, t.location(in: nil), annullato: annullate) } }
        if numeri.isEmpty { state = .failed }                                         // pronto per il prossimo gesto
    }
    override func reset() {
        super.reset()
        if !numeri.isEmpty { numeri = [:]; palco?.perse() }
    }
}

/// Il pizzico del trackpad sul Mac (nessun dito sullo schermo).
private final class TrackpadPalco: NSObject, UIGestureRecognizerDelegate {
    private weak var palco: PalcoIcone?
    private var mio = false
    init(_ palco: PalcoIcone) { self.palco = palco }

    @objc func pizzica(_ g: UIPinchGestureRecognizer) {
        guard let palco else { return }
        let p = g.location(in: nil)
        switch g.state {
        case .began:
            mio = palco.libero && palco.dentro(p)
            if mio { palco.trackpad(p, scala: Double(g.scale)) }
        case .changed: if mio { palco.trackpad(p, scala: Double(g.scale)) }
        case .ended, .cancelled, .failed:
            if mio { palco.trackpadFine() }
            mio = false
        default: break
        }
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith altro: UIGestureRecognizer) -> Bool { true }
}

extension PalcoIcone {
    /// Il dito parte dentro un cerchio aperto: è la sua ruota, gli swipe dai bordi non lo prendono.
    func sulCerchioAperto(_ p: CGPoint) -> Bool {
        guard libero, fisica.attiva else { return false }
        let q = punto(p)
        return fisica.cerchi.contains { $0.e > 0.5 && hypot(Double(q.x) - $0.x, Double(q.y) - $0.y) < $0.r }
    }
    func prendeCerchio(_ p: CGPoint) -> Bool {
        let q = punto(p)
        return fisica.prende(q.x, q.y)
    }

    /// Attacca il riconoscitore alla finestra (una volta sola).
    func installa() {
        guard !installato, let w = FasciaAlta.finestra else { return }
        installato = true
        PalcoIcone.attuale = self
        PizzicoAlta.condiviso.installa()
        w.addGestureRecognizer(DitaPalco(self))
        guard ProcessInfo.processInfo.isiOSAppOnMac else { return }
        let t = TrackpadPalco(self), g = UIPinchGestureRecognizer(target: t, action: #selector(TrackpadPalco.pizzica(_:)))
        g.cancelsTouchesInView = false
        g.allowedTouchTypes = []
        g.delegate = t
        w.addGestureRecognizer(g)
        trackpadMac = t
    }
}

// MARK: - LE VISTE DEL PALCO

/// L'anello: le icone di vetro, i nomi dei gruppi, la GHIERA 3. Si ridisegna solo quando si muove.
struct VistaAnello: View {
    let palco: PalcoIcone
    @ObservedObject private var battito: BattitoPalco
    init(palco: PalcoIcone) { self.palco = palco; _battito = ObservedObject(wrappedValue: palco.anello) }

    var body: some View { let _ = RegistaTocco.conta("VistaAnello");
        Canvas { gc, size in RegistaTocco.tela("PalcoIcone:720");
            var g = gc
            g.translateBy(x: size.width / 2, y: size.height / 2)
            DisegnoPalco.disegnaAnello(g, palco.fisica, palco.stato, gruppi: palco.gruppi, angoli: palco.angoli, passo: palco.passo, figure: palco.figure)
        }
        .frame(width: 420, height: 420)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// I cinque cerchi, sopra il reattore.
struct VistaCerchi: View {
    let palco: PalcoIcone
    @ObservedObject private var battito: BattitoPalco
    init(palco: PalcoIcone) { self.palco = palco; _battito = ObservedObject(wrappedValue: palco.cerchi) }

    var body: some View { let _ = RegistaTocco.conta("VistaCerchi");
        Canvas { gc, size in RegistaTocco.tela("PalcoIcone:738");
            guard palco.fisica.attiva else { return }
            var g = gc
            g.translateBy(x: size.width / 2, y: size.height / 2)
            DisegnoPalco.disegnaCerchi(g, palco.fisica, giro: palco.stato.giro, angoli: palco.angoli, nomi: palco.nomi, figure: palco.figure,
                                       premuta: palco.premuta, ora: palco.ora)
        }
        .frame(width: 420, height: 520)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// VISTA: a destra sotto il reattore, dove arriva il pollice. Mostra dove porta: i cinque cerchi, oppure l'anello di icone. Sparisce mentre
/// si parla e se un cerchio aperto ci arriva sopra.
/// 2 gen 2027 (il signore: «vorrei che tu abbassassi anche l'icona della view così che sia sulla stessa linea di "in attesa"… ma rimanere a destra»): sta
/// alla stessa altezza della scritta della fase in tutte e due le viste. Coi cerchi la scritta scende (ScritteSottoCerchi) e lui scende con lei.
struct TastoVista: View {
    let palco: PalcoIcone
    let nascosto: Bool
    /// Dal centro del reattore: l'altezza della scritta con le icone, e di quanto scende coi cerchi.
    let riga: CGFloat, scende: CGFloat
    @ObservedObject private var battito: BattitoPalco
    init(palco: PalcoIcone, nascosto: Bool, riga: CGFloat, scende: CGFloat) {
        self.palco = palco
        self.nascosto = nascosto
        self.riga = riga
        self.scende = scende
        _battito = ObservedObject(wrappedValue: palco.intorno)
    }

    var body: some View { let _ = RegistaTocco.conta("TastoVista");
        let f = palco.fisica, v = f.disegnoVista
        let y = riga + scende * CGFloat((f.attiva ? FisicaCerchi.liscia(f.vista) : 0) * (1 - f.ritiro))
        let coperto = f.attiva && f.cerchi.contains { hypot($0.x - 160, $0.y - Double(y)) < $0.r + 16 }
        let via = nascosto || coperto || !f.avviata
        Button { palco.vista() } label: {
            SegnoVista(v: v)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(StileStark())
        .opacity(via ? 0 : 1)
        .animation(.easeInOut(duration: 0.18), value: via)
        .allowsHitTesting(!via)
        .accessibilityHidden(via)
        .accessibilityLabel(v > 0.5 ? "Vista a icone" : "Vista a cerchi")
        .offset(x: 160, y: y)
    }
}

/// Il suo disegno (0: i cinque cerchi, 1: l'anello delle icone). 2 gen 2027: si rifà solo quando cambia, non a ogni passo delle icone.
private struct SegnoVista: View {
    let v: Double

    var body: some View {
        Canvas { gc, size in RegistaTocco.tela("PalcoIcone:794");
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            gc.fill(Path(ellipseIn: CGRect(x: c.x - 15, y: c.y - 15, width: 30, height: 30)),
                    with: .radialGradient(Gradient(stops: [
                        Gradient.Stop(color: Tinta.buio.opacity(0.55), location: 0), Gradient.Stop(color: Tinta.buio.opacity(0.5), location: 0.62),
                        Gradient.Stop(color: Tinta.buio.opacity(0), location: 1),
                    ]), center: c, startRadius: 0, endRadius: 15))
            gc.fill(Path(ellipseIn: CGRect(x: c.x - 15, y: c.y - 15, width: 30, height: 30)),
                    with: .radialGradient(Gradient(stops: [
                        Gradient.Stop(color: Tinta.c.opacity(0.05), location: 0.42), Gradient.Stop(color: Tinta.c.opacity(0.22), location: 0.74),
                        Gradient.Stop(color: Tinta.c.opacity(0), location: 1),
                    ]), center: c, startRadius: 0, endRadius: 15))
            var alone = gc
            alone.addFilter(.shadow(color: Tinta.c.opacity(0.7), radius: 1.5))
            alone.drawLayer { g in                                  // un alone solo per tutto il disegno, non uno per tratto
                // i cinque cerchi
                let a5 = max(0, min(1, 1 - v * 1.6)), a27 = max(0, min(1, v * 1.6 - 0.6))
                if a5 > 0.01 {
                    var q = g
                    q.opacity = a5
                    q.translateBy(x: c.x, y: c.y)
                    q.scaleBy(x: 0.55 * (1 + v * 0.7), y: 0.55 * (1 + v * 0.7))
                    q.rotate(by: .degrees(v * 50))
                    for i in 0..<5 {
                        let a = -Double.pi / 2 + Double(i) * 2 * .pi / 5
                        q.stroke(Path(ellipseIn: CGRect(x: 7.6 * cos(a) - 3.1, y: 7.6 * sin(a) - 3.1, width: 6.2, height: 6.2)), with: .color(Tinta.l), lineWidth: 1.5)
                    }
                }
                // l'anello delle icone
                if a27 > 0.01 {
                    var q = g
                    q.opacity = a27
                    q.translateBy(x: c.x, y: c.y)
                    q.scaleBy(x: 0.55 * (0.5 + v * 0.5), y: 0.55 * (0.5 + v * 0.5))
                    q.rotate(by: .degrees((1 - v) * -50))
                    for i in 0..<12 {
                        let a = -Double.pi / 2 + Double(i) * 2 * .pi / 12
                        q.fill(Path(ellipseIn: CGRect(x: 8.6 * cos(a) - 1.05, y: 8.6 * sin(a) - 1.05, width: 2.1, height: 2.1)), with: .color(Tinta.l))
                    }
                    q.stroke(Path(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6)), with: .color(Tinta.l), lineWidth: 1.4)
                }
            }
        }
    }
}

/// Le scritte sotto il reattore scendono di 42 punti quando ci sono i cerchi (sotto c'è INTELLIGENCE), e il suggerimento lascia il posto.
struct ScritteSottoCerchi: ViewModifier {
    let palco: PalcoIcone
    let soloSuggerimento: Bool
    /// Quello che dice o che sente non è un suggerimento: resta.
    let resta: Bool
    @ObservedObject private var battito: BattitoPalco
    init(palco: PalcoIcone, soloSuggerimento: Bool, resta: Bool = false) { self.palco = palco; self.soloSuggerimento = soloSuggerimento; self.resta = resta; _battito = ObservedObject(wrappedValue: palco.intorno) }

    func body(content: Content) -> some View {
        let f = palco.fisica, v = (f.attiva ? FisicaCerchi.liscia(f.vista) : 0) * (1 - f.ritiro)
        content
            .offset(y: soloSuggerimento ? 0 : 42 * v)
            .opacity(soloSuggerimento && !resta ? 1 - v : 1)
    }
}

/// Una coordinata della ghiera (000 · 090 · 180 · 270): si toglie quando le passa sopra un'icona o un cerchio, niente sopra i numeri.
struct CoordinataLibera: ViewModifier {
    let palco: PalcoIcone
    let x: Double
    let y: Double
    @ObservedObject private var battito: BattitoPalco
    init(palco: PalcoIcone, x: Double, y: Double) { self.palco = palco; self.x = x; self.y = y; _battito = ObservedObject(wrappedValue: palco.anello) }

    func body(content: Content) -> some View { content.opacity(palco.fisica.libera(x: x, y: y, giro: palco.stato.giro)) }
}
#endif
