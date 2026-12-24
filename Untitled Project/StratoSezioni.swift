import Foundation
import SwiftUI
import Combine

// MARK: - MARK XI · le sezioni restano aperte (mockup approvato dal signore il 3 nov)
// Prima ogni sezione era una schermata di iOS (fullScreenCover): chiusa, spariva del tutto. Ora stanno tutte in un contenitore
// sopra JARVIS (`StratoSezioni` in ContentView): fino a 10 vive, in ordine d'apertura; all'undicesima si chiude la più vecchia.
// Una sola è davanti; le altre restano dietro, vive (con i loro dati, dove le aveva lasciate), come nel mockup. Le sezioni con
// la fotocamera (o col microfono) dietro vanno in PAUSA (l'ultima immagine resta ferma) e davanti riprendono da dove erano, la
// fotocamera col suo suono (scelta B del signore, 3 nov; «deve funzionare tutto come il mockup»). Il Wiretap dietro continua a
// registrare (e intanto JARVIS non ascolta); l'Interprete dietro si ferma e davanti riprende. Studio e Social sono sezioni come le
// altre (la pagina web resta viva dietro).
//
// La regola che tiene tutto in ordine: lo «stato» di sempre di ogni sezione (mostraVitals, scheda, jarvis.occhi…) acceso vuol
// dire «davanti». Mandata dietro, il suo stato si spegne ma la sezione resta nell'elenco (`dietro`); chiusa davvero, esce.

extension Notification.Name {
    /// MARK XI: un comando a voce delle sezioni aperte («sezioni aperte», «quella di prima», «chiudi il meteo»…).
    static let jarvisComandoSezioni = Notification.Name("jarvisComandoSezioni")
    /// 4 nov (il signore, strada B): una richiesta nuova a voce per una sezione già aperta, davanti o dietro («portami al luogo»,
    /// «come arrivo da Bea?», «metro laser», «video di…»): la sezione torna davanti e la fa sul posto, senza riaprirsi.
    /// userInfo: "reparto" (il `rawValue` del Reparto) e, per Ricordi, "guida" e "salva".
    static let jarvisRichiestaSezione = Notification.Name("jarvisRichiestaSezione")
}

/// MARK XI (4 nov, approvati dal signore): i comandi a voce delle sezioni aperte arrivano da JARVIS o dal microfono di una
/// sezione (Wiretap, Sentinella, Interprete, Trainer, Profiler, Scanner); li esegue la schermata principale, che ha l'elenco.
enum ComandiSezioni {
    static func invia(_ c: ComandoVocale) {
        NotificationCenter.default.post(name: .jarvisComandoSezioni, object: nil, userInfo: ["comando": c])
    }
}

/// MARK XI (4 nov): il Wiretap aperto, per chiuderlo da fuori come il suo «Chiudi» (pagine olografiche, «chiudi tutto», «chiudi
/// il Wiretap»): con del testo parte il verbale, niente si perde. Il padrone è il registratore della vista, così una vista
/// vecchia che se ne va non cancella quella nuova.
enum WiretapAperto {
    private(set) static var chiudi: (() -> Void)?
    private static var padrone: ObjectIdentifier?
    static func registra(_ id: ObjectIdentifier, chiudi c: @escaping () -> Void) { padrone = id; chiudi = c }
    static func lascia(_ id: ObjectIdentifier) {
        guard padrone == id else { return }
        padrone = nil
        chiudi = nil
        microfono(false)
    }
    /// 13.9 (3): JARVIS lascia il microfono al Wiretap, e lo riprende quando il Wiretap lo lascia (li mette Jarvis).
    /// 14.0 (31) (il signore, 9 dic 04:20: «Jarvis deve essere sempre avanti a tutti»): non più appena il Wiretap si apre, ma solo
    /// quando registra (REC, anche in pausa: il suo audio resta acceso). Aperto e fermo, il microfono è di JARVIS.
    static var quandoSiApre: (() -> Void)?
    static var quandoSiChiude: (() -> Void)?
    /// Il Wiretap sta registrando: il microfono è suo.
    private(set) static var inRegistrazione = false
    /// Il Wiretap prende (`si`) o lascia il microfono: lo dice a JARVIS.
    static func microfono(_ si: Bool) {
        guard si != inRegistrazione else { return }
        inRegistrazione = si
        if si { quandoSiApre?() } else { quandoSiChiude?() }
    }
    /// 13.9 (3) (il signore, 24 nov: «Wiretap funziona malissimo: registra alcune parole, dopo una pausa perde il resto, il verbale
    /// risulta vuoto»): il Wiretap è aperto (davanti o dietro) e il microfono è suo. Finché è vero JARVIS non ascolta (né il «Jarvis»
    /// in attesa, né l'ascolto dopo una risposta, né l'orecchio mentre parla) e non cambia né spegne l'audio dell'iPhone: prima lo
    /// faceva e il microfono del Wiretap si fermava dopo poche parole.
    static var aperto: Bool { chiudi != nil }
}

/// 13.9 (4) (debug del 24 nov, punto 2): il microfono è di una sezione: il Wiretap aperto o l'orecchio dei comandi acceso di
/// Sentinella, Allenatore, Profiler, Scanner, Interprete. Finché è vero JARVIS non cambia né spegne l'audio dell'iPhone (lo faceva
/// a fine risposta, e l'orecchio della sezione restava sordo). Gli orecchi sono tenuti deboli: una sezione chiusa senza fermarlo
/// non lascia il microfono «occupato» per sempre.
@MainActor
enum MicrofonoSezioni {
    private final class Debole {
        weak var oggetto: AnyObject?
        init(_ o: AnyObject) { oggetto = o }
    }
    private static var orecchi: [ObjectIdentifier: Debole] = [:]
    static func entra(_ o: AnyObject) { orecchi[ObjectIdentifier(o)] = Debole(o) }
    static func esce(_ o: AnyObject) { orecchi[ObjectIdentifier(o)] = nil }
    static var occupato: Bool {
        if WiretapAperto.inRegistrazione { return true }                        // 14.0 (31): solo mentre registra
        orecchi = orecchi.filter { $0.value.oggetto != nil }
        return !orecchi.isEmpty
    }
}

/// Una sezione del contenitore.
enum Sezione: Hashable {
    // 9 nov notte (il signore: «si apre due volte ed è orribile così»): niente più la sezione a parte per scegliere la lingua
    // dell'Interprete: la lingua si sceglie dentro l'Interprete, come nel mockup
    case impostazioni, browser, occhi, interprete, sentinella, wiretap, profiler, allenatore, lidar, vitals, ricordi, confidente
    case scheda(SchedaApp)
    case pagina(String)                 // MARK X: Studio e Social

    /// Il nome, come sulla corona (le pagine olografiche, la scritta APERTA dell'ologramma).
    var nome: String {
        switch self {
        case .impostazioni: return "Impostazioni"
        case .browser: return "Browser"
        case .occhi: return "Occhi"
        case .interprete: return "Interprete"
        case .sentinella: return "Sentinella"
        case .wiretap: return "Wiretap"
        case .profiler: return "Profiler"
        case .allenatore: return "Trainer"
        case .lidar: return "LiDAR"
        case .vitals: return "Vitals"
        case .ricordi: return "Ricordi"
        case .confidente: return "Confidente"
        case .pagina(let n): return n
        case .scheda(let s):
            switch s {
            case .github: return "GitHub"
            case .edith: return "EDITH"
            case .email: return "Email"
            case .app: return "Workshop"            // 24 dic: qui era rimasto «App» (il nome è cambiato il 13 dic): a voce «chiudi il Workshop» e
                                                    // i comandi dentro non lo trovavano, e la sua carta restava senza miniatura
            default: return s.rawValue.prefix(1).uppercased() + s.rawValue.dropFirst()
            }
        }
    }

    /// Fotocamera o microfono: dietro va in pausa (e riprende quando torna davanti).
    var inPausaDietro: Bool {
        switch self {
        case .occhi, .sentinella, .profiler, .allenatore, .lidar, .interprete: return true
        case .scheda(let s): return s == .scanner || s == .shazam
        default: return false
        }
    }

    /// Studio, Social e Browser: pagine web (WKWebView). Nelle pagine olografiche il ciano se lo mettono dentro (OloWeb).
    var paginaWeb: Bool {
        switch self {
        case .pagina, .browser: return true
        default: return false
        }
    }

    /// Le sezioni con la fotocamera: scelte dalle pagine olografiche hanno già il loro suono d'apertura (niente «scelta»).
    var conFotocamera: Bool {
        switch self {
        case .occhi, .sentinella, .profiler, .allenatore, .lidar: return true
        case .scheda(let s): return s == .scanner
        default: return false
        }
    }
}

/// L'elenco delle sezioni aperte.
final class PilaSezioni: ObservableObject {
    struct Voce: Identifiable, Equatable {
        let id = UUID()
        let sezione: Sezione
        /// Ricordi: la scheda con cui si erano aperti.
        var ricordi: VistaRicordi.Scheda?
        /// Occhi, Interprete, Studio e Social: con cosa si erano aperti (servono per disegnarli anche dietro, a stato spento).
        var occhiata: Occhiata?
        var lingua: Lingua?
        var pagina: AperturaPagina?
        static func == (a: Voce, b: Voce) -> Bool { a.id == b.id && a.ricordi == b.ricordi && a.pagina?.id == b.pagina?.id }
    }

    @Published private(set) var voci: [Voce] = []
    /// La sezione davanti (nil: JARVIS).
    @Published private(set) var davanti: UUID?
    /// Le sezioni che stanno andando dietro: il loro stato si spegne, ma non sono chiuse.
    private(set) var vannoDietro: Set<Sezione> = []

    /// 14.0 (36) (il signore, 10 dic 05:15: «la tab alta deve gestire tutte le sezioni aperte, se c'è un limite togliamolo»): tutte
    /// le sezioni restano vive (prima 10: all'undicesima si chiudeva la più vecchia mentre l'altra si apriva, ed era il blocco di mezzo
    /// secondo all'apertura del Diario nel video delle 05:09). Se iOS chiede memoria si chiudono le più vecchie dietro (ContentView).
    static let massimo = 64

    var voceDavanti: Voce? { voci.first { $0.id == davanti } }
    func voce(_ s: Sezione) -> Voce? { voci.first { $0.sezione == s } }
    var nomiAperti: Set<String> { Set(voci.map(\.sezione.nome)) }

    /// La sezione si accende (davanti): nuova in fondo all'elenco, o una che c'era già (torna davanti, sveglia se era spenta).
    /// Restituisce la sezione da chiudere perché sono più di 10 (la più vecchia, mai quella davanti).
    @discardableResult func accesa(_ s: Sezione, ricordi: VistaRicordi.Scheda? = nil, occhiata: Occhiata? = nil,
                                   lingua: Lingua? = nil, pagina: AperturaPagina? = nil) -> Sezione? {
        vannoDietro.remove(s)
        if let i = voci.firstIndex(where: { $0.sezione == s }) {
            if let ricordi { voci[i].ricordi = ricordi }
            if let occhiata { voci[i].occhiata = occhiata }
            if let lingua { voci[i].lingua = lingua }
            if let pagina { voci[i].pagina = pagina }
            davanti = voci[i].id
            return nil
        }
        var v = Voce(sezione: s)
        v.ricordi = ricordi
        v.occhiata = occhiata
        v.lingua = lingua
        v.pagina = pagina
        voci.append(v)
        davanti = v.id
        // la più vecchia, mai quella davanti né il Wiretap (4 nov, il signore: la registrazione non si chiude mai da sola)
        if voci.count > PilaSezioni.massimo, let vecchia = voci.first(where: { $0.id != davanti && $0.sezione != .wiretap }) {
            return vecchia.sezione
        }
        return nil
    }

    /// 9 nov: la lingua dell'Interprete scelta o cambiata dentro la sezione (tornando davanti da dietro riparte con questa).
    func linguaInterprete(_ l: Lingua) {
        guard let i = voci.firstIndex(where: { $0.sezione == .interprete }) else { return }
        voci[i].lingua = l
    }

    /// Lo stato della sezione si è spento: se stava andando dietro resta (spenta se ha la fotocamera), altrimenti è chiusa ed esce.
    /// Vero: è chiusa davvero.
    @discardableResult func spenta(_ s: Sezione) -> Bool {
        guard let i = voci.firstIndex(where: { $0.sezione == s }) else { vannoDietro.remove(s); return false }
        if vannoDietro.contains(s) {
            vannoDietro.remove(s)
            if davanti == voci[i].id { davanti = nil }
            return false
        }
        if davanti == voci[i].id { davanti = nil }
        voci.remove(at: i)
        return true
    }

    /// La sezione sta per andare dietro (subito dopo il suo stato si spegne).
    func vaDietro(_ s: Sezione) {
        guard voce(s) != nil else { return }
        vannoDietro.insert(s)
    }

    /// Toglie dall'elenco una sezione già dietro (chiusa dalle pagine olografiche, o la più vecchia oltre le 10).
    func togli(_ s: Sezione) {
        vannoDietro.remove(s)
        voci.removeAll { $0.sezione == s }
    }

    /// La sezione vicina nel cerchio delle aperte (per lo swipe dai bordi): `passo` +1 la prossima, −1 la precedente.
    /// 14.0 (36) (il signore, 10 dic: «quando roteo… mi spariscono dalla tab alta, come fossero tutte aperte»): `salta` sono le sezioni
    /// nella 3V, fuori dal cerchio (passandoci sopra venivano davanti e lasciavano la 3V, una alla volta).
    /// 15.0 (3) (il signore, 11 dic 02:28, scelta «giro solo tra le sezioni»: «vado avanti, vado avanti… e poi non posso più tornare
    /// indietro, a che serve?»): JARVIS non è più nel cerchio. Prima dopo l'ultima sezione arrivava JARVIS e lì il giro finiva (da
    /// JARVIS i bordi aprono le tab). Ora Meteo → Musica → Foto → Meteo, avanti e indietro; con una sezione sola non gira.
    func vicina(di id: UUID?, passo: Int, salta: Set<UUID> = []) -> UUID? {
        let giro = voci.filter { !salta.contains($0.id) }.map(\.id)
        guard giro.count > 1, let id, let i = giro.firstIndex(of: id) else { return nil }
        let n = giro.count
        return giro[((i + passo) % n + n) % n]
    }
}
