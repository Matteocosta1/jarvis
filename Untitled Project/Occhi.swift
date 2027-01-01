#if os(iOS)
import SwiftUI
import AVFoundation
import UIKit
import ImageIO
import UniformTypeIdentifiers
import CoreVideo
import CoreMedia

/// Gli occhi di JARVIS: la fotocamera posteriore con un mirino da HUD.
/// Automatico: si apre, aggancia e scatta da solo dopo poco più di un secondo («Jarvis, cosa sto guardando?»).
/// Manuale: il tasto di scatto (icona 👁️, comodo per le copertine dei dischi); dalla build 23 senza mirino, come il mockup.
/// Giro (video): 5 secondi mentre il signore muove il telefono, 4 fotogrammi ben distanziati
/// («fai un giro», scaffali, file di dischi, stanze). Si avvia a voce o con il tasto REC del mirino manuale.
/// Le foto escono già ridotte (lato massimo 1280 px, 1024 nel giro, JPEG) e vanno al cervello, che le guarda e risponde a voce.
/// Occhi aperti in modalità manuale: «Jarvis, …» detto mentre inquadra fa scattare la foto (come il tasto).
enum OcchiAperti {
    static var scatta: (() -> Bool)?
    static var giro: (() -> Bool)?        // «Jarvis, fai un giro»: come il tasto REC
    static var comando: ((ComandoVocale.AzioneScheda) -> Bool)?   // «girati», «zoom», «allarga», «zoom normale»
    /// Build 23: «mostra le etichette», «scansione olografica», «aggancia il bersaglio», «cerca questo sul web»… (Occhi manuali aperti).
    static var stark: ((ComandoOcchi) -> Bool)?
    /// Build 23: la voce di JARVIS dagli Occhi («Ecco cosa ho trovato, Sir.»): la imposta Jarvis.
    static var parla: ((String) -> Void)?
    /// 29 dic · CIELO: la risposta a una domanda sul cielo; per qualche secondo il seguito («quanto è lontana?») vale senza «Jarvis».
    static var racconta: ((String) -> Void)?
    /// 13.9 (21–22): gli Occhi manuali restano aperti e consegnano qui ogni foto (la imposta Jarvis: la manda a JARVIS con la
    /// frase detta e la mette fra le FOTO da scegliere).
    static var consegna: (([Data]) -> Void)?
    /// 4 dic · VIDEO (pagina «JARVIS · Video» v3, approvata dal signore alle 23:58): il video registrato tenendo premuto REC (o a voce)
    /// va a Jarvis, che ne fa una carta in FOTO come le foto.
    static var consegnaVideo: ((URL) -> Void)?
    /// 14.0 (18): il video da 10 secondi chiesto da JARVIS («guarda» con registra): va a lui (nil se non è riuscito).
    static var consegnaRec: ((URL?) -> Void)?
    /// «Registra un video» dalla schermata principale: gli Occhi registrano appena la fotocamera è pronta.
    static var videoSubito = false
    /// 5 dic: «registra un video col flash», «apri gli Occhi col flash»: gli Occhi si aprono col FLASH acceso.
    static var flashSubito = false
    /// «Fammi vedere le foto» con gli Occhi aperti: si apre FOTO.
    static var apriFoto: (() -> Bool)?
    /// 15.0 (23) · X-RAY: «Jarvis, X-ray» e «X-ray del corpo» (15.0 (30): il CORPO), «X-ray selfie», «spegni i raggi X» con gli Occhi
    /// manuali aperti ("CORPO", "SELFIE", "OFF"). Torna la frase che dice JARVIS; nil se gli Occhi non sono pronti (allora si riaprono, come gli altri comandi).
    static var raggiX: ((String) -> String?)?
    /// 15.0 (23): il lato chiesto a voce con il comando di giro (`.occhiGira`), che Jarvis mette qui solo mentre lo esegue:
    /// true davanti («guardami», «fai un selfie», «fotocamera davanti»), false dietro («fotocamera dietro»), nil gira e basta.
    static var versoGiro: Bool?

    /// Il lato detto nella frase del giro. «Fai un selfie» con la fotocamera già davanti non la gira più dietro (prima sì),
    /// e coi raggi X accesi vuol dire SELFIE, non «cambia».
    static func verso(_ frase: String) -> Bool? {
        let f = " " + frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ") + " "
        if [" selfie ", " davanti ", " anteriore ", " frontale ", " guardami ", " guarda me ", " inquadrami ", " inquadra me "].contains(where: { f.contains($0) }) {
            return true
        }
        if [" dietro ", " posteriore "].contains(where: { f.contains($0) }) { return false }
        return nil
    }
    /// 26 ott: aperti dallo Studio (tasto OCCHI): STUDIO già acceso, inquadra e scatta e la foto torna nello Studio.
    static var studioAcceso = false
    /// 26 ott sera: aperti da Social (riquadro OCCHI di PUBBLICA): lo scatto torna a Social, pronto da pubblicare.
    static var socialAcceso = false
    /// 26 ott sera: la didascalia scritta in Social prima di toccare OCCHI (torna a Social con lo scatto o il video).
    static var socialDida: String?
}

struct Occhiata: Identifiable {
    let id = UUID()
    let automatico: Bool
    var video = false
    var cucina = false
    /// Lo zoom con cui si aprono gli Occhi: «guarda da lontano» → 3×, «guarda tutta la stanza» → 0,5×.
    var zoom: CGFloat = 1
    /// Build 23, aperti a voce: già con l'OLOGRAMMA, le ETICHETTE o il bersaglio agganciato (a mano si aprono sempre spenti).
    var olo = false
    var eti = false
    var aggancia = false
    /// MARK X, aperti a voce: «manda questo pezzo allo Studio» / «pubblica questa foto su Instagram» → a fuoco, poi parte da sola.
    var manda: String? = nil
    /// MARK X · AEREO, aperti a voce: il comando (AEREO, AEREO_DOVE…) e la frase detta.
    var aereo: (p: String, frase: String)? = nil
    /// 13.9 (22) (il signore, 28 nov 07:01): aperti a voce («apri gli occhi», «Jarvis, …» o scritto): gli scatti si raccolgono e si
    /// scelgono in FOTO, e le foto tenute partono a JARVIS tutte insieme. Dall'icona: ogni scatto va a JARVIS subito.
    var aVoce = false
    /// 14.0 (18), 6 dic (il signore: «guarda che film sto guardando, fai un video così capisci… il rec da 10 secondi con comando
    /// vocale»): gli Occhi registrano un video vero di questi secondi, con l'audio, e si fermano da soli («stop» lo ferma prima).
    var rec: Double? = nil
    /// 15.0 (23), 15 dic (il signore: «quando gli dico guardami o fai un selfie… apre la telecamera frontale», issue 47): aperti da
    /// JARVIS già sulla fotocamera frontale.
    var frontale = false
    /// 15.0 (23) · X-RAY (mockup approvato il 15 dic): aperti a voce coi raggi X già accesi (SELFIE o CORPO).
    var raggiX: ModoRaggiX? = nil
    /// 29 dic · CIELO, aperti a voce: il comando sul cielo e la frase detta («che stella è quella?», «cosa si vede stanotte?»).
    var cielo: (c: ComandoCielo, frase: String)? = nil
}

struct Occhi: View {
    let automatico: Bool
    var video = false
    /// Cucina (icona forchetta): stessa fotocamera, ma con la sua veste calda e tre richieste da scegliere.
    var cucina = false
    /// Lo zoom di partenza (lo sceglie JARVIS dalla richiesta a voce).
    var zoomIniziale: CGFloat = 1
    /// 15.0 (23) (issue 47): si aprono già sulla fotocamera frontale (selfie), come dopo il tasto «Selfie».
    var frontaleIniziale = false
    /// Build 23: aperti a voce con «scansione olografica», «mostra le etichette», «aggancia il bersaglio».
    var oloIniziale = false
    var etiIniziale = false
    var agganciaIniziale = false
    /// MARK X: aperti a voce per mandare la foto allo Studio o a Social ("studio" / "social").
    var mandaIniziale: String? = nil
    /// MARK X · AEREO: aperti a voce con «che aereo è quello?» (o una domanda sull'aereo).
    var aereoIniziale: (p: String, frase: String)? = nil
    /// 14.0 (18): il video da 10 secondi chiesto da JARVIS (si apre, registra, si ferma e si chiude da solo).
    var recSecondi: Double? = nil
    /// 15.0 (23) · X-RAY: aperti a voce coi raggi X («Jarvis, X-ray», «X-ray del corpo»), mezzo secondo dopo l'apertura (come il mockup).
    var raggiXIniziale: ModoRaggiX? = nil
    /// 29 dic · CIELO: aperti a voce col cielo («Jarvis, guarda il cielo», «dov'è Giove?»). La fotocamera qui può anche mancare.
    var cieloIniziale: (c: ComandoCielo, frase: String)? = nil
    /// Le foto scattate: una, oppure i fotogrammi del giro. Vuoto = chiuso senza scattare.
    let fine: ([Data]) -> Void

    /// Il giro: quanto dura e quanti fotogrammi manda a JARVIS.
    static let durataGiro = 5.0
    /// 5 dic (il signore, 03:10): tenuto mezzo secondo (l'anello attorno a REC si riempie) = video; prima = il giro.
    static let sogliaREC = 0.5
    static let fotogrammiGiro = 4

    @State private var motore = MotoreOcchi()
    @State private var stato = "AGGANCIO OTTICO"
    @State private var lampo = false
    @State private var scattando = false
    @State private var chiuso = false
    @State private var agganciato = false
    @State private var modoVisto = false            // 27 ott: la scritta di caricamento sotto OCCHI è passata, ora il modo
    @State private var registrando = false
    /// 26 ott sera: il video per Social (REC con gli Occhi aperti da Social).
    @State private var filmando = false
    @State private var inizioFilm = Date()
    /// 4 dic · VIDEO: il video di adesso è per JARVIS (REC tenuto premuto o «registra un video»), non per Social.
    @State private var perJarvis = false
    /// 4 dic · VIDEO: il FLASH (foto col flash; giro e video con la torcia), il dito su REC, il tempo che decide tocco o video.
    @State private var flash = false
    @State private var premutoREC = false
    @State private var fermaAlRilascio = false
    @State private var attesaREC: Task<Void, Never>?
    /// 5 dic (il signore, 03:10: «vorrei che il pulsante diventasse rosso… il feedback aptico in timing con l'azione… la cosa di
    /// pressione»): l'anello che si riempie tenendo premuto, il video davvero partito (rosso pieno e colpo forte in quell'istante),
    /// il dito ancora giù (rete di sicurezza se iOS si prende il gesto: il tasto non resta mai bloccato).
    @State private var caricaREC: CGFloat = 0
    @State private var inOnda = false
    @State private var fermatoDalDito = false
    @GestureState private var ditoREC = false
    /// La didascalia scritta in Social prima di venire qui: torna a Social con lo scatto.
    @State private var didaSocial: String?
    @State private var mancano = 5
    @State private var davanti = false          // selfie: fotocamera frontale
    @State private var cambiando = false
    /// Zoom come sulla Fotocamera dell'iPhone: 0,5× grandangolo, 1×, 2×, 3× teleobiettivo (dove c'è), più il pizzico.
    @State private var zoom: CGFloat = 1
    @State private var zoomInizioPizzico: CGFloat?
    @State private var preselezioni: [CGFloat] = [1]
    @State private var zoomMassimo: CGFloat = 1
    /// L'ultimo tocco sullo zoom: in automatico lo scatto aspetta che il signore abbia finito di aggiustare.
    @State private var ultimoTocco = Date()
    /// Cucina: 0 cosa cucino con quello che vedo, 1 che piatto è (e la ricetta), 2 valori nutrizionali.
    @AppStorage("cucinaModo") private var modoCucina = 0
    static let richiesteCucina = ["RICETTE", "ANALISI PIATTO", "VALORI"]   // 27 ott: «cosa cucino» → RICETTE
    private var tinta: Color { Color.ciano }
    // BUILD 23 — gli Occhi alla Stark (solo gli Occhi manuali): riconoscimento, ologramma, CERCA
    @StateObject private var stark = StatoOcchi()
    @ObservedObject private var guida = GuidaCondivisa.condivisa
    /// Un avviso di CERCA resta 2 secondi al posto dei conti.
    @State private var avviso: String?
    @State private var web: (id: UUID, nome: String, cosa: String, esito: CervelloOcchi.Esito?)?
    /// Decisione 29: la fonte di CERCA toccata, aperta nel browser interno di JARVIS (sopra gli Occhi, che restano accesi sotto).
    @State private var fonte: PaginaWeb?
    /// I pezzi dell'interfaccia sopra la ripresa (i nomi piccoli non ci vanno sopra).
    @State private var riservati: [String: CGRect] = [:]
    /// MARK X · AEREO: il cielo (aerei veri intorno), l'icona AEREO (compare quando lo chiede a voce, come il mockup)
    /// e il campo visivo della fotocamera (con lo zoom) per mettere gli aerei dove sono davvero.
    @StateObject private var cielo = CieloOcchi()
    @State private var tastoAereo = false
    @State private var campoAereo: Double = 70
    /// 26 ott: STUDIO acceso (da solo, senza ETICHETTE né OLOGRAMMA): il prossimo scatto va allo Studio.
    @State private var modoStudio = false
    /// 26 ott sera: aperti da Social › OCCHI: il prossimo scatto torna a Social.
    @State private var modoSocial = false
    /// 13.9 (22): FOTO, il cover flow degli scatti da scegliere (su: archivio, giù: scarta), aperto dalla miniatura sopra CERCA.
    @State private var fotoAperte = false
    /// 15.0 (23) · X-RAY (RaggiX.swift): accesi, la fotocamera degli Occhi si ferma e la usa ARKit (viso, mano, scheletro);
    /// sotto c'è il pannello del mockup al posto di zoom e tasti. `raggiXVista`: la vista AR, montata quando la fotocamera è libera.
    @StateObject private var raggi = StatoRaggiX()
    @State private var raggiX = false
    @State private var raggiXVista = false
    @State private var genRaggiX = 0
    @State private var pannelloRaggiX: CGRect = .zero
    /// 29 dic · CIELO (cartella Cielo): il cielo vero sopra la ripresa, con la bussola o col dito. `fondoCielo`: dove finisce il suo
    /// pannello, sopra i cerchi. `senzaCamera`: chiesto a voce dove la fotocamera non c'è (Mac) o non è permessa: si gira a mano e basta.
    @StateObject private var stelle = RegiaCielo()
    @State private var fondoCielo: CGFloat = 0
    @State private var senzaCamera = false
    /// MARK XI: gli Occhi sono dietro un'altra sezione (la fotocamera è ferma). Spenti lì i raggi X, la fotocamera si riaccende
    /// solo quando tornano davanti.
    @State private var dietroOra = false
    /// Gli Occhi manuali (non la Cucina, non l'automatico, non il giro): qui c'è il riconoscimento del mockup 23.
    private var manualeStark: Bool { !automatico && !video && !cucina }
    /// X-RAY c'è dove ARKit segue il viso o il corpo (non sul Mac): solo negli Occhi manuali.
    private var raggiDisponibili: Bool { manualeStark && (SupportoRaggiX.almenoUno || RegistaTocco.otto) }
    private var occupato: Bool { scattando || registrando }
    /// Il modo scritto sotto il titolo.
    private var modoDetto: String {
        if cucina { return video ? "GIRO DEL FRIGO" : Occhi.richiesteCucina[min(modoCucina, 2)] }
        if recSecondi != nil { return "VIDEO" }
        if video { return "GIRO" }
        if automatico { return "AUTOMATICO" }
        return raggiX ? "RAGGI X" : stelle.acceso ? "CIELO" : "MANUALE"
    }
    /// Senza bussola lo zoom è solo del cielo: la fotocamera non c'entra.
    private var zoomDelCielo: Bool { stelle.acceso && !stelle.conBussola }
    /// Quanto può essere alto quello che si apre nel pannello di CIELO: quattro righe, e mai sopra la scheda (10 punti sotto).
    private var spazioCielo: CGFloat {
        guard fondoCielo > 0 else { return 164 }
        let scheda: CGFloat = CGFloat(ScenaCielo.scheda.y + ScenaCielo.scheda.h), libero: CGFloat = fondoCielo - scheda - 101
        return max(104, min(164, libero))
    }
    /// Quanto spazio fra un'icona e l'altra: con i raggi X sono otto (larghe 44), se no sette (larghe 46).
    private var passoIcone: CGFloat {
        let largo: CGFloat = stark.schermo.width - 40
        return raggiDisponibili ? max(0, min(5, (largo - 352) / 7)) : max(2, min(5, (largo - 322) / 6))
    }

    var body: some View { let _ = RegistaTocco.conta("Occhi");
        ZStack {
            Color.black.ignoresSafeArea()
            AnteprimaOcchi(sessione: motore.sessione)
                .ignoresSafeArea()
                .gesture(
                    MagnifyGesture()
                        .onChanged { g in
                            guard !davanti, agganciato else { return }
                            let inizio = zoomInizioPizzico ?? zoom
                            if zoomInizioPizzico == nil { zoomInizioPizzico = zoom }
                            imposta(inizio * g.magnification, animato: false)
                        }
                        .onEnded { _ in zoomInizioPizzico = nil }
                )
                .onTapGesture(coordinateSpace: .global) { p in      // build 23: un tocco su un oggetto, JARVIS aggancia quello
                    guard manualeStark, agganciato, !occupato else { return }
                    stark.tocco(p)
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { stark.schermo = $0 }
                .opacity(agganciato && !cambiando ? 1 : 0)
                .animation(.easeOut(duration: 0.4), value: agganciato && !cambiando)
            if raggiXVista {
                // 15.0 (23) · X-RAY: la ripresa di ARKit coi raggi X; i nomi stanno fra la testata e il pannello
                VistaRaggiX(stato: raggi, modo: raggi.modo, dati: raggi.pannello, cima: (riservati["testa"]?.maxY ?? 90) + 6,
                            fondo: (pannelloRaggiX.height > 0 ? pannelloRaggiX.minY : stark.schermo.height * 0.9) - 6)
                    .ignoresSafeArea()
            }
            if !cucina {
                // build 23: il riconoscimento (Occhi manuali) e la freccia della GUIDA di SATELLITE, se è in corso
                RiconoscimentoHUD(stato: stark, manuale: manualeStark && agganciato && !cambiando && !raggiX && !stelle.acceso, riservati: Array(riservati.values), guida: guida.stato)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            if manualeStark && agganciato && !cambiando && cielo.acceso {
                // MARK X · AEREO: il radar, il mirino sull'aereo vero, il filo e la scheda con l'ologramma
                VistaCieloOcchi(cielo: cielo, campo: { campoAereo }) {
                    withAnimation(.easeOut(duration: 0.3)) { web = nil; cielo.foglio = "che aereo è quello?" }
                    Suoni.riuscito()
                }
                .ignoresSafeArea()
            }
            if manualeStark, let r = stelle.risorse {
                // 29 dic · CIELO: le stelle, le figure e i pianeti dove sono davvero (a mano coprono la ripresa) e la scheda con l'ologramma
                CieloDegliOcchi(regia: stelle, risorse: r).transition(.opacity)
            }
            // decisione 26: negli Occhi MANUALE niente mirino (angoli, reticolo, riga di scansione), come il mockup 23;
            // l'automatico, il giro e la Cucina lo tengono
            if !manualeStark {
                MirinoHUD(agganciato: agganciato, scattando: scattando || registrando, tinta: tinta)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            if filmando {                                    // il video per Social: il tempo che passa
                VStack {
                    HStack(spacing: 8) {
                        Circle().fill(Color.red).frame(width: 10, height: 10)
                            .shadow(color: .red, radius: 6)
                        TimelineView(.periodic(from: inizioFilm, by: 1)) { t in
                            // 14.0 (18): il video da 10 secondi chiesto da JARVIS conta all'indietro
                            let passati = t.date.timeIntervalSince(inizioFilm)
                            let s = recSecondi.map { max(0, Int(($0 - passati).rounded(.up))) } ?? max(0, Int(passati))
                            Text("REC · \(s / 60):\(String(format: "%02d", s % 60))")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .tracking(3)
                                .foregroundStyle(.white)
                                .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Capsule())
                    .padding(.top, 70)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            if registrando {
                VStack {
                    HStack(spacing: 8) {
                        Circle().fill(Color.red).frame(width: 10, height: 10)
                            .shadow(color: .red, radius: 6)
                        Text("REC · \(mancano)")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .tracking(3)
                            .foregroundStyle(.white)
                            .contentTransition(.numericText(countsDown: true))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Capsule())
                    .padding(.top, 70)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            Color.white.opacity(lampo ? 0.85 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 14) {
                // 7 nov sera (il signore: «metti icona, titolo e sottotitolo nel frame dove c'è Chiudi»): come tutte le sezioni
                // (BarraSezione), la testata nella riga della X, a 16 punti dal bordo; le righe di quello che vede sotto il modo
                HStack(alignment: .top, spacing: 0) {
                HStack(alignment: manualeStark ? .top : .center) {
                    // 26 ott notte: l'icona con l'anello che gira, come nelle altre schede
                    AnelloOcchi(icona: cucina ? "fork.knife" : "eye", tinta: tinta)
                    VStack(alignment: .leading, spacing: 2) {
                        // 27 ott: il nome della sezione (niente J.A.R.V.I.S.), sotto il modo
                        Text(cucina ? "CUCINA" : "OCCHI")
                            .font(.system(size: 18, weight: .bold, design: .monospaced))
                            .tracking(3)
                        // 27 ott (il signore): appena tolto il caricamento arriva la scritta della sezione con l'animazione delle
                        // altre (TestoCodice), si legge, scorre via e arriva il modo (MANUALE…), che resta
                        ZStack(alignment: .leading) {
                            Text(" ").hidden()
                            if agganciato {
                                TestoCodice(testo: modoVisto ? modoDetto : TestiCaricamento.di(cucina ? "Cucina" : "Occhi").uppercased())
                            }
                        }
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .tracking(2)
                        .task(id: agganciato) {
                            guard agganciato, !modoVisto else { return }
                            try? await Task.sleep(for: .milliseconds(1300))
                            modoVisto = true
                        }
                        if manualeStark && stelle.acceso {
                            RigheCieloVista(righe: stelle.righe)            // 29 dic · CIELO: cosa è agganciato, dove si guarda
                        } else if manualeStark {
                            // sotto OCCHI · MANUALE, piccolo, quello che vede (come i sistemi all'avvio)
                            RigheOcchi(righe: righeInfo)
                                .animation(.easeOut(duration: 0.35), value: righeInfo.map(\.chiave))
                                .shadow(color: tinta.opacity(0.6), radius: 6)   // solo le righe sopra la fotocamera, per leggerle
                        }
                    }
                    .foregroundStyle(tinta)                         // 27 ott: niente bagliore su titolo e modo, come le altre sezioni
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["testa"] = $0 }
                    Spacer(minLength: 0)
                }
                .padding(.top, 2)                  // l'icona centrata sulla X (alta 44), come nella riga di «Chiudi» delle altre
                .padding(.trailing, 12)
                Button { Suoni.tocco(); chiudi([]) } label: { TondoX(tinta: tinta) }
                    .accessibilityLabel("Chiudi")
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["chiudi"] = $0 }
                }
                .padding(.horizontal, -4)          // la riga e la testata a 16 punti dai bordi, come le altre sezioni (il resto a 20)
                .padding(.top, -12)                // e attaccate al bordo sicuro in alto
                Spacer()
                if !manualeStark {
                    Text(stato)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(tinta)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())
                        .contentTransition(.opacity)
                }
                if cucina && !video && !registrando {
                    // cosa vuole sapere: si sceglie prima di scattare, e resta ricordato
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { k in
                            Button { Suoni.tocco(); withAnimation(.easeOut(duration: 0.2)) { modoCucina = k } } label: {
                                Text(Occhi.richiesteCucina[k])
                                    .font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1)
                                    .foregroundStyle(modoCucina == k ? Color.black : tinta)
                                    .padding(.horizontal, 10).padding(.vertical, 7)
                                    .background(modoCucina == k ? tinta : Color.black.opacity(0.5))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(tinta.opacity(0.6), lineWidth: 1))
                            }
                            .buttonStyle(StileStark())
                        }
                    }
                }
                if manualeStark {
                    // 13.9 (22) (il signore, 06:23–06:27): l'ultimo scatto da scegliere, piccolo, sopra CERCA; con più foto la pila e il
                    // numero; un tocco apre FOTO dalla prima
                    MiniaturaFoto { Suoni.tocco(); withAnimation(.easeOut(duration: 0.22)) { fotoAperte = true } }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["foto"] = $0.width > 0 ? $0 : nil }
                }
                if manualeStark && raggiX {
                    // 15.0 (23) · X-RAY: il pannello del mockup sopra le icone (SELFIE/CORPO, STRATI, ASPETTO, REALTÀ, MISURE)
                    PannelloRaggiX(stato: raggi, dati: raggi.pannello) { m in cambiaModoRaggiX(m) }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pannelloRaggiX = $0; riservati["raggi"] = $0 }
                        .onDisappear { pannelloRaggiX = .zero; riservati["raggi"] = nil }
                        .transition(AnyTransition.opacity.combined(with: AnyTransition.offset(y: 8)))
                }
                if manualeStark && stelle.acceso {
                    // 29 dic · CIELO: lo zoom, SEGUI e il pannello coi suoi tasti. I cerchi qui sotto restano sempre (il signore, 06:31:
                    // «deve esserci sempre il modo di poter tornare indietro alle sezioni di occhi (i cerchi)»)
                    ComandiCielo(regia: stelle, dati: stelle.pannello, massimo: spazioCielo, zoom: Group { if preselezioni.count > 1 { selettoreZoom } })
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
                            if abs(r.maxY - fondoCielo) > 0.5 { fondoCielo = r.maxY }
                            stelle.bordi(alto: Double((riservati["testa"]?.minY ?? 53) + 77), basso: Double(r.minY - 10))
                        }
                        .transition(AnyTransition.opacity.combined(with: AnyTransition.offset(y: 8)))
                }
                if manualeStark {
                    // le tre icone sopra lo zoom: ETICHETTE, OLOGRAMMA (si accendono e si spengono), CERCA (il solo bersaglio)
                    // 8 nov (il signore): cinque icone più piccole, 14 fra l'una e l'altra; AEREO sempre, l'ultima a destra
                    // 15.0 (23) · X-RAY, la settima: come il mockup le icone si stringono (5 punti fra l'una e l'altra; meno se non ci stanno).
                    // Le altre icone usano la fotocamera degli Occhi: con i raggi X accesi prima li spengono, poi fanno la loro cosa
                    // 29 dic · CIELO, l'ultima a destra: con i raggi X sono otto, gli stessi cerchi solo più vicini (come il mockup)
                    let otto: Bool = raggiDisponibili
                    HStack(alignment: .top, spacing: passoIcone) {
                        // 4 dic · VIDEO (pagina «JARVIS · Video» v3): FLASH, la prima a sinistra: foto col flash, giro e video con la torcia
                        TastoOcchi(tipo: .flash, titolo: "FLASH", acceso: flash, stretto: otto) {
                            Suoni.tocco(); conCamera { impostaFlash(!flash) }
                        }
                        TastoOcchi(tipo: .etichette, titolo: "ETICHETTE", acceso: stark.eti, stretto: otto) {
                            guard !occupato else { return }
                            Suoni.tocco(); conCamera { mettiEtichette(!stark.eti) }
                        }
                        TastoOcchi(tipo: .ologramma, titolo: "OLOGRAMMA", acceso: stark.olo, stretto: otto) {
                            guard !occupato else { return }
                            Suoni.tocco(); conCamera { mettiOlogramma(!stark.olo) }
                        }
                        TastoOcchi(tipo: .cerca, titolo: "CERCA", acceso: false, stretto: otto) {
                            guard !occupato else { return }
                            Suoni.tocco(); conCamera { cerca() }
                        }
                        TastoOcchiStudio(acceso: modoStudio, stretto: otto) {   // MARK X: STUDIO si accende; poi lo scatto va sul banco dello Studio
                            guard !occupato else { return }
                            Suoni.tocco()
                            conCamera {
                                modoStudio.toggle(); modoSocial = false
                                if modoStudio { avvisa("SCATTI: LA FOTO VA ALLO STUDIO") }
                            }
                        }
                        // MARK X · AEREO: si accende e si spegne; 8 nov (il signore) sempre presente, dopo STUDIO (prima solo chiesto a voce)
                        TastoOcchi(tipo: .aereo, titolo: "AEREO", acceso: cielo.acceso, stretto: otto) {
                            guard !occupato else { return }
                            Suoni.tocco()
                            conCamera {
                                if cielo.acceso { spegniAereo() } else { Task { _ = await accendiAereo("che aereo è quello?") } }
                            }
                        }
                        if raggiDisponibili {
                            // 15.0 (30) · X-RAY (il signore, 17 dic: «clicco x ray e la prima fotocamera… quella posteriore… prima passa a
                            // corpo poi se vuoi puoi selezionare selfie»): dall'icona si accendono sul CORPO (come il mockup); il pannello
                            // (o «guardami») passa al SELFIE
                            TastoOcchi(tipo: .raggiX, titolo: "X-RAY", acceso: raggiX, stretto: otto) {
                                guard !occupato, !filmando, !cambiando else { return }
                                Suoni.tocco()
                                if raggiX { Task { await spegniRaggiX() } } else { _ = accendiRaggiX(.corpo) }
                            }
                        }
                        // 29 dic · CIELO (il signore, 04:38: «metti la classica icona tonda con delle stelle, e rispetta il layout attuale»)
                        TastoOcchi(tipo: .cielo, titolo: "CIELO", acceso: stelle.acceso, stretto: otto) {
                            guard !occupato, !filmando, !cambiando else { return }
                            Suoni.tocco()
                            if stelle.acceso { stelle.spegni() } else { accendiCielo() }
                        }
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["icone"] = $0 }
                }
                if !video && !davanti && agganciato && !raggiX && !stelle.acceso && (preselezioni.count > 1 || zoomMassimo > 1.05) {
                    selettoreZoom
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["zoom"] = $0 }
                }
                if !automatico && !video && !raggiX && !stelle.acceso && !senzaCamera {
                    HStack(spacing: 34) {
                        // selfie: si vede lei e chi c'è dietro
                        Button { Task { await giraFotocamera() } } label: {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(tinta)
                                .frame(width: 54, height: 54)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                                .overlay(Circle().stroke(tinta.opacity(0.6), lineWidth: 1.5))
                        }
                        .buttonStyle(StileStark())
                        .disabled(!agganciato || scattando || registrando || cambiando || filmando)
                        .accessibilityLabel(davanti ? "Fotocamera posteriore" : "Selfie")
                        Button { scatta() } label: {
                            ZStack {
                                Circle().stroke(tinta, lineWidth: 3).frame(width: 74, height: 74)
                                Circle().fill(tinta.opacity(scattando ? 0.9 : 0.25)).frame(width: 60, height: 60)
                                Image(systemName: cucina ? "fork.knife" : "eye").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                            }
                            .shadow(color: tinta.opacity(0.7), radius: 10)
                        }
                        .buttonStyle(StileStark())
                        .disabled(!agganciato || scattando || registrando || filmando)
                        .accessibilityLabel("Scatta")
                        // giro di 5 secondi: muova il telefono lungo lo scaffale o la stanza
                        // 26 ott sera: aperti da Social, REC registra il video per Social (tocco = parte, tocco = stop)
                        // 4 dic · VIDEO (pagina «JARVIS · Video», approvata): tocco = il giro di sempre; tenuto premuto = video per JARVIS
                        // con l'audio (lasciato il dito si ferma, al massimo 30 s); partito a voce, un tocco lo ferma. Per Social come prima
                        // 5 dic: premuto = si schiaccia e l'anello si riempie; giro o video in corso = rosso pieno
                        ZStack {
                            Circle().fill(Color.red.opacity(recAttivo ? 1 : 0)).frame(width: 54, height: 54)
                            Circle().stroke(Color.red.opacity(recAttivo ? 1 : 0.85), lineWidth: 2).frame(width: 54, height: 54)
                            Circle().trim(from: 0, to: caricaREC)
                                .stroke(Color.red, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 64, height: 64)
                            Text("REC").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundStyle(.white)
                        }
                        .shadow(color: .red.opacity(recAttivo ? 0.95 : 0.5), radius: recAttivo ? 14 : 8)
                        .scaleEffect(premutoREC && !recAttivo ? 0.92 : 1)
                        .animation(.easeOut(duration: 0.12), value: premutoREC)
                        .animation(.easeOut(duration: 0.15), value: recAttivo)
                        .contentShape(Circle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .updating($ditoREC) { _, giu, _ in giu = true }
                                .onChanged { _ in premeREC() }
                                .onEnded { _ in lasciaREC() }
                        )
                        .onChange(of: ditoREC) { _, giu in if !giu { ditoPerso() } }
                        .allowsHitTesting(agganciato && !scattando && !registrando)
                        .accessibilityElement()
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel(filmando ? "Ferma il video" : (modoSocial && manualeStark ? "Video per Social" : "Giro di cinque secondi; tenuto premuto, video"))
                        .accessibilityAction { lasciaRECAccessibile() }
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["tasti"] = $0 }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            // AEREO: il foglio con i dati del volo, come quello di CERCA
            if let chiesto = cielo.foglio, cielo.fase == .agganciato {
                VStack {
                    Spacer()
                    FoglioVoloOcchi(cielo: cielo, chiesto: chiesto) {
                        withAnimation(.easeOut(duration: 0.25)) { cielo.foglio = nil }; riservati["web"] = nil
                    }
                    .frame(maxHeight: stark.schermo.height * 0.56)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["web"] = $0 }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            // CERCA: il foglio sale dal basso, la fotocamera resta viva sopra
            if let w = web {
                VStack {
                    Spacer()
                    FoglioWebOcchi(nome: w.nome, cosa: w.cosa, esito: w.esito, apri: { u in Suoni.tocco(); fonte = PaginaWeb(url: u) },
                                   manda: { k in manda(k) }) {
                        withAnimation(.easeOut(duration: 0.25)) { web = nil }; riservati["web"] = nil
                    }
                        .frame(maxHeight: stark.schermo.height * 0.56)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { riservati["web"] = $0 }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(w.id)
            }
            // 13.9 (22): FOTO sopra la fotocamera (che resta accesa sotto); si chiude con la X, o da solo finite le foto
            if fotoAperte {
                FlussoFoto(conCamera: true, inizio: nil) { withAnimation(.easeIn(duration: 0.16)) { fotoAperte = false } }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .statusBarHidden()
        .sheet(item: $fonte) { p in BrowserInterno(url: p.url).ignoresSafeArea() }      // decisione 29: come «Apri la pagina» della galleria
        .task { await prepara() }
        .animation(.spring(duration: 0.45, bounce: 0.4), value: tastoAereo)
        .animation(.easeOut(duration: 0.3), value: cielo.foglio)
        .onChange(of: zoom) { if stelle.acceso { stelle.zoomato(Double(zoom)) } else { aggiornaCampo() } }
        .onChange(of: zoomDelCielo) { _, suo in
            // senza bussola lo zoom è solo del cielo (0,5 · 1 · 2 · 3); chiuso il cielo tornano quelli della fotocamera
            if suo { preselezioni = [0.5, 1, 2, 3]; zoomMassimo = 8; zoom = 1 } else { leggiZoom(); motore.zoom(1, animato: false) }
        }
        .onChange(of: stelle.acceso) { _, si in if !si, senzaCamera { chiudiSenzaCamera() } }
        .onChange(of: fotoAperte) { _, aperte in stelle.pausa(.foto, aperte) }        // sotto FOTO il cielo sta fermo
        // MARK XI: dietro la fotocamera si ferma (l'ultima immagine resta), davanti riparte col suo suono
        .pausaDietro(ferma: { dietroOra = true; motore.ferma(); fonte = nil; stelle.pausa(.dietro, true) },  // 4 nov: anche la pagina della fonte (iOS) si chiude
                     riprendi: {
                         dietroOra = false
                         // 15.0 (23): con i raggi X la fotocamera è di ARKit (la sua sessione riprende da sé, VistaRaggiX)
                         if !raggiX && !senzaCamera { motore.avvia(posizione: davanti ? .front : .back) { _ in } }
                         stelle.pausa(.dietro, false)
                         Suoni.aperturaCamera()
                     })
        .onChange(of: raggi.guasto) { _, g in
            // l'anatomia non si è caricata: come il mockup, JARVIS lo dice e i raggi X si spengono
            guard g else { return }
            raggi.guasto = false
            Suoni.errore()
            OcchiAperti.parla?("Non riesco ad accendere i raggi X, Sir.")
            Task { await spegniRaggiX() }
        }
        .onDisappear {
            cielo.spegni(); ComandoOcchi.aereoAgganciato = false
            stelle.congeda()
            OcchiAperti.scatta = nil; OcchiAperti.giro = nil; OcchiAperti.comando = nil; OcchiAperti.stark = nil; OcchiAperti.apriFoto = nil
            OcchiAperti.raggiX = nil
            attesaREC?.cancel(); attesaREC = nil
            stark.visore.imposta(attivo: false, olo: false, bersaglio: nil)
            motore.ferma()
        }
        // 14.0 (34): la scheda nella 3V. CUCINA: AGGIUNGI ALLA SPESA chiede a JARVIS di mettere nella Spesa quello che manca per la ricetta
        // che ha appena proposto (una risposta del cervello). OCCHI: le etichette e CERCA vivono sulla fotocamera, che c'è solo davanti:
        // il tasto riporta gli Occhi davanti e le accende
        .schedaTab(cucina ? "Cucina" : "Occhi", perLaTab) { id in
            switch id {
            case "guarda":
                // 14.0 (44) (il signore, 10 dic 10:19: «conferma e crea»): GUARDA (Occhi) e COSA CUCINO? (Cucina) portano la fotocamera
                // a tutto schermo; dopo lo scatto la foto va a JARVIS e la sezione torna da sola nella tab alta
                MiniSezioni.condivise.dallaTabAlta.insert(Regia.chiave(cucina ? "Cucina" : "Occhi"))
                _ = await Regia.condivisa.esegui(["sezione": "Occhi", "azione": "apri"])
                return nil
            case "spesa":
                MiniSezioni.chiedi?("Jarvis, aggiungi alla spesa quello che manca per la ricetta che mi hai appena proposto.")
                return "Chiesto a JARVIS: mette nella Spesa quello che manca"
            case "etichette", "cerca":
                _ = await Regia.condivisa.esegui(["sezione": "Occhi", "azione": "apri"])
                try? await Task.sleep(for: .milliseconds(500))
                _ = OcchiAperti.stark?(id == "cerca" ? .cerca : .etichette(true))
                return nil
            default:
                return nil
            }
        }
    }

    private var perLaTab: MiniSezioni.Dati {
        if cucina {
            return MiniSezioni.Dati(grande: "Cucina", piccole: ["Quello che manca va nella Spesa"],
                                    tasti: [MiniSezioni.Tasto(id: "guarda", testo: "COSA CUCINO?", frasi: ["cosa cucino", "cosa posso cucinare"]),
                                            MiniSezioni.Tasto(id: "spesa", testo: "AGGIUNGI ALLA SPESA",
                                                              frasi: ["aggiungi alla spesa", "aggiungilo alla spesa", "aggiungi quello che manca", "metti in lista quello che manca"])])
        }
        return MiniSezioni.Dati(grande: "Occhi", piccole: ["GUARDA: scatta e JARVIS le dice cosa vede"],
                                tasti: [MiniSezioni.Tasto(id: "guarda", testo: "GUARDA", frasi: ["guarda", "scatta e dimmi"]),
                                        MiniSezioni.Tasto(id: "etichette", testo: "ETICHETTE", frasi: ["mostra le etichette", "accendi le etichette"]),
                                        MiniSezioni.Tasto(id: "cerca", testo: "CERCA", frasi: ["cerca questo sul web", "cercalo sul web"])])
    }

    // MARK: Build 23 — riconoscimento, ologramma, CERCA

    /// Le righe sotto OCCHI · MANUALE: l'aggancio, lo scatto, un avviso di CERCA, i conti; se no «INQUADRI E SCATTI».
    private var righeInfo: [(chiave: String, testo: String)] {
        if raggiX { return raggi.righe }                        // 15.0 (23) · X-RAY: testa, mandibola, mano, corpo
        if !agganciato || occupato { return [("s", stato)] }
        if let avviso { return [("s", avviso)] }
        if senzaCamera { return [("s", "FOTOCAMERA NON DISPONIBILE")] }
        if cielo.acceso { return cielo.righe() }
        if stark.eti || stark.olo, !stark.conti.isEmpty { return stark.conti }
        return [("s", "INQUADRI E SCATTI")]
    }

    // MARK: 29 dic · CIELO

    /// Dall'icona: il cielo si apre e JARVIS dice cosa ha agganciato.
    private func accendiCielo() {
        Task {
            guard await preparaCielo() else { return }
            if await stelle.accendi() { stelle.presenta() }
        }
    }

    /// A voce: se il cielo è spento prima lo accende, poi risponde.
    private func comandoCielo(_ c: ComandoCielo, _ frase: String) {
        if c == .spegni || stelle.acceso { stelle.comando(c, frase); return }
        Task {
            while cambiando && !chiuso { try? await Task.sleep(for: .milliseconds(100)) }      // un giro di fotocamera in corso: aspetta che finisca
            guard await preparaCielo() else { return }
            stelle.comando(c, frase)
        }
    }

    /// Prima del cielo si chiude quello che c'è (raggi X, AEREO, il foglio di CERCA, etichette e ologramma) e la fotocamera torna quella
    /// dietro. Poi si legge quanto vede, così le stelle stanno dove sono davvero.
    private func preparaCielo() async -> Bool {
        guard manualeStark, agganciato, !chiuso, !occupato, !filmando, !cambiando else { return false }
        if raggiX { guard await spegniRaggiX() else { return false } }
        if cielo.acceso { spegniAereo() }
        if web != nil || cielo.foglio != nil {
            withAnimation(.easeOut(duration: 0.25)) { web = nil; cielo.foglio = nil }
            riservati["web"] = nil
        }
        if stark.eti { mettiEtichette(false) }
        if stark.olo { mettiOlogramma(false) }
        if davanti && !senzaCamera { await giraFotocamera(suono: false) }
        guard !chiuso, agganciato else { return false }
        let m = motore, z = Double(zoom)
        if let c = await Task.detached(priority: .userInitiated, operation: { m.campoVisivo() }).value { stelle.fotocamera(campo: c, zoom: z) }
        return !chiuso
    }

    /// Il cielo chiuso dove la fotocamera non c'è: come sempre, lo si legge e gli Occhi si chiudono.
    private func chiudiSenzaCamera() {
        guard !chiuso, !stelle.via else { return }
        Suoni.errore()
        Task {
            try? await Task.sleep(for: .seconds(2))
            if !stelle.acceso, !stelle.via { chiudi([]) }                       // chiusi e riaperti intanto: quelli nuovi non si toccano
        }
    }

    // MARK: MARK X · AEREO

    /// Il campo visivo vero (con lo zoom): subito e di nuovo quando lo zoom ha finito di scivolare.
    private func aggiornaCampo() {
        let m = motore
        Task {
            for attesa in [0, 400] {
                if attesa > 0 { try? await Task.sleep(for: .milliseconds(attesa)) }
                if let c = await Task.detached(priority: .userInitiated, operation: { m.campoVisivo() }).value { campoAereo = c }
            }
        }
    }

    /// Cerca in cielo, aggancia l'aereo più vicino al centro e apre il foglio dicendo la frase breve (come il mockup).
    private func accendiAereo(_ chiesto: String) async -> Bool {
        tastoAereo = true
        withAnimation(.easeOut(duration: 0.25)) { web = nil }
        aggiornaCampo()
        let ok = await cielo.accendi(schermo: stark.schermo, campo: campoAereo)
        guard !chiuso else { return false }
        guard ok else {
            Suoni.errore()
            OcchiAperti.parla?("Non vedo aerei in cielo qui intorno, Sir.")
            return false
        }
        ComandoOcchi.aereoAgganciato = true
        Suoni.pronto()
        try? await Task.sleep(for: .milliseconds(900))
        guard !chiuso, cielo.fase == .agganciato else { return false }
        cielo.foglio = chiesto
        Suoni.riuscito()
        OcchiAperti.parla?(cielo.breve())
        return true
    }

    private func spegniAereo() {
        cielo.spegni()
        ComandoOcchi.aereoAgganciato = false
    }

    /// I comandi a voce sull'aereo (Occhi aperti; a Occhi chiusi li aprono, agganciano e poi rispondono).
    private func comandoAereo(_ p: String, _ chiesto: String) {
        Task {
            if p == "AEREO_OFF" { spegniAereo(); OcchiAperti.parla?("Ricerca degli aerei spenta, Sir."); return }
            if cielo.fase != .agganciato {
                guard await accendiAereo(chiesto), p != "AEREO" else { return }
                try? await Task.sleep(for: .seconds(1.6))
                guard !chiuso, cielo.fase == .agganciato else { return }
            } else if p == "AEREO" {
                cielo.foglio = chiesto
                Suoni.riuscito()
                OcchiAperti.parla?(cielo.breve())
                return
            }
            if p == "AEREO_ALTRO" {
                guard await cielo.altro(schermo: stark.schermo, campo: campoAereo) else { OcchiAperti.parla?("Vedo solo questo aereo, Sir."); return }
                Suoni.pronto()
                cielo.foglio = chiesto
                OcchiAperti.parla?("Agganciato l'altro, Sir. " + cielo.breve().replacingOccurrences(of: ", Sir", with: ""))
                return
            }
            OcchiAperti.parla?(cielo.risposta(p))
        }
    }

    // MARK: 15.0 (23) · X-RAY

    /// Accende i raggi X: chiude AEREO e il foglio di CERCA, ferma la fotocamera degli Occhi e, appena è libera, monta la vista
    /// di ARKit (che la usa per il viso, la mano e lo scheletro). 15.0 (30): dall'icona e a voce sul CORPO; a voce sul SELFIE solo se
    /// chiesto («X-ray selfie», «guardami ai raggi X»).
    @discardableResult
    private func accendiRaggiX(_ chiesto: ModoRaggiX) -> Bool {
        guard raggiDisponibili, agganciato, !chiuso, !occupato, !filmando, !cambiando, !senzaCamera else { return false }
        let m: ModoRaggiX = chiesto == .corpo ? (SupportoRaggiX.corpo ? .corpo : .selfie) : (SupportoRaggiX.selfie ? .selfie : .corpo)
        if raggiX { cambiaModoRaggiX(m); return true }
        genRaggiX += 1
        let mio = genRaggiX
        if cielo.acceso { spegniAereo() }
        if stelle.acceso { stelle.spegni() }
        if web != nil || cielo.foglio != nil {
            withAnimation(.easeOut(duration: 0.25)) { web = nil; cielo.foglio = nil }
            riservati["web"] = nil
        }
        raggi.modo = m
        raggi.mostra([("xr", "RAGGI X · CARICO L'ANATOMIA")])
        raggi.pannello.aperto = false              // 15 dic (il signore: «parte chiuso»): si vede la persona intera; una scheda lo apre
        davanti = m == .selfie
        withAnimation(.easeOut(duration: 0.28)) { raggiX = true }
        let mo = motore
        Task {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in mo.fermaPoi { c.resume() } }
            guard raggiX, genRaggiX == mio, !chiuso else { return }
            raggiXVista = true
        }
        return true
    }

    /// SELFIE (fotocamera davanti) o CORPO (dietro): la vista AR cambia sessione da sé; dopo, gli Occhi restano su quel lato.
    private func cambiaModoRaggiX(_ m: ModoRaggiX) {
        let possibile = m == .corpo ? SupportoRaggiX.corpo : SupportoRaggiX.selfie
        guard raggiX, raggi.modo != m, possibile else { return }
        raggi.modo = m
        davanti = m == .selfie
    }

    /// Spegne i raggi X e riaccende la fotocamera degli Occhi appena ARKit l'ha lasciata (fino a tre tentativi).
    /// Torna true quando la fotocamera è di nuovo pronta.
    @discardableResult
    private func spegniRaggiX() async -> Bool {
        guard raggiX else { return true }
        genRaggiX += 1
        let mio = genRaggiX
        cambiando = true
        raggiXVista = false
        withAnimation(.easeOut(duration: 0.22)) { raggiX = false }
        // MARK XI: spenti con gli Occhi dietro (a voce), la fotocamera non si riaccende dietro le quinte: aspetta che tornino davanti
        var aspettato = false
        while dietroOra {
            aspettato = true
            try? await Task.sleep(for: .milliseconds(200))
            guard genRaggiX == mio, !chiuso else { return false }
        }
        let mo = motore
        let posizione: AVCaptureDevice.Position = davanti ? .front : .back
        var ok = false
        // ARKit lascia la fotocamera in un attimo; tornati da dietro l'ha lasciata da tempo: si riaccende subito
        for attesa in [aspettato ? 0 : 250, 400, 700] {
            try? await Task.sleep(for: .milliseconds(attesa))
            guard genRaggiX == mio, !chiuso else { return false }
            ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in mo.avvia(posizione: posizione) { c.resume(returning: $0) } }
            if ok { break }
        }
        guard genRaggiX == mio, !chiuso else { return false }
        if ok {
            leggiZoom()
            stato = davanti ? "SELFIE · LEI E CHI LE STA DIETRO" : "INQUADRI E SCATTI"
            try? await Task.sleep(for: .milliseconds(200))          // l'esposizione si assesta, poi la ripresa torna
        } else {
            Suoni.errore()
            avvisa("FOTOCAMERA NON DISPONIBILE")
        }
        if genRaggiX == mio { cambiando = false }
        return ok
    }

    /// Le icone e i comandi che usano la fotocamera degli Occhi: coi raggi X accesi prima li spegne (la fotocamera torna),
    /// poi fa la cosa chiesta; senza raggi X la fa subito.
    /// 29 dic · CIELO: anche il cielo si chiude prima (la fotocamera è già accesa sotto).
    private func conCamera(_ azione: @escaping @MainActor () -> Void) {
        if senzaCamera { Suoni.errore(); OcchiAperti.parla?("Qui la fotocamera non c'è, Sir."); return }
        if stelle.acceso { stelle.spegni() }
        guard raggiX else { azione(); return }
        Task { if await spegniRaggiX() { azione() } }
    }

    private func mettiOlogramma(_ v: Bool) {
        stark.olo = v
        if !stark.olo && !stark.eti { stark.spento() } else { stark.aggiorna() }
    }

    private func mettiEtichette(_ v: Bool) {
        stark.eti = v
        if !stark.olo && !stark.eti { stark.spento() } else { stark.aggiorna() }
    }

    /// Un avviso di CERCA al posto dei conti per 2 secondi.
    private func avvisa(_ t: String) {
        avviso = t
        Task {
            try? await Task.sleep(for: .seconds(2))
            if avviso == t { avviso = nil }
        }
    }

    /// MARK X · STUDIO e PUBBLICA SU SOCIAL (come il mockup): il bersaglio con un po' di margine (o tutta l'inquadratura, se non
    /// c'è un bersaglio) va alla pagina dello Studio, che ne fa un ologramma 3D, o a Social, pronto da pubblicare. Gli Occhi si chiudono.
    /// 26 ott (deciso dal signore): non serve più ETICHETTE né OLOGRAMMA. Con un bersaglio agganciato va il suo ritaglio;
    /// senza, JARVIS scatta una foto vera (come il tasto di scatto) e manda tutta l'inquadratura.
    private func manda(_ k: String) {
        guard agganciato, !chiuso, !scattando else { OcchiAperti.parla?("Un attimo, Sir: la fotocamera sta ancora mettendo a fuoco."); return }
        let o = (stark.olo || stark.eti) ? stark.obiettivo : nil
        let nome = o.map { stark.titolo($0) ?? $0.nome.lowercased() } ?? "inquadratura"
        let visore = stark.visore
        scattando = true
        Aptica.tocca(.rigid)
        // 8 nov (controllo): acceso e spento nello stesso istante SwiftUI non disegnava il lampo: si spegne quando è acceso
        withAnimation(.easeOut(duration: 0.06)) { lampo = true } completion: {
            withAnimation(.easeIn(duration: 0.45)) { lampo = false }
        }
        Task {
            var dati: Data?
            if let o {
                let box = o.box
                dati = await Task.detached(priority: .userInitiated) { visore.ritaglio(box, lato: 1600) }.value
            }
            if dati == nil {
                let foto = await withCheckedContinuation { (c: CheckedContinuation<Data?, Never>) in
                    motore.scatta(veloce: false) { d in c.resume(returning: d) }
                }
                dati = foto.flatMap { Occhi.riduci($0, lato: 1600) }
            }
            scattando = false
            guard !chiuso, let dati, let img = UIImage(data: dati) else {
                if !chiuso { Suoni.errore(); OcchiAperti.parla?("La foto non è riuscita, Sir: riprovi.") }
                return
            }
            modoStudio = false
            modoSocial = false
            Suoni.riuscito()
            OcchiAperti.parla?(k == "studio" ? "\(nome.prefix(1).uppercased() + nome.dropFirst()): lo mando allo Studio, Sir." : "La preparo per Instagram, Sir.")
            chiudi([])
            try? await Task.sleep(for: .milliseconds(650))          // il tempo che gli Occhi si chiudano
            PaginaMarkX.apri(AperturaPagina(sezione: k == "studio" ? "Studio" : "Social", foto: img, nomeFoto: nome,
                                            didascalia: k == "social" ? didaSocial : nil))
        }
    }

    // MARK: 4 dic · VIDEO per JARVIS (pagina «JARVIS · Video» v3, approvata dal signore alle 23:58)

    /// REC rosso pieno: il giro in corso, il video davvero partito (o quello per Social).
    private var recAttivo: Bool { registrando || inOnda || (filmando && !perJarvis) }

    /// Il dito su REC: un colpo leggero e il tasto si schiaccia; l'anello si riempie in mezzo secondo e, se il dito è ancora giù,
    /// parte il video. Se sta già registrando (partito a voce) il rilascio lo ferma.
    private func premeREC() {
        guard !premutoREC else { return }
        premutoREC = true
        Aptica.tocca(.soft)
        if modoSocial && manualeStark { return }                      // per Social il REC resta tocco = parte, tocco = ferma
        if filmando { fermaAlRilascio = true; return }
        fermaAlRilascio = false
        caricaREC = 0
        withAnimation(.linear(duration: Occhi.sogliaREC)) { caricaREC = 1 }
        attesaREC?.cancel()
        attesaREC = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Occhi.sogliaREC))
            guard !Task.isCancelled, premutoREC else { return }
            attesaREC = nil
            filmaPerJarvis()
        }
    }

    /// Il dito si alza: tocco breve = il giro (o il REC di Social); dopo un video tenuto premuto, il video si ferma (col colpo
    /// nell'istante in cui si ferma).
    private func lasciaREC() {
        premutoREC = false
        withAnimation(.easeOut(duration: 0.12)) { caricaREC = 0 }
        if modoSocial && manualeStark { fermaAlRilascio = false; filma(); return }
        if fermaAlRilascio { fermaAlRilascio = false; fermaVideoDalDito(); return }
        if let a = attesaREC { a.cancel(); attesaREC = nil; Task { await giro() }; return }
        if filmando && perJarvis { fermaVideoDalDito() }
    }

    private func fermaVideoDalDito() {
        fermatoDalDito = true
        Aptica.tocca(.medium)
        Suoni.tocco()
        motore.fermaFilm()
    }

    /// iOS si è preso il dito (un altro gesto, una notifica) senza il rilascio: niente giro per sbaglio, il video si ferma, il tasto
    /// torna libero. Un attimo dopo, così il rilascio normale arriva prima.
    private func ditoPerso() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard premutoREC else { return }
            premutoREC = false
            withAnimation(.easeOut(duration: 0.12)) { caricaREC = 0 }
            attesaREC?.cancel()
            attesaREC = nil
            if modoSocial && manualeStark { return }
            if filmando && perJarvis { fermaAlRilascio = false; fermaVideoDalDito() }
        }
    }

    /// VoiceOver: il tocco di REC (giro, o ferma il video).
    private func lasciaRECAccessibile() {
        if modoSocial && manualeStark { filma() } else if filmando { motore.fermaFilm() } else { Task { await giro() } }
    }

    /// Registra un video con l'audio per JARVIS (al massimo 30 s), con la torcia se il FLASH è acceso. Finito, va a Jarvis (carta in
    /// FOTO, come le foto). 14.0 (18): `massimo` 10 per il video chiesto da JARVIS.
    private func filmaPerJarvis(massimo: Double = 30) {
        guard agganciato, !scattando, !registrando, !chiuso, !cambiando, !filmando else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("occhi-video-\(UUID().uuidString).mov")
        filmando = true
        perJarvis = true
        inizioFilm = Date()
        stato = flash ? "REGISTRO · TORCIA ACCESA" : "REGISTRO"
        fermatoDalDito = false
        motore.filma(url, massimo: massimo, torcia: flash, partito: { ok in
            Task { @MainActor in
                if ok {
                    // 5 dic: il colpo forte e il rosso pieno nell'istante in cui il video parte davvero
                    Aptica.tocca(.heavy)
                    inOnda = true
                    caricaREC = 0
                    return
                }
                filmando = false
                perJarvis = false
                Suoni.errore()
                OcchiAperti.parla?("Il video non parte, Sir: riprovi.")
            }
        }, finito: { u in
            Task { @MainActor in finitoVideoJarvis(u) }
        })
    }

    private func finitoVideoJarvis(_ u: URL?) {
        filmando = false
        perJarvis = false
        inOnda = false
        if !fermatoDalDito { Aptica.tocca(.medium) }   // fermato dai 30 secondi o a voce
        fermatoDalDito = false
        guard !chiuso else { if let u { try? FileManager.default.removeItem(at: u) }; return }
        // 14.0 (18): il video da 10 secondi chiesto da JARVIS va a lui (che lo guarda e risponde), e gli Occhi si chiudono
        if recSecondi != nil {
            if u == nil { Suoni.errore() } else { Suoni.tocco() }
            OcchiAperti.consegnaRec?(u)
            chiudi([])
            return
        }
        guard let u else { Suoni.errore(); OcchiAperti.parla?("Il video non è riuscito, Sir: riprovi."); return }
        Suoni.tocco()
        stato = "INQUADRI E SCATTI"
        OcchiAperti.consegnaVideo?(u)
    }

    /// Il FLASH: le foto col flash; il giro e i video con la torcia (anche accesa a metà registrazione).
    private func impostaFlash(_ acceso: Bool) {
        flash = acceso
        motore.impostaFlash(acceso)
        if filmando || registrando { motore.torcia(acceso) }
        avvisa(acceso ? "FLASH ACCESO" : "FLASH SPENTO")
    }

    /// 26 ott sera · il video per Social: REC parte, REC ferma (al massimo 60 s). Il video, ricompresso per Instagram, va a Social
    /// con la copertina e la didascalia scritta prima; lì si sceglie REEL o STORIA.
    private func filma() {
        guard agganciato, !scattando, !chiuso, !cambiando else { return }
        if filmando { Suoni.tocco(); motore.fermaFilm(); return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("occhi-social-\(UUID().uuidString).mov")
        filmando = true
        inizioFilm = Date()
        stato = "REGISTRO PER SOCIAL"
        Suoni.tocco()
        motore.filma(url, massimo: 60, partito: { ok in
            guard !ok else { return }
            Task { @MainActor in
                filmando = false
                Suoni.errore()
                OcchiAperti.parla?("Il video non parte, Sir: riprovi.")
            }
        }, finito: { u in
            Task { @MainActor in finitoFilm(u) }
        })
    }

    private func finitoFilm(_ u: URL?) {
        let secondi = max(1, Int(Date().timeIntervalSince(inizioFilm).rounded()))
        filmando = false
        guard !chiuso else { if let u { try? FileManager.default.removeItem(at: u) }; return }
        guard let u else { Suoni.errore(); OcchiAperti.parla?("Il video non è riuscito, Sir: riprovi."); return }
        guard secondi >= 3 else {
            try? FileManager.default.removeItem(at: u)
            OcchiAperti.parla?("Troppo corto, Sir: Instagram vuole almeno tre secondi.")
            return
        }
        scattando = true
        stato = "PREPARO IL VIDEO"
        Task {
            let pronto = try? await VideoSocial.comprimi(u)
            try? FileManager.default.removeItem(at: u)
            var copertina: UIImage?
            if let pronto { copertina = await VideoSocial.copertina(pronto) }
            scattando = false
            guard !chiuso, let pronto, let copertina else {
                if let pronto { try? FileManager.default.removeItem(at: pronto) }
                if !chiuso { Suoni.errore(); OcchiAperti.parla?("Il video non è riuscito, Sir: riprovi.") }
                return
            }
            modoSocial = false
            Suoni.riuscito()
            OcchiAperti.parla?("Video di \(secondi) secondi, Sir: lo porto a Social.")
            chiudi([])
            try? await Task.sleep(for: .milliseconds(650))          // il tempo che gli Occhi si chiudano
            PaginaMarkX.apri(AperturaPagina(sezione: "Social", foto: copertina, nomeFoto: "video", didascalia: didaSocial,
                                            video: pronto, secondiVideo: secondi))
        }
    }

    /// CERCA: il solo bersaglio (quello col mirino pieno o toccato) va al cervello, che lo cerca sul web e risponde nel foglio,
    /// con il riassunto e tre fonti. Le persone no (niente ricerca di volti).
    private func cerca() {
        guard let o = stark.obiettivo, stark.olo || stark.eti else {
            avvisa(stark.olo || stark.eti ? "TOCCHI UN OGGETTO DA CERCARE" : "ACCENDA ETICHETTE O OLOGRAMMA")
            return
        }
        if o.tipo == .persona {
            avvisa("LE PERSONE NON LE CERCO")
            OcchiAperti.parla?("Le persone non le cerco sul web, Sir.")
            return
        }
        stark.blocca()                                          // il mirino resta su quello cercato
        let titolo = stark.titolo(o) ?? ""
        let cosa = titolo.isEmpty ? o.nome : titolo
        let id = UUID()
        withAnimation(.easeOut(duration: 0.3)) { web = (id: id, nome: o.nome, cosa: cosa, esito: nil) }
        Suoni.schedaApre()
        let visore = stark.visore, box = o.box, nome = o.nome
        Task {
            let foto = await Task.detached(priority: .userInitiated) { visore.ritaglio(box, lato: 768) }.value
            let esito = await CervelloOcchi.cerca(nome: nome, cosa: cosa, immagine: foto)
            guard web?.id == id, !chiuso else { return }
            web?.esito = esito
            switch esito {
            case .trovato: Suoni.riuscito(); OcchiAperti.parla?("Ecco cosa ho trovato, Sir.")
            case .persona: OcchiAperti.parla?("Le persone non le cerco sul web, Sir.")
            case .errore: Suoni.errore()
            }
        }
    }

    // MARK: Lavoro

    private func prepara() async {
        let inizio = Date()
        if manualeStark {
            // 29 dic · CIELO: la voce e lo zoom sono quelli degli Occhi; le stelle si preparano qui dietro, così il tasto risponde subito
            stelle.via = false
            stelle.parla = { t, seguito in
                if seguito, let f = OcchiAperti.racconta { f(t) } else { OcchiAperti.parla?(t) }
            }
            stelle.zoom = { Double(zoom) }
            stelle.metteZoom = { imposta(CGFloat($0), animato: false) }
            Task {
                if cieloIniziale == nil { try? await Task.sleep(for: .milliseconds(1200)) }
                if !chiuso { stelle.prepara() }
            }
        }
        let soloCielo: Bool = manualeStark && cieloIniziale != nil
        let permesso = await AVCaptureDevice.requestAccess(for: .video)
        guard permesso || soloCielo else {
            stato = "ACCESSO NEGATO · IMPOSTAZIONI › JARVIS › FOTOCAMERA"
            Suoni.errore()
            try? await Task.sleep(for: .seconds(2.5))
            chiudi([])
            return
        }
        if manualeStark {
            // build 23: i fotogrammi piccoli (come l'anteprima) vanno al riconoscimento, sulla coda della fotocamera
            let visore = stark.visore
            motore.fotogramma = { px, frontale, fuoco in visore.analizza(px, frontale: frontale, fuoco: fuoco) }
        }
        // 15.0 (23) (issue 47): «guardami», «fai un selfie»: si parte dalla frontale, come dopo il tasto «Selfie» (senza zoom)
        if frontaleIniziale { davanti = true }
        let posizione: AVCaptureDevice.Position = frontaleIniziale ? .front : .back
        var pronto = false
        if permesso {
            pronto = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
                motore.avvia(posizione: posizione) { ok in c.resume(returning: ok) }
            }
        }
        senzaCamera = !pronto && soloCielo
        guard pronto || soloCielo else {
            stato = "FOTOCAMERA NON DISPONIBILE"
            Suoni.errore()
            try? await Task.sleep(for: .seconds(2))
            chiudi([])
            return
        }
        leggiZoom()
        if !davanti && abs(zoomIniziale - 1) > 0.05 { imposta(zoomIniziale, animato: true) }
        let resta = Apertura.caricamento - Date().timeIntervalSince(inizio)          // 26 ott notte: sotto c'è il caricamento delle schede (AperturaHUD)
        if resta > 0 { try? await Task.sleep(for: .seconds(resta)) }
        // 1 gen 2027: chiusi mentre la fotocamera partiva: niente suono e niente comandi a voce lasciati accesi da Occhi che non ci sono più
        guard !chiuso, !Task.isCancelled else { return }
        agganciato = true
        Suoni.aperturaCamera()
        if let s = recSecondi {
            // 14.0 (18): il video da 10 secondi chiesto da JARVIS: parte da solo, «stop» lo ferma prima, finito va a lui
            stato = "SISTEMI OTTICI ATTIVI"
            OcchiAperti.comando = { a in
                guard case .occhiStop = a, filmando else { return false }
                fermaVideoDalDito()
                return true
            }
            try? await Task.sleep(for: .milliseconds(700))     // il tempo di mettere a fuoco
            filmaPerJarvis(massimo: s)
        } else if video {
            stato = "SISTEMI OTTICI ATTIVI"
            try? await Task.sleep(for: .milliseconds(700))     // il tempo di mettere a fuoco
            await giro()
        } else if automatico {
            stato = zoom > 1.05 || zoom < 0.95 ? "ANALISI OTTICA · \(Occhi.etichetta(zoom))" : "ANALISI OTTICA"
            ultimoTocco = Date()
            // scatta da solo appena nessuno tocca lo zoom per un attimo (col teleobiettivo un po' di più: deve mettere a fuoco)
            while !chiuso && !scattando {
                try? await Task.sleep(for: .milliseconds(100))
                let attesa = zoom > 1.5 ? 1.8 : 1.3
                if Date().timeIntervalSince(ultimoTocco) >= attesa { break }
            }
            scatta()
        } else {
            stato = cucina ? "INQUADRI FRIGO, DISPENSA O PIATTO" : (davanti ? "SELFIE · LEI E CHI LE STA DIETRO" : "INQUADRI E SCATTI")
            OcchiAperti.scatta = {                     // a voce: «Jarvis, guarda là in fondo»
                guard agganciato, !scattando, !chiuso, !cambiando else { return false }
                if senzaCamera { conCamera {}; return false }
                conCamera { scatta() }                 // 15.0 (23): coi raggi X accesi prima li spegne, poi scatta
                return true
            }
            OcchiAperti.comando = { a in               // a voce: i tasti della fotocamera
                guard agganciato, !scattando, !registrando, !chiuso, !cambiando else { return false }
                if raggiX {
                    // 15.0 (23) · X-RAY: «girati» passa da SELFIE a CORPO e ritorno, «guardami» al SELFIE, «fotocamera dietro» al
                    // CORPO; il resto vuole la fotocamera degli Occhi
                    switch a {
                    case .occhiGira:
                        let verso = OcchiAperti.versoGiro
                        cambiaModoRaggiX(verso.map { $0 ? ModoRaggiX.selfie : ModoRaggiX.corpo } ?? (raggi.modo == .corpo ? .selfie : .corpo))
                        Suoni.tocco()
                        return true
                    case .occhiStop:
                        return false
                    default:
                        conCamera { _ = OcchiAperti.comando?(a) }
                        return true
                    }
                }
                if stelle.acceso {
                    // 29 dic · CIELO: lo zoom è anche il suo; girarsi, il video e il flash vogliono la fotocamera, e il cielo si chiude
                    switch a {
                    case .occhiZoomAvanti, .occhiZoomIndietro, .occhiZoomNormale: break
                    case .occhiStop: return false
                    default:
                        conCamera { _ = OcchiAperti.comando?(a) }
                        return true
                    }
                }
                switch a {
                case .occhiGira:
                    // 15.0 (23): «guardami», «fai un selfie» con la fotocamera già davanti la lasciano lì (prima la giravano dietro)
                    if let verso = OcchiAperti.versoGiro, verso == davanti { break }
                    Task { await giraFotocamera() }
                case .occhiZoomAvanti:
                    let dopo = preselezioni.first(where: { $0 > zoom + 0.05 }) ?? min(zoom * 2, zoomMassimo)
                    imposta(dopo, animato: true)
                case .occhiZoomIndietro:
                    let prima = preselezioni.last(where: { $0 < zoom - 0.05 }) ?? (preselezioni.first ?? 1)
                    imposta(prima, animato: true)
                case .occhiZoomNormale: imposta(1, animato: true)
                case .occhiVideo:                      // 4 dic · VIDEO: «registra un video», «stop», il flash
                    guard !filmando else { return false }
                    filmaPerJarvis()
                    return true
                case .occhiStop:
                    guard filmando else { return false }
                    motore.fermaFilm()
                case .occhiFlashSi: impostaFlash(true)
                case .occhiFlashNo: impostaFlash(false)
                case .occhiVideoFlash:                 // 5 dic: «registra col flash»
                    guard !filmando else { return false }
                    if !flash { impostaFlash(true) }
                    filmaPerJarvis()
                    return true
                default: return false
                }
                Suoni.tocco()
                return true
            }
            OcchiAperti.giro = {                       // a voce: «Jarvis, fai un giro»
                guard agganciato, !scattando, !registrando, !chiuso, !cambiando else { return false }
                conCamera { Task { await giro() } }
                return true
            }
            OcchiAperti.apriFoto = {                   // 4 dic: «fammi vedere le foto»
                guard !FotoOcchi.condivise.inAttesa.isEmpty, !chiuso else { return false }
                withAnimation(.easeOut(duration: 0.22)) { fotoAperte = true }
                return true
            }
            if OcchiAperti.flashSubito {               // 5 dic: «… col flash» dalla schermata principale
                OcchiAperti.flashSubito = false
                impostaFlash(true)
            }
            if OcchiAperti.videoSubito {               // 4 dic: «registra un video» dalla schermata principale
                OcchiAperti.videoSubito = false
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(700))     // il tempo di mettere a fuoco
                    filmaPerJarvis()
                }
            }
            if manualeStark {
                // deciso dal signore (24 ott): all'apertura niente acceso; aperti a voce, acceso solo quello che chiede
                stark.olo = oloIniziale
                stark.eti = etiIniziale
                stark.aggiorna()
                if OcchiAperti.studioAcceso {                // dallo Studio: STUDIO già acceso, basta lo scatto
                    OcchiAperti.studioAcceso = false
                    modoStudio = true
                    avvisa("SCATTI: LA FOTO VA ALLO STUDIO")
                } else if OcchiAperti.socialAcceso {         // da Social › OCCHI: lo scatto torna a Social
                    OcchiAperti.socialAcceso = false
                    modoSocial = true
                    didaSocial = OcchiAperti.socialDida
                    avvisa("SCATTI: LA FOTO VA A SOCIAL")
                }
                OcchiAperti.socialDida = nil
                OcchiAperti.stark = { c in                 // a voce: «mostra le etichette», «scansione olografica»…
                    guard agganciato, !chiuso else { return false }
                    if case .raggiX = c { return false }    // i raggi X hanno il loro (OcchiAperti.raggiX)
                    if case .cielo(let q, let f) = c { comandoCielo(q, f); return true }       // 29 dic · CIELO
                    if stelle.acceso || senzaCamera {       // gli altri comandi vogliono la ripresa: il cielo si chiude
                        conCamera { _ = OcchiAperti.stark?(c) }
                        return true
                    }
                    if raggiX {                             // 15.0 (23): prima si spengono i raggi X, poi il comando
                        conCamera { _ = OcchiAperti.stark?(c) }
                        return true
                    }
                    switch c {
                    case .etichette(let v): mettiEtichette(v)
                    case .ologramma(let v): mettiOlogramma(v); if v { stark.aggancia() }
                    case .aggancia: mettiOlogramma(true); stark.aggancia()
                    case .cerca: cerca()
                    case .studio: manda("studio")
                    case .social: manda("social")
                    case .aereo(let p, let f): comandoAereo(p, f)
                    case .raggiX, .cielo: break
                    }
                    return true
                }
                OcchiAperti.raggiX = { p in                // 15.0 (23) · X-RAY: «Jarvis, X-ray», «X-ray del corpo», «spegni i raggi X»
                    guard agganciato, !chiuso, raggiDisponibili, !senzaCamera else { return nil }
                    if p == "OFF" {
                        guard raggiX else { return "I raggi X sono già spenti, Sir." }     // come a Occhi chiusi (e il mockup)
                        Task { await spegniRaggiX() }
                        return "Raggi X spenti, Sir."
                    }
                    let m: ModoRaggiX = p == "SELFIE" ? .selfie : .corpo       // 15.0 (30): di base il CORPO
                    guard (m == .corpo ? SupportoRaggiX.corpo : SupportoRaggiX.selfie) else {
                        return m == .corpo ? "Su questo iPhone i raggi X del corpo non ci sono, Sir." : "Su questo iPhone il selfie ai raggi X non c'è, Sir."
                    }
                    if occupato || filmando { return "Prima finisco la ripresa, Sir." }
                    Task {                                  // un giro di fotocamera in corso: aspetta che finisca
                        while cambiando && !chiuso { try? await Task.sleep(for: .milliseconds(100)) }
                        if !chiuso { _ = accendiRaggiX(m) }
                    }
                    return m == .corpo ? "Raggi X, Sir." : "Raggi X sul selfie, Sir."
                }
                if let m = raggiXIniziale {                  // 15.0 (23) · X-RAY: come il mockup, mezzo secondo dopo l'apertura
                    try? await Task.sleep(for: .milliseconds(500))
                    if !chiuso { _ = accendiRaggiX(m) }
                }
                if let q = cieloIniziale {                   // 29 dic · CIELO: come il mockup, appena gli Occhi sono aperti
                    try? await Task.sleep(for: .milliseconds(300))
                    if !chiuso { comandoCielo(q.c, q.frase) }
                }
                if let a = aereoIniziale {                   // MARK X · AEREO: come il mockup, 0,7 s dopo l'apertura
                    try? await Task.sleep(for: .milliseconds(700))
                    if !chiuso { comandoAereo(a.p, a.frase) }
                }
                if agganciaIniziale {
                    try? await Task.sleep(for: .milliseconds(900))
                    if !chiuso { stark.aggancia() }
                }
                if let k = mandaIniziale {                   // come il mockup: aspetta che la fotocamera sia a fuoco, poi parte
                    try? await Task.sleep(for: .milliseconds(2700))
                    if !chiuso { manda(k) }
                }
            }
        }
    }

    /// Fotocamera davanti (selfie) o dietro.
    private func giraFotocamera(suono: Bool = true) async {
        guard !cambiando else { return }
        if suono { Suoni.tocco() }
        cambiando = true
        let nuova = !davanti
        let m = motore
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            m.avvia(posizione: nuova ? .front : .back) { ok in c.resume(returning: ok) }
        }
        if ok {
            davanti = nuova
            leggiZoom()
            stato = nuova ? "SELFIE · LEI E CHI LE STA DIETRO" : (cucina ? "INQUADRI FRIGO, DISPENSA O PIATTO" : "INQUADRI E SCATTI")
        }
        try? await Task.sleep(for: .milliseconds(250))
        cambiando = false
    }

    /// I tasti dello zoom, come nella Fotocamera: quello attivo è pieno e mostra lo zoom esatto mentre si pizzica.
    private var selettoreZoom: some View {
        HStack(spacing: 8) {
            ForEach(preselezioni, id: \.self) { p in
                let attivo = attivaPreselezione == p
                Button { Suoni.tocco(); Aptica.scelta(); imposta(p, animato: true) } label: {
                    Text(attivo ? Occhi.etichetta(zoom) : Occhi.etichetta(p, corta: true))
                        .font(.system(size: attivo ? 12 : 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(attivo ? Color.black : tinta)
                        .frame(width: attivo ? 44 : 36, height: attivo ? 44 : 36)
                        .background(attivo ? tinta : Color.black.opacity(0.5))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(tinta.opacity(0.6), lineWidth: 1))
                        .shadow(color: tinta.opacity(attivo ? 0.6 : 0), radius: 6)
                }
                .buttonStyle(StileStark())
                .animation(.spring(duration: 0.25), value: attivo)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color.black.opacity(0.35))
        .clipShape(Capsule())
    }

    /// La preselezione «di competenza» dello zoom attuale (2,4× accende il 2×).
    private var attivaPreselezione: CGFloat {
        preselezioni.last(where: { zoom >= $0 - 0.05 }) ?? preselezioni.first ?? 1
    }

    static func etichetta(_ z: CGFloat, corta: Bool = false) -> String {
        if z < 0.95 { return corta ? "0,5" : "0,5×" }
        let tondo = (z * 10).rounded() / 10
        let testo = tondo == tondo.rounded() ? String(Int(tondo)) : String(format: "%.1f", Double(tondo)).replacingOccurrences(of: ".", with: ",")
        return corta ? testo : "\(testo)×"
    }

    private func leggiZoom() {
        let info = motore.zoomDisponibile()
        preselezioni = info.preselezioni
        zoomMassimo = info.massimo
        zoom = 1
    }

    private func imposta(_ valore: CGFloat, animato: Bool) {
        let minimo = preselezioni.first ?? 1
        let v = min(max(valore, minimo), zoomMassimo)
        zoom = v
        ultimoTocco = Date()
        if automatico && !scattando { stato = "ANALISI OTTICA · \(Occhi.etichetta(v))" }
        if !zoomDelCielo { motore.zoom(v, animato: animato) }
    }

    private func scatta() {
        guard agganciato, !scattando, !chiuso, !cambiando else { return }
        if modoStudio && manualeStark { manda("studio"); return }   // STUDIO acceso: lo scatto va allo Studio
        if modoSocial && manualeStark { manda("social"); return }   // aperti da Social: lo scatto torna a Social
        scattando = true
        stato = "ACQUISIZIONE"
        Aptica.tocca(.rigid)
        Suoni.tocco()
        // 8 nov (controllo): acceso e spento nello stesso istante SwiftUI non disegnava il lampo: si spegne quando è acceso
        withAnimation(.easeOut(duration: 0.06)) { lampo = true } completion: {
            withAnimation(.easeIn(duration: 0.45)) { lampo = false }
        }
        motore.scatta(veloce: false) { dati in
            let jpeg = dati.flatMap { Occhi.riduci($0) }
            Task { @MainActor in
                // 13.9 (21–22) (il signore: «sia nell'apertura dall'icona che a voce»): negli Occhi manuali la foto va a JARVIS (e fra le
                // FOTO da scegliere) e la fotocamera resta aperta per lo scatto dopo; si chiudono con la X o con «chiudi»
                if manualeStark, let jpeg, let consegna = OcchiAperti.consegna {
                    consegna([jpeg])
                    scattando = false
                    stato = "INQUADRI E SCATTI"
                    // 14.0 (44): partiti dal tasto della tab alta (GUARDA, COSA CUCINO?): scattata la foto, tornano nella tab alta
                    let nome = cucina ? "Cucina" : "Occhi"
                    if MiniSezioni.condivise.dallaTabAlta.contains(Regia.chiave(nome)) {
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(900))
                            MiniSezioni.tornaNellaTab(nome)
                        }
                    }
                    return
                }
                chiudi(jpeg.map { [$0] } ?? [])
            }
        }
    }

    /// Il giro: 5 secondi, 4 fotogrammi distribuiti nel tempo (circa uno ogni secondo e un quarto), poi si chiude da solo.
    private func giro() async {
        guard agganciato, !scattando, !registrando, !chiuso else { return }
        registrando = true
        stato = "ACQUISIZIONE IN MOVIMENTO"
        if flash { motore.torcia(true) }                         // 4 dic: col FLASH acceso il giro ha la torcia
        Aptica.tocca(.rigid)
        let inizio = Date()
        let passo = Occhi.durataGiro / Double(Occhi.fotogrammiGiro)
        var fotogrammi: [Data] = []
        let conto = Task { @MainActor in                       // il conto alla rovescia sullo schermo
            for s in stride(from: Int(Occhi.durataGiro), through: 1, by: -1) {
                withAnimation { mancano = s }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        for k in 0..<Occhi.fotogrammiGiro {
            let quando = passo * (Double(k) + 0.4)               // 0,5 · 1,75 · 3 · 4,25 secondi
            let attesa = quando - Date().timeIntervalSince(inizio)
            if attesa > 0 { try? await Task.sleep(for: .seconds(attesa)) }
            guard !chiuso else { conto.cancel(); return }
            let dati = await withCheckedContinuation { (c: CheckedContinuation<Data?, Never>) in
                motore.scatta(veloce: true) { d in c.resume(returning: d) }
            }
            if let dati, let jpeg = Occhi.riduci(dati, lato: 1024) { fotogrammi.append(jpeg) }
            Aptica.tocca(.light)
        }
        let resto = Occhi.durataGiro - Date().timeIntervalSince(inizio)
        if resto > 0 { try? await Task.sleep(for: .seconds(resto)) }
        conto.cancel()
        Aptica.tocca(.medium)    // 5 dic: il giro finisce (il tasto torna vuoto) nello stesso istante
        if flash { motore.torcia(false) }
        guard !chiuso else { return }
        registrando = false
        Suoni.tocco()
        // 13.9 (22): il giro dal tasto REC degli Occhi manuali: i fotogrammi vanno a JARVIS e la fotocamera resta aperta, come lo scatto
        if manualeStark, !fotogrammi.isEmpty, let consegna = OcchiAperti.consegna {
            consegna(fotogrammi)
            stato = "INQUADRI E SCATTI"
            return
        }
        stato = "ANALISI"
        chiudi(fotogrammi)
    }

    private func chiudi(_ dati: [Data]) {
        guard !chiuso else { return }
        chiuso = true
        OcchiAperti.scatta = nil
        OcchiAperti.giro = nil
        OcchiAperti.comando = nil
        OcchiAperti.stark = nil
        OcchiAperti.raggiX = nil
        stelle.spegni()
        stark.visore.imposta(attivo: false, olo: false, bersaglio: nil)
        motore.ferma()
        fine(dati)
    }

    /// Lato massimo 1280 px (1024 nel giro) e JPEG al 70%: la foto resta leggera per il cervello, ma la copertina si legge bene.
    /// Fatto con ImageIO: gira fuori dal thread principale e raddrizza la foto secondo l'orientamento del telefono.
    nonisolated static func riduci(_ dati: Data, lato: Int = 1280) -> Data? {
        guard let sorgente = CGImageSourceCreateWithData(dati as CFData, nil) else { return nil }
        let opzioni: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: lato,
        ]
        guard let piccola = CGImageSourceCreateThumbnailAtIndex(sorgente, 0, opzioni as CFDictionary) else { return nil }
        let uscita = NSMutableData()
        guard let destinazione = CGImageDestinationCreateWithData(uscita as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destinazione, piccola, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(destinazione) else { return nil }
        return uscita as Data
    }
}

// MARK: - Mirino da HUD: angoli, reticolo che gira, riga di scansione

struct MirinoHUD: View {
    let agganciato: Bool
    let scattando: Bool
    var tinta: Color = .ciano
    @Environment(\.sezioneDietro) private var dietro          // 4 nov: dietro (MARK XI) il mirino si ferma

    var body: some View { let _ = RegistaTocco.conta("MirinoHUD");
        TimelineView(.animation(minimumInterval: nil, paused: dietro)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in
                let w = Double(size.width), h = Double(size.height)
                let c = CGPoint(x: w / 2, y: h / 2)
                let lato = min(w, h) * 0.72
                let colore = scattando ? Color.orange : tinta
                let x0 = (w - lato) / 2, y0 = (h - lato) / 2
                let braccio = lato * 0.12

                // angoli del riquadro
                var angoli = Path()
                for (ax, ay, dx, dy) in [(x0, y0, 1.0, 1.0), (x0 + lato, y0, -1.0, 1.0), (x0, y0 + lato, 1.0, -1.0), (x0 + lato, y0 + lato, -1.0, -1.0)] {
                    angoli.move(to: CGPoint(x: ax, y: ay + dy * braccio))
                    angoli.addLine(to: CGPoint(x: ax, y: ay))
                    angoli.addLine(to: CGPoint(x: ax + dx * braccio, y: ay))
                }
                gc.stroke(angoli, with: .color(colore.opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                // reticolo al centro: due archi che girano in senso opposto
                let giro = t * (agganciato ? 0.8 : 2.4)
                for (r, verso, lung) in [(lato * 0.16, 1.0, 0.6), (lato * 0.21, -1.0, 0.35)] {
                    var arco = Path()
                    let inizio = Angle(radians: giro * verso)
                    arco.addArc(center: c, radius: r, startAngle: inizio, endAngle: inizio + .radians(2 * .pi * lung), clockwise: false)
                    gc.stroke(arco, with: .color(colore.opacity(0.7)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                }
                var croce = Path()
                croce.move(to: CGPoint(x: c.x - 8, y: c.y)); croce.addLine(to: CGPoint(x: c.x + 8, y: c.y))
                croce.move(to: CGPoint(x: c.x, y: c.y - 8)); croce.addLine(to: CGPoint(x: c.x, y: c.y + 8))
                gc.stroke(croce, with: .color(colore.opacity(0.8)), lineWidth: 1)

                // riga di scansione che scende nel riquadro
                let p = (t * 0.55).truncatingRemainder(dividingBy: 1)
                let y = y0 + lato * p
                let riga = Path(CGRect(x: x0, y: y - 1, width: lato, height: 2))
                gc.fill(riga, with: .color(colore.opacity(0.55)))
                let scia = Path(CGRect(x: x0, y: max(y0, y - 40), width: lato, height: min(40, y - y0)))
                gc.fill(scia, with: .linearGradient(Gradient(colors: [colore.opacity(0), colore.opacity(0.14)]),
                                                    startPoint: CGPoint(x: 0, y: y - 40), endPoint: CGPoint(x: 0, y: y)))

                // tacche laterali con lettura «telemetrica»
                for k in 0..<12 {
                    let ty = y0 + lato * Double(k) / 11
                    var tacca = Path()
                    tacca.move(to: CGPoint(x: x0 - 14, y: ty)); tacca.addLine(to: CGPoint(x: x0 - (k % 3 == 0 ? 4 : 8), y: ty))
                    tacca.move(to: CGPoint(x: x0 + lato + 14, y: ty)); tacca.addLine(to: CGPoint(x: x0 + lato + (k % 3 == 0 ? 4 : 8), y: ty))
                    gc.stroke(tacca, with: .color(colore.opacity(0.45)), lineWidth: 1)
                }
            }
        }
    }
}

// MARK: - Anteprima della fotocamera

struct AnteprimaOcchi: UIViewRepresentable {
    let sessione: AVCaptureSession

    final class Vista: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var anteprima: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> Vista {
        let v = Vista()
        v.backgroundColor = .black
        v.anteprima.session = sessione
        v.anteprima.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ v: Vista, context: Context) {}
}

// MARK: - Motore della fotocamera (lavora su una coda sua, fuori dal thread principale)

nonisolated final class MotoreOcchi: NSObject, AVCapturePhotoCaptureDelegate, AVCaptureVideoDataOutputSampleBufferDelegate,
                                     AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    let sessione = AVCaptureSession()
    private let uscita = AVCapturePhotoOutput()
    private let coda = DispatchQueue(label: "it.discosizer.jarvis.occhi")
    /// Build 23: i fotogrammi per il riconoscimento degli Occhi manuali (piccoli come l'anteprima, BGRA, verticali, non specchiati),
    /// su una coda loro. Nil (Profiler, Traccia): niente uscita video, la fotocamera è quella di sempre. Va impostato prima di `avvia`.
    var fotogramma: (@Sendable (CVPixelBuffer, _ frontale: Bool, _ fuoco: Double) -> Void)?
    private let video = AVCaptureVideoDataOutput()
    private let codaVideo = DispatchQueue(label: "it.discosizer.jarvis.occhi.video")
    private var configurata = false
    private var consegna: (@Sendable (Data?) -> Void)?
    /// 25 dic: di quale scatto è `consegna` (la fine di uno scatto vecchio non tocca quello nuovo).
    private var idScatto: Int64 = 0
    /// Quale fotocamera è montata: quella dietro (di solito) o quella davanti (selfie nel Profiler).
    private var montata: AVCaptureDevice.Position = .back
    private var camera: AVCaptureDevice?
    /// Fattore del dispositivo che corrisponde a «1×» (con il grandangolo è 2: lo 0,5× è il fattore 1).
    private var base: CGFloat = 1
    private var passaggi: [CGFloat] = []

    /// Le preselezioni da mostrare (0,5× se c'è il grandangolo, 1×, 2×, e il teleobiettivo vero) e lo zoom massimo sensato.
    func zoomDisponibile() -> (preselezioni: [CGFloat], massimo: CGFloat) {
        coda.sync {
            guard let cam = camera, montata == .back else { return ([1], 1) }
            var p: [CGFloat] = []
            if base > 1 { p.append(0.5) }
            p.append(1)
            p.append(2)
            for x in passaggi.dropFirst(base > 1 ? 1 : 0) {
                let m = (x / base * 10).rounded() / 10
                if m > 1.05 && !p.contains(m) { p.append(m) }
            }
            let massimo = min(cam.maxAvailableVideoZoomFactor / base, 15)
            p = p.filter { $0 <= massimo + 0.01 }.sorted()
            return (p, max(massimo, 1))
        }
    }

    /// MARK X · AEREO: il campo visivo vero dell'inquadratura (gradi sul lato lungo, già con lo zoom), per mettere gli aerei
    /// sullo schermo dove sono davvero. Nil se la fotocamera non c'è o è quella davanti.
    func campoVisivo() -> Double? {
        coda.sync {
            guard let cam = camera, montata == .back else { return nil }
            let g = Double(Ottica.campo(cam))
            let campo = g > 1 ? g : 70
            let z = Double(max(cam.videoZoomFactor, 0.1))
            return 2 * atan(tan(campo / 2 * .pi / 180) / z) * 180 / .pi
        }
    }

    /// Zoom «mostrato» (0,5×, 1×, 3×…): lo traduce nel fattore del dispositivo. animato = scivola come nella Fotocamera.
    func zoom(_ mostrato: CGFloat, animato: Bool) {
        coda.async {
            guard let cam = self.camera, (try? cam.lockForConfiguration()) != nil else { return }
            let f = min(max(mostrato * self.base, cam.minAvailableVideoZoomFactor), cam.maxAvailableVideoZoomFactor)
            if animato { cam.ramp(toVideoZoomFactor: f, withRate: 12) } else { cam.cancelVideoZoomRamp(); cam.videoZoomFactor = f }
            cam.unlockForConfiguration()
        }
    }

    func avvia(posizione: AVCaptureDevice.Position = .back, pronto: @escaping @Sendable (Bool) -> Void) {
        coda.async {
            if !self.configurata || posizione != self.montata {
                self.sessione.beginConfiguration()
                self.sessione.sessionPreset = .photo
                for vecchio in self.sessione.inputs { self.sessione.removeInput(vecchio) }
                // dietro: la fotocamera «virtuale» che unisce grandangolo, principale e teleobiettivo (passa da sola tra le lenti)
                let virtuale = posizione == .back
                    ? (AVCaptureDevice.default(.builtInTripleCamera, for: .video, position: .back)
                       ?? AVCaptureDevice.default(.builtInDualWideCamera, for: .video, position: .back)
                       ?? AVCaptureDevice.default(.builtInDualCamera, for: .video, position: .back))
                    : nil
                guard let cam = virtuale ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: posizione)
                        ?? AVCaptureDevice.default(for: .video),          // sul Mac: la webcam, qualunque sia
                      let ingresso = try? AVCaptureDeviceInput(device: cam),
                      self.sessione.canAddInput(ingresso) else {
                    self.sessione.commitConfiguration()
                    pronto(false)
                    return
                }
                self.sessione.addInput(ingresso)
                if !self.sessione.outputs.contains(self.uscita) {
                    guard self.sessione.canAddOutput(self.uscita) else { self.sessione.commitConfiguration(); pronto(false); return }
                    self.sessione.addOutput(self.uscita)
                }
                if self.fotogramma != nil {
                    // build 23: l'uscita video per il riconoscimento (se non si può aggiungere, gli Occhi restano quelli di sempre)
                    if !self.sessione.outputs.contains(self.video), self.sessione.canAddOutput(self.video) {
                        self.video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                        self.video.alwaysDiscardsLateVideoFrames = true
                        self.video.automaticallyConfiguresOutputBufferDimensions = false
                        self.video.deliversPreviewSizedOutputBuffers = true      // piccoli come l'anteprima: veloci per Vision
                        self.video.setSampleBufferDelegate(self, queue: self.codaVideo)
                        self.sessione.addOutput(self.video)
                    }
                    if let c = self.video.connection(with: .video) {
                        if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }          // verticale, come lo schermo
                        if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = false }
                    }
                }
                self.sessione.commitConfiguration()
                self.montata = posizione
                self.camera = cam
                // con la fotocamera virtuale lo zoom 1.0 è il grandangolo: la base «1×» è il primo punto di passaggio
                let passaggi = cam.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
                self.base = (cam.deviceType == .builtInTripleCamera || cam.deviceType == .builtInDualWideCamera) ? (passaggi.first ?? 1) : 1
                self.passaggi = passaggi
                if (try? cam.lockForConfiguration()) != nil {
                    if cam.isFocusModeSupported(.continuousAutoFocus) { cam.focusMode = .continuousAutoFocus }
                    cam.videoZoomFactor = min(max(self.base, cam.minAvailableVideoZoomFactor), cam.maxAvailableVideoZoomFactor)
                    cam.unlockForConfiguration()
                }
                self.configurata = true
            }
            if !self.sessione.isRunning { self.sessione.startRunning() }
            pronto(self.sessione.isRunning)
        }
    }

    func ferma() {
        coda.async { if self.sessione.isRunning { self.sessione.stopRunning() } }
    }

    /// 15.0 (23) · X-RAY: ferma la sessione e poi avvisa (la fotocamera passa ad ARKit solo quando è libera).
    func fermaPoi(_ fatto: @escaping @Sendable () -> Void) {
        coda.async {
            if self.sessione.isRunning { self.sessione.stopRunning() }
            fatto()
        }
    }

    // MARK: 26 ott sera · il video per Social (Occhi aperti da Social, tasto REC)
    // Durante la registrazione la sessione passa a 1080p (il formato foto non è fatto per i video) con il microfono dell'iPhone,
    // dentro la sessione audio di JARVIS (non ne crea una sua); finita, torna com'era. Il riconoscimento intanto continua (iOS 16+).
    private let film = AVCaptureMovieFileOutput()
    private var microfono: AVCaptureDeviceInput?
    private var finitoFilm: (@Sendable (URL?) -> Void)?

    /// Parte a registrare in `url` (al massimo `massimo` secondi). `partito(false)` se non si può; `finito` con il file (o nil) alla fine.
    /// 4 dic · VIDEO: il FLASH degli Occhi: le foto (non i fotogrammi veloci del giro) col flash; giro e video con la torcia.
    private var flash = false
    func impostaFlash(_ acceso: Bool) { coda.async { self.flash = acceso } }
    func torcia(_ accesa: Bool) { coda.async { self.metteTorcia(accesa) } }
    private func metteTorcia(_ accesa: Bool) {             // sulla coda
        guard let cam = camera, cam.hasTorch, (try? cam.lockForConfiguration()) != nil else { return }
        if accesa, cam.isTorchModeSupported(.on) { try? cam.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel) }
        else if cam.isTorchModeSupported(.off) { cam.torchMode = .off }
        cam.unlockForConfiguration()
    }

    func filma(_ url: URL, massimo: Double, torcia: Bool = false, partito: @escaping @Sendable (Bool) -> Void, finito: @escaping @Sendable (URL?) -> Void) {
        coda.async {
            guard self.sessione.isRunning, !self.film.isRecording, let cam = self.camera else { partito(false); return }
            let zoom = cam.videoZoomFactor
            self.sessione.beginConfiguration()
            if self.sessione.canSetSessionPreset(.hd1920x1080) { self.sessione.sessionPreset = .hd1920x1080 }
            if !self.sessione.outputs.contains(self.film) {
                guard self.sessione.canAddOutput(self.film) else { self.sessione.sessionPreset = .photo; self.sessione.commitConfiguration(); partito(false); return }
                self.sessione.addOutput(self.film)
            }
            self.sessione.automaticallyConfiguresApplicationAudioSession = false
            if self.microfono == nil, let m = AVCaptureDevice.default(for: .audio), let i = try? AVCaptureDeviceInput(device: m), self.sessione.canAddInput(i) {
                self.sessione.addInput(i)
                self.microfono = i
            }
            if let c = self.film.connection(with: .video) {
                if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }               // verticale, come lo schermo
                if c.isVideoStabilizationSupported { c.preferredVideoStabilizationMode = .auto }
            }
            self.sessione.commitConfiguration()
            if (try? cam.lockForConfiguration()) != nil {                                       // lo zoom scelto resta
                cam.videoZoomFactor = min(max(zoom, cam.minAvailableVideoZoomFactor), cam.maxAvailableVideoZoomFactor)
                cam.unlockForConfiguration()
            }
            self.film.maxRecordedDuration = CMTime(seconds: massimo, preferredTimescale: 600)
            self.finitoFilm = finito
            self.film.startRecording(to: url, recordingDelegate: self)
            if torcia { self.metteTorcia(true) }
            partito(true)
        }
    }

    func fermaFilm() {
        coda.async { if self.film.isRecording { self.film.stopRecording() } }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: (any Error)?) {
        coda.async {
            let finito = self.finitoFilm
            self.finitoFilm = nil
            self.metteTorcia(false)                                         // 4 dic: la torcia si spegne con la registrazione
            let zoom = self.camera?.videoZoomFactor
            self.sessione.beginConfiguration()
            self.sessione.removeOutput(self.film)
            if let m = self.microfono { self.sessione.removeInput(m); self.microfono = nil }
            if self.sessione.canSetSessionPreset(.photo) { self.sessione.sessionPreset = .photo }
            self.sessione.commitConfiguration()
            if let cam = self.camera, let zoom, (try? cam.lockForConfiguration()) != nil {
                cam.videoZoomFactor = min(max(zoom, cam.minAvailableVideoZoomFactor), cam.maxAvailableVideoZoomFactor)
                cam.unlockForConfiguration()
            }
            // fermato da lui o arrivato al massimo: il file è buono anche con l'«errore» di fine corsa
            let buono = error == nil || ((error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false)
            if !buono { try? FileManager.default.removeItem(at: url) }
            finito?(buono ? url : nil)
        }
    }

    /// veloce: per i fotogrammi del giro, scatto immediato senza elaborazioni pesanti.
    func scatta(veloce: Bool, _ fine: @escaping @Sendable (Data?) -> Void) {
        coda.async {
            guard self.sessione.isRunning, self.consegna == nil else { fine(nil); return }
            self.consegna = fine
            let impostazioni = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            if veloce { impostazioni.photoQualityPrioritization = .speed }
            if !veloce, self.flash, self.uscita.supportedFlashModes.contains(.on) { impostazioni.flashMode = .on }   // 4 dic: FLASH
            self.idScatto = impostazioni.uniqueID
            self.uscita.capturePhoto(with: impostazioni, delegate: self)
        }
    }

    /// Build 23: un fotogramma per il riconoscimento, con la sua focale in pixel (campo visivo e zoom di adesso).
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let f = fotogramma, let px = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let porta = connection.inputPorts.first
        let frontale = porta?.sourceDevicePosition == .front
        let lato = max(CVPixelBufferGetWidth(px), CVPixelBufferGetHeight(px))
        var fuoco = Ottica.fuoco(campo: 70, latoLungo: lato)
        if let cam = (porta?.input as? AVCaptureDeviceInput)?.device {
            fuoco = Ottica.fuoco(campo: Ottica.campo(cam), latoLungo: lato, zoom: cam.videoZoomFactor)
        }
        f(px, frontale, fuoco)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let dati = error == nil ? photo.fileDataRepresentation() : nil
        coda.async {
            let f = self.consegna
            self.consegna = nil
            f?(dati)
        }
    }

    /// 25 dic (controllo): Apple chiama questa sempre, una volta per scatto e per ultima; quella con la foto può non arrivare (uno
    /// scatto interrotto a metà da una telefonata). Senza questa la consegna restava occupata: chi aspettava la foto aspettava per
    /// sempre e gli scatti dopo tornavano vuoti.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: (any Error)?) {
        let id = resolvedSettings.uniqueID
        coda.async {
            guard id == self.idScatto, let f = self.consegna else { return }     // la foto è già arrivata, o è uno scatto più nuovo
            self.consegna = nil
            f(nil)
        }
    }
}
/// L'icona della sezione dentro l'anello che gira (come TestataScheda), per gli Occhi e la Cucina.
struct AnelloOcchi: View {
    let icona: String
    let tinta: Color
    @Environment(\.sezioneDietro) private var dietro          // 4 nov: dietro (MARK XI) l'arco si ferma
    var body: some View { let _ = RegistaTocco.conta("AnelloOcchi");
        ZStack {
            Circle().stroke(tinta.opacity(0.25), lineWidth: 1)
            TimelineView(.animation(minimumInterval: nil, paused: dietro)) { t in
                Circle().trim(from: 0, to: 0.3).stroke(tinta, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3 * 360))
            }
            Image(systemName: icona).font(.system(size: 16, weight: .medium)).foregroundStyle(tinta)
        }
        .frame(width: 40, height: 40)
        .shadow(color: tinta.opacity(0.5), radius: 10)
        .padding(.trailing, 6)
    }
}
#endif
