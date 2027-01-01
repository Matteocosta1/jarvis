#if os(iOS)
import AVFoundation
import CoreHaptics
import QuartzCore
import UIKit

/// I suoni dell'interfaccia, alla Stark. Se nel progetto c'è un file audio con il nome giusto, si usa quello;
/// altrimenti l'app genera un piccolo segnale sintetico. File riconosciuti (m4a, mp3, wav o caf):
///   «tick» (o «tocco») → tocco su un'icona      «avvio» → suono di fondo mentre le icone si accendono
///   «avvio» ha già dentro una pulsazione per ogni icona, al passo dell'avvio (150 ms, 110 tra i gruppi, INTELLIGENCE 120)
///   «plim» → accensione di ogni singola icona (se manca, silenzio)      «inlinea» → fine sequenza
///   «scheda» → una sezione si apre (caricamento)      «schedapronta» → la sezione è pronta
/// Si spengono con «Suoni dell'interfaccia» nelle impostazioni.
@MainActor
enum Suoni {
    static var attivi: Bool { UserDefaults.standard.object(forKey: "suoni") as? Bool ?? true }

    /// All'apertura l'audio dell'iPhone va preso SUBITO, prima della musica d'avvio: l'avvio ha la precedenza.
    /// «playback»: suona anche col silenzioso, la musica di altre app si abbassa, i tasti del volume regolano JARVIS.
    static func preparaAudio() {
        guard !ChiamataJarvis.attiva else { return }      // 16.0 (35): aperta durante la telefonata di JARVIS: l'audio è della chiamata
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? s.setActive(true)
        // 24 dic: la musica d'avvio pronta adesso, prima che si muova qualcosa: nell'istante in cui parte (e parte l'orologio di icone e click)
        // non si apre più nessun file
        if attivi, avvioPronto == nil, let url = file("avvio") { avvioPronto = try? AVAudioPlayer(contentsOf: url); avvioPronto?.prepareToPlay() }
    }
    private static var avvioPronto: AVAudioPlayer?

    /// Finito l'avvio: l'audio torna come prima (la musica delle altre app risale); poi l'ascolto e la voce lo prendono come sempre.
    static func fineAvvioAudio() async {
        // prima finiscono i suoni ancora in corso («in linea», la coda della musica): spegnere l'audio li taglierebbe
        for _ in 0..<30 where lettori.contains(where: { $0.isPlaying }) || SuoniTab.condivisi.suonaAncora { try? await Task.sleep(for: .milliseconds(100)) }
        guard !ChiamataJarvis.attiva else { return }      // 16.0 (35): l'audio è della telefonata di JARVIS
        let s = AVAudioSession.sharedInstance()
        try? s.setActive(false, options: .notifyOthersOnDeactivation)
        try? s.setCategory(.ambient, mode: .default, options: [])
    }

    /// Tocco su un'icona o sul reattore. 13 nov: un tocco durante la voce dell'avvio la fa sfumare (a icone finite): il signore
    /// sta già facendo altro, la voce di JARVIS II non resta sopra la sezione che si apre.
    static func tocco() {
        #if DEBUG
        if RegistaTocco.acceso { RegistaTocco.condiviso.preso("tick") }       // banco del tocco (solo ramo claude/tocco)
        #endif
        sfumaAvvio(); Aptica.click(); suona(.tocco)
    }
    /// JARVIS inizia ad ascoltare.
    static func ascolto() { suona(.ascolto) }
    /// JARVIS ha finito e torna in attesa.
    /// Conferma: solo la vibrazione. Il suono «pronto» è tolto (20 ott, su richiesta): niente suono finché non se ne sceglie un altro.
    static func pronto() {
        Aptica.pronto()
    }
    /// Spunte verdi «Fatto» (promesse, spesa, ricordi) e SOS: qui il suono «pronto» resta (20 ott). Pieno+, 100%.
    static func fatto() {
        Aptica.pronto()
        if attivi, let url = file("pronto") { riproduci(url, volume: 1.0) }
    }
    /// Qualcosa non è andato.
    static func errore() { suona(.errore) }
    /// Sistemi in linea, all'apertura.
    static func avvio() { suona(.avvio) }

    // 8 nov notte (video del signore 21:57, misurato fotogramma per fotogramma: in Cuore la salita si fermava per 4 fotogrammi
    // proprio quando suonava «pronta», e poi saltava avanti): i suoni dell'apertura delle sezioni hanno i loro lettori già pronti
    // (`pronti`, preparati all'avvio con quelli delle pagine). Nel momento dell'apertura non si apre più nessun file: si suona e basta.

    /// Una sezione si apre (parte il caricamento HUD). File: «scheda». Se manca, il suono dell'ascolto.
    static func schedaApre() {
        guard attivi else { return }
        guard let u = file("scheda") else { suona(.ascolto); return }
        SuoniTab.condivisi.apertura(u)
    }
    /// La sezione ha i dati e si stampa sullo schermo. File: «schedapronta». Se manca, il suono di «pronto».
    /// Il suono del caricamento sfuma in quel momento, così i due non si accavallano.
    static func schedaPronta(soloSfuma: Bool = false) {
        guard attivi else { return }
        SuoniTab.condivisi.sfumaApertura(in: 0.18)
        // MARK XVI (il signore, 23 dic 04:43: «questo il suono quando si aprono le sezioni»): il suo suono, su tutte, a fine caricamento
        // (prima «schedapronta»), Bea e Spesa comprese. «schedapronta» resta di riserva se il file manca.
        if soloSfuma { return }                                      // con la fotocamera il suono lo dà `aperturaCamera`, una volta sola
        if suonaPronto("sezione", volume: 1.0) == nil { _ = suonaPronto("schedapronta", volume: 1.0) }
    }
    /// Dentro una sezione, una cosa è riuscita (trovato, salvata, scansione finita). File: «schedapronta», come prima della MARK XVI: il suono
    /// del signore è solo delle sezioni che si aprono.
    static func riuscito() { _ = suonaPronto("schedapronta", volume: 1.0) }
    /// L'apertura delle sezioni dal vivo e personali: Bea, Spesa, Occhi, Allenatore, Profiler. File: «apertura»;
    /// se manca, il suono delle schede. Usa lo stesso lettore delle schede, così «schedaPronta» lo sfuma.
    static func apertura() {
        guard attivi else { return }
        guard let u = file("apertura") else { schedaApre(); return }
        SuoniTab.condivisi.apertura(u)
    }
    /// L'apertura delle sezioni con fotocamera (Occhi, Cucina, Allenatore, Profiler, Scanner), quando la fotocamera è pronta.
    /// File: «aperturacamera»; finché non c'è, lo stesso suono di «apertura».
    static func aperturaCamera() {
        Aptica.fotocamera()
        guard attivi else { return }
        if suonaPronto("sezione", volume: 1.0) != nil { return }          // MARK XVI: lo stesso suono di tutte le sezioni
        if suonaPronto("aperturacamera", volume: 1.0) != nil { return }
        apertura()
    }
    /// La chat si stampa all'avvio: i caratteri che si caricano. File: «chatcarica». Sfuma con `chatPronta()`.
    static func chatCarica() {
        guard attivi, let url = file("chatcarica") else { return }
        BattitoMani.ignora(per: 0.5)
        SuoniTab.condivisi.unico(url, volume: 0.7)                   // come le schede: 70% (24 dic: dalla coda, la stampa comincia in quell'istante)
    }
    /// La chat è stampata: il suono del caricamento sfuma.
    static func chatPronta() {
        if let url = file("chatcarica") { SuoniTab.condivisi.sfuma(url, in: 0.25) }
    }
    /// La chat si svuota (cestino › Pulisci). File: «chatsvuota».
    static func chatSvuota() {
        guard attivi, let url = file("chatsvuota") else { return }
        riproduci(url, volume: 1.0)
    }
    /// Click delle tre icone in alto (SISTEMI, cestino, impostazioni). File: «clicktesta»; se manca, il tick normale.
    static func clickTesta() {
        sfumaAvvio()                                                 // 13 nov: come il tocco, la voce dell'avvio sfuma
        Aptica.click()
        guard attivi else { return }
        if let url = file("clicktesta") { riproduci(url, volume: 1.0); return }
        tocco()
    }
    // MARK: MARK XI (mockup del 3 nov, suoni scelti dal signore)

    /// Il click delle icone del Dock in alto (Social, Musica, Studio, Sistemi, cestino, Impostazioni): mixkit «modern technology
    /// select» (3124). File: «dock». Sul Mac suona anche passandoci sopra col puntatore (`clickDockSopra`).
    static func clickDock() {
        Aptica.click()
        guard attivi else { return }
        if let url = file("dock") { riproduci(url, volume: 1.0); return }
        clickTesta()
    }
    /// Sul Mac, il puntatore che entra su un'icona del Dock: lo stesso click, al massimo uno ogni 60 ms.
    static func clickDockSopra() {
        guard attivi, let url = file("dock") else { return }
        let ora = CACurrentMediaTime()
        guard ora - ultimoDockSopra >= 0.06 else { return }
        ultimoDockSopra = ora
        riproduci(url, volume: 0.7)
    }
    private static var ultimoDockSopra: CFTimeInterval = 0

    /// 9 nov: la pressione lunga sul reattore, microfono SPENTO. File: «spento» (il suono scelto dal signore, «ui sound off»).
    static func microfonoSpento() {
        guard attivi, let url = file("spento") else { return }
        riproduci(url, volume: 1.0)
    }

    /// Lo scatto della click wheel: un'icona passa in alto. File: «ruota» (mixkit «mouse hard clicking», un colpo solo).
    /// Arriva a raffica (fino a uno ogni 35 ms): quattro lettori già pronti, a turno, così parte senza ritardo.
    static func scattoRuota() {
        guard attivi, let url = file("ruota") else { return }
        riproduci(url, volume: 0.86)
    }

    /// La corona si è fermata: l'ologramma dell'icona si crea. File: «olo» (mixkit «click melodic tone»).
    static func tonoOlo() {
        guard attivi, let url = file("olo") else { return }
        riproduci(url, volume: 0.86)
    }

    // MARK: MARK XVI · i suoni della SCALA, scelti dal signore (23 dic, 04:17–05:07)
    // Un gesto, un suono, sempre uguale (stessa velocità, stessa nota), lungo quanto l'animazione; al ritorno lo stesso al contrario
    // («quando rientrano è lo stesso suono al contrario»). Partono dalla coda delle tab: lo schermo non aspetta.

    /// Le icone escono dal reattore (0,455 s) o rientrano (0,367 s, al contrario). File: «icone», «iconevia».
    static func icone(fuori: Bool) { suonaTab(fuori ? "icone" : "iconevia", volume: 1.0, intensita: 0.45, nitidezza: 0.35) }
    /// Un cerchio si apre (0,322 s: le icone dentro si accendono a tempo) o si chiude (al contrario). File: «cerchio», «cerchiovia».
    static func cerchio(aperto: Bool) { suonaTab(aperto ? "cerchio" : "cerchiovia", volume: 1.0, intensita: 0.5, nitidezza: 0.45) }

    // MARK: MARK XI · i suoni delle pagine, a tempo con l'animazione (3 nov sera, «sincronizza alla perfezione»)
    // «sparisce», «caricaolo» e «scelta» hanno due lettori già pronti ciascuno (niente file da aprire nel momento del gesto) e
    // partono a un istante preciso dell'orologio audio (`play(atTime:)`), tenendo conto del ritardo dell'uscita (altoparlante
    // ~10–20 ms, cuffie Bluetooth di più). Ogni funzione restituisce fra quanto il suono si sente davvero: l'animazione si regola
    // su quello, così i colpi del suono e i momenti dell'animazione coincidono.

    /// Prepara i lettori (all'apertura del contenitore delle sezioni), così il primo gesto non aspetta.
    static func preparaPagine() {
        // 8 nov notte: anche i suoni dell'apertura delle sezioni (vedi schedaApre)
        // 23 dic (MARK XVI): anche loro, il tocco, gli scatti, il tono e i click in alto suonano dalla coda delle tab
        for n in ["sparisce-lampo", "caricaolo", "scelta", "scheda", "schedapronta", "sezione", "apertura", "aperturacamera", "chatcarica"] {
            if let u = file(n) { SuoniTab.condivisi.pronto(u, quanti: SuoniTab.aSezione) }
        }
        for n in ["tick", "ruota", "olo", "dock", "clicktesta", "plim"] { if let u = file(n) { SuoniTab.condivisi.pronto(u, quanti: SuoniTab.aRaffica) } }
        // 15.0 (6): i suoni delle tab hanno i loro lettori e il loro motore della vibrazione, fuori dallo schermo (SuoniTab)
        var tab: [String: URL] = [:]
        for n in ["filo", "filovia", "tabvia", "icone", "iconevia", "cerchio", "cerchiovia"] { if let u = file(n) { tab[n] = u } }
        SuoniTab.condivisi.prepara(tab)
        for t in [Tipo.ascolto, .errore] {                          // 24 dic: i bip pronti prima che servano
            let dati = cache[t] ?? genera(t)
            cache[t] = dati
            SuoniTab.condivisi.bip("bip-\(t)", dati, volume: 1.0, suona: false)
        }
    }

    /// Le pagine olografiche delle sezioni aperte compaiono. File: «caricaolo» (vadim «holographic interface menu opening»).
    /// Sfuma al primo gesto (`zittisciOlo`). Restituisce fra quanti secondi si sente.
    @discardableResult static func caricaOlo() -> TimeInterval {
        suonaPronto("caricaolo", volume: 1.0) ?? 0
    }
    /// Si sfoglia, si sceglie o si chiude una pagina: il suono delle pagine sfuma (0,25 s).
    static func zittisciOlo() {
        if let u = file("caricaolo") { SuoniTab.condivisi.sfuma(u, in: 0.25) }
    }

    /// AGGANCIO: la sezione vola nel reattore. File: «sparisce» (vadim «hologram menu appear»; colpi a 0,466 e 1,002 s).
    /// 14.0 (45) (il signore, 10 dic 11:27: «chiaramente il B… è molto tecnologico, spacca»): «sparisce-lampo», lo stesso suono 1,7
    /// volte più veloce alla stessa nota (TempiAggancio.velocita; colpi a 0,274 e 0,589 s). «sparisce» resta nel progetto.
    /// Restituisce fra quanti secondi si sente (l'aggancio cade 0,26 s dopo).
    @discardableResult static func sparisce() -> TimeInterval {
        suonaPronto("sparisce-lampo", volume: 1.0) ?? 0
    }

    /// Scelta una pagina dalle pagine olografiche (solo le sezioni senza fotocamera: quelle con la fotocamera hanno il loro suono).
    /// File: «scelta» (soundshelfstudio «sci-fi ui click»). `fra`: fra quanti secondi deve sentirsi (quando la pagina arriva).
    static func sceltaPagina(fra: TimeInterval = 0) {
        _ = suonaPronto("scelta", volume: 1.0, fra: fra)
    }

    /// 12.0 (16): compare un widget di FILO («mostrami…», «fissalo»). File: «filo» (il signore, «chisper ui pop-up open»).
    static func filo() {
        suonaTab("filo", volume: 1.0, intensita: 0.7, nitidezza: 0.4)   // 14 nov: la tab suona e vibra nello stesso istante
    }

    /// 13.1: FILO va via (lo swipe a destra, la X di un argomento, «toglilo», «togli tutto»). File: «filovia» (il signore, 13 nov
    /// 23:24, rescopicsound «modern interface swoosh whoosh small 02»).
    static func filoVia() {
        suonaTab("filovia", volume: 1.0, intensita: 0.5, nitidezza: 0.2)   // 14 nov: la tab suona e vibra nello stesso istante
    }

    /// 15.0 (4) (il signore, 11 dic 10:39: «il suono nuovo… quando la tab va, quando la nascondo, o entrambe le tab le nascondo,
    /// perché quando le tab le nascondo hanno lo stesso suono di quando cancello le sezioni dalla tab»): la tab che va via (alta o
    /// bassa, nascosta o chiusa da lui: swipe, X, due dita, a voce) ha il suo suono; «filovia» resta per quello che si cancella
    /// (argomenti, pagine, sezioni, «togli tutto»). Nascoste da sole (i 10 secondi) restano mute come prima. File: «tabvia»
    /// (soundreality «interface 11»): 12 dB più forte dei suoni delle tab, suona a 0,45 (circa −7 dB), forte come «filovia».
    static func tabVia() {
        suonaTab("tabvia", volume: 0.45, intensita: 0.5, nitidezza: 0.2)  // suono e vibrazione nello stesso istante
    }

    /// 15.0 (6): suono e vibrazione delle tab partono dalla loro coda (SuoniTab): lo schermo non aspetta. La vibrazione c'è anche coi
    /// suoni spenti, come prima (Aptica.tabArriva / tabVia, stessa forza).
    private static func suonaTab(_ nome: String, volume: Float, intensita: Float, nitidezza: Float) {
        Rumori.quanti += 1                                                   // banco
        SuoniTab.condivisi.suona(nome, file: attivi ? file(nome) : nil, volume: volume, colpo: (intensita, nitidezza))
    }

    /// Suona `nome` in modo che si senta fra `fra` secondi (o appena possibile): restituisce fra quanto si sente davvero; nil: suoni spenti, o
    /// il file non c'è. 23 dic (MARK XVI): parte dalla coda delle tab (SuoniTab), lo schermo non aspetta.
    private static func suonaPronto(_ nome: String, volume: Float, fra: TimeInterval = 0) -> TimeInterval? {
        Rumori.quanti += 1                                                   // banco
        guard attivi, let u = file(nome) else { return nil }
        return SuoniTab.condivisi.aTempo(u, volume: volume, fra: fra)
    }

    /// Il tick di un'icona che si accende all'avvio: un segnale digitale da HUD, non una nota.
    /// Un impulso di rumore elettronico brevissimo più un «ping» che scende di tono in 40 ms, con una minima
    /// variazione da un'icona all'altra. Stile: «hud» (predefinito), «note» (la scala di prima) o «off».
    static func plim(_ indice: Int) {
        guard attivi else { return }
        if indice == 0, let url = file("avvio"), let p = avvioPronto ?? (try? AVAudioPlayer(contentsOf: url)) {   // musica d'avvio: 100%
            avvioPronto = nil
            // 12.0 (14): l'avvio è JARVIS II (16,6 s, la voce continua dopo le icone): il lettore resta qui, così si sa quando
            // finisce e lo si può sfumare se il signore chiede qualcosa prima
            p.volume = 1.0
            lettoreAvvio?.stop()
            lettoreAvvio = p
            p.play()
            BattitoMani.ignora(per: p.duration + 0.2)                 // un suono dell'app non è un battito di mani
        }
        if let url = file("plim") { riproduci(url, volume: 1.0); return }   // pim delle icone: 100% (l'avvio si deve sentire)
        let stile = UserDefaults.standard.string(forKey: "suonoAvvio") ?? "off"   // sintesi solo se scelta apposta
        guard stile != "off" else { return }
        let k = min(max(indice, 0), 23)
        let chiave = "\(stile)-\(k)"
        let dati = cachePlim[chiave] ?? (stile == "note" ? generaNota(k) : generaTick(k))
        cachePlim[chiave] = dati
        guard let p = try? AVAudioPlayer(data: dati) else { return }
        p.volume = 0.6
        lettori.removeAll { !$0.isPlaying }
        lettori.append(p)
        p.play()
        BattitoMani.ignora(per: max(0.5, p.duration + 0.2))          // un «tick» dell'app non è un battito di mani
    }

    // MARK: 12.0 (14) · la voce dell'avvio (JARVIS II)

    private static var lettoreAvvio: AVAudioPlayer?
    private static var chiudiCoda = false
    /// 13 nov · l'avvio è aperto da quando l'app si accende (`apriAvvio`, prima ancora che parta il file, ~0,4 s dopo) fino a sequenza
    /// finita. Prima una richiesta arrivata nel primo istante (tasto Azione o notifica toccata ad app chiusa) andava persa: il file
    /// non c'era ancora, la voce durava tutti i 16,6 s e la lettura della notifica, dopo 8 s, partiva sopra la voce.
    private static var avvioAperto = false

    /// La sequenza d'avvio comincia: da qui le richieste di sfumare la voce valgono (anche prima che parta il file).
    static func apriAvvio() {
        avvioAperto = true
        chiudiCoda = false
    }

    /// Il file d'avvio sta ancora suonando (le icone e la chat sono già finite: resta la voce).
    static var avvioSuona: Bool { lettoreAvvio?.isPlaying == true }

    /// Il signore chiede qualcosa (tasto Azione, reattore, una notifica da leggere): la voce dell'avvio sfuma in mezzo secondo.
    /// Durante le icone non si tocca: la richiesta vale da quando la sequenza è finita (la raccoglie `attendiFineAvvio`).
    /// Solo ad avvio aperto: fuori dall'avvio una richiesta non resta in sospeso per quello dopo.
    static func sfumaAvvio() { if avvioAperto || lettoreAvvio != nil { chiudiCoda = true } }

    /// Aspetta che il file d'avvio finisca da solo, oppure lo sfuma (0,5 s) appena qualcuno lo chiede.
    static func attendiFineAvvio() async {
        while let p = lettoreAvvio, p.isPlaying {
            if chiudiCoda {
                p.setVolume(0, fadeDuration: 0.5)
                try? await Task.sleep(for: .milliseconds(520))
                p.stop()
                break
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        lettoreAvvio = nil
        chiudiCoda = false
        avvioAperto = false
    }

    /// Chiusura della sequenza: «sistemi in linea», un doppio ping discendente, morbido.
    static func inLinea() {
        guard attivi else { return }
        if let url = file("inlinea") { riproduci(url, volume: 0.5); return }
        guard (UserDefaults.standard.string(forKey: "suonoAvvio") ?? "off") != "off" else { return }
        let dati = cachePlim["inlinea"] ?? generaInLinea()
        cachePlim["inlinea"] = dati
        guard let p = try? AVAudioPlayer(data: dati) else { return }
        p.volume = 0.3
        lettori.removeAll { !$0.isPlaying }
        lettori.append(p)
        p.play()
        BattitoMani.ignora(per: max(0.5, p.duration + 0.2))          // un «tick» dell'app non è un battito di mani
    }

    private static var cachePlim: [String: Data] = [:]

    /// Il file audio del signore, se è stato trascinato nel progetto.
    private static var cacheFile: [String: URL?] = [:]
    private static func file(_ nome: String) -> URL? {
        if let u = cacheFile[nome] { return u }
        let u = ["m4a", "mp3", "wav", "caf"].lazy.compactMap { Bundle.main.url(forResource: nome, withExtension: $0) }.first
        cacheFile[nome] = u
        return u
    }
    /// 23 dic (MARK XVI): il tocco, gli scatti della ruota, il tono dei cerchi, i click in alto, i pim dell'avvio. Prima ogni volta si apriva il
    /// file e partiva il lettore sul filo dello schermo, proprio nell'istante in cui comincia l'animazione (la stessa causa dello scatto delle
    /// tab, 11 dic: buchi da 23 a 97 ms). Ora partono dalla coda delle tab: stesso suono, stesso volume, stesso istante.
    private static func riproduci(_ url: URL, volume: Float) {
        BattitoMani.ignora(per: 0.5)                                 // un «tick» dell'app non è un battito di mani (il resto lo dice la coda)
        SuoniTab.condivisi.breve(url, volume: volume)
    }

    /// Tick da HUD: 8 ms di rumore filtrato (il «click» elettronico) + ping 2400→1500 Hz che muore in 45 ms.
    private static func generaTick(_ k: Int) -> Data {
        let freq = 44100.0, durata = 0.075
        let campioni = Int(freq * durata)
        var pcm = [Float](repeating: 0, count: campioni + 200)
        // ogni icona è leggermente diversa: ±4% di intonazione, deterministico per indice
        let varia = 1.0 + (Double((k * 7919) % 17) / 17.0 - 0.5) * 0.08
        var fase = 0.0
        var rumoreFiltrato = 0.0
        var seme: UInt32 = UInt32(12345 + k * 777)
        for i in 0..<campioni {
            let t = Double(i) / freq
            // ping: parte acuto e scende, decadimento esponenziale rapido
            let f = (2400.0 * varia) * pow(1500.0 / 2400.0, min(1, t / 0.04))
            fase += 2 * .pi * f / freq
            let inviluppoPing = min(1, t / 0.0015) * exp(-t / 0.016)
            let ping = sin(fase) * inviluppoPing
            // click: rumore bianco passato in un filtro passa-basso, solo nei primi 8 ms
            seme = seme &* 1664525 &+ 1013904223
            let bianco = Double(seme >> 8) / Double(1 << 24) * 2 - 1
            rumoreFiltrato = rumoreFiltrato * 0.55 + bianco * 0.45
            let inviluppoClick = t < 0.008 ? exp(-t / 0.0025) : 0
            let click = rumoreFiltrato * inviluppoClick
            pcm[i] = Float((ping * 0.55 + click * 0.5) * 0.6)
        }
        return wav(pcm, frequenza: Int(freq))
    }

    /// «Sistemi in linea»: due ping, il secondo più basso, con una coda corta.
    private static func generaInLinea() -> Data {
        let freq = 44100.0
        let note: [(Double, Double, Double)] = [(1320, 0.0, 0.12), (990, 0.11, 0.22)]   // (hz, inizio, durata)
        let campioni = Int(freq * 0.36)
        var pcm = [Float](repeating: 0, count: campioni)
        for (f, inizio, durata) in note {
            var fase = 0.0
            let da = Int(inizio * freq), n = Int(durata * freq)
            for i in 0..<n where da + i < campioni {
                let t = Double(i) / freq
                fase += 2 * .pi * f / freq
                let inv = min(1, t / 0.004) * exp(-t / (durata * 0.35))
                pcm[da + i] += Float((sin(fase) + 0.2 * sin(2 * fase)) * inv * 0.4)
            }
        }
        return wav(pcm, frequenza: Int(freq))
    }

    /// La scala di prima (pentatonica), per chi la preferisce.
    private static func generaNota(_ k: Int) -> Data {
        let gradi = [0, 2, 4, 7, 9]
        let semitoni = gradi[k % 5] + 12 * ((k / 5) % 2)
        let f = 1046.5 * pow(2, Double(semitoni) / 12)
        let freq = 44100.0, durata = 0.16
        let campioni = Int(freq * (durata + 0.02))
        var pcm = [Float](repeating: 0, count: campioni)
        var fase = 0.0
        for i in 0..<Int(freq * durata) {
            let p = Double(i) / (freq * durata)
            fase += 2 * .pi * f / freq
            let inviluppo = min(1, p * 60) * pow(1 - p, 3)
            pcm[i] = Float((sin(fase) + 0.3 * sin(2 * fase) + 0.12 * sin(3 * fase)) * inviluppo * 0.45)
        }
        return wav(pcm, frequenza: Int(freq))
    }
    private enum Tipo: CaseIterable { case tocco, ascolto, pronto, errore, avvio }
    private static var cache: [Tipo: Data] = [:]
    private static var lettori: [AVAudioPlayer] = []

    private static func suona(_ t: Tipo) {
        Rumori.quanti += 1                                                   // banco
        guard attivi else { return }
        if t == .tocco, let url = file("tick") ?? file("tocco") { riproduci(url, volume: 1.0); return }   // click su icone e SISTEMI: 100%
        let dati = cache[t] ?? genera(t)
        cache[t] = dati
        BattitoMani.ignora(per: 0.5)                                 // un «tick» dell'app non è un battito di mani (il resto lo dice la coda)
        SuoniTab.condivisi.bip("bip-\(t)", dati, volume: 1.0)        // bip generati («parli adesso», errore): Pieno+, 100%
    }

    // MARK: Sintesi: ogni suono è una o più note con inviluppo morbido, scritte come WAV in memoria

    private struct Nota { let da: Double; let a: Double; let durata: Double; let inizio: Double; let volume: Double }

    private static func genera(_ t: Tipo) -> Data {
        let note: [Nota]
        switch t {
        case .tocco:   note = [Nota(da: 1500, a: 2100, durata: 0.05, inizio: 0, volume: 0.9)]
        case .ascolto: note = [Nota(da: 660, a: 660, durata: 0.07, inizio: 0, volume: 0.8), Nota(da: 990, a: 1100, durata: 0.10, inizio: 0.08, volume: 0.9)]
        case .pronto:  note = [Nota(da: 1100, a: 1000, durata: 0.07, inizio: 0, volume: 0.8), Nota(da: 740, a: 700, durata: 0.14, inizio: 0.08, volume: 0.7)]
        case .errore:  note = [Nota(da: 240, a: 200, durata: 0.12, inizio: 0, volume: 0.9), Nota(da: 240, a: 200, durata: 0.12, inizio: 0.16, volume: 0.9)]
        case .avvio:   note = [Nota(da: 320, a: 1500, durata: 0.55, inizio: 0, volume: 0.6), Nota(da: 1500, a: 1500, durata: 0.12, inizio: 0.58, volume: 0.5),
                               Nota(da: 2000, a: 2000, durata: 0.10, inizio: 0.74, volume: 0.45)]
        }
        let freq = 44100.0
        let fine = note.map { $0.inizio + $0.durata }.max() ?? 0.1
        let campioni = Int(freq * (fine + 0.03))
        var pcm = [Float](repeating: 0, count: campioni)
        for n in note {
            let inizio = Int(n.inizio * freq), lunghezza = Int(n.durata * freq)
            var fase = 0.0
            for k in 0..<lunghezza where inizio + k < campioni {
                let p = Double(k) / Double(lunghezza)
                let f = n.da + (n.a - n.da) * p
                fase += 2 * .pi * f / freq
                // attacco rapido, coda morbida; un filo di seconda armonica per il timbro «vetro»
                let inviluppo = min(1, p * 25) * pow(1 - p, 1.6)
                pcm[inizio + k] += Float((sin(fase) + 0.25 * sin(2 * fase)) * inviluppo * n.volume * 0.5)
            }
        }
        return wav(pcm, frequenza: Int(freq))
    }

    private static func wav(_ pcm: [Float], frequenza: Int) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let byteDati = UInt32(pcm.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + byteDati); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(frequenza)); u32(UInt32(frequenza * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(byteDati)
        for v in pcm { u16(UInt16(bitPattern: Int16(max(-1, min(1, v)) * 32767))) }
        return d
    }
}

// MARK: - 15.0 (6) · I suoni delle tab, senza fermare lo schermo
/// Il signore, 11 dic 13:49 (video delle 13:48): «quando rientra… sembra che sfarfalli, sembra che si sdoppi». Misurato fotogramma per
/// fotogramma: ogni uscita e ogni rientro delle tab si fermava 3 fotogrammi (~50 ms) proprio quando partiva, poi saltava avanti (in
/// jarvis_fotogrammi buchi da 23 a 97 ms in tutti i 32 movimenti, una volta 205). Nello stesso istante partivano suono e vibrazione,
/// sul thread dello schermo: il lettore veniva fermato e ripreparato a ogni colpo (stop e prepareToPlay rifanno la coda audio) e il
/// motore della vibrazione, spento dal microfono, si riaccendeva aspettando. Ora suono e vibrazione delle tab partono da una coda
/// tutta loro: sullo schermo non aspetta niente. Si sentono uguali, nello stesso istante. Lettori e motore si toccano solo dalla coda.
nonisolated final class SuoniTab: @unchecked Sendable {
    static let condivisi = SuoniTab()
    /// Il telefono vibra (il Mac no): si chiede una volta sola.
    static let vibraQui = CHHapticEngine.capabilitiesForHardware().supportsHaptics && !ProcessInfo.processInfo.isiOSAppOnMac
    private let coda = DispatchQueue(label: "jarvis.suoni.tab", qos: .userInteractive)
    private var lettori: [String: [AVAudioPlayer]] = [:]
    private var turno: [String: Int] = [:]
    private var motore: CHHapticEngine?
    private var acceso = false
    private var ultimoColpo: CFTimeInterval = 0

    /// All'avvio: i lettori pronti (due per suono) e il motore della vibrazione acceso, sulla coda.
    func prepara(_ file: [String: URL]) {
        coda.async { [self] in
            for (nome, url) in file where lettori[nome] == nil { lettori[nome] = lettoriPer(url) }
            _ = accendi()
        }
    }

    /// Suono (se c'è il file: coi suoni spenti no) e vibrazione nello stesso istante, dalla coda.
    func suona(_ nome: String, file: URL?, volume: Float, colpo: (intensita: Float, nitidezza: Float)) {
        coda.async { [self] in
            vibra(colpo.intensita, colpo.nitidezza)
            guard let file else { return }
            if lettori[nome] == nil { lettori[nome] = lettoriPer(file) }
            guard let l = lettori[nome], !l.isEmpty else { return }
            let k = (turno[nome] ?? 0) % l.count                          // due a turno: uno riparte mentre l'altro finisce
            turno[nome] = k + 1
            let p = l[k]
            if p.isPlaying { p.pause() }                                   // pause, non stop: stop disfa la coda audio pronta
            p.currentTime = 0
            p.volume = volume
            p.play()
            BattitoMani.ignora(per: p.duration + 0.3)                      // un suono dell'app non è un battito di mani
        }
    }

    private func lettoriPer(_ url: URL, quanti: Int = 2) -> [AVAudioPlayer] {
        let l = (0..<quanti).compactMap { _ in try? AVAudioPlayer(contentsOf: url) }
        l.forEach { $0.prepareToPlay() }
        return l
    }

    // MARK: 23 dic (MARK XVI) · tutti gli altri suoni dell'interfaccia, dalla stessa coda

    /// Il lettore dell'ultima apertura di una sezione: la nuova la ferma, «pronta» la sfuma.
    private var aperta: AVAudioPlayer?
    private let lucchetto = NSLock()
    private var finoA = Date.distantPast
    private var ritardo: TimeInterval = 0
    private var osservatori: [NSObjectProtocol] = []

    /// Un suono breve sta ancora suonando (l'audio dell'avvio non si spegne finché c'è).
    var suonaAncora: Bool { lucchetto.lock(); defer { lucchetto.unlock() }; return Date() < finoA }

    /// Quanto ci mette l'uscita audio (altoparlante ~10–20 ms, cuffie Bluetooth di più). Si chiede alla sessione dalla coda, all'avvio, quando
    /// cambia l'uscita e dopo ogni suono a tempo: chi disegna legge l'ultimo valore senza aspettare.
    private var uscita: TimeInterval { lucchetto.lock(); defer { lucchetto.unlock() }; return ritardo }
    private func leggiUscita() {
        let u = min(0.25, max(0, AVAudioSession.sharedInstance().outputLatency))
        lucchetto.lock(); ritardo = u; lucchetto.unlock()
    }

    /// Fino a quando si sente (e il battito di mani non conta).
    private func segna(_ secondi: TimeInterval) {
        BattitoMani.ignora(per: max(0.5, secondi + 0.2))
        lucchetto.lock(); finoA = max(finoA, Date().addingTimeInterval(secondi)); lucchetto.unlock()
    }

    /// Quanti lettori tenere pronti: due per i suoni delle sezioni (come prima), quattro per quelli brevi che arrivano in fila (tocco, scatti, click).
    static let aSezione = 2, aRaffica = 4

    /// I lettori di un file; la prima volta si preparano.
    private func fila(_ url: URL, _ quanti: Int) -> [AVAudioPlayer] {
        let nome = url.lastPathComponent
        if let l = lettori[nome] { return l }
        let l = lettoriPer(url, quanti: quanti)
        lettori[nome] = l
        return l
    }

    /// Quello libero, a turno; se suonano tutti, quello partito per primo ricomincia.
    private func libero(_ url: URL, _ quanti: Int) -> AVAudioPlayer? {
        let l = fila(url, quanti), nome = url.lastPathComponent
        guard !l.isEmpty else { return nil }
        let t = turno[nome] ?? 0
        let k = (0..<l.count).map { (t + $0) % l.count }.first { !l[$0].isPlaying } ?? t % l.count
        turno[nome] = k + 1
        return l[k]
    }

    /// All'avvio: i lettori di un file pronti prima che servano.
    func pronto(_ url: URL, quanti: Int) {
        coda.async { [self] in
            _ = fila(url, quanti)
            guard osservatori.isEmpty else { return }
            leggiUscita()
            let nc = NotificationCenter.default
            osservatori.append(nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { [weak self] _ in
                guard let self else { return }
                self.permessoSicuro = false          // 24 dic: cambiato l'audio, il prossimo colpo prima ricontrolla il permesso (qui non si tocca niente)
                self.coda.async { self.leggiUscita() }
            })
            // iOS ha riavviato i suoi servizi audio (raro): i lettori di prima non suonano più, si rifanno al prossimo suono
            osservatori.append(nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { [weak self] _ in
                guard let self else { return }
                self.coda.async {
                    self.lettori.removeAll()
                    self.turno.removeAll()
                    self.aperta = nil
                    self.acceso = false
                }
            })
        }
    }

    /// L'ultima cosa saputa del permesso di vibrare col microfono aperto (sotto lucchetto): falsa appena l'audio cambia.
    private var permesso = false
    private var permessoSicuro: Bool {
        get { lucchetto.lock(); defer { lucchetto.unlock() }; return permesso }
        set { lucchetto.lock(); permesso = newValue; lucchetto.unlock() }
    }
    /// Con il microfono aperto iOS spegne le vibrazioni se il permesso non c'è più: si rimette, solo se serve. Sulla coda.
    private func permetti() {
        guard SuoniTab.vibraQui else { return }                            // sul Mac niente vibra: l'audio non si tocca
        let s = AVAudioSession.sharedInstance()
        if !s.allowHapticsAndSystemSoundsDuringRecording { try? s.setAllowHapticsAndSystemSoundsDuringRecording(true) }
        permessoSicuro = s.allowHapticsAndSystemSoundsDuringRecording
    }
    /// 24 dic: un colpo dei generatori di iOS (vogliono il filo dello schermo). Col permesso già sicuro parte subito, senza chiedere niente
    /// all'audio; se l'audio è appena cambiato, prima si rimette il permesso dalla coda. Dopo ogni colpo si ricontrolla, sempre dalla coda.
    @MainActor func colPermesso(_ vibra: @escaping @MainActor @Sendable () -> Void) {
        guard SuoniTab.vibraQui else { return }
        if permessoSicuro {
            vibra()
            coda.async { [self] in permetti() }
        } else {
            coda.async { [self] in
                permetti()
                Task { @MainActor in vibra() }
            }
        }
    }

    /// 24 dic: i bip generati dall'app («parli adesso», errore): i lettori si fanno una volta e partono dalla coda come gli altri.
    func bip(_ nome: String, _ dati: Data, volume: Float, suona: Bool = true) {
        coda.async { [self] in
            if lettori[nome] == nil {
                let l = (0..<SuoniTab.aSezione).compactMap { _ in try? AVAudioPlayer(data: dati) }
                l.forEach { $0.prepareToPlay() }
                lettori[nome] = l
            }
            guard suona, let l = lettori[nome], !l.isEmpty else { return }
            let t = turno[nome] ?? 0, p = l[t % l.count]
            turno[nome] = t + 1
            if p.isPlaying { p.pause() }
            p.currentTime = 0
            p.volume = volume
            p.play()
            segna(p.duration)
        }
    }
    /// 24 dic: un suono lungo che accompagna un'animazione (la chat che si carica): uno solo alla volta, da capo.
    func unico(_ url: URL, volume: Float) {
        coda.async { [self] in
            for p in fila(url, SuoniTab.aSezione) where p.isPlaying { p.stop() }
            guard let p = libero(url, SuoniTab.aSezione) else { return }
            p.currentTime = 0
            p.volume = volume
            p.play()
            BattitoMani.ignora(per: max(0.5, p.duration + 0.2))            // come prima: la fine dell'avvio non lo aspetta (sfuma con la chat)
        }
    }

    /// Un suono breve, subito (il tocco, uno scatto, un click).
    func breve(_ url: URL, volume: Float) {
        coda.async { [self] in
            guard let p = libero(url, SuoniTab.aRaffica) else { return }
            if p.isPlaying { p.pause() }
            p.currentTime = 0
            p.volume = volume
            p.play()
            segna(p.duration)
        }
    }

    /// Un suono a tempo con un'animazione: si sente fra `fra` secondi (o appena possibile). Restituisce fra quanto si sente davvero.
    func aTempo(_ url: URL, volume: Float, fra: TimeInterval) -> TimeInterval {
        let esce = uscita, anticipo = max(0.012, fra - esce)               // 12 ms: il tempo all'audio di mettersi in fila, preciso
        let chiesto = CACurrentMediaTime()
        BattitoMani.ignora(per: anticipo + 0.5)
        coda.async { [self] in
            guard let p = libero(url, SuoniTab.aSezione) else { return }
            p.stop()
            p.currentTime = 0
            p.volume = volume
            p.prepareToPlay()
            let manca = max(0.002, anticipo - (CACurrentMediaTime() - chiesto))   // la preparazione è già passata: l'istante resta quello
            p.play(atTime: p.deviceCurrentTime + manca)
            segna(manca + p.duration)
            leggiUscita()
        }
        return anticipo + esce
    }

    /// Una sezione si apre: a volume pieno; l'apertura di prima si ferma.
    func apertura(_ url: URL) {
        coda.async { [self] in
            guard let p = libero(url, SuoniTab.aSezione) else { return }
            if let prima = aperta, prima !== p { prima.stop() }
            p.stop()
            p.currentTime = 0
            p.volume = 1.0
            aperta = p
            p.play()
            segna(p.duration)
        }
    }
    func sfumaApertura(in secondi: TimeInterval) {
        coda.async { [self] in if let p = aperta, p.isPlaying { p.setVolume(0, fadeDuration: secondi) } }
    }

    /// Quello che suona di questo file sfuma.
    func sfuma(_ url: URL, in secondi: TimeInterval) {
        coda.async { [self] in for p in lettori[url.lastPathComponent] ?? [] where p.isPlaying { p.setVolume(0, fadeDuration: secondi) } }
    }

    /// Il colpo della tab (come Aptica.tabArriva / tabVia): non più di uno ogni 100 ms.
    private func vibra(_ intensita: Float, _ nitidezza: Float) {
        guard SuoniTab.vibraQui else { return }
        let ora = CACurrentMediaTime()
        guard ora - ultimoColpo > 0.1 else { return }
        ultimoColpo = ora
        BattitoMani.ignora(per: 0.5)                                       // la vibrazione arriva al microfono come un battito
        // con il microfono aperto iOS spegne le vibrazioni dell'app se il permesso non c'è più: si rimette, solo se serve
        permetti()
        guard let m = accendi() else { return }
        let evento = CHHapticEvent(eventType: .hapticTransient,
                                   parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensita),
                                                CHHapticEventParameter(parameterID: .hapticSharpness, value: nitidezza)],
                                   relativeTime: 0)
        if let disegno = try? CHHapticPattern(events: [evento], parameters: []), let p = try? m.makePlayer(with: disegno) {
            try? p.start(atTime: CHHapticTimeImmediate)
        }
    }

    /// 23 dic (MARK XVI): i colpi delle pagine, della fotocamera e della missione (Aptica): istante, intensità e nitidezza di ognuno, e sotto il primo
    /// un filo di corpo. Quanto spesso, lo decide Aptica. `riserva`: il motore non c'è, vibra il generatore di iOS (sullo schermo, dove vuole lui).
    func colpi(_ lista: [(t: Double, intensita: Float, nitidezza: Float)], corpo: (intensita: Float, nitidezza: Float, durata: Double)? = nil,
               riserva: @escaping @MainActor @Sendable () -> Void) {
        guard SuoniTab.vibraQui else { return }
        coda.async { [self] in
            permetti()
            var eventi: [CHHapticEvent] = lista.map { c in
                CHHapticEvent(eventType: .hapticTransient,
                              parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: c.intensita),
                                           CHHapticEventParameter(parameterID: .hapticSharpness, value: c.nitidezza)],
                              relativeTime: c.t)
            }
            if let c = corpo {
                eventi.append(CHHapticEvent(eventType: .hapticContinuous,
                                            parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: c.intensita),
                                                         CHHapticEventParameter(parameterID: .hapticSharpness, value: c.nitidezza)],
                                            relativeTime: 0, duration: c.durata))
            }
            if let m = accendi(), let disegno = try? CHHapticPattern(events: eventi, parameters: []), let p = try? m.makePlayer(with: disegno) {
                try? p.start(atTime: CHHapticTimeImmediate)
            } else {
                Task { @MainActor in riserva() }
            }
        }
    }

    /// Il motore acceso (spento dal sistema o dal microfono, si riaccende qui sulla coda: lo schermo non aspetta).
    private func accendi() -> CHHapticEngine? {
        guard SuoniTab.vibraQui else { return nil }
        if let motore, acceso { return motore }
        do {
            let m = try motore ?? CHHapticEngine()
            m.playsHapticsOnly = true
            m.resetHandler = { [weak self] in
                guard let self else { return }
                self.coda.async { self.acceso = false }
            }
            m.stoppedHandler = { [weak self] _ in
                guard let self else { return }
                self.coda.async { self.acceso = false }
            }
            try m.start()
            motore = m
            acceso = true
            return m
        } catch {
            acceso = false
            return nil
        }
    }
}
#endif
