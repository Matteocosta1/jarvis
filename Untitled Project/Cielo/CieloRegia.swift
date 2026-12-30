#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import CoreLocation
import QuartzCore
import Combine
import WeatherKit

// MARK: - CIELO · la regia (29 dic 2026)
// Tiene insieme il motore (i conti, su un filo a parte), la scena (cosa si aggancia), i sensori, la posizione, le orbite del giorno, le nuvole e il
// pannello. Quello che cambia spesso (le righe, la scheda, gli elenchi) sta in oggetti suoi: un numero che cambia ridisegna quel numero, non gli Occhi.

/// Le righe sotto OCCHI.
final class RigheCielo: ObservableObject {
    @Published private(set) var righe: [(chiave: String, testo: String)] = [(chiave: "a", testo: "CIELO")]
    func mostra(_ r: [(chiave: String, testo: String)]) { if r.map(\.testo) != righe.map(\.testo) { righe = r } }
}

/// La scheda a sinistra.
final class SchedaCieloViva: ObservableObject {
    @Published var dati: SchedaCielo?
    @Published var visibile = false
}

/// I sette tasti e quello che si apre sotto, in un foglio solo: cambia tutto in una volta, lo guarda una vista sola (ComandiCielo) e lo passa alle altre.
/// Prima lo seguivano tre viste, e il contenuto cambiava senza animazione un attimo prima dell'apertura con: SwiftUI finiva il primo cambio a metà del
/// secondo, e la prima vista iscritta restava indietro. Chi è la prima cambia a ogni avvio: in certi avvii, chiuso e riaperto in meno di un quarto di
/// secondo, il tasto si accendeva e sotto restava vuoto (29 dic, trovato dal robot). Per questo l'animazione sta sulle viste, non sul cambio.
final class PannelloCieloVivo: ObservableObject {
    nonisolated enum Tasto: String, CaseIterable, Sendable { case stelle, pianeti, satelliti, costellazioni, eventi, posizione, mito }
    nonisolated struct Foglio: Equatable, Sendable {
        /// Il tasto acceso.
        var tasto: Tasto = .stelle
        /// Se sotto c'è qualcosa di aperto, e di quale tasto è quello che si vede.
        var aperto = false
        var pieno: Tasto?
        var voci: [VoceCielo] = []
        var posizione: PosizioneCielo?
        var mito: MitoCielo?
        /// EVENTI: stanotte o i prossimi.
        var prossimi = false
        var agganciato: Astro?
        /// L'istante del punto che si muove sull'arco (millisecondi).
        var adesso = 0.0
        /// «Che senso ha?»: il testo parte da lì.
        var dalSenso = false
    }
    @Published private(set) var foglio = Foglio()
    /// Si scrive una volta sola, e solo se qualcosa cambia davvero.
    func scrivi(_ cambia: (inout Foglio) -> Void) {
        var f = foglio
        cambia(&f)
        if f != foglio { foglio = f }
    }
}

final class RegiaCielo: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var acceso = false
    /// Le cose pesanti ci sono e lo schermo del cielo è montato.
    @Published private(set) var risorse: RisorseCielo?
    /// Il cielo è girato a mano: compare SEGUI.
    @Published private(set) var aMano = false
    /// C'è un telefono da seguire. Senza (Mac, iPhone virtuale) si gira col dito e lo zoom è solo del cielo.
    @Published private(set) var conBussola = true

    let righe = RigheCielo(), scheda = SchedaCieloViva(), pannello = PannelloCieloVivo()
    private(set) var scena: ScenaCielo?
    weak var schermo: SchermoCielo?
    weak var schermoOlogramma: SchermoOlogramma?
    /// La voce (`seguito`: è la risposta a una domanda, quella dopo vale senza «Jarvis»), e lo zoom degli Occhi.
    var parla: (_ frase: String, _ seguito: Bool) -> Void = { _, _ in }
    var zoom: () -> Double = { 1 }
    var metteZoom: (Double) -> Void = { _ in }

    /// Gli Occhi che lo ospitano non ci sono più.
    var via = false

    /// Perché il cielo è fermo: gli Occhi dietro un'altra sezione, FOTO aperto sopra, l'app chiusa.
    nonisolated enum Pausa: Sendable { case dietro, foto, sfondo }
    private var pause: Set<Pausa> = []
    var inPausa: Bool { !pause.isEmpty }

    private let sensi = SensiCielo()
    private let posizione = CLLocationManager()
    private var generazione = 0, frasi = 0, ordini = 0, chiusure = 0
    private var daAccendere: ScenaCielo.SpecieCercata?
    private var attesa: CheckedContinuation<Bool, Never>?
    private var ultimoConto = 0.0, inConto = false, ultimeRighe = 0.0, ultimaScheda = 0.0, ultimoPannello = 0.0
    private var schedaDi: Astro?
    private var ologrammi: OlogrammaAstro?, luneAlle = 0.0, pari = false
    private var nuvole: VoceCielo?, nuvoleAlle = 0.0
    /// Il pannello è aperto (o si sta aprendo), e il tasto toccato quando il cielo non era ancora pronto.
    private var apertoOra = false, daAprire: PannelloCieloVivo.Tasto?
    var bordoAlto = 130.0, bordoBasso = 600.0
    /// L'ultima cosa l'ha chiesta a voce, non col dito. E lo schermo tenuto acceso da qui.
    private var aVoce = false, tengoAcceso = false

    #if DEBUG
    static weak var inUso: RegiaCielo?                        // banco del tocco (solo ramo claude/tocco)
    static var sposta = 0.0
    #endif
    override init() {
        super.init()
        #if DEBUG
        RegiaCielo.inUso = self
        #endif
        posizione.delegate = self
        posizione.desiredAccuracy = kCLLocationAccuracyHundredMeters
        posizione.distanceFilter = 500
        NotificationCenter.default.addObserver(self, selector: #selector(viaDallApp), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(tornaNellApp), name: UIApplication.willEnterForegroundNotification, object: nil)
    }
    @objc private func viaDallApp() { pausa(.sfondo, true) }
    @objc private func tornaNellApp() { pausa(.sfondo, false) }

    #if DEBUG
    private var adesso: Double { Date().timeIntervalSince1970 * 1000 + RegiaCielo.sposta }      // banco: la sera anche di giorno
    #else
    private var adesso: Double { Date().timeIntervalSince1970 * 1000 }
    #endif
    private var permesso: Bool { posizione.authorizationStatus == .authorizedWhenInUse || posizione.authorizationStatus == .authorizedAlways }

    // MARK: Prepararsi, accendere, spegnere

    /// Appena aperti gli Occhi, fuori dallo schermo: così toccando CIELO si apre subito.
    func prepara() {
        Task {
            guard let r = await RisorseCielo.carica() else { return }
            if ologrammi == nil { ologrammi = OlogrammaAstro(dati: r.dati) }
            await leOrbite(r)
        }
    }
    /// Le orbite tenute sul telefono (la prima volta).
    private func leOrbite(_ r: RisorseCielo) async {
        guard await r.motore.orbite.isEmpty else { return }
        if let o = await Task.detached(priority: .utility, operation: { OrbiteCielo.salvate() }).value { await r.motore.imposta(orbite: o) }
    }

    /// Accende il cielo. Torna vero quando le stelle sono fiorite.
    @discardableResult
    func accendi(_ che: ScenaCielo.SpecieCercata = .tutto) async -> Bool {
        guard !via else { return false }
        generazione += 1
        let mio = generazione, partita = CACurrentMediaTime()
        rispondi(false)
        withAnimation(.easeOut(duration: 0.24)) { acceso = true }
        segna()
        conBussola = sensi.ci
        righe.mostra([(chiave: "a", testo: "CIELO")])
        scheda.visibile = false
        scheda.dati = nil
        schedaDi = nil
        Suoni.schedaApre()
        if posizione.authorizationStatus == .notDetermined { posizione.requestWhenInUseAuthorization() }
        sensi.accendi(nordVero: permesso)
        posizione.startUpdatingLocation()
        guard let r = await RisorseCielo.carica() else {
            guard mio == generazione, acceso else { return false }
            spegni()
            Suoni.errore()
            parla("Non riesco ad aprire il cielo, Sir.", false)
            return false
        }
        guard mio == generazione, acceso else { return false }
        let s = scena ?? nuova(r)
        if let l = posizione.location, l.horizontalAccuracy >= 0 {
            await r.motore.imposta(lat: l.coordinate.latitude, lon: l.coordinate.longitude, metri: l.verticalAccuracy >= 0 ? l.altitude : 120)
        }
        await conta(r, s)
        // la prima lettura della bussola: di solito un decimo di secondo
        let fino = CACurrentMediaTime() + 1.4
        while sensi.ci, mio == generazione, acceso, sensi.leggi(alle: CACurrentMediaTime()) == nil, CACurrentMediaTime() < fino {
            try? await Task.sleep(for: .milliseconds(12))
        }
        guard mio == generazione, acceso else { return false }
        if sensi.leggi(alle: CACurrentMediaTime()) == nil { conBussola = false; s.senzaTelefono() }
        s.calmo = UIAccessibility.isReduceMotionEnabled
        zoomato(zoom())
        daAccendere = che
        if risorse == nil { risorse = r }
        schermo?.parti()
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in attesa = c }
        guard mio == generazione, acceso else { return false }
        Suoni.schedaPronta(soloSfuma: true)
        Fotogrammi.condiviso.riga("cielo-apertura", durata: CACurrentMediaTime() - partita, fotogrammi: 0, persi: 0, buco: 0, hz: 0, sezioni: conBussola ? 1 : 0)
        if let k = daAprire { daAprire = nil; apri(k) }
        dopoAcceso(r, mio)
        return ok
    }
    private func rispondi(_ b: Bool) { let c = attesa; attesa = nil; c?.resume(returning: b) }

    private func nuova(_ r: RisorseCielo) -> ScenaCielo {
        let s = ScenaCielo(dati: r.dati)
        s.lettere(r.grafica.lettere)
        s.alto = bordoAlto
        s.basso = bordoBasso
        s.ascolti = ScenaCielo.Ascolti(scatto: { Suoni.scattoRuota(); Aptica.scelta() },
                                       scelto: { [weak self] in self?.cambiato() },
                                       mano: { [weak self] b in self?.mano(b) },
                                       arrivato: { [weak self] a in self?.dici { await $0.eccolo(a) } },
                                       pronta: { [weak self] in self?.rispondi(true) },
                                       allineato: { [weak self] a in self?.dici { await $0.allineato(a) } },
                                       altrove: { [weak self] a, su in self?.dici { await $0.altrove(a, piuSu: su) } })
        scena = s
        if ologrammi == nil { ologrammi = OlogrammaAstro(dati: r.dati) }
        return s
    }
    private func mano(_ b: Bool) { if aMano != b { withAnimation(.easeOut(duration: 0.2)) { aMano = b } } }

    /// Con calma, a cielo aperto: le orbite del giorno, le nuvole, e gli elenchi pronti per quando li tocca.
    private func dopoAcceso(_ r: RisorseCielo, _ mio: Int) {
        Task {
            await leOrbite(r)
            if let o = await Task.detached(priority: .utility, operation: { await OrbiteCielo.nuove() }).value { await r.motore.imposta(orbite: o); riempi() }
            guard mio == generazione else { return }
            _ = await r.motore.stanotte()
            _ = await r.motore.eventi()
            guard nuvole == nil || CACurrentMediaTime() - nuvoleAlle > 1800 else { return }
            let lat = await r.motore.lat, lon = await r.motore.lon
            guard let ore = await RegiaCielo.nuvoleVere(CLLocation(latitude: lat, longitude: lon)) else { return }
            nuvole = await r.motore.nuvole(ore)
            nuvoleAlle = CACurrentMediaTime()
            riempi()
        }
    }
    /// Le nuvole delle prossime ore, da Apple Meteo (0 sereno, 1 coperto).
    private static func nuvoleVere(_ dove: CLLocation) async -> [(ms: Double, quanto: Double)]? {
        guard let q = try? await WeatherService.shared.weather(for: dove, including: .hourly) else { return nil }
        return q.forecast.prefix(36).map { (ms: $0.date.timeIntervalSince1970 * 1000, quanto: $0.cloudCover) }
    }

    func spegni() {
        guard acceso else { return }
        generazione += 1
        frasi += 1
        ordini += 1
        let caricava = scena?.pronta != true
        daAccendere = nil
        daAprire = nil
        schermo?.ferma()
        scena?.spegni()
        sensi.spegni()
        posizione.stopUpdatingLocation()
        apertoOra = false
        pannello.scrivi { $0 = PannelloCieloVivo.Foglio() }
        withAnimation(.easeOut(duration: 0.2)) { acceso = false; risorse = nil }
        segna()
        chiudiMisura()
        finestre = 0
        if caricava { Suoni.schedaPronta(soloSfuma: true) }
        rispondi(false)
    }

    /// Gli Occhi si chiudono: quello che era in attesa non deve più accendere niente, né chiudere gli Occhi aperti dopo; le loro funzioni si lasciano,
    /// se no resterebbero in memoria tutti e due.
    func congeda() {
        via = true
        spegni()
        parla = { _, _ in }
        zoom = { 1 }
        metteZoom = { _ in }
    }

    /// Fermo quando non si vede: niente disegno, niente sensori, niente posizione. Tornato davanti riparte da dove punta il telefono.
    func pausa(_ m: Pausa, _ b: Bool) {
        let era = inPausa
        if b { pause.insert(m) } else { pause.remove(m) }
        segna()
        guard acceso, era != inPausa else { return }
        if inPausa {
            schermo?.ferma()
            sensi.spegni()
            posizione.stopUpdatingLocation()
        } else {
            sensi.accendi(nordVero: permesso)
            posizione.startUpdatingLocation()
            schermo?.parti()
        }
    }

    /// Chi ascolta sa se il cielo è davanti (se è dietro un'altra sezione «un'altra» non è una stella), e lo schermo non si spegne mentre guarda su.
    private func segna() {
        ComandoCielo.acceso = acceso && !pause.contains(.dietro)
        let serve = acceso && !inPausa
        if serve, !tengoAcceso, !UIApplication.shared.isIdleTimerDisabled { UIApplication.shared.isIdleTimerDisabled = true; tengoAcceso = true }
        else if !serve, tengoAcceso { UIApplication.shared.isIdleTimerDisabled = false; tengoAcceso = false }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last, l.horizontalAccuracy >= 0 else { return }
        let a = l.coordinate.latitude, b = l.coordinate.longitude, m = l.verticalAccuracy >= 0 ? l.altitude : 120
        Task { @MainActor in
            guard self.acceso, let r = await RisorseCielo.carica() else { return }
            await r.motore.imposta(lat: a, lon: b, metri: m)
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
    /// Il permesso dato adesso, col cielo già aperto: dal nord della bussola a quello vero.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.acceso, !self.inPausa, self.permesso, self.sensi.attivi, self.sensi.magnetico else { return }
            self.sensi.spegni()
            self.sensi.accendi(nordVero: true)
            self.posizione.startUpdatingLocation()
        }
    }

    // MARK: Lo spazio e lo zoom

    /// Dove si può scrivere: sotto la testata e sopra i comandi (punti dello schermo).
    func bordi(alto: Double, basso: Double) {
        guard alto.isFinite, basso.isFinite, basso > alto else { return }
        bordoAlto = alto
        bordoBasso = basso
        scena?.alto = alto
        scena?.basso = basso
    }

    /// Quanto si vede in altezza a 1× (la tangente di mezzo campo): lo zoom la divide, qui come nella fotocamera.
    private var mezzo = tan(71.0 / 2 * MotoreCielo.G)
    /// La fotocamera vera: quanti gradi vede adesso, con quale zoom. Senza bussola lo zoom è solo del cielo e la fotocamera non c'entra.
    func fotocamera(campo g: Double, zoom z: Double) {
        guard conBussola, g.isFinite, g > 1, g < 170, z > 0.05 else { return }
        mezzo = tan(g / 2 * MotoreCielo.G) * z
        zoomato(z)
    }
    func zoomato(_ z: Double) { scena?.campo = 2 * atan(mezzo / max(0.1, z)) / MotoreCielo.G }

    // MARK: A ogni fotogramma

    func passo(ora: Double, dt: Double) -> ScenaCielo? {
        guard acceso, !inPausa, let s = scena, let r = risorse else { return nil }
        if conBussola || sensi.attivi, let q = sensi.leggi(alle: ora) {
            s.telefono(q.giro, gira: q.gira, vecchio: q.vecchio, dt: dt)
            if !conBussola, s.pronta { conBussola = true; mano(s.aMano) }          // i sensori sono arrivati tardi: resta a mano, e compare SEGUI
        }
        if let c = daAccendere { daAccendere = nil; s.accendi(c, ora: ora) }
        guard s.acceso else { return nil }
        s.passo(ora: ora, ms: adesso)
        if ora - ultimoConto >= 0.5, !inConto {
            ultimoConto = ora
            inConto = true
            Task { await conta(r, s); inConto = false }
        }
        if ora - ultimeRighe >= 0.16 { ultimeRighe = ora; righe.mostra(s.righe(incerta: sensi.incerta)) }
        if ora - ultimaScheda >= 1 { aggiornaScheda() }
        let si = s.agganciata && schedaDi != nil && s.sel != nil
        if scheda.visibile != si { scheda.visibile = si }
        if apertoOra, ora - ultimoPannello >= 1 { ultimoPannello = ora; riempi() }
        return s
    }
    private func conta(_ r: RisorseCielo, _ s: ScenaCielo) async {
        let c = await r.motore.aggiorna(adesso)
        let orbite = await r.motore.orbite, lat = await r.motore.lat, lon = await r.motore.lon, metri = await r.motore.metri
        s.imposta(c, orbite: orbite, lat: lat, lon: lon, metri: metri)
    }

    /// L'ologramma della scheda, un fotogramma sì e uno no.
    func ologramma(ora: Double) {
        pari.toggle()
        guard pari, let v = schermoOlogramma, let s = scena, let a = s.sel, a == schedaDi else { return }
        if a == .pianeta(.giove), abs(ora - luneAlle) > 30 { luneAlle = ora; ologrammi?.lune = OlogrammaAstro.luneDiGiove(adesso) }
        var p = PennelloCielo()
        p.lettere = s.pennello.lettere
        ologrammi?.disegna(a, s.cielo, satellite: s.chi(a), t: ora.truncatingRemainder(dividingBy: 36_000), da: s.daQuando, sole: s.versoSole(a), calmo: s.calmo, &p)
        v.disegna(p)
    }

    // MARK: La scheda

    private func cambiato() {
        aggiornaScheda()
        let a = scena?.sel
        pannello.scrivi { $0.agganciato = a }
        if apertoOra, pannello.foglio.tasto == .posizione || pannello.foglio.tasto == .mito { riempi() }
    }
    private func aggiornaScheda() {
        ultimaScheda = scena?.ora ?? 0
        guard let s = scena, let a = s.sel, let r = risorse else { return }
        Task {
            let d = await r.motore.scheda(a)
            guard acceso, s.sel == a else { return }
            if scheda.dati != d { scheda.dati = d }
            schedaDi = a
        }
    }
    /// Toccata la scheda: si apre POSIZIONE.
    func toccaScheda() {
        Suoni.tocco()
        aVoce = false
        if apertoOra, pannello.foglio.tasto == .posizione { chiudiPannello() } else { apri(.posizione) }
    }

    // MARK: Il dito sul cielo

    func tocco(_ x: Double, _ y: Double) {
        guard let s = scena, s.pronta else { return }
        aVoce = false
        if apertoOra, pannello.foglio.tasto != .posizione, pannello.foglio.tasto != .mito { chiudiPannello() }
        s.tocco(x, y)
    }
    func segui() { Suoni.tocco(); scena?.segui() }

    // MARK: Il pannello

    func tocca(_ k: PannelloCieloVivo.Tasto) {
        Suoni.tocco()
        if apertoOra, pannello.foglio.tasto == k { chiudiPannello() } else { apri(k) }
    }
    func toccaFreccia() {
        Suoni.tocco()
        if apertoOra { chiudiPannello() } else { apri(pannello.foglio.tasto) }
    }
    func tocca(prossimi b: Bool) {
        Suoni.tocco()
        if pannello.foglio.prossimi != b { apri(.eventi, prossimi: b) }
    }

    func apri(_ k: PannelloCieloVivo.Tasto, prossimi: Bool? = nil, dalSenso: Bool = false) {
        guard acceso else { return }
        guard let s = scena, s.pronta, let r = risorse else { pannello.scrivi { $0.tasto = k }; daAprire = k; return }      // ancora un attimo: si apre appena ci sono le stelle
        pannello.scrivi {
            $0.tasto = k
            if let prossimi { $0.prossimi = prossimi }
            $0.dalSenso = dalSenso
        }
        apertoOra = true
        let specie: [PannelloCieloVivo.Tasto: SpecieAstro] = [.stelle: .stella, .pianeti: .pianeta, .satelliti: .satellite, .costellazioni: .costellazione]
        s.filtra(specie[k])
        s.tieni(k == .posizione || k == .mito)
        if k == .posizione || k == .mito, s.sel == nil { _ = s.scegli(.tutto) }
        let a = s.sel
        pannello.scrivi { $0.agganciato = a }
        ultimoPannello = s.ora
        riempi()
        // i passaggi della notte: un satellite alla volta, il cielo non rallenta
        if k == .satelliti { Task { await r.motore.nottata(); if pannello.foglio.tasto == .satelliti { riempi() } } }
    }
    func chiudiPannello() {
        daAprire = nil
        guard apertoOra else { return }
        apertoOra = false
        chiusure += 1
        let mia = chiusure
        pannello.scrivi { $0.aperto = false }
        // chiuso del tutto, quello che c'era dentro si smonta: mentre il cielo gira non deve costare niente
        Task {
            try? await Task.sleep(for: .milliseconds(240))
            if !apertoOra, mia == chiusure { pannello.scrivi { $0.pieno = nil } }
        }
        scena?.filtra(nil)
        scena?.tieni(false)
    }

    /// Quello che si vede sotto i tasti: si chiede al motore e si mostra tutto insieme. I numeri vivi si aggiornano ogni secondo.
    private func riempi() {
        guard apertoOra, let s = scena, let r = risorse else { return }
        let k = pannello.foglio.tasto, prossimi = pannello.foglio.prossimi, a = s.sel, delSuo = k == .posizione || k == .mito
        Task {
            var voci: [VoceCielo] = [], posto: PosizioneCielo?, mito: MitoCielo?
            switch k {
            case .stelle: voci = await r.motore.elenco(.stelle)
            case .pianeti: voci = await r.motore.elenco(.pianeti)
            case .satelliti: voci = await r.motore.elenco(.satelliti)
            case .costellazioni: voci = await r.motore.elenco(.costellazioni)
            case .eventi:
                voci = prossimi ? await r.motore.eventi().voci : await r.motore.stanotte().voci
                if !prossimi, let nuvole { voci.insert(nuvole, at: 0) }
            case .posizione: if let a { posto = await r.motore.posizione(a) }
            case .mito: if let a { mito = await r.motore.pagina(mito: a) }
            }
            // intanto può essere cambiato: vale solo l'ultima cosa chiesta
            guard acceso, apertoOra, pannello.foglio.tasto == k, pannello.foglio.prossimi == prossimi, !delSuo || s.sel == a else { return }
            let scelto = s.sel, ora = adesso
            pannello.scrivi {
                $0.voci = voci
                $0.posizione = posto
                $0.mito = mito
                if k == .posizione { $0.adesso = ora }
                $0.agganciato = scelto
                $0.pieno = k
                $0.aperto = true
            }
        }
    }

    /// Una voce toccata: se adesso c'è ci si va, se no JARVIS dice quando torna e l'elenco resta.
    func vai(_ v: VoceCielo) {
        guard let a = v.astro, let s = scena else { return }
        Suoni.tocco()
        aVoce = false
        if s.cerca(a) == .sotto { dici { await $0.assente(a) } } else { chiudiPannello() }
    }

    // MARK: La voce

    /// Chiede la frase al motore e la fa dire: vale solo l'ultima.
    private func dici(_ f: @escaping @MainActor (MotoreCielo) async -> String) {
        guard let r = risorse else { return }
        frasi += 1
        let mio = frasi, seguito = aVoce
        Task {
            let t = await f(r.motore)
            guard acceso, mio == frasi, !t.isEmpty else { return }
            parla(t, seguito)
        }
    }
    private func di(_ t: String) { frasi += 1; parla(t, aVoce) }
    /// Acceso dall'icona: JARVIS dice cosa ha agganciato.
    func presenta() { aVoce = false; if let a = scena?.sel { dici { await $0.detta(a) } } else { di("Un cielo di stelle, Sir.") } }

    /// Un comando a voce. Se il cielo è spento prima lo accende.
    func comando(_ c: ComandoCielo, _ chiesto: String) {
        guard !via else { return }
        aVoce = true
        if c == .spegni {
            let era = acceso
            spegni()
            di(era ? "Cielo chiuso, Sir." : "Il cielo è già chiuso, Sir.")
            return
        }
        ordini += 1
        let mio = ordini
        Task {
            if !acceso || scena?.pronta != true || risorse == nil {
                let che: ScenaCielo.SpecieCercata = c == .stella ? .astro : c == .costellazione ? .solo(.costellazione) : .tutto
                await accendi(che)
                guard acceso, scena?.pronta == true, ordini == mio else { return }
            }
            esegui(c, chiesto)
        }
    }
    private func esegui(_ c: ComandoCielo, _ chiesto: String) {
        guard let s = scena, let r = risorse else { return }
        func scegli(_ che: ScenaCielo.SpecieCercata, _ niente: String) {
            chiudiPannello()
            if let a = s.scegli(che) { dici { await $0.detta(a, chiesto: chiesto) } } else { di(niente) }
        }
        /// Di quello nominato («quanto è lontana Vega?»), o di quello agganciato: allora si apre anche il suo tasto.
        func racconta(_ nome: String?, _ tasto: PannelloCieloVivo.Tasto, senso: Bool, _ f: @escaping @MainActor (MotoreCielo, Astro) async -> String) {
            if let nome {
                dici { m in
                    guard let a = await m.trova(nome) else { return "Questo in cielo non lo trovo, Sir." }
                    return await f(m, a)
                }
                return
            }
            guard let a = s.sel ?? s.scegli(.tutto) else { di("Mi porti una stella al centro, Sir."); return }
            apri(tasto, dalSenso: senso)
            dici { await f($0, a) }
        }
        switch c {
        case .apri: scegli(.tutto, "Un cielo di stelle, Sir.")
        case .stella: scegli(.astro, "Mi porti una stella al centro, Sir.")
        case .costellazione: scegli(.solo(.costellazione), "Mi porti una stella al centro, Sir.")
        case .pianeta: scegli(.solo(.pianeta), "Qui non c'è un pianeta, Sir.")
        case .satellite: scegli(.solo(.satellite), "Qui non passa niente adesso, Sir.")
        case .elenco(let e):
            apri(PannelloCieloVivo.Tasto(rawValue: e.rawValue) ?? .stelle)
            dici { await $0.dettaElenco(e) }
        case .stanotte:
            apri(.eventi, prossimi: false)
            dici { await $0.stanotte().detto }
        case .eventi:
            apri(.eventi, prossimi: true)
            dici { await $0.eventi().detto }
        case .passa(let cinese):
            chiudiPannello()
            let n = cinese ? Orbita.tiangong : Orbita.stazione
            if s.vettore(.satellite(n)) != nil { _ = s.cerca(.satellite(n)) }
            dici { await $0.dettaPassaggio(n) }
        case .dove(let nome):
            chiudiPannello()
            ordini += 1
            let mio = ordini
            Task {
                guard let a = await r.motore.trova(nome) else { di("Questo in cielo non lo trovo, Sir."); return }
                guard acceso, mio == ordini else { return }
                switch s.cerca(a) {
                case .sotto: dici { await $0.assente(a) }
                case .freccia: dici { await $0.segua(a) }
                case .qui, .volo: break                                        // arrivato, lo dice la scena
                }
            }
        case .posizione(let n): racconta(n, .posizione, senso: false) { await $0.dettaPosizione($1) }
        case .quanto(let n): racconta(n, .posizione, senso: false) { await $0.dettaQuanto($1) }
        case .mito(let n): racconta(n, .mito, senso: false) { await $0.mito($1) }
        case .senso(let n): racconta(n, .mito, senso: true) { await $0.dettaSenso($1) }
        case .altra: if let a = s.altra() { dici { await $0.detta(a) } } else { di("Qui non c'è altro, Sir.") }
        case .segui:
            chiudiPannello()
            guard conBussola else { di("Qui non c'è la bussola, Sir: il cielo si gira a mano."); return }
            let era = s.aMano
            s.segui()
            di(era ? "Seguo il telefono, Sir." : "Lo sto già seguendo, Sir.")
        case .allinea:
            chiudiPannello()
            guard conBussola else { di("Qui non c'è la bussola, Sir: il cielo è già al suo posto."); return }
            guard let a = s.perAllineare() else { di("Adesso non c'è niente di abbastanza luminoso, Sir: riprovi più tardi."); return }
            s.chiediAllinea(a)
            dici { await $0.tocchi(a) }
        case .chiudi: chiudiPannello()
        case .spegni: spegni()
        }
    }

    // MARK: La misura (tabella jarvis_fotogrammi, come i raggi X)
    // Ogni 10 secondi di cielo in movimento due righe, al massimo 6 finestre per volta: «…-disegno» (fotogrammi arrivati e persi, il buco più lungo)
    // e «…-lavoro» (il lavoro dell'app per fotogramma: persi = quelli sopra 4 millesimi, buco = il più lungo).

    private var misurati = 0.0, quanti = 0, persi = 0, buco = 0.0, lenti = 0, lavoroMax = 0.0, finestre = 0, hz = 120

    func misura(dt: Double, atteso: Double, svelto: Bool, lavoro: Double) {
        #if DEBUG
        if RegistaTocco.acceso { RegistaTocco.misureCielo.append((dt: dt, atteso: atteso, lavoro: lavoro, svelto: svelto)) }
        #endif
        guard svelto, finestre < 6, dt < 1 else { return }
        misurati += dt
        quanti += 1
        let mancati = Int((dt / atteso).rounded()) - 1
        if mancati > 0 { persi += mancati }
        buco = max(buco, dt)
        if lavoro > 0.004 { lenti += 1 }
        lavoroMax = max(lavoroMax, lavoro)
        hz = Int((1 / atteso).rounded())
        if misurati >= 10 { chiudiMisura() }
    }
    private func chiudiMisura() {
        if misurati > 2 {
            let n = aMano || !conBussola ? "cielo-mano" : "cielo-telefono"
            Fotogrammi.condiviso.riga(n + "-disegno", durata: misurati, fotogrammi: quanti, persi: persi, buco: buco, hz: hz)
            Fotogrammi.condiviso.riga(n + "-lavoro", durata: misurati, fotogrammi: quanti, persi: lenti, buco: lavoroMax, hz: hz)
            finestre += 1
        }
        misurati = 0; quanti = 0; persi = 0; buco = 0; lenti = 0; lavoroMax = 0
    }
}

// MARK: - Le orbite del giorno

/// Gli elementi dei satelliti che si vedono a occhio nudo: CelesTrak, gratis e senza chiave. Una richiesta al giorno (è la sua regola), tenute sul
/// telefono: senza rete valgono quelle di prima, fino a due settimane.
nonisolated enum OrbiteCielo {
    private static let indirizzo = "https://celestrak.org/NORAD/elements/gp.php?GROUP=visual&FORMAT=csv"
    private static let chiesteAlle = "cieloOrbiteChieste"
    private static var file: URL? { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("cielo-orbite.csv") }

    /// Quanto sono vecchie quelle sul telefono (secondi).
    private static func eta() -> Double? {
        guard let f = file, let q = try? FileManager.default.attributesOfItem(atPath: f.path), let d = q[.modificationDate] as? Date else { return nil }
        return Date().timeIntervalSince(d)
    }
    static func salvate() -> [Orbita]? {
        guard let f = file, let e = eta(), e < 14 * 86_400, let t = try? String(contentsOf: f, encoding: .utf8) else { return nil }
        let o = Orbita.daCSV(t)
        return o.count > 20 ? o : nil
    }
    /// Quelle nuove, se è passato un giorno. Se risponde con un errore si riprova fra sei ore, non prima.
    static func nuove() async -> [Orbita]? {
        if let e = eta(), e < 86_400 { return nil }
        let ultima = UserDefaults.standard.double(forKey: chiesteAlle), ora = Date().timeIntervalSince1970
        guard ora - ultima > 6 * 3600, let u = URL(string: indirizzo), let f = file else { return nil }
        var r = URLRequest(url: u, timeoutInterval: 15)
        r.setValue("JARVIS (iPhone)", forHTTPHeaderField: "User-Agent")
        guard let (d, q) = try? await URLSession.shared.data(for: r) else { return nil }       // senza rete: si riprova alla prossima apertura
        UserDefaults.standard.set(ora, forKey: chiesteAlle)
        guard (q as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let o = Orbita.daCSV(String(decoding: d, as: UTF8.self))
        guard o.count > 20 else { return nil }
        try? d.write(to: f, options: .atomic)
        return o
    }
}
#endif
