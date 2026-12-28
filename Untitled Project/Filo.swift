#if os(iOS)
import Foundation
import Combine
import CoreGraphics      // sottoIcone (CGFloat)
import SwiftUI           // 5 dic: withAnimation (lo zoom della tab a voce)

// MARK: - 12.0 (16) · IL FILO DEL DISCORSO e i WIDGET FILO
// Il signore (13 nov sera): «JARVIS deve sempre sapere cosa sono "questo", "quello", "la", "quella di prima", anche dopo cinque
// frasi e cambiando sezione… messo sotto al dialogo, non come comando». Ogni cosa che JARVIS mostra, dice o fa entra nel filo col
// suo genere e numero (il meteo, la canzone, il messaggio di Bea, Bea): così «mandalo», «salvala», «rispondile», «quello di prima»
// trovano la cosa giusta. Il filo lo usano l'app (i comandi rapidi di Insieme) e il cervello (la riga FILO dentro [Schermo]).
// E alle 20:58: «mostrami… si apre FILO che mostra quello che stiamo facendo, senza dover aprire le sezioni… sono come dei widget».
// FILO (una scheda sola: «Mostrami…», «Fammi vedere…», «Fissalo») sta qui; la disegna FiloWidget.swift. Come il mockup.

/// Una cosa del discorso: quello che JARVIS ha mostrato, detto o fatto.
struct CosaFilo {
    /// Unica: «msg:<id>», «p:Bea», «brano:<id>», «post», «risposta»…
    var chiave: String
    /// messaggio, persona, brano, risposta, post, impegno, sezione, lista
    var tipo: String
    /// I nomi con cui il signore la chiama (il loro genere è in `Filo.generi`): «meteo», «previsione», «canzone»…
    var nomi: [String]
    var titolo: String
    var riga: String
    /// Come la dice JARVIS: «il messaggio di Bea», «Bea», «il meteo di stasera».
    var detto: String
    /// Di chi è (il messaggio di Bea) o chi è (la persona).
    var persona: String? = nil
    /// Per le persone: "f" o "m".
    var genere: Character? = nil
    /// Da leggere a voce.
    var testo: String? = nil
    /// Pronto da mandare a qualcuno (nil: lo scrive il cervello).
    var daMandare: String? = nil
    /// Il numero di chi l'ha scritto (un messaggio arrivato): la risposta va lì.
    var numero: String? = nil
    /// Dove si riapre (il tocco sul widget).
    var sezione: String? = nil
    var quando = Date()
}

/// Una riga di FILO: un dato mostrato («Oggi nuvoloso · 14°», «11:30 dentista · 18:00 palestra»), con la sezione che si apre al tocco.
struct RigaFilo: Identifiable, Equatable {
    let id: String
    /// Il titolo del dato («A Bea», «Da Bea», «Post»): si legge davanti alla riga quando non è il nome dell'argomento.
    var titolo: String
    var riga: String
    var sezione: String?
    var alle: Date
    /// Aspetta una risposta (il messaggio che parte col sì): finché c'è, il suo argomento non sparisce.
    var resta = false
    /// 14 nov: un simbolo davanti alla riga (la batteria): le informazioni dell'iniziativa si vedono, non solo si sentono.
    var icona: String? = nil
    /// 5 dic · FOTO nella tab (il signore, 04:13–04:57): le foto e i video del rullino trovati o guardati da JARVIS (al più 5: il primo
    /// grande, gli altri sotto) e quanti sono in tutto (per il «+N»).
    var media: [MediaFilo] = []
    var totale = 0
    /// 14.0 (29): la scheda di una sezione trascinata qui dalla tab bassa (il piccolo ologramma e i suoi dati).
    var scheda: SchedaTab? = nil
}

/// 5 dic · una foto o un video del rullino nella tab: l'identificativo della libreria e, per un video, la durata.
nonisolated struct MediaFilo: Identifiable, Equatable, Sendable {
    let id: String
    let secondi: Double?
    /// 14.0 (23), 7 dic (il signore, 18:38: «me le metti sulla TAB» dopo le immagini dal web): un'immagine del web o di Discogs.
    /// Nil: una foto o un video del rullino (`id` è l'identificativo della libreria).
    var web: Immagine? = nil

    /// Quello che mostrano la tab e il visore: l'immagine del web, o la foto del rullino.
    var immagine: Immagine { web ?? Immagine(fonte: "Le sue foto", locale: id, secondi: secondi) }
}

/// Un argomento di FILO (METEO, AGENDA, MESSAGGI…): la sua testata, le sue righe, fissato o no.
struct ArgomentoFilo: Identifiable, Equatable {
    var id: String { nome }
    let nome: String
    var righe: [RigaFilo]
    /// «Fissalo»: resta finché lui non lo chiude.
    var fisso = false
    /// Una notifica («mostrami…»): quando sparisce. Nil: resta.
    var scade: Date?
    /// Sparita: non si vede, ma torna con lo swipe verso sinistra dal bordo destro, nella fascia di FILO.
    var nascosto = false
    /// Appena arrivato o aggiornato (si accende entrando).
    var giro = 0
    /// Quando è stato mostrato l'ultima volta: si accende solo se è appena successo (non quando FILO viene richiamato).
    var aggiornato = Date()
    /// 13.1: quando è sparito (scaduto o mandato via). Se non è fissato, dopo mezz'ora non si richiama più (come il filo del
    /// discorso): il dato è vecchio.
    var nascostoAlle: Date?
    /// 14 nov: il nome mostrato nella testata quando è diverso dal nome dell'argomento («PIANO · SERATA DI SABATO»).
    var etichetta: String?
}

@MainActor
final class Filo: ObservableObject {
    static let condiviso = Filo()

    private var cose: [CosaFilo] = []
    /// Gli argomenti di FILO, il più recente per primo (anche quelli spariti, da richiamare).
    @Published private(set) var argomenti: [ArgomentoFilo] = [] { didSet { schedeCambiate() } }

    /// 14.0 (31): una scheda di sezione che non è più nella 3V (tolta a voce, la 3V svuotata o mandata via): la sezione, aperta,
    /// torna carta nella tab bassa (una sezione sta in un posto solo).
    private func schedeCambiate() {
        let t = Trascina.condiviso
        guard !t.in3V.isEmpty else { return }
        // 14.0 (36) (il signore, 10 dic, scelta B): la 3V mandata via tiene le sue schede (nascoste con lei, tornano quando la richiama):
        // contano anche quelle degli argomenti nascosti. Tornano carte solo se le trascina giù, le toglie o svuota la 3V
        t.restano(Set(argomenti.flatMap(\.righe).compactMap { $0.scheda?.voce }))
    }
    /// Richiamato con lo swipe dal bordo destro: resta finché lui non lo rimanda via.
    @Published private(set) var richiamato = false
    /// 13.8 · richiamata col dito senza niente da riportare: la tab si apre lo stesso, vuota, con «NESSUNA NOTIFICA» (il
    /// signore, 22 nov 07:28: «la tab alta non si può richiamare col dito anche se vuota»), finché lui non la manda via.
    @Published private(set) var vuota = false
    /// Il dito è su FILO (scorre, tocca): le notifiche aspettano.
    private var tocco = false
    /// 15.0 (3): si scrive nel box di ricerca della scheda del Browser: la tab non si nasconde da sola; finito, ripartono i 10 secondi.
    var scrive = false {
        didSet { if oldValue, !scrive { programmaNascondi() } }
    }
    private var fonti: Set<String> = []
    private var controllo: Task<Void, Never>?
    /// Il menu SISTEMI o la tendina PROTOCOLLI sono aperti (FILO si è fatto da parte): i tocchi lì non sono per FILO.
    var daParte = false
    /// Dove finiscono le icone di sistema in alto (in punti, sullo schermo): FILO sta subito sotto.
    @Published var sottoIcone: CGFloat = 0
    /// 5 dic · ZOOM A DUE DITA (il signore, 05:10–08:39): la misura della tab (1 la sua, fino a 1,5); resta finché lui non la cambia.
    @Published var scala: CGFloat = 1
    /// 5 dic: il visore a tutto schermo delle foto e dei video nella tab (un tocco; a voce «aprila», «la seconda»). Il signore
    /// (06:20: «quando esco, la tab deve rimanere come l'ho trovata»): mentre il visore è aperto la tab è come tenuta col dito (non si
    /// stringe e non va via); chiuso, riparte il suo tempo intero.
    @Published var visore: VisoreFilo? {
        didSet { if (visore == nil) != (oldValue == nil) { toccato(visore != nil, da: "visore") } }
    }
    /// 5 dic: le foto dell'ultima ricerca (tutte, nell'ordine), per metterle nella tab quando lo chiede lui («mettila nella tab»,
    /// «riapri la tab con i graffiti»): la tab con le foto non si apre più da sola a ogni ricerca (il signore, 06:20).
    private(set) var ultimeFoto: (media: [MediaFilo], totale: Int, video: Int)?
    /// Quello che si vede adesso.
    var visti: [ArgomentoFilo] { argomenti.filter { !$0.nascosto } }
    /// 13.1 (il signore, 14 nov: «se copre una sezione aperta usa la trasparenza dinamica della navigazione olografica»): FILO è
    /// a fuoco quando arriva, si aggiorna, viene richiamato o toccato; in secondo piano sopra una sezione diventa vetro trasparente
    /// (come le pagine dietro della PILA). Toccato torna a fuoco. 14.0 (26): il dito fuori non la stringe più; 14.0 (27): nemmeno il
    /// tempo, in secondo piano va solo col tasto «riduci».
    /// 14 nov (scelta del signore, 09:08): in secondo piano la tab è COMPATTA, una riga per argomento (il nome e il dato); toccata
    /// torna intera (il primo tocco la riapre e basta, come il Dock). Come il mockup.
    @Published private(set) var fuoco = true
    /// Quando il dito l'ha appena svegliata (era compatta): quel tocco la riapre e basta, non apre e non chiude niente.
    private var svegliataAlle: Date?
    /// 13.9 (22) (il signore, 28 nov 07:35: «quando è grande anche quell'altra rimane grande»): aperta grande da lui (richiamata dal
    /// bordo, il tasto «apri», riaperta col dito) resta grande, come la tab bassa: si stringe solo col tasto «riduci». 14.0 (27):
    /// ormai vale per tutte, anche per quelle arrivate da sole.
    private var grandeDaLui = false
    /// 21 nov: quando la pressione lunga ha appena fissato (o sganciato) un argomento: il dito che si alza non apre e non chiude niente.
    private var fissatoAlle: Date?
    /// 14 nov (scelta del signore: «si accende la riga che dice»): la frase che JARVIS sta dicendo adesso, piegata (minuscole, senza
    /// accenti), da quando e per quanto (stimato): nella tab si accende la riga di cui sta parlando.
    struct VoceOra: Equatable {
        let testo: String
        let inizio: Date
        let durata: TimeInterval
    }
    @Published private(set) var voceOra: VoceOra?
    private var riposa: Task<Void, Never>?
    /// Dove sta la scheda sullo schermo (coordinate della finestra): un tocco fuori la manda in secondo piano.
    var rettScheda: CGRect = .zero
    /// 5 dic: la misura con cui la tab si vede adesso (rettScheda è già ingrandita: divisa per questa torna quella di nascita).
    var scalaVista: CGFloat = 1
    /// 13.7: dove stanno i tre tasti (chiudi, riduci, apri): il dito lì non sveglia la tab (se no da piccola si aprirebbe sotto il
    /// dito e il tasto non arriverebbe), come il mockup.
    var rettTasti: CGRect = .zero
    /// 13.9 (22): dove sta la fascia invisibile del bordo destro che la richiama (zero quando la tab c'è): il dito che parte da lì
    /// per richiamare la tab alta non è «fuori» per la tab bassa, che resta grande.
    var rettFascia: CGRect = .zero
    /// 13.7: l'argomento che sta uscendo a sinistra (chiuso con lo swipe): la sua uscita va verso sinistra invece che a destra.
    @Published var esceASinistra: String?
    private var pulizia: Task<Void, Never>?
    /// 14.0 (29): una pagina della tab bassa è in mano (1: la tab si accende), è sopra la tab (2: si accende di più), è entrata (3: il
    /// lampo dell'arrivo, poi torna 0).
    @Published var bersaglio = 0

    // MARK: Il filo

    /// Quante cose ricorda il filo: tutte le schede delle sezioni (35) più le altre del discorso.
    static let coseMassime = 60

    /// Il filo vale mezz'ora dall'ultima volta che se n'è parlato.
    private var vive: [CosaFilo] { cose.filter { Date().timeIntervalSince($0.quando) < 1800 } }

    /// Una cosa nuova nel discorso (o di nuovo in cima, se c'era già).
    @discardableResult
    func metti(_ c: CosaFilo) -> CosaFilo {
        var c = c
        c.quando = Date()
        cose.removeAll { $0.chiave == c.chiave }
        cose.insert(c, at: 0)
        if cose.count > Filo.coseMassime { cose.removeLast(cose.count - Filo.coseMassime) }   // 14.0 (36): tutte le sezioni nella 3V (prima 20)
        return c
    }

    /// Una cosa dello stesso tipo prende il posto della vecchia (il brano cambiato), oppure entra in cima (`inCima`) o in fondo.
    func sostituisci(_ c: CosaFilo, inCima: Bool) {
        if inCima { metti(c); return }
        if let i = cose.firstIndex(where: { $0.tipo == c.tipo }) {
            guard cose[i].chiave != c.chiave else { return }
            var nuova = c
            nuova.quando = cose[i].quando
            cose[i] = nuova
            return
        }
        var nuova = c
        nuova.quando = Date()
        if cose.count >= Filo.coseMassime { cose.removeLast() }     // in fondo ci sono le più vecchie
        cose.append(nuova)
    }

    /// Una persona nel discorso: «lei», «lui», «rispondile», «chiamalo».
    func persona(_ nome: String) {
        metti(CosaFilo(chiave: "p:" + Regia.chiave(nome), tipo: "persona", nomi: [], titolo: nome, riga: "", detto: Filo.detto(nome),
                       persona: nome, genere: Filo.genere(di: nome)))
    }

    /// «Questo»: l'ultima cosa (non una persona) di cui si è parlato.
    var questo: CosaFilo? { vive.first { $0.tipo != "persona" } }

    /// La cosa che corrisponde: per nome («la canzone»), per genere e numero («la», «quello»), di qualcuno («quello di Bea»),
    /// «di prima» (la penultima che corrisponde).
    func cosa(genere g: Character? = nil, plurale p: Bool = false, nome: String? = nil, di: String? = nil, prima: Bool = false,
              tipi: Set<String>? = nil) -> CosaFilo? {
        let ok = vive.filter { r in
            guard r.tipo != "persona" else { return false }
            if let tipi, !tipi.contains(r.tipo) { return false }
            if let di, Regia.chiave(r.persona ?? "") != Regia.chiave(di) { return false }
            if let nome { return Filo.ha(r, nome) }
            guard let g else { return true }
            return r.nomi.contains { n in let x = Filo.gn(n); return x.genere == g && x.plurale == p }
        }
        return prima && ok.count > 1 ? ok[1] : ok.first
    }

    /// Chi: l'ultima persona del discorso (del genere detto: «-le», «lei» → f; «-gli», «lui» → m).
    func chi(genere g: Character? = nil) -> String? {
        if let p = vive.first(where: { $0.tipo == "persona" && (g == nil || $0.genere == g) }) { return p.persona }
        return vive.first { r in r.persona.map { g == nil || Filo.genere(di: $0) == g } ?? false }?.persona
    }

    /// La riga per il cervello (dentro [Schermo]): il filo dal più recente, coi generi.
    func perCervello() -> String? {
        let v = Array(vive.prefix(8))
        guard !v.isEmpty else { return ricercheDette }                  // 14.0 (25): le ricerche di foto da rimettere
        let righe = v.enumerated().map { i, r -> String in
            if r.tipo == "persona" { return "\(i + 1). \(r.detto) (persona, \(r.genere == "f" ? "lei" : "lui"))" }
            let nomi = r.nomi.map { "\($0) \(Filo.generi[$0] ?? "m")" }.joined(separator: ", ")
            return "\(i + 1). \(r.detto) [\(nomi)]" + (r.riga.isEmpty ? "" : " — " + String(Filo.inLinea(r.riga).prefix(140)))
        }
        var riga = "FILO (le cose di cui si parla, dalla più recente: «questo», «lo», «la», «quello di prima», «lei», «gli», «le» si risolvono qui guardando genere e numero; se è davvero ambiguo chiedi in quattro parole): " + righe.joined(separator: " · ")
        if !visti.isEmpty {
            let schede: [String] = visti.map { (a: ArgomentoFilo) -> String in
                let dati: String = a.righe.map { Filo.inLinea(Filo.testo(di: $0, in: a.nome)) }.joined(separator: " / ")
                return a.nome + (a.fisso ? " (fissato)" : "") + ": " + dati
            }
            riga += " ‖ FILO sullo schermo: " + schede.joined(separator: "; ")
        }
        if let r = ricercheDette { riga += " ‖ " + r }
        return riga
    }

    /// Una risposta del cervello entra nel filo: «la risposta», coi nomi delle cose di cui parla (dalla domanda e dagli strumenti
    /// usati: il meteo, l'agenda, la ricerca…), pronta da fissare. Da mandare la riscrive il cervello (parla a «Sir»).
    func risposta(_ testo: String, azioni: [String], domanda: String?) {
        let t = TagVoce.togli(testo).trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 12 else { return }
        let q = Set(FineFrase.paroleNude((domanda ?? "") + " " + azioni.joined(separator: " ")))
        var nomi = ["risposta"], titolo = "Risposta"
        if !q.isDisjoint(with: ["meteo", "tempo", "piove", "pioggia", "pioverà", "gradi", "temperatura", "ombrello", "vento", "neve"]) {
            nomi = ["meteo", "tempo", "previsione", "risposta"]; titolo = "Meteo"
        } else if !q.isDisjoint(with: ["agenda", "calendario", "impegni", "impegno", "appuntamento", "appuntamenti", "riunione", "calendario_leggi"]) {
            nomi = ["impegno", "appuntamento", "risposta"]; titolo = "Agenda"
        } else if !q.isDisjoint(with: ["notizie", "notizia", "cerca", "cerca_web", "web", "ricerca"]) {
            nomi = ["notizia", "risultato", "risposta"]; titolo = "Notizia"
        }
        metti(CosaFilo(chiave: "risposta", tipo: "risposta", nomi: nomi, titolo: titolo, riga: Filo.primaFrase(t),
                       detto: titolo == "Meteo" ? "il meteo appena detto" : "la risposta di poco fa", testo: t))
    }

    // MARK: FILO, una scheda sola (13 nov, 22:33–23:02)
    // Il signore: «come FILO ma tutto raggruppato in un'unica tab», sotto le icone di sistema in alto a destra. «Mostrami…» è una
    // notifica: sparisce da sola in 2,8 s; «fissalo» la tiene; toccato resta finché lui non ha finito di scorrere. Ogni argomento
    // ha la sua testata e la X che chiude solo quello. Le cose sparite tornano con lo swipe dal bordo destro, nella fascia di FILO (13.1); lo swipe a destra su
    // FILO le rimanda via. Scelta SCORRI (23:02): gli argomenti uno sotto l'altro. Come il mockup (v1216/q16-9.js).

    static let durataNotifica: TimeInterval = 2.8

    /// 20 nov (il signore: «OK», l'elenco che sparisce): una notifica resta in base a quante voci ha l'argomento. Un dato solo
    /// 2,8 s come sempre; ogni voce in più di un elenco (o impegno dell'agenda) altri 0,9 s, fino a 20 s (20 voci ≈ 19,9 s; 23 nov: prima 14 s, con 12 voci al massimo).
    /// 14.0 (25), 8 dic (il signore, 02:11: «non deve stringersi e deve stare qualche secondo in più, almeno 5»): le foto nella tab
    /// restano almeno 6 secondi dopo l'ultima parola di JARVIS, e restano grandi fino a quando spariscono («fissala» le tiene).
    /// 14.0 (27): le foto non scadono più (restano finché non le chiude lui, vedi `mostra`); questa durata resta per i conti dell'elenco.
    static let durataFoto: TimeInterval = 6

    /// 14.0 (27): un argomento che non scade da solo anche senza essere fissato: dentro c'è qualcosa che aspetta il sì, oppure foto o
    /// immagini (il signore, 05:27: restano finché non le chiude lui).
    static func restaDaSolo(_ a: ArgomentoFilo) -> Bool {
        a.righe.contains { $0.resta || !$0.media.isEmpty }
    }

    static func durata(_ a: ArgomentoFilo) -> TimeInterval {
        guard a.nome != "Piano" else { return durataNotifica }           // il piano ha le sue regole (resta mentre lavora, finito 5 s)
        // 5 dic (scelta del signore, 05:06: «un giro del video»): le foto e i video come un elenco (0,9 s per miniatura); se il primo
        // è un video, resta finché ha fatto un giro intero, al massimo 15 s
        if let r = a.righe.first(where: { !$0.media.isEmpty }) {
            let miniature: TimeInterval = durataNotifica + 0.9 * Double(max(0, min(r.media.count, 4) - 1))
            let giro: TimeInterval = r.media.first?.secondi.map { min(15, $0 + 1.2) } ?? 0
            return min(max(miniature, giro, Filo.durataFoto), 20)     // 14.0 (25): le foto si guardano, almeno 6 s
        }
        let n: Int = a.righe.reduce(0) { (somma: Int, r: RigaFilo) -> Int in
            let voci: Int = a.nome == "Agenda" ? r.riga.components(separatedBy: " · ").count : Filo.voci(r.riga).count
            return somma + max(1, voci)
        }
        // 21 nov (il signore: «poter rileggere lì tutta la risposta»): un testo lungo resta il tempo di leggerlo, 50 ms a lettera
        // oltre le prime 60 (come il mockup), sempre fino a 20 s (23 nov); toccata o fissata resta finché lui vuole
        let lettere: Int = a.righe.reduce(0) { (somma: Int, r: RigaFilo) -> Int in somma + r.riga.count }
        let elenco: TimeInterval = durataNotifica + 0.9 * Double(max(0, n - 1))
        let lettura: TimeInterval = durataNotifica + 0.05 * Double(max(0, lettere - 60))
        return min(max(elenco, lettura), 20)                              // 23 nov: fino a 20 s (le 20 voci), come il mockup
    }

    /// 21 nov (il signore: «la frase finisce coi puntini anziché poter rileggere lì tutta la risposta»): di una risposta di JARVIS
    /// la tab mostra tutto il testo, non solo la prima frase; le altre cose la loro riga (o come si chiamano).
    static func rigaIntera(_ c: CosaFilo) -> String {
        if c.tipo == "risposta", let t = c.testo, !t.isEmpty { return t }
        return c.riga.isEmpty ? c.detto : c.riga
    }

    /// Il nome dell'argomento: la sezione da cui viene (il briefing è l'agenda), o il titolo.
    static func argomento(sezione: String?, titolo: String) -> String {
        switch sezione {
        case "Briefing"?: return "Agenda"
        case "Social"?: return "Instagram"
        case let s?: return s
        case nil: return titolo.isEmpty ? "Filo" : titolo
        }
    }

    /// Mostra (o aggiorna) un dato nel suo argomento, che passa davanti. `resta`: non è una notifica (il messaggio che aspetta il
    /// sì); `dura`: notifica di un'altra durata; `fisso`: «fissalo».
    func mostra(_ chiave: String, titolo: String, riga: String, sezione: String?, dura: TimeInterval? = nil, suono: Bool = true,
                resta: Bool = false, fisso: Bool = false, icona: String? = nil, media: [MediaFilo] = [], totale: Int = 0,
                scheda: SchedaTab? = nil) {
        let nome = Filo.argomento(sezione: sezione, titolo: titolo)
        let appare = visti.isEmpty && !vuota                              // 14 nov (il signore): ogni volta che la tab compare, il suo suono
        var nuova = RigaFilo(id: chiave, titolo: titolo, riga: riga, sezione: sezione, alle: Date(), resta: resta, icona: icona,
                             media: media, totale: max(totale, media.count))
        nuova.scheda = scheda
        // 5 dic: lo stesso dato riscritto senza le foto («fissala» dal cervello) le tiene, e tiene la loro nascita
        if media.isEmpty, let vecchia = argomenti.lazy.flatMap(\.righe).first(where: { $0.id == chiave && !$0.media.isEmpty }) {
            nuova.media = vecchia.media
            nuova.totale = vecchia.totale
            nuova.alle = vecchia.alle
        }
        var a: ArgomentoFilo
        if let i = argomenti.firstIndex(where: { $0.nome == nome }) {
            a = argomenti.remove(at: i)
        } else if let i = argomenti.firstIndex(where: { $0.righe.contains { $0.id == chiave } }) {
            a = argomenti.remove(at: i)                                   // lo stesso dato era sotto un altro nome: si sposta
            a.righe.removeAll { $0.id == chiave }
            if !a.righe.isEmpty { argomenti.insert(a, at: i) }
            a = ArgomentoFilo(nome: nome, righe: [])
        } else {
            a = ArgomentoFilo(nome: nome, righe: [])
        }
        a.righe.removeAll { $0.id == chiave }
        a.righe.insert(nuova, at: 0)
        if a.righe.count > 4 { a.righe.removeLast(a.righe.count - 4) }
        if fisso { a.fisso = true }
        // una notifica scade; un argomento fissato, o con dentro qualcosa che aspetta il sì, resta. 14.0 (27), 8 dic (il signore,
        // 05:27: «dopo sei secondi le immagini sono sparite dalla tab, questa cosa va cambiata»; issue #39: «restare finché non le
        // toglie lui»): anche le foto e le immagini restano, finché non le chiude lui
        a.scade = a.fisso || Filo.restaDaSolo(a) ? nil : Date().addingTimeInterval(max(dura ?? Filo.durataNotifica, Filo.durata(a)))
        a.nascosto = false
        a.nascostoAlle = nil
        a.giro += 1
        a.aggiornato = Date()
        for k in argomenti.indices where argomenti[k].fisso {                                    // i fissati tornano con lui
            argomenti[k].nascosto = false
            argomenti[k].nascostoAlle = nil
        }
        argomenti.insert(a, at: 0)
        // 14.0 (31): oltre 6 escono le più vecchie già mandate via (da richiamare), mai una che si vede
        while argomenti.count > 6, let i = argomenti.lastIndex(where: { $0.nascosto }) { argomenti.remove(at: i) }
        // 14 nov (il signore: «le cose non spariscono dopo 2,8 secondi»): richiamato dal bordo restava fermo per sempre, anche coi
        // dati nuovi; un dato nuovo riporta le regole di sempre (notifica 2,8 s, fissato resta)
        richiamato = false
        vuota = false
        programma()
        svegli()
        if suono || appare { Suoni.filo() }
    }

    /// 14.0 (29) · una sezione trascinata (o lanciata) qui dalla tab bassa: la sua scheda, fissata (resta finché non la toglie lui);
    /// nel filo del discorso come la sezione («fissala», «toglila»). Compatta, la riga dice il dato che conta.
    func mostraScheda(_ s: SchedaTab) {
        let chiave = "scheda:" + Regia.chiave(s.sezione)
        let riassunto: String = ([s.grande] + s.piccole.prefix(1)).joined(separator: " · ")
        metti(CosaFilo(chiave: chiave, tipo: "sezione", nomi: [s.sezione.lowercased()], titolo: s.sezione, riga: riassunto, detto: s.sezione,
                       sezione: s.sezione))
        // 15.0 (3) (il signore, 11 dic 02:26–02:33: «che cazzo ci fa fissata se non gliel'ho detto… tieni la tab aperta 10 secondi e
        // poi, se ci sono più sezioni da vedere, gli dico io fissala»): la mini sezione arriva non fissata (niente puntina); la tab
        // resta 10 secondi dall'ultima cosa e si nasconde da sola, con tutto dentro (si richiama col bordo destro)
        mostra(chiave, titolo: s.sezione, riga: riassunto, sezione: s.sezione, scheda: s)
        programmaNascondi()
    }

    // MARK: 15.0 (3) · la tab con le mini sezioni si nasconde da sola

    /// Quanto resta la tab alta non fissata con dentro mini sezioni, dall'ultima cosa (arrivo, richiamo, dito, JARVIS che finisce).
    static let restaMiniSezioni: TimeInterval = 10
    private var nascondi: Task<Void, Never>?
    /// Nella tab che si vede c'è almeno una mini sezione.
    private var conMiniSezioni: Bool { visti.contains { $0.righe.contains { $0.scheda != nil } } }
    /// La tab che si nasconde da sola: aperta, con mini sezioni, niente di fissato. Le sole notifiche restano (9 dic: «lo tolgo io»).
    private var siNasconde: Bool { aperta && !vuota && conMiniSezioni && !visti.contains(where: \.fisso) }

    /// Riparte il tempo (o si ferma, se la tab è fissata o non ha mini sezioni).
    func programmaNascondi() {
        nascondi?.cancel()
        nascondi = nil
        guard siNasconde else { return }
        nascondi = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Filo.restaMiniSezioni))
            guard !Task.isCancelled, let self else { return }
            self.nascondiDaSola()
        }
    }

    /// Scaduto il tempo: via come con lo swipe (in silenzio), le mini sezioni restano dentro. Il dito sopra, JARVIS che parla, una
    /// carta in mano, il visore aperto o il Wiretap che registra: aspetta altri 10 secondi.
    private func nascondiDaSola() {
        guard siNasconde else { return }
        // MARK XVI: da parte (un cerchio aperto, la ruota in mano) il tempo non corre: riparte quando torna
        if tocco || voce || scrive || TabDaParte.condivise.alta > 0.5 || Trascina.condiviso.attiva || visore != nil || WiretapAperto.inRegistrazione {
            programmaNascondi()
            return
        }
        withAnimation(.timingCurve(0.4, 0, 0.8, 0.4, duration: TempiTab.via)) { rimandaVia(daLui: false) }
    }

    /// 5 dic · FOTO nella tab (il signore, 04:13–05:06): le foto e i video che JARVIS ha trovato o guardato nel rullino. L'argomento
    /// FOTO con la riga di cosa sono, il primo grande e gli altri sotto; la cosa entra nel filo («fissala», «toglila»).
    /// 14.0 (25), 8 dic (il signore, 02:11: «non si capisce più cosa si sta guardando», due voci FOTO e IMMAGINI insieme): una voce
    /// sola, FOTO, per il rullino e per il web. La ricerca nuova prende il suo posto; la riga dice da dove vengono.
    func mostraMedia(_ media: [MediaFilo], totale: Int, video: Int) {
        guard let primo = media.first else { return }
        ultimeFoto = (media, totale, video)
        fotoUltimaParola = true
        let n = max(totale, media.count)
        let riga: String
        if primo.web != nil {
            let titolo = (primo.web?.titolo ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            riga = n > 1 ? "\(n) immagini dal web" : (titolo.isEmpty ? "Immagine dal web" : String(titolo.prefix(60)))
        } else {
            let foto = max(0, n - video)
            if n == 1 {
                riga = (primo.secondi == nil ? "Foto" : "Video") + (FiloMedia.quando(primo.id).map { " · " + $0 } ?? "")
            } else if video == 0 {
                riga = "\(n) foto"
            } else if foto == 0 {
                riga = "\(n) video"
            } else {
                riga = "\(foto) foto e \(video) video"
            }
        }
        // la sezione FOTO (il tocco sulla testata la apre) solo per il rullino; per il web niente sezione: l'argomento è «Foto» lo stesso
        let sezione: String? = primo.web == nil ? "Foto" : nil
        metti(CosaFilo(chiave: Filo.chiaveFoto, tipo: "lista", nomi: ["foto", "immagini", "immagine", "video"], titolo: "Foto", riga: riga,
                       detto: "le foto", sezione: sezione))
        mostra(Filo.chiaveFoto, titolo: "Foto", riga: riga, sezione: sezione, media: media, totale: n)
    }

    /// Le foto sono l'ultima cosa arrivata: «aprila», «la seconda» (senza «foto») valgono per loro finché lui non chiede altro a JARVIS.
    private(set) var fotoUltimaParola = false
    /// C'è un'ultima ricerca da mettere nella tab.
    var haFoto: Bool { ultimeFoto != nil }
    /// Una domanda nuova parte verso il cervello: da qui «aprila» e «la seconda» possono voler dire altro.
    func nuovaRichiesta() { fotoUltimaParola = false }

    /// 14.0 (25), 8 dic (il signore, 02:11: «se gli dico "aspetta, mostrami di nuovo quello di prima che hai messo in tab" lui lo
    /// rimette: la tab deve essere una ricerca visiva visualizzabile»): le ultime ricerche di foto, del web e del rullino, dalla più
    /// vecchia all'ultima, con la frase che le ha chieste. La tab mostra l'ultima; «quella di prima» si rimette (regia foto_tab con
    /// «indietro»). Chiusa la tab, restano.
    nonisolated struct RicercaFoto: Sendable {
        let etichetta: String
        let media: [MediaFilo]
        let totale: Int
        let video: Int
        var web: Bool { media.first?.web != nil }
    }
    private(set) var ricerche: [RicercaFoto] = []

    /// Una ricerca nuova (rullino o web): si ricorda in cima alle altre. Nella tab va con `mettiFotoNellaTab`.
    func ricordaFoto(_ media: [MediaFilo], totale: Int, video: Int, etichetta: String = "") {
        guard let primo = media.first else { return }
        ultimeFoto = (media, totale, video)
        let e = etichetta.trimmingCharacters(in: .whitespacesAndNewlines)
        let nuova = RicercaFoto(etichetta: String(e.prefix(80)), media: media, totale: totale, video: video)
        // la stessa ricerca che cresce (altre immagini nella stessa risposta) prende il posto dell'ultima, non ne aggiunge una
        if let ultima = ricerche.last, ultima.media.first?.id == primo.id { ricerche[ricerche.count - 1] = nuova; return }
        ricerche.append(nuova)
        if ricerche.count > 6 { ricerche.removeFirst(ricerche.count - 6) }
    }

    /// Rimette nella tab la ricerca di `indietro` volte prima (0: l'ultima, 1: quella di prima…). Falso se non c'è.
    @discardableResult
    func mostraRicerca(indietro: Int) -> Bool {
        let i = ricerche.count - 1 - max(0, indietro)
        guard ricerche.indices.contains(i) else { return false }
        let r = ricerche[i]
        mostraMedia(r.media, totale: r.totale, video: r.video)
        return true
    }

    /// Per il cervello: le ricerche che si possono rimettere nella tab, dall'ultima.
    /// 14.0 (27), 8 dic (05:25: «Già in tab, i treni di Dondi» detto con la tab vuota dopo «togli tutto»; issue #39 punto 3): la
    /// riga dice sempre, anche con una ricerca sola, se adesso nella tab ci sono le foto o no.
    var ricercheDette: String? {
        guard !ricerche.isEmpty else { return nil }
        let righe = ricerche.reversed().enumerated().map { k, r -> String in
            let fonte = r.web ? "web" : "rullino"
            let cosa = r.etichetta.isEmpty ? "senza frase" : "«\(r.etichetta)»"
            return "\(k) \(cosa) (\(fonte), \(max(r.totale, r.media.count)))"
        }
        let adesso: String = fotoNellaTab ? "nella tab adesso c'è la 0" : "nella tab adesso NON ci sono foto"
        return "RICERCHE FOTO (\(adesso); foto_tab rimette l'ultima, con valori {\"indietro\":\"N\"} la N): " + righe.joined(separator: " · ")
    }

    /// La voce FOTO adesso sullo schermo: una ricerca nuova la aggiorna (il signore, 02:11: «la tab è dinamica e si aggiorna con i
    /// nuovi risultati»).
    var fotoNellaTab: Bool { visti.contains { $0.righe.contains { $0.id == Filo.chiaveFoto } } }

    /// 14.0 (24), 7 dic (il signore, 22:14: «se dalla tab apro una foto a tutto schermo e gli dico chiudi la tab e chiudi le foto,
    /// chiudi tutto, deve chiudere anche quella»): il visore nasce dalla tab. Quando la tab va via per un comando (a voce, dalla regia)
    /// o se ne tolgono le foto, si chiude con lei. Se invece la tab sparisce da sola, il visore resta (5 dic): qui non si passa.
    func chiudiVisore() {
        if visore != nil { visore = nil }
    }

    /// La riga della tab con le foto: una sola, per il rullino e per il web (14.0 (25)).
    static let chiaveFoto = "foto:ricerca"

    /// 14.0 (23), 7 dic (il signore, 18:38: «me le metti sulla TAB» dopo «trovami i treni dipinti»): le immagini arrivate sotto la
    /// risposta si ricordano come le foto del rullino. 14.0 (25), 8 dic (il signore, 02:11: «una ricerca di immagini apre la tab da
    /// sola, ok»): `nellaTab` le porta subito nella tab. Le foto del rullino (`locale`) no: quelle le ricorda già foto_cerca, coi video.
    func ricordaImmagini(_ immagini: [Immagine], nellaTab: Bool, etichetta: String) {
        let media = immagini.filter { $0.locale == nil && ($0.grande ?? $0.miniatura) != nil }
            .prefix(60).map { MediaFilo(id: $0.id, secondi: nil, web: $0) }
        guard !media.isEmpty else { return }
        ricordaFoto(media, totale: media.count, video: 0, etichetta: etichetta)
        if nellaTab { mettiFotoNellaTab() }
    }

    /// 14.0 (23), 7 dic (il signore, 18:38: «chiudi la tab e chiudi le foto» → «le foto non erano aperte», mentre le vedeva): quello
    /// che lui chiama «le foto» quando la sezione FOTO è chiusa. Prima il visore a tutto schermo, poi le foto nella tab (anche se la
    /// tab è appena andata via nello stesso comando: erano lì). Nil: davvero non c'è niente di foto sullo schermo.
    func chiudiFotoVisibili() -> String? {
        if visore != nil {
            visore = nil
            return "chiuso il visore delle foto a tutto schermo"
        }
        let conFoto = argomenti.filter { a in a.righe.contains { $0.id == Filo.chiaveFoto } }
        guard !conFoto.isEmpty else { return nil }
        let viste = conFoto.contains { !$0.nascosto }
        let ora = Date()
        let appena = conFoto.contains { a in a.nascostoAlle.map { quando in ora.timeIntervalSince(quando) < 15 } ?? false }
        guard viste || appena else { return nil }
        togli(Filo.chiaveFoto)
        return viste ? "tolte dalla tab le foto che si vedevano" : "le foto erano nella tab, andata via con lei: tolte anche dal richiamo"
    }

    /// «Mettila nella tab», «aprimela nella tab», «riapri la tab con le foto»: le foto dell'ultima ricerca nella tab. Falso se non
    /// ce ne sono.
    @discardableResult
    func mettiFotoNellaTab() -> Bool {
        guard let u = ultimeFoto else { return false }
        mostraMedia(u.media, totale: u.totale, video: u.video)
        return true
    }

    /// Le foto e i video della tab adesso sullo schermo (a fuoco): «aprila», «la seconda», «a tutto schermo» valgono qui.
    var mediaInVista: Bool { fuoco && visti.contains { $0.righe.contains { !$0.media.isEmpty } } }

    /// Apre nel visore a tutto schermo la foto `i` della tab (-1: l'ultima). Falso se non c'è.
    @discardableResult
    func apriMedia(_ i: Int) -> Bool {
        guard let r = visti.lazy.flatMap(\.righe).first(where: { !$0.media.isEmpty }) else { return false }
        let k = i < 0 ? r.media.count - 1 : i
        guard r.media.indices.contains(k) else { return false }
        visore = VisoreFilo(lista: r.media, da: k)
        return true
    }

    /// 5 dic · lo zoom della tab a voce («ingrandisci la tab», «tab normale»): la stessa molla del pizzico; da compatta si riapre.
    func zoom(_ grande: Bool) {
        let m: CGFloat = grande ? min(ZoomTab.grande, ZoomTab.massimoAlta) : 1
        withAnimation(ZoomTab.molla) { scala = m }
        ZoomTab.tocca(false)
        svegli()
    }

    /// 14.0 (30): con tutte e due le tab aperte «chiudi la tab» chiede quale: fino a quando vale la risposta («la bassa», «l'alta»).
    /// 14.0 (31): tutti i comandi detti senza dire quale tab (ComandoTab.senzaQuale): quello che aspetta la risposta.
    var chiedeQualeFino: Date?
    var inAttesaDiQuale: ComandoTab?

    /// 14.0 (30): la tab è fissata (la puntina in testata): fissata vuota, o fissato tutto quello che c'è.
    var tabFissata: Bool { vuota ? vuotaFissa : (!visti.isEmpty && visti.allSatisfy(\.fisso)) }

    /// 14.0 (30) · «sganciala»: la tab torna a sparire da sola, come le notifiche (quello che c'è riparte dai suoi secondi).
    func sganciaTab() -> Bool {
        guard aperta, tabFissata || visti.contains(where: \.fisso) else { return false }
        let ora = Date()
        for k in argomenti.indices where !argomenti[k].nascosto && argomenti[k].fisso {
            argomenti[k].fisso = false
            argomenti[k].scade = ora.addingTimeInterval(6)
            argomenti[k].giro += 1
        }
        vuotaFissa = false
        programma()
        svegli()
        return true
    }

    /// 14.0 (30) · tolta l'ultima voce con lo swipe a sinistra (normale o ingrandita): la tab resta, vuota, con «NESSUNA NOTIFICA»
    /// (il signore, 17:12 e 17:29: «può servire all'altra tab, non è giusto che venga chiusa»), come la tab bassa con «NESSUNA PAGINA».
    func restaAccesaVuota() {
        guard visti.isEmpty, !vuota else { return }
        vuota = true
        richiamato = true
        grandeDaLui = true
        controllo?.cancel()
        svegli()
    }

    /// 5 dic · le tab a voce. 14.0 (30): la mappa approvata (ComandoTab). Vero se la frase era per le tab: anche quando non c'è
    /// niente da fare (un suono d'errore, niente cervello). Falso: va avanti. `.chiudi(.vista)` con tutte e due aperte la decide
    /// prima Jarvis (chiede «quale tab?»): qui arriva già con la tab.
    /// 14.0 (27): la tab alta è sullo schermo anche aperta vuota («NESSUNA NOTIFICA», magari fissata): i comandi valgono anche lì.
    var aperta: Bool { !visti.isEmpty || vuota }

    /// 14.0 (31): la sezione aperta che lui ha nominato («il meteo», «la musica», «il tempo»): il suo nome o una delle sue chiavi.
    func sezioneAperta(_ detto: String) -> PilaSezioni.Voce? {
        let k = Regia.chiave(detto)
        guard !k.isEmpty, let voci = Regia.condivisa.pila?.voci else { return nil }
        if let v = voci.first(where: { Regia.chiave($0.sezione.nome) == k }) { return v }
        guard let d = Regia.destinazioni.first(where: { $0.chiavi.contains { Regia.chiave($0) == k } }) else { return nil }
        return voci.first { Regia.chiave($0.sezione.nome) == Regia.chiave(d.nome) }
    }

    func comando(_ c: ComandoTab) -> Bool {
        let curva = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.26)
        let p = Pagine.condivisa
        let dueAperte = aperta && p.su
        // «la tab»: quella che si vede, prima l'alta; nessuna delle due: l'alta (da richiamare)
        func quale(_ q: QualeTab) -> QualeTab { q == .vista ? (aperta || !p.su ? .alta : .bassa) : q }
        func tutteE(_ q: QualeTab, alta: () -> Bool, bassa: () -> Bool) {
            switch quale(q) {
            case .alta: if !alta() { Suoni.errore() }
            case .bassa: if !bassa() { Suoni.errore() }
            default:
                let a = aperta ? alta() : false, b = p.su ? bassa() : false
                if !a && !b { Suoni.errore() }
            }
        }
        switch c {
        case .vedi(let i, let esplicito):
            // «aprila» senza foto nella tab, o dopo un'altra domanda a JARVIS (e senza «foto»): è un'altra cosa
            guard mediaInVista, esplicito || fotoUltimaParola else { return false }
            if !apriMedia(i) { Suoni.errore() }
        case .foto:
            // le foto dell'ultima ricerca; se non ce ne sono, la tab com'era
            if mettiFotoNellaTab() { break }
            if visti.isEmpty { withAnimation(curva) { _ = richiama() } } else { withAnimation(curva) { apri() } }
        case .gradino(let su, let q):
            // un gradino: piccola · normale · grande (il signore, 17:40: «riduci la tab la fa ridurre se è zoomata; se non è zoomata
            // la fa diventare piccolina»)
            tutteE(q, alta: {
                guard aperta else { return false }
                if su {
                    if !fuoco { withAnimation(curva) { apri() } } else if scala < 1.01 { zoom(true) } else { return false }
                } else {
                    if scala > 1.01 { zoom(false) } else if fuoco { withAnimation(curva) { riduci() } } else { return false }
                }
                return true
            }, bassa: {
                guard p.su else { return false }
                if su {
                    if p.piccola { p.stringi(false) } else if p.scala < 1.01 { p.zoom(true) } else { return false }
                } else {
                    if p.scala > 1.01 { p.zoom(false) } else if !p.piccola { p.stringi(true) } else { return false }
                }
                return true
            })
        case .misura(let m, let q):
            tutteE(q, alta: {
                guard aperta else { return false }
                switch m {
                case .piccola: if scala > 1.01 { zoom(false) }; withAnimation(curva) { riduci() }
                case .normale: zoom(false); withAnimation(curva) { apri() }
                case .grande: withAnimation(curva) { apri() }; zoom(true)
                }
                return true
            }, bassa: {
                guard p.su else { return false }
                switch m {
                case .piccola: if p.scala > 1.01 { p.zoom(false) }; p.stringi(true)
                case .normale: p.stringi(false); p.zoom(false)
                case .grande: p.stringi(false); p.zoom(true)
                }
                return true
            })
        case .fissa(let si, let q):
            tutteE(q, alta: {
                guard si else { return sganciaTab() }
                return fissaTab(appena: questo)                             // vuota, piena, o l'ultima sparita (come «fissala»)
            }, bassa: {
                guard p.su else { return false }
                if p.fissa != si { p.fissaOSgancia() }
                return true
            })
        case .nascondi(let q):
            // va via e si richiama; le sezioni restano aperte
            tutteE(q, alta: {
                guard aperta else { return false }
                Suoni.tabVia()                                                  // 15.0 (4): il suono della tab che va via
                withAnimation(.timingCurve(0.4, 0, 0.8, 0.4, duration: TempiTab.via)) { rimandaVia() }
                return true
            }, bassa: {
                guard p.su else { return false }
                p.chiudi(muto: dueAperte && quale(q) == .tutte)             // tutte e due: un suono solo
                return true
            })
        case .chiudi(let q):
            // chiude, con quello che c'è dentro (il signore, 17:36: «chiudere è chiudere»): l'alta si svuota e va via; la bassa va
            // via e si chiudono tutte le sezioni aperte
            tutteE(q, alta: {
                guard aperta else { return false }
                Suoni.tabVia()                                                  // 15.0 (4)
                MiniSezioni.condivise.dallaTabAlta.removeAll()                  // 15.0 (3): chiusa da lui, le sezioni aperte da lì non tornano
                Trascina.condiviso.liberaTutte(chiudendo: true)                 // 14.0 (31): con le sue sezioni (le schede)
                withAnimation(.timingCurve(0.4, 0, 0.8, 0.4, duration: 0.24)) { _ = togliTutti() }
                return true
            }, bassa: {
                guard p.su else { return false }
                p.chiudi(muto: dueAperte && quale(q) == .tutte)
                // 14.0 (31): le sue carte; le sezioni nella 3V sono dell'alta e restano
                if p.in3V.isEmpty { Task { _ = await Regia.condivisa.esegui(["azione": "chiuditutto"]) } }
                else { for id in p.ordine { p.chiudiPagina?(id) } }
                return true
            })
        case .richiama(let q):
            let r: QualeTab = q == .vista ? .alta : q
            // niente da riportare ma c'è l'ultima ricerca: quella (issue 33, «dopo la riapertura la tab era vuota»)
            if r == .alta || r == .tutte, !(visti.isEmpty && argomenti.isEmpty && mettiFotoNellaTab()) {
                if visti.isEmpty { withAnimation(curva) { _ = richiama() } } else { withAnimation(curva) { apri() } }
            }
            // come la regia (13.9 (34)): con una sezione davanti prima va da parte, poi la tab bassa si apre (già lì e piccola: grande)
            if r == .bassa || r == .tutte { Task { _ = await Regia.condivisa.esegui(["azione": "pagineapri"]) } }
        case .lancia(let q):
            // nella tab alta: la pagina al centro della bassa ci vola dentro. Nella bassa (14.0 (31)): l'ultima scheda arrivata nella 3V
            // torna carta. Detto senza quale con una sola tab aperta: va verso l'altra
            let verso: QualeTab = q == .vista ? (p.su ? .alta : .bassa) : q
            if verso == .bassa { if !Trascina.condiviso.giuAVoce("") { Suoni.errore() }; break }
            guard verso == .alta, p.su, p.lancia() else { Suoni.errore(); break }
        case .sposta(let detto, let verso):
            // 14.0 (31) · «su il meteo» / «giù il meteo»: il nome deve essere di una sezione aperta, se no la frase è per il cervello
            var voce: UUID?
            if !detto.isEmpty {
                guard let v = sezioneAperta(detto) else { return false }
                voce = v.id
            }
            // 14.0 (32) · «manda Occhi nella tab» senza dire quale: nell'altra tab (nella 3V va giù, nella tab bassa va su)
            let su = verso ?? !(voce.map { p.in3V.contains($0) } ?? false)
            if su {
                guard let id = voce, !p.in3V.contains(id) else { Suoni.errore(); break }      // già nella 3V
                if p.su {
                    if !p.lancia(id: id) { Suoni.errore() }
                } else {
                    // la tab bassa non c'è: si apre (con la sezione davanti, prima va dietro), poi la carta vola su
                    Task {
                        _ = await Regia.condivisa.esegui(["azione": "pagineapri"])
                        try? await Task.sleep(for: .milliseconds(380))
                        if !Pagine.condivisa.lancia(id: id) { Suoni.errore() }
                    }
                }
            } else {
                let nome = voce.flatMap { id in Regia.condivisa.pila?.voci.first { $0.id == id }?.sezione.nome } ?? ""
                if !Trascina.condiviso.giuAVoce(nome) { Suoni.errore() }
            }
        // «pagina dopo», «apri questa pagina», «chiudi questa pagina»: solo con la tab bassa aperta; se no la frase è per altro
        // (la pagina web del Browser, il diario) e va avanti
        case .pagina(let passo):
            guard p.su else { return false }
            if !p.sposta(passo) { Suoni.errore() }
        case .paginaApri:
            guard p.su else { return false }
            if !p.apriAlCentro() { Suoni.errore() }
        case .paginaChiudi:
            guard p.su else { return false }
            if !p.chiudiAlCentro() { Suoni.errore() }
        }
        return true
    }

    /// 14 nov · il PIANO in FILO (Piano.swift): un argomento suo, i passi nel loro ordine (fino a 8). Mentre il cervello lavora resta e
    /// torna davanti a ogni passo; finito, è una notifica di 5 secondi (poi si richiama come gli altri).
    func mostraPiano(titolo: String, righe: [RigaFilo], finito: Bool) {
        let nome = "Piano"
        let appare = visti.isEmpty && !vuota
        var a: ArgomentoFilo
        if let i = argomenti.firstIndex(where: { $0.nome == nome }) { a = argomenti.remove(at: i) } else { a = ArgomentoFilo(nome: nome, righe: []) }
        a.righe = Array(righe.prefix(8))
        a.etichetta = "\u{00A0}"                                          // 14 nov (il signore): nessuna scritta, solo i passi
        a.scade = finito ? Date().addingTimeInterval(5) : nil
        a.nascosto = false
        a.nascostoAlle = nil
        // 14 nov (il signore: «non voglio né che saltelli né che si accenda, solo che si spunti»): un passo fatto cambia solo il suo
        // segno (e il tocco di Aptica); niente lampo. Si accende solo il piano appena arrivato (ArgomentoFilo nuovo: aggiornato adesso)
        argomenti.insert(a, at: 0)
        // 14.0 (31): oltre 6 escono le più vecchie già mandate via (da richiamare), mai una che si vede
        while argomenti.count > 6, let i = argomenti.lastIndex(where: { $0.nascosto }) { argomenti.remove(at: i) }
        richiamato = false
        vuota = false
        programma()
        svegli()
        if appare { Suoni.filo() }
    }

    /// 14.0 (26), 8 dic (il signore, 03:30: «fissala» è la tab; la frase di JARVIS fissata nella tab è un bug). La tab sullo schermo
    /// si fissa com'è (vuota, resta vuota anche dopo le cose che arrivano e vanno); sparita (scaduta o chiusa), torna l'ultima cosa
    /// che c'era, fissata; mai aperta: falso, niente tab («Sir, fisso che cosa?»). La cosa aperta nella stessa frase («apri il
    /// meteo e fissalo», `appena`: entrata nel filo meno di 3 s fa, dopo l'ultima della tab) va nella tab fissata, come prima; la
    /// risposta di JARVIS mai.
    func fissaTab(appena c: CosaFilo?) -> Bool {
        let ultimaTab: Date = argomenti.map(\.aggiornato).max() ?? .distantPast
        if let c, c.tipo != "risposta", Date().timeIntervalSince(c.quando) < 3, c.quando > ultimaTab {
            fissa(c)
            return true
        }
        if !visti.isEmpty {
            for k in argomenti.indices where !argomenti[k].nascosto && !argomenti[k].fisso {
                argomenti[k].fisso = true
                argomenti[k].scade = nil
                argomenti[k].giro += 1
            }
            programma()
            svegli()
            Suoni.filo()
            return true
        }
        if vuota {
            vuotaFissa = true
            Suoni.filo()
            return true
        }
        guard let ultima = argomenti.compactMap(\.nascostoAlle).max() else { return false }
        let da = ultima.addingTimeInterval(-0.5)                         // l'ultima tab: quelle sparite insieme per ultime
        for k in argomenti.indices where argomenti[k].nascosto && (argomenti[k].nascostoAlle ?? .distantPast) >= da {
            argomenti[k].nascosto = false
            argomenti[k].nascostoAlle = nil
            argomenti[k].fisso = true
            argomenti[k].scade = nil
            argomenti[k].giro += 1
        }
        richiamato = false
        vuota = false
        programma()
        svegli()
        Suoni.filo()
        return true
    }

    /// 14.0 (26): la tab vuota fissata («fissala» con la tab aperta vuota) resta aperta anche quando le cose arrivate se ne vanno.
    private var vuotaFissa = false
    private func restaVuotaSeFissa() {
        if vuotaFissa, visti.isEmpty { vuota = true }
    }

    /// «Fissalo»: l'argomento di quella cosa resta (se c'è già non si duplica).
    func fissa(_ c: CosaFilo) {
        let nome = Filo.argomento(sezione: c.sezione, titolo: c.titolo)
        if let i = argomenti.firstIndex(where: { $0.nome == nome }) {
            var a = argomenti.remove(at: i)
            a.fisso = true; a.scade = nil; a.nascosto = false; a.nascostoAlle = nil; a.giro += 1; a.aggiornato = Date()
            argomenti.insert(a, at: 0)
            programma()
            svegli()
            Suoni.filo()
            return
        }
        mostra("c:" + c.chiave, titolo: c.titolo, riga: Filo.rigaIntera(c), sezione: c.sezione, fisso: true)
    }

    /// Toglie un dato (`chiave`), o senza chiave l'argomento di cui si parla («toglilo»: la cosa del discorso, se no quello davanti,
    /// se FILO è via l'ultimo mostrato). Vero se c'era.
    @discardableResult
    func togli(_ chiave: String? = nil) -> Bool {
        let eraAperta = aperta
        if let chiave {
            guard let i = argomenti.firstIndex(where: { $0.righe.contains { $0.id == chiave } }) else { return false }
            if argomenti[i].righe.contains(where: { $0.id == chiave && !$0.media.isEmpty }) { chiudiVisore() }   // 14.0 (24)
            argomenti[i].righe.removeAll { $0.id == chiave }
            if argomenti[i].righe.isEmpty { argomenti.remove(at: i) }
            else if !argomenti[i].fisso, !Filo.restaDaSolo(argomenti[i]), argomenti[i].scade == nil {
                argomenti[i].scade = Date().addingTimeInterval(Filo.durata(argomenti[i]))   // non aspetta più niente: torna una notifica
            }
            fineSeVuoto(eraAperta)
            return true
        }
        let delDiscorso = questo.map { Filo.argomento(sezione: $0.sezione, titolo: $0.titolo) }
        guard let nome = argomenti.first(where: { $0.nome == delDiscorso })?.nome ?? visti.first?.nome ?? argomenti.first?.nome else { return false }
        return togliArgomento(nome)
    }

    /// Come si legge una riga: col suo titolo davanti quando non è il nome dell'argomento («A Bea: «Arrivo alle otto.»»).
    static func testo(di r: RigaFilo, in argomento: String) -> String {
        let t = r.titolo.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t.lowercased() != argomento.lowercased() else { return r.riga }
        return t + ": " + r.riga
    }

    /// 20 nov (il signore: «righe in colonna, scorrimento verticale»): un elenco dentro una riga ha le voci una per riga (a capo).
    /// Una voce sola non è un elenco. Vale per ogni argomento; l'agenda resta coi suoi « · ».
    static func voci(_ riga: String) -> [String] {
        riga.replacingOccurrences(of: "\\n", with: "\n")                  // l'a capo scritto per esteso dal cervello vale lo stesso
            .split(whereSeparator: \.isNewline)
            .map { (s: Substring) -> String in s.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// L'elenco su una riga sola (per il cervello e per i registri): le voci separate da « / ».
    static func inLinea(_ riga: String) -> String { voci(riga).joined(separator: " / ") }

    /// La X sulla testata: chiude solo quell'argomento.
    @discardableResult
    func togliArgomento(_ nome: String) -> Bool {
        guard let i = argomenti.firstIndex(where: { $0.nome == nome }) else { return false }
        let eraAperta = aperta
        if argomenti[i].righe.contains(where: { !$0.media.isEmpty }) { chiudiVisore() }    // 14.0 (24): via le foto, via la foto grande
        argomenti.remove(at: i)
        fineSeVuoto(eraAperta)
        return true
    }

    /// «Togli tutto»: quanti argomenti c'erano.
    @discardableResult
    func togliTutti() -> Int {
        let n = argomenti.count
        chiudiVisore()                                                                   // 14.0 (24)
        argomenti.removeAll()
        richiamato = false
        vuota = false
        vuotaFissa = false
        controllo?.cancel()
        pulizia?.cancel()
        riposa?.cancel()
        fuoco = true
        return n
    }

    /// Lo swipe verso sinistra dal bordo destro, nella fascia di FILO: tutto quello che c'era torna, e resta. Senza niente da
    /// riportare (13.8) si apre vuota, con «NESSUNA NOTIFICA». Il valore dice se c'era qualcosa da riportare.
    /// 14.0 (29): `muto` quando la richiama la pagina presa dalla tab bassa (suona all'arrivo, non alla presa).
    @discardableResult
    func richiama(muto: Bool = false) -> Bool {
        if visti.isEmpty && !vuota { Fotogrammi.condiviso.tab("alta") }  // 15.0 (4): la misura della tab che esce
        PalcoIcone.attuale?.ruotaAPosto()
        guard !argomenti.isEmpty else {
            let eraVia = !vuota
            vuota = true
            richiamato = true
            grandeDaLui = true
            controllo?.cancel()
            svegli()
            if eraVia && !muto { Suoni.filo() }
            return false
        }
        vuota = false
        for k in argomenti.indices {
            argomenti[k].nascosto = false
            argomenti[k].nascostoAlle = nil
        }
        richiamato = true
        grandeDaLui = true
        controllo?.cancel()
        svegli()
        if !muto { Suoni.filo() }
        programmaNascondi()                                              // 15.0 (3)
        return true
    }

    /// Lo swipe a destra su FILO: tutto via (resta da richiamare con lo swipe dal bordo; per cancellare c'è la X).
    /// `daLui` (15.0 (3), il signore, 11 dic 02:39–02:40: «se io la tab la nascondo o la chiudo… quando chiudo la sezione non ci
    /// torna»): mandata via da lui (swipe, X, due dita, a voce), le sezioni aperte da lì non sono più legate alla tab alta e con
    /// «Chiudi» si chiudono davvero. Nascosta da sola (i 10 secondi, la carta che non è entrata) restano legate e ci tornano.
    func rimandaVia(daLui: Bool = true) {
        if !visti.isEmpty || vuota { Fotogrammi.condiviso.tab("alta-via") }             // 15.0 (4): la misura della tab che rientra
        nascondi?.cancel()                                                               // 15.0 (3)
        nascondi = nil
        if daLui { MiniSezioni.condivise.dallaTabAlta.removeAll() }
        chiudiVisore()                                                                   // 14.0 (24)
        // 14.0 (36) (scelta B del signore, 10 dic): le schede delle sezioni restano nella 3V, nascoste con lei, e tornano quando la
        // richiama (prima tornavano carte nella tab bassa e sembravano lanciate due volte)
        let ora = Date()
        for k in argomenti.indices where !argomenti[k].nascosto {
            argomenti[k].nascosto = true
            argomenti[k].nascostoAlle = ora
        }
        richiamato = false
        grandeDaLui = false
        vuota = false
        vuotaFissa = false
        controllo?.cancel()
        riposa?.cancel()
        fuoco = true
        programmaPulizia()
    }

    /// Il dito su FILO: le notifiche aspettano e FILO resta a fuoco; finito (anche lo scorrimento), altri 2,8 secondi.
    /// Le fonti sono tre e si sommano: il dito appoggiato (TocchiSchermo, anche fermo, come il pointerdown del mockup), il
    /// trascinamento della scheda e lo scorrimento della lista (che continua anche dopo il dito).
    func toccato(_ sopra: Bool, da fonte: String = "dito") {
        if sopra { fonti.insert(fonte) } else { fonti.remove(fonte) }
        let ora = !fonti.isEmpty
        guard ora != tocco else { return }
        tocco = ora
        if !ora { programmaNascondi() }                                  // 15.0 (3): 10 secondi dall'ultimo tocco
        if ora {
            controllo?.cancel()
            riposa?.cancel()
            fuoco = true
            return
        }
        for k in argomenti.indices where !argomenti[k].fisso && argomenti[k].scade != nil {
            let t = Date().addingTimeInterval(Filo.durata(argomenti[k]))         // 20 nov: un elenco lascia più tempo per leggerlo
            argomenti[k].scade = max(argomenti[k].scade ?? t, t)
        }
        programma()
        svegli()
    }

    /// FILO a fuoco adesso. 14.0 (27), 8 dic (il signore, 05:29: «la tab la devo restringere io, solo con il bottone. Basta che si
    /// restringe in automatico»): non si stringe mai da sola, nemmeno fissata; piccola solo col tasto «riduci» o «riduci la tab».
    private func svegli() {
        fuoco = true
        riposa?.cancel()
    }

    /// Un dito si appoggia sullo schermo (TocchiSchermo, coordinate della finestra). Su FILO: FILO a fuoco e il conto delle
    /// notifiche fermo finché il dito non si alza. Fuori: 14.0 (26), 8 dic (il signore, 03:11: «la tab deve rimanere grande
    /// sempre, qualsiasi cosa che tocco»; 03:21: «e nemmeno quella bassa»): FILO resta com'è.
    func toccoSchermo(_ p: CGPoint) {
        guard !visti.isEmpty || vuota, !daParte, rettScheda.width > 0 else { return }
        if rettTasti.width > 0, TastiTab.Oltre.alta.attorno(rettTasti).contains(p) { return }   // 13.7: i tre tasti fanno solo il loro
        // 23 nov (il signore: «le tab possono rimanere ingrandite entrambe nello stesso istante»): il dito sulla tab bassa (PAGINE)
        // non è «fuori»: FILO resta com'è
        let pagine = Pagine.condivisa
        if pagine.su, pagine.rett.contains(p) { return }
        // 13.9 (22): anche il dito che richiama la tab bassa dal bordo sinistro (la sua fascia) lascia la tab alta com'è
        if !pagine.su, pagine.fascia(pagine.zona()).contains(p) { return }
        if rettScheda.contains(p) {
            if !fuoco { Aptica.click(); grandeDaLui = true }             // 14 nov: si riapre sotto il dito, la selezione fine (13.9 (22): e resta)
            svegliataAlle = fuoco ? nil : Date()                         // era compatta: questo tocco la riapre e basta
            toccato(true, da: "appoggiato")
        }
    }

    /// 13.7 · il tasto «riduci» (il signore, 21 nov 20:22: «come quelli di Apple: uno per farla grande, uno per chiuderla e uno per
    /// ridurla»): la tab compatta, una riga per argomento, subito.
    func riduci() {
        riposa?.cancel()
        guard !visti.isEmpty || vuota else { return }
        grandeDaLui = false
        fuoco = false
    }

    /// 13.7 · il tasto «apri»: la tab intera (poi, come sempre, compatta 2,8 s dopo se nessuno la tocca).
    func apri() {
        guard !visti.isEmpty || vuota else { return }
        grandeDaLui = true
        svegli()
    }

    /// Il tocco che l'ha appena riaperta (era compatta): vero una volta sola, e chi lo riceve non fa niente (come il Dock).
    /// La pressione lunga ha appena fissato: vero una volta sola (entro 0,8 s), e chi lo riceve (la riga, la X) non fa niente.
    func consumaFissa() -> Bool {
        guard let f = fissatoAlle else { return false }
        fissatoAlle = nil
        return Date().timeIntervalSince(f) < 0.8
    }

    func consumaSveglia() -> Bool {
        guard let s = svegliataAlle else { return false }
        svegliataAlle = nil
        return Date().timeIntervalSince(s) < 1.2
    }

    /// 26 dic: il dito corre di lato sulla tab (la manda via, o chiude un argomento): alzandosi sopra una riga non la apre, uno swipe non è un tocco
    /// (visto sull'iPhone virtuale: mandata via la tab, si apriva anche la sezione della riga). Scade da sola: 0,8 s dall'ultimo movimento, 0,25 s
    /// dal dito alzato.
    private var corsaFino = Date.distantPast
    var corsa: Bool { Date() < corsaFino }
    func corre() { corsaFino = Date().addingTimeInterval(0.8) }
    func corsaFinita() { corsaFino = min(corsaFino, Date().addingTimeInterval(0.25)) }

    /// 14 nov: una frase di JARVIS comincia a suonare (Jarvis.suonoIniziato): la riga della tab di cui parla si accende.
    func voceIniziata(_ frase: String) {
        let t = Filo.piega(TagVoce.togli(frase))
        guard t.contains(where: { $0.isLetter }) else { voceOra = nil; return }
        // la durata stimata: circa 68 ms a lettera (la voce di JARVIS), almeno un secondo
        voceOra = VoceOra(testo: t, inizio: Date(), durata: max(1, Double(t.count) * 0.068))
    }

    /// Minuscole, senza accenti: per confrontare quello che dice JARVIS con le righe della tab.
    static func piega(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
    }

    /// Le parole di una riga che JARVIS potrebbe dire («11:30 dentista» → dentista), senza quelle che dice sempre.
    private static let paroleVuote: Set<String> = ["oggi", "domani", "ieri", "stasera", "alle", "dalle", "sono", "anche", "della", "delle",
                                                    "dello", "degli", "nella", "nelle", "questo", "questa", "quello", "quella", "tutto",
                                                    "tutti", "molto", "ancora", "dopo", "prima", "adesso", "sempre", "niente", "nuovi",
                                                    "nuovo", "fra", "minuti", "inviato", "pronto"]

    /// La riga accesa adesso: fra le righe (id, testo), quella la cui parola JARVIS ha appena detto (l'ultima già arrivata).
    static func rigaDetta(_ righe: [(id: String, testo: String)], voce: VoceOra?, ora: Date) -> String? {
        guard let v = voce else { return nil }
        let frase = v.testo as NSString
        let dove = min(1, max(0, ora.timeIntervalSince(v.inizio) / v.durata)) * Double(frase.length)
        var scelta: String?
        var ultima = -1
        for r in righe {
            let parole = piega(r.testo).split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 && !paroleVuote.contains($0) }
            let dette = parole.map { frase.range(of: $0).location }.filter { $0 != NSNotFound }
            guard let k = dette.min(), Double(k) <= dove, k > ultima else { continue }
            ultima = k
            scelta = r.id
        }
        return scelta
    }

    /// 14 nov: gli istanti in cui la riga accesa cambia (la voce arriva alla parola di una riga): la tab si ridisegna proprio allora,
    /// al fotogramma giusto, senza controlli a intervalli.
    static func cambiDetta(_ righe: [(id: String, testo: String)], voce: VoceOra?) -> [Date] {
        guard let v = voce else { return [] }
        let frase = v.testo as NSString
        guard frase.length > 0 else { return [] }
        var istanti: [Date] = []
        for r in righe {
            let parole = piega(r.testo).split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 && !paroleVuote.contains($0) }
            guard let k = parole.map({ frase.range(of: $0).location }).filter({ $0 != NSNotFound }).min() else { continue }
            istanti.append(v.inizio.addingTimeInterval(v.durata * Double(k) / Double(frase.length) + 0.001))
        }
        return istanti.sorted()
    }

    /// Il dito si alza (o il tocco finisce in un altro modo).
    func ditoAlzato() {
        // il tocco che l'ha riaperta vale solo per quel tocco: se non è finito su un tasto, poco dopo non conta più
        if svegliataAlle != nil {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(400))
                self?.svegliataAlle = nil
            }
        }
        if fonti.contains("appoggiato") { toccato(false, da: "appoggiato") }
    }

    private func fineSeVuoto(_ eraAperta: Bool) {
        if visti.isEmpty { richiamato = false }
        restaVuotaSeFissa()
        if eraAperta { restaAccesaVuota() }                     // 14.0 (31): svuotata non va via da sola («NESSUNA NOTIFICA»)
        programma()
        programmaPulizia()
    }

    /// Le notifiche scadute spariscono (restano da richiamare).
    /// 14 nov (il signore: «resta finché ne state parlando»): mentre JARVIS parla le notifiche non scadono; quando ha finito,
    /// ripartono da lì (2,8 s dopo la sua ultima parola), così il dato non sparisce mentre lo sta ancora dicendo.
    private(set) var voce = false
    func jarvisParla(_ si: Bool) {
        guard si != voce else { return }
        voce = si
        if !si {
            for k in argomenti.indices where !argomenti[k].fisso && !argomenti[k].nascosto {
                let fine = Date().addingTimeInterval(Filo.durata(argomenti[k]))   // 20 nov: un elenco resta di più dopo la sua ultima parola
                if let s = argomenti[k].scade, s < fine { argomenti[k].scade = fine }
            }
            voceOra = nil                                                // ha finito: nessuna riga accesa
            programmaNascondi()                                          // 15.0 (3): 10 secondi dalla sua ultima parola
            if fuoco, !visti.isEmpty { svegli() }                        // 14 nov: compatta 2,8 s dopo la sua ultima parola
        }
        programma()
    }

    /// 14 nov: il cervello fissa o sgancia un argomento per nome (la regia, «tab_fissa» / «tab_sgancia»). Falso se non c'è.
    @discardableResult
    func fissa(argomento nome: String, si: Bool) -> Bool {
        guard let i = argomenti.firstIndex(where: { Regia.chiave($0.nome) == Regia.chiave(nome) }) else { return false }
        if argomenti[i].fisso != si { fissaArgomento(argomenti[i].nome) }
        if si, argomenti[i].nascosto { argomenti[i].nascosto = false; argomenti[i].nascostoAlle = nil; svegli() }
        return true
    }

    /// Il nome dell'argomento com'è nella tab, detto dal cervello o da lui («il meteo», «agenda», «Briefing»).
    func nomeArgomento(_ detto: String) -> String? {
        let k = Regia.chiave(detto)
        guard !k.isEmpty else { return nil }
        let nome = Regia.destinazione(detto).map { Filo.argomento(sezione: $0.nome, titolo: $0.nome) }
        return argomenti.first { Regia.chiave($0.nome) == k || ($0.etichetta.map { Regia.chiave($0) == k } ?? false) || $0.nome == nome }?.nome
    }

    /// 14 nov: tenuto premuto col dito, l'argomento si fissa (come «fissalo»); di nuovo, si sgancia.
    func fissaArgomento(_ nome: String) {
        guard let i = argomenti.firstIndex(where: { $0.nome == nome }) else { return }
        fissatoAlle = Date()
        argomenti[i].fisso.toggle()
        // 14.0 (27): sganciate, le foto restano lo stesso (non scadono più); le notifiche tornano a scadere
        argomenti[i].scade = argomenti[i].fisso || Filo.restaDaSolo(argomenti[i]) ? nil : Date().addingTimeInterval(Filo.durata(argomenti[i]))
        argomenti[i].giro += 1
        programma()
        programmaNascondi()                                              // 15.0 (3): fissata resta, sganciata riparte il tempo
        svegli()
    }

    /// 14.0 (31) (il signore, 9 dic 04:25: «rimane lì, punto, lo tolgo io se lo voglio togliere, non deve togliere nulla in automatico
    /// questa tab»): niente nella 3V sparisce più da solo (prima le notifiche scadevano dopo qualche secondo e la tab, vuota, se ne
    /// andava). Restano finché lui non le toglie (swipe a sinistra, «togli il meteo») o non manda via la tab.
    private func programma() {
        controllo?.cancel()
    }

    /// 21 nov (scelta del signore: «le ultime cose mostrate»): gli argomenti spariti non escono più da FILO dopo mezz'ora; lo swipe
    /// dal bordo riporta sempre le ultime cose mostrate. Restano gli ultimi 6 (i più vecchi escono quando ne arriva uno nuovo).
    /// Prima qui partiva la pulizia dei 30 minuti: si ferma quella eventualmente in corso.
    private func programmaPulizia() {
        pulizia?.cancel()
        pulizia = nil
    }

    // MARK: I nomi, il genere, il numero

    /// Il genere e il numero dei nomi con cui il signore chiama le cose: "m", "f", "mp", "fp".
    static let generi: [String: String] = [
        "messaggio": "m", "messaggi": "mp", "meteo": "m", "tempo": "m", "previsione": "f", "brano": "m", "pezzo": "m", "canzone": "f",
        "traccia": "f", "musica": "f", "post": "m", "bozza": "f", "didascalia": "f", "foto": "f", "giornata": "f", "briefing": "m",
        "impegno": "m", "impegni": "mp", "appuntamento": "m", "dentista": "m", "palestra": "f", "cena": "f", "lista": "f", "spesa": "f",
        "profilo": "m", "instagram": "m", "progetto": "m", "piano": "m", "promemoria": "m", "nota": "f", "risposta": "f", "notizia": "f",
        "risultato": "m", "sezione": "f", "mail": "f", "email": "f", "riunione": "f", "agenda": "f",
    ]
    static let sinonimi: [String: String] = ["canzone": "brano", "pezzo": "brano", "traccia": "brano", "musica": "brano", "tempo": "meteo",
                                             "previsione": "meteo", "bozza": "post", "didascalia": "post", "appuntamento": "impegno", "email": "mail"]

    static func gn(_ nome: String) -> (genere: Character, plurale: Bool) {
        let g = generi[nome] ?? "m"
        return (g.first ?? "m", g.count > 1)
    }

    static func ha(_ r: CosaFilo, _ nome: String) -> Bool {
        r.nomi.contains(nome) || sinonimi[nome].map { r.nomi.contains($0) } == true || r.nomi.contains { sinonimi[$0] == nome }
    }

    /// Come si dice una persona: «la mamma», «Bea».
    static func detto(_ nome: String) -> String {
        switch Regia.chiave(nome) {
        case "mamma": return "la mamma"
        case "papa": return "il papà"
        default: return nome
        }
    }

    /// «di Bea», «della mamma»; «a Bea», «alla mamma».
    static func di(_ nome: String) -> String {
        switch Regia.chiave(nome) {
        case "mamma": return "della mamma"
        case "papa": return "del papà"
        default: return "di " + nome
        }
    }
    static func a(_ nome: String) -> String {
        switch Regia.chiave(nome) {
        case "mamma": return "alla mamma"
        case "papa": return "al papà"
        default: return "a " + nome
        }
    }

    /// Il genere di un nome di persona: i nomi in -a sono di donna, tranne quelli di uomo che finiscono in -a.
    static func genere(di nome: String) -> Character {
        let primo = Regia.chiave(String(nome.split(separator: " ").first ?? Substring(nome)))
        if ["mamma", "nonna", "zia", "sorella", "bea", "beatrice"].contains(primo) { return "f" }
        if ["papa", "nonno", "zio", "fratello", "luca", "andrea", "nicola", "mattia", "elia", "enea", "tobia", "battista"].contains(primo) { return "m" }
        let donna = primo.hasSuffix("a") || ["irene", "adele", "rachele", "noemi", "agnese", "beatrice"].contains(primo)
        return donna ? "f" : "m"
    }

    /// La prima frase di un testo (per la riga di un widget).
    static func primaFrase(_ t: String) -> String {
        let pulito = t.replacingOccurrences(of: "\n", with: " ")
        if let r = pulito.range(of: #"[.!?](\s|$)"#, options: .regularExpression) { return String(pulito[..<r.upperBound]).trimmingCharacters(in: .whitespaces) }
        return String(pulito.prefix(120))
    }
}
#endif
