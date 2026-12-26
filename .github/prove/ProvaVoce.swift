// 14 dic 2026 (il signore: «fai le prime due»): le frasi a voce del Workshop provate a ogni controllo di compilazione, sul codice
// vero dell'app. I pezzi (le parole dei comandi, gli schemi, la posizione, i nomi dei progetti, le sezioni, la descrizione di CREA e
// le frasi delle azioni) li prende .github/prove/estrai.py da Regia.swift, ModelloApp.swift e SezioneApp.swift; qui c'è solo l'ordine
// in cui li usa la regia (Regia.subitoUno) e cosa deve succedere. Prima queste frasi le provavo a mano, una volta sola.
import Foundation

@main
struct ProvaVoce {
    nonisolated(unsafe) static var errori = 0
    nonisolated(unsafe) static var prove = 0

    static func controlla(_ frase: String, _ atteso: String, _ avuto: String) {
        prove += 1
        if atteso == avuto { print("✓ «\(frase)» → \(avuto)") } else { print("✗ «\(frase)» → \(avuto) (doveva: \(atteso))"); errori += 1 }
    }

    static func p(_ nome: String, _ tipo: String, _ stato: String = "pronta") -> ProgettoApp {
        ProgettoApp(["id": nome.lowercased().replacingOccurrences(of: " ", with: "-"), "nome": nome, "tipo": tipo, "stato": stato])
    }

    /// I progetti di prova (gli stessi delle prove a mano del 13 dic), messi in ordine come sullo schermo (`gruppi`).
    static let progetti: [ProgettoApp] = {
        let tutti = [p("Rinomina foto", "PROGRAMMA", "notte"), p("Lavori", "APP", "errore"), p("Meteo barca", "APP"), p("Meteo", "APP"),
                     p("Sito Bea", "SITO"), p("Mostra", "SITO"), p("Regali Bea", "NEGOZIO", "notte"), p("Portfolio King Rusto", "PORTFOLIO")]
        return VistaAppProva.gruppi.flatMap { g in tutti.filter { $0.tipo == g.0 } }
    }()
    static var daCostruire: [ProgettoApp] { progetti.filter { $0.inAttesa || $0.inErrore } }

    static func uno(_ trovati: [ProgettoApp], _ verbo: String) -> String {
        trovati.count == 1 ? "\(verbo) \(trovati[0].nome)" : "\(verbo): chiede quale (\(trovati.map(\.nome).joined(separator: ", ")))"
    }

    /// Quello che fa la regia col Workshop davanti (Regia.subitoUno): le azioni nell'ordine, per ognuna le sue frasi.
    static func workshop(_ frase: String) -> String {
        let parole = Regia.paroleComando(frase)
        guard !parole.isEmpty else { return "cervello" }
        for (nome, frasi) in frasiWorkshop {
            for schema in frasi {
                // «ora» e «apri» hanno il valore libero (`solo(se:)`): sono loro solo se il nome detto c'è davvero
                let libero = nome == "ora" || nome == "apri"
                guard let m = Regia.combaciaDove(parole, schema, altro: libero ? [] : nil) else { continue }
                let v = m.valore
                switch nome {
                case "crea":
                    // AzioneRegia «crea»: «costruisci ora Lavori» è «Ora» di un progetto che c'è già (la prossima azione)
                    if let primo = v.split(separator: " ").first.map({ String($0) }), ["ora", "adesso", "subito"].contains(primo),
                       !OfficinaApp.detti(String(v.drop { $0 != " " }), fra: daCostruire).isEmpty { continue }
                    guard let r = VistaAppProva.descrizione(v) else { continue }
                    return "CREA \(r.notte ? "stanotte" : "adesso"): \(r.testo)"
                case "stanotte":
                    return "CREA stanotte: \(v)"
                case "idee":
                    return "IDEE"
                case "ora":
                    let t = OfficinaApp.detti(v, fra: daCostruire)
                    guard !t.isEmpty else { continue }
                    return uno(t, "ORA")
                case "apri":
                    let t = OfficinaApp.detti(v, fra: progetti)
                    guard !t.isEmpty else { continue }
                    if Regia.destinazione(v) != nil { continue }      // «apri la spesa»: la sezione, non un progetto
                    return uno(t, "APRE")
                default:
                    continue
                }
            }
        }
        return "cervello"
    }

    /// 15.0 (35): quello che fa la regia con gli Obiettivi davanti (Regia.subitoUno): le azioni nell'ordine, per ognuna le sue frasi.
    /// «novita» e «apri» hanno il valore libero (`solo(se:)`): sono loro solo se l'obiettivo detto c'è davvero (VoceObiettivi.detto).
    static func obiettivi(_ frase: String, _ lista: [Obiettivo]) -> String {
        let parole = Regia.paroleComando(frase)
        guard !parole.isEmpty else { return "cervello" }
        for (nome, frasi, solo) in frasiObiettivi {
            for schema in frasi {
                guard let m = Regia.combaciaDove(parole, schema, altro: solo ? [] : nil) else { continue }
                guard solo else { return "\(nome.uppercased()): \(m.valore)" }
                guard let o = VoceObiettivi.detto(m.valore, fra: lista) else { continue }
                return "\(nome.uppercased()) \(o.nome)"
            }
        }
        return "cervello"
    }

    static func main() {
        let officina = OfficinaApp()
        officina.progetti = progetti

        print("== «apri …» col Workshop davanti: nomeDetto (prima delle storpiature) e la regia ==")
        let apri: [(String, Bool, String)] = [
            ("Jarvis, apri Lavori", true, "APRE Lavori"), ("apri lavori", true, "APRE Lavori"),
            ("aprimi il progetto Rinomina foto", true, "APRE Rinomina foto"), ("apri Rinomina foto", true, "APRE Rinomina foto"),
            ("apri rinomina", false, "APRE Rinomina foto"), ("apri il portfolio", false, "APRE Portfolio King Rusto"),
            ("apri king rusto", false, "APRE Portfolio King Rusto"), ("apri Bea", false, "cervello"),
            ("apri il sito di Bea", false, "APRE Sito Bea"), ("apri la seconda", false, "APRE Meteo barca"),
            ("apri l'ultima", false, "APRE Rinomina foto"), ("apri il meteo", false, "cervello"), ("apri la spesa", false, "cervello"),
            ("apri l'app", false, "cervello"), ("apri un messaggio per Bea", false, "cervello"), ("apri Spotify", false, "cervello"),
            ("apri mostra", true, "APRE Mostra"), ("apri Meteo barca", true, "APRE Meteo barca"), ("apri il workshop", false, "cervello"),
            ("apri lavoro", false, "APRE Lavori"), ("apri le foto", false, "cervello"), ("apri meteo", false, "cervello"),
            ("apri il sito", false, "APRE: chiede quale (Sito Bea, Mostra)"), ("apri i siti", false, "APRE: chiede quale (Sito Bea, Mostra)"),
            ("apri il programma", false, "APRE Rinomina foto"), ("apri il negozio di Bea", false, "APRE Regali Bea"),
            ("apri il progetto", false, "cervello"), ("aprimi l'app Lavori", true, "APRE Lavori"),
        ]
        for (frase, nome, atteso) in apri {
            controlla(frase + " (nomeDetto)", String(nome), String(officina.nomeDetto(frase)))
            controlla(frase, atteso, workshop(frase))
        }

        print("\n== le altre azioni del Workshop (crea, stanotte, idee, ora) ==")
        let azioni: [(String, String)] = [
            ("crea un sito per la mostra di marzo", "CREA adesso: sito per la mostra di marzo"),
            ("costruisci ora Lavori", "ORA Lavori"), ("costruisci ora Rinomina foto", "ORA Rinomina foto"),
            ("crea ora un sito per la mostra", "CREA adesso: sito per la mostra"),
            ("crea stanotte un negozio per le magliette", "CREA stanotte: negozio per le magliette"),
            ("stanotte creami un portfolio delle sculture", "CREA stanotte: portfolio delle sculture"),
            ("stanotte ho dormito poco", "cervello"), ("stanotte ha piovuto?", "cervello"),
            ("fallo stanotte un gestionale completo", "CREA stanotte: gestionale completo"), ("fallo ora Lavori", "ORA Lavori"),
            // in attesa, nell'ordine dello schermo: Lavori (app), Regali Bea (negozio), Rinomina foto (programma)
            ("fallo ora la seconda", "ORA Regali Bea"), ("costruisci ora la prima", "ORA Lavori"),
            ("costruisci ora Mostra", "cervello"), ("crea", "cervello"), ("costruiscimi adesso", "cervello"),
            ("crea una nota per domani", "CREA adesso: nota per domani"),
            ("creami un'app per le spese di casa", "CREA adesso: app per le spese di casa"),
            ("aprimi il programma", "APRE Rinomina foto"), ("dammi delle idee", "IDEE"), ("costruisci ora", "cervello"),
            ("crea la prima", "cervello"), ("costruisci ora il negozio", "ORA Regali Bea"), ("crea l'ultima", "cervello"),
            ("crea un sito di 2 pagine", "CREA adesso: sito di 2 pagine"),
            ("costruisci adesso un gestionale per il magazzino", "CREA adesso: gestionale per il magazzino"),
        ]
        for (frase, atteso) in azioni { controlla(frase, atteso, workshop(frase)) }

        print("\n== i comandi degli Occhi (ComandoOcchi.riconosci): X-RAY (15.0 (23)) e gli altri ==")
        func occhi(_ c: ComandoOcchi?) -> String {
            switch c {
            case .raggiX(let p)?: return "X-RAY \(p)"
            case .etichette(let v)?: return "ETICHETTE \(v)"
            case .ologramma(let v)?: return "OLOGRAMMA \(v)"
            case .aggancia?: return "AGGANCIA"
            case .cerca?: return "CERCA"
            case .studio?: return "STUDIO"
            case .social?: return "SOCIAL"
            case .aereo(let p, _)?: return p
            case nil: return "cervello"
            }
        }
        let comandiOcchi: [(String, String)] = [
            // 15.0 (30) (il signore, 17 dic: «la prima fotocamera in uso deve essere quella posteriore, sia come comando fisico che
            // vocale»): di base il CORPO; il SELFIE solo se chiesto
            ("Jarvis, X-ray", "X-RAY CORPO"), ("X-ray", "X-RAY CORPO"), ("Jarvis, X-ray del corpo", "X-RAY CORPO"),
            ("Jarvis, spegni i raggi X", "X-RAY OFF"), ("raggi x", "X-RAY CORPO"), ("fammi i raggi x", "X-RAY CORPO"),
            ("ics rei", "X-RAY CORPO"), ("xray corpo intero", "X-RAY CORPO"), ("togli i raggi x", "X-RAY OFF"), ("basta x ray", "X-RAY OFF"),
            ("Jarvis, accendi i raggi X sul corpo", "X-RAY CORPO"), ("guardami ai raggi x", "X-RAY SELFIE"), ("x ray off", "X-RAY OFF"),
            ("Jarvis, X-ray selfie", "X-RAY SELFIE"), ("raggi x sul viso", "X-RAY SELFIE"), ("fammi i raggi x della faccia", "X-RAY SELFIE"),
            ("raggi x della testa", "X-RAY SELFIE"),
            ("ho fatto i raggi x al ginocchio", "cervello"), ("i raggi x fanno male?", "cervello"), ("cosa sono i raggi x", "cervello"),
            ("mostra le etichette", "ETICHETTE true"), ("togli le etichette", "ETICHETTE false"), ("scansione olografica", "OLOGRAMMA true"),
            ("che aereo è quello?", "AEREO"), ("Jarvis, cerca questo sul web", "CERCA"), ("ciao come stai", "cervello"),
        ]
        for (frase, atteso) in comandiOcchi { controlla(frase, atteso, occhi(ComandoOcchi.riconosci(frase))) }
        // 16 dic (il signore: «gli ho detto apri raggi X e m'ha aperto Studio»): una frase lunga che FINISCE con l'ordine dei raggi X
        // vale per gli Occhi (Jarvis 2: riconosci, poi raggiXInFondo); senza un verbo d'ordine resta al cervello
        let frasiLunghe: [(String, String)] = [
            ("ho messo il nuovo fratellino nella build e funziona gli x ray ok Apri visione raggi X", "X-RAY CORPO"),
            ("perfetto, adesso spegni i raggi x", "X-RAY OFF"), ("dopo ti spiego, intanto apri i raggi x sul corpo", "X-RAY CORPO"),
            ("fammi vedere i raggi x", "X-RAY CORPO"), ("mi hanno fatto i raggi x", "cervello"),
            ("ok adesso fammi vedere i raggi x sul selfie", "X-RAY SELFIE"),
            ("come si fa ad attivare i raggi x", "cervello"), ("non aprire i raggi x", "cervello"),
            ("ho fatto i raggi x al ginocchio", "cervello"), ("i raggi x fanno male?", "cervello"), ("cosa sono i raggi x", "cervello"),
        ]
        for (frase, atteso) in frasiLunghe {
            controlla(frase, atteso, occhi(ComandoOcchi.riconosci(frase) ?? ComandoOcchi.raggiXInFondo(frase)))
        }
        for (c, atteso) in [(ComandoOcchi.raggiX("SELFIE"), "Raggi X sul selfie, Sir."), (ComandoOcchi.raggiX("CORPO"), "Raggi X, Sir."),
                            (ComandoOcchi.raggiX("OFF"), "Raggi X spenti, Sir.")] {
            controlla("risposta \(occhi(c))", atteso, c.risposta ?? "nil")
        }

        print("\n== il lato detto col giro della fotocamera (OcchiAperti.verso): davanti, dietro, o gira e basta ==")
        let lati: [(String, String)] = [
            ("Jarvis, fai un selfie", "davanti"), ("guardami", "davanti"), ("fotocamera davanti", "davanti"), ("inquadrami", "davanti"),
            ("selfie", "davanti"), ("fotocamera dietro", "dietro"), ("camera dietro", "dietro"), ("girati", "gira"),
            ("gira la fotocamera", "gira"), ("cambia fotocamera", "gira"),
        ]
        for (frase, atteso) in lati {
            let v = OcchiAperti.verso(frase)
            controlla(frase, atteso, v == true ? "davanti" : v == false ? "dietro" : "gira")
        }

        // 15.0 (34) (il signore, 19 dic: «non dovevi aprire il browser, dovevi rispondere»): la ricerca video è un ordine solo se la
        // frase comincia con la richiesta; un discorso che più avanti contiene «voglio» e «video» va a JARVIS
        print("\n== la ricerca video a voce (RicercaVideoAVoce): l'ordine all'inizio apre il Browser, il discorso va a JARVIS ==")
        func parole(_ frase: String) -> [String] {                   // come in ComandoVocale.riconosci: minuscole, senza accenti né «Jarvis»
            var t = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
                .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
                .split(separator: " ").map(String.init)
            while let p = t.first, ["ehi", "ok", "hey", "jarvis", "giarvis", "jervis"].contains(p) { t.removeFirst() }
            return t
        }
        let video: [(String, String)] = [
            ("Jarvis, fammi vedere dei video di Daft Punk dal vivo", "VIDEO daft punk dal vivo"), ("cercami i video del Milan", "VIDEO milan"),
            ("mostrami qualche video di gatti su YouTube", "VIDEO gatti"), ("metti un video dei Daft Punk", "VIDEO daft punk"),
            ("voglio vedere dei video di cucina giapponese", "VIDEO cucina giapponese"),
            ("Jarvis, per favore fammi vedere i video del concerto", "VIDEO concerto"), ("fammi un video col flash", "cervello"),
            ("boh, secondo me è diventato un gioco dove io voglio che lo ammetta, e poi ho visto un video su questa cosa", "cervello"),
            ("voglio dirti una cosa, ieri sera ho visto un video bellissimo", "cervello"), ("ho visto un video di gatti", "cervello"),
        ]
        for (frase, atteso) in video {
            controlla(frase, atteso, RicercaVideoAVoce.cosa(parole(frase)).map { "VIDEO \($0)" } ?? "cervello")
        }

        // 15.0 (35) (21 dic, il signore: «Continuiamo OBIETTIVI»): le frasi del mockup e i casi vicini, sugli obiettivi di prova
        print("\n== gli Obiettivi a voce (la regia con gli Obiettivi davanti, VoceObiettivi) ==")
        let listaObi = [Obiettivo(["id": 1, "nome": "Lotti Mac", "cerca": "aste di lotti Mac con chip M", "accesa": true]),
                        Obiettivo(["id": 2, "nome": "Bandi Lombardia", "cerca": "bandi per le imprese in Lombardia", "accesa": true]),
                        Obiettivo(["id": 3, "nome": "ThinkPad T14", "cerca": "un ThinkPad T14 usato", "accesa": false])]
        let frasiObi: [(String, String)] = [
            ("Jarvis, novità sui lotti Mac?", "NOVITA Lotti Mac"), ("novità sui lotti", "NOVITA Lotti Mac"),
            ("ci sono novità sul ThinkPad?", "NOVITA ThinkPad T14"), ("qualche novità sui bandi?", "NOVITA Bandi Lombardia"),
            ("novità sul meteo", "cervello"), ("novità sulle aste", "cervello"), ("novità?", "cervello"),
            ("apri lotti mac", "APRI Lotti Mac"), ("aprimi i bandi", "APRI Bandi Lombardia"), ("apri il ThinkPad", "APRI ThinkPad T14"),
            ("apri il meteo", "cervello"), ("apri gli obiettivi", "cervello"), ("apri la spesa", "cervello"),
            ("crea un obiettivo ogni lunedì cerca bandi in Toscana", "CREA: ogni lunedi cerca bandi in toscana"),
            ("nuovo obiettivo cerca un iPad Pro sotto 400 euro", "CREA: cerca un ipad pro sotto 400 euro"),
            ("crea un obiettivo", "cervello"), ("come va con i lotti?", "cervello"),
        ]
        for (frase, atteso) in frasiObi { controlla(frase, atteso, obiettivi(frase, listaObi)) }
        // VOCE nella pagina: un cambio va a MODIFICA (circa 0,001 $), una domanda ha la risposta dall'elenco (gratis)
        let voceObi: [(String, Bool)] = [
            ("Jarvis, c'è qualcosa di buono?", false), ("Jarvis, alza a 350 euro", true), ("bastano 5 giorni", true),
            ("ogni lunedì alle 9", true), ("tutti i lunedì alle 9", true), ("cerca anche a Torino", true), ("metti sotto 300", true),
            ("sono tutte buone?", false), ("quanto costa il primo?", false), ("dimmi le buone", false), ("grazie", false),
            ("e il secondo quanto costa", false),
        ]
        for (frase, atteso) in voceObi {
            controlla("VOCE «\(frase)»", atteso ? "MODIFICA" : "DOMANDA", VoceObiettivi.cambia(frase) ? "MODIFICA" : "DOMANDA")
        }
        controlla("Obiettivi (sezione)", "Obiettivi", Regia.destinazione("obiettivi")?.nome ?? "nil")
        // 25 dic (debug): spento non «continua a cercare»; con una voce buona, spento o acceso, la frase resta quella
        let vuoto: [String: Any] = ["id": 4, "nome": "Vinili", "cerca": "vinili rari", "giri": 3]
        controlla("ACCESO, niente di buono", "Niente di buono finora, Sir: continuo a cercare.", Obiettivo(vuoto.merging(["accesa": true]) { a, _ in a }).fraseJarvis)
        controlla("SPENTO, niente di buono", "Niente di buono finora, Sir. È spento: non cerco.", Obiettivo(vuoto.merging(["accesa": false]) { a, _ in a }).fraseJarvis)
        controlla("SPENTO, mai partito", "È spento, Sir: non cerco niente.", Obiettivo(["id": 5, "nome": "Vinili", "accesa": false]).fraseJarvis)
        controlla("tutti spenti", "Nessun obiettivo acceso, Sir.", TestiObiettivi.fraseTutti([Obiettivo(["id": 5, "nome": "Vinili", "accesa": false])]))

        // 16.0 (35) · MARK XVI (21 dic, il signore: «aggiungiamo Jarvis che chiama al telefono»): le frasi del mockup e i casi vicini,
        // con l'ora ferma (21 dic 2026, 16:54:20 a Roma) e la frase che JARVIS dice; quello che non è suo va al cervello
        print("\n== le chiamate a voce (ComandoChiamata): chiamami, annulla, il congedo al telefono ==")
        let roma = TimeZone(identifier: "Europe/Rome")!
        var calRoma = Calendar(identifier: .gregorian)
        calRoma.timeZone = roma
        let adesso = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 16, minute: 54, second: 20))!
        func chiamata(_ frase: String) -> String {
            switch ComandoChiamata.capisci(frase, adesso: adesso, fuso: roma) {
            case .chiama(let q, let motivo, let tra)?:
                return ComandoChiamata.frasePresa(q, traMinuti: tra, adesso: adesso, fuso: roma) + (motivo.isEmpty ? "" : " · per \(motivo)")
            case .annulla(let ora, let minuti)?:
                return "ANNULLA " + (ora.map { "\($0)" + (minuti.map { ":" + String(format: "%02d", $0) } ?? "") } ?? "tutte")
            case .annullaTutte?: return "ANNULLA TUTTE"
            case .elenco?: return "ELENCO"
            case .mancaOra?: return "A CHE ORA"
            case nil: return "cervello"
            }
        }
        let frasiChiamata: [(String, String)] = [
            ("Jarvis, chiamami tra un minuto", "La chiamo alle 16:55, Sir."),
            ("Jarvis, chiamami alle 8 per la riunione", "La chiamo domani alle 8:00, Sir. · per la riunione"),
            ("Jarvis, annulla la chiamata delle 8", "ANNULLA 8"),
            ("chiamami tra 10 minuti", "La chiamo alle 17:04, Sir."), ("chiamami fra mezz'ora", "La chiamo alle 17:24, Sir."),
            ("chiamami tra un'ora e mezza", "La chiamo alle 18:24, Sir."), ("telefonami tra un quarto d'ora", "La chiamo alle 17:09, Sir."),
            ("chiamami alle 18:30", "La chiamo oggi alle 18:30, Sir."), ("chiamami alle 8 e mezza di sera", "La chiamo oggi alle 20:30, Sir."),
            ("chiamami stasera alle 9 per Bea", "La chiamo oggi alle 21:00, Sir. · per Bea"),
            ("chiamami domani alle 7 e un quarto", "La chiamo domani alle 7:15, Sir."), ("chiamami dopodomani alle 9", "La chiamo mercoledì alle 9:00, Sir."),
            ("mi chiami alle otto meno un quarto?", "La chiamo domani alle 7:45, Sir."), ("chiamami all'una", "La chiamo domani all'1:00, Sir."),
            ("chiamami a mezzogiorno per il pranzo", "La chiamo domani alle 12:00, Sir. · per il pranzo"),
            ("chiamami alle 8 per favore", "La chiamo domani alle 8:00, Sir."),
            ("chiamami alle 17 per la consegna del lotto, grazie", "La chiamo oggi alle 17:00, Sir. · per la consegna del lotto"),
            ("chiamami per la riunione alle 8", "La chiamo domani alle 8:00, Sir. · per la riunione"),
            ("chiamami", "A CHE ORA"), ("chiamami stasera", "A CHE ORA"), ("chiamami domani per la riunione", "A CHE ORA"), ("chiamami più tardi", "A CHE ORA"),
            ("chiamami dopo", "A CHE ORA"), ("puoi chiamarmi venerdì mattina?", "A CHE ORA"), ("chiamami per favore", "A CHE ORA"),
            ("mi puoi chiamare tra venti minuti?", "La chiamo alle 17:14, Sir."), ("fammi una chiamata alle 9", "La chiamo domani alle 9:00, Sir."),
            ("svegliami con una chiamata alle 7", "La chiamo domani alle 7:00, Sir."), ("fammi una telefonata domani alle 8 per la riunione", "La chiamo domani alle 8:00, Sir. · per la riunione"),
            ("fammi una chiamata a Bea alle 9", "cervello"), ("fammi una chiamata a mezzogiorno", "La chiamo domani alle 12:00, Sir."),
            ("fammi una chiamata", "A CHE ORA"), ("svegliami alle 7", "cervello"),
            ("chiamami quando arrivi", "cervello"), ("chiamami Sir", "cervello"), ("chiamami Alessandro", "cervello"), ("non hai chiamato", "cervello"),
            ("ti ho detto di chiamarmi domani", "cervello"), ("chiama Bea", "cervello"), ("ricordami di chiamare la mamma alle 8", "cervello"),
            ("chiamami un taxi", "cervello"), ("che ore sono?", "cervello"), ("tra un minuto arrivo", "cervello"),
            ("annulla la chiamata", "ANNULLA tutte"), ("cancella la chiamata delle 8 e mezza", "ANNULLA 8:30"),
            ("non chiamarmi alle 8", "ANNULLA 8"), ("annulla il promemoria delle 8", "cervello"), ("annulla la chiamata a Bea", "cervello"),
            ("non chiamarmi più", "ANNULLA tutte"), ("Jarvis, annulla tutte le chiamate", "ANNULLA TUTTE"),
            ("chiamami un taxi alle 8", "cervello"), ("chiamami Bea alle 8", "cervello"),
            ("chiamami, per favore, alle 9", "La chiamo domani alle 9:00, Sir."), ("chiamami esattamente alle 18", "La chiamo oggi alle 18:00, Sir."),
            ("Jarvis chiamami pure tra 5 minuti", "La chiamo alle 16:59, Sir."), ("puoi chiamarmi alle 7?", "La chiamo domani alle 7:00, Sir."),
            ("non chiamare", "cervello"), ("non mi chiamare alle 8", "ANNULLA 8"),
            ("chiamami alle 9 di venerdì", "La chiamo venerdì alle 9:00, Sir."),
            ("chiamami venerdì alle 9", "La chiamo venerdì alle 9:00, Sir."),
            ("chiamami lunedì alle 9", "La chiamo lunedì alle 9:00, Sir."),
            ("chiamami lunedì alle 18", "La chiamo oggi alle 18:00, Sir."),
            ("chiamami martedì sera alle 9 per la cena", "La chiamo domani alle 21:00, Sir. · per la cena"),
            ("chiamami alle 8 per la riunione di lunedì", "La chiamo domani alle 8:00, Sir. · per la riunione di lunedì"),
            ("chiamami per la riunione venerdì alle 9", "La chiamo venerdì alle 9:00, Sir. · per la riunione"),
            ("chiamami per favore alle 9 di venerdì", "La chiamo venerdì alle 9:00, Sir."),
            ("chiamami questa sera alle 9", "La chiamo oggi alle 21:00, Sir."),
            ("chiamami nel pomeriggio alle 5", "La chiamo oggi alle 17:00, Sir."),
            ("chiamami di nuovo alle 18", "La chiamo oggi alle 18:00, Sir."),
            ("chiamami al telefono alle 18", "La chiamo oggi alle 18:00, Sir."),
            ("cancella tutte le chiamate", "ANNULLA TUTTE"),
            ("Jarvis, quando mi chiami?", "ELENCO"), ("quali chiamate ho in programma, Sir?", "ELENCO"), ("quando mi chiama Bea?", "cervello"),
            ("che chiamate ho perso?", "cervello"),
        ]
        for (frase, atteso) in frasiChiamata { controlla(frase, atteso, chiamata(frase)) }
        // 26 dic (il signore: «correggilo con massima competenza»): chi deve chiamare, il «non», l'ora e il giorno giusti
        let frasi26: [(String, String)] = [
            // per un altro: va al messaggio o al cervello, JARVIS non programma niente
            ("scrivi a Matteo di chiamarmi alle 9", "cervello"), ("scrivi a Matteo: chiamami alle 9", "cervello"), ("scrivi a Matteo chiamami alle 9", "cervello"),
            ("manda un messaggio a Bea e dille di chiamarmi alle 9", "cervello"), ("di' a Matteo di chiamarmi alle 9", "cervello"), ("dì a Bea che mi chiami alle 9", "cervello"),
            ("digli di chiamarmi alle 9", "cervello"), ("rispondile che può chiamarmi alle 9", "cervello"), ("rispondi chiamami alle 9", "cervello"),
            ("chiedi a Bea se può chiamarmi alle 9", "cervello"), ("puoi dirle di chiamarmi alle 9?", "cervello"), ("fai sapere a mio padre di chiamarmi alle 9", "cervello"),
            ("ricordami che Matteo deve chiamarmi alle 9", "cervello"), ("il dottore deve chiamarmi alle 9", "cervello"), ("Matteo ha promesso di chiamarmi alle 9", "cervello"),
            ("voglio che Bea mi chiami alle 9", "cervello"), ("ho chiesto al dottore di chiamarmi alle 9", "cervello"), ("scrivi a Matteo di non chiamarmi alle 9", "cervello"),
            ("Bea mi ha scritto chiamami domani", "cervello"), ("perché mi chiami alle 9?", "cervello"), ("dovevi chiamarmi alle 8", "cervello"), ("chiamami per nome", "cervello"),
            // due richieste in una frase: la seconda è per lui
            ("scrivi a Bea che arrivo e chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("aggiungi il latte e ricordati di chiamarmi alle 8", "La chiamo domani alle 8:00, Sir."),
            // il «non»
            ("domani non chiamarmi alle 8", "ANNULLA 8"), ("per favore non chiamarmi alle 8", "ANNULLA 8"), ("no, non chiamarmi alle 8", "ANNULLA 8"), ("alle 8 non chiamarmi", "ANNULLA 8"),
            ("non voglio che mi chiami alle 8", "ANNULLA 8"), ("non mi devi più chiamare alle 8", "ANNULLA 8"), ("evita di chiamarmi alle 8", "ANNULLA 8"), ("è meglio se non mi chiami alle 8", "ANNULLA 8"),
            ("sono sveglio, non serve che mi chiami", "ANNULLA tutte"), ("Bea arriva alle 7, non chiamarmi", "ANNULLA tutte"), ("non chiamarmi, Sir", "cervello"),
            ("non dimenticarti di chiamarmi alle 8", "La chiamo domani alle 8:00, Sir."), ("non ti dimenticare di chiamarmi domani alle 8", "La chiamo domani alle 8:00, Sir."),
            ("non è che mi chiami alle 8?", "La chiamo domani alle 8:00, Sir."), ("non puoi chiamarmi alle 8?", "La chiamo domani alle 8:00, Sir."), ("non puoi chiamarmi alle 8, sono fuori", "ANNULLA 8"),
            ("non adesso, richiamami tra mezz'ora", "La chiamo alle 17:24, Sir."), ("non adesso, chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("non ho sonno, mi chiami alle 9?", "La chiamo domani alle 9:00, Sir."),
            ("non ti preoccupare, chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("se non mi chiami alle 8 non mi sveglio", "La chiamo domani alle 8:00, Sir."),
            // più di un'ora: quella della chiamata
            ("domani ho il treno alle 10, chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("tra un'ora ho la riunione, chiamami alle 18:30", "La chiamo oggi alle 18:30, Sir."),
            ("alle 8 chiamami, che alle 10 ho il treno", "La chiamo domani alle 8:00, Sir."), ("mettimi la sveglia alle 7 e chiamami alle 8", "La chiamo domani alle 8:00, Sir."),
            ("chiamami alle 8, no, alle 9", "La chiamo domani alle 9:00, Sir."), ("annulla la chiamata delle 8, anzi delle 9", "ANNULLA 9"), ("annulla le due chiamate", "ANNULLA TUTTE"),
            // l'ora è di un'altra frase: la chiede
            ("domani alle 9 ho la riunione, chiamami", "A CHE ORA"), ("sono le 5 e ho sonno, chiamami domani", "A CHE ORA"), ("chiamami domani, alle 10 ho il treno", "A CHE ORA"),
            ("ho il treno alle 10, puoi chiamarmi?", "A CHE ORA"), ("Matteo mi aspetta alle 10, chiamami dopo", "A CHE ORA"), ("chiamami un'ora prima della riunione", "A CHE ORA"),
            ("chiamami dopo cena", "A CHE ORA"), ("vado a dormire, chiamami domattina", "A CHE ORA"), ("domani mi chiami?", "A CHE ORA"), ("ricordati di chiamarmi", "A CHE ORA"),
            ("mi chiami?", "cervello"), ("quando arrivi chiamami", "cervello"), ("chiamami dopo che hai finito", "cervello"),
            // le ore a parole
            ("chiamami alle 8 meno dieci", "La chiamo domani alle 7:50, Sir."), ("chiamami alle otto meno 5 minuti", "La chiamo domani alle 7:55, Sir."), ("chiamami alle ore 8", "La chiamo domani alle 8:00, Sir."),
            ("chiamami alle ventuno e quarantadue", "La chiamo oggi alle 21:42, Sir."), ("chiamami alle 11 di notte", "La chiamo oggi alle 23:00, Sir."), ("chiamami per mezzogiorno", "La chiamo domani alle 12:00, Sir."),
            ("chiamami tra un'ora e un quarto", "La chiamo alle 18:09, Sir."), ("chiamami tra due ore e venti", "La chiamo alle 19:14, Sir."), ("chiamami tra tre quarti d'ora", "La chiamo alle 17:39, Sir."),
            ("chiamami tra una mezz'ora", "La chiamo alle 17:24, Sir."), ("chiamami tra un'oretta", "La chiamo alle 17:54, Sir."), ("chiamami tra una decina di minuti", "La chiamo alle 17:04, Sir."),
            ("chiamami tra ventiquattro minuti", "La chiamo alle 17:18, Sir."), ("chiamami tra un paio d'ore", "La chiamo alle 18:54, Sir."),
            // il giorno
            ("chiamami stasera alle 9 che domani devo partire", "La chiamo oggi alle 21:00, Sir."), ("chiamami alle 18 per la riunione di domani", "La chiamo oggi alle 18:00, Sir. · per la riunione"),
            ("domani chiamami alle 8, venerdì ho l'esame", "La chiamo domani alle 8:00, Sir."), ("chiamami oggi alle 8", "La chiamo oggi alle 20:00, Sir."), ("chiamami alle 8 per la cena di stasera", "La chiamo oggi alle 20:00, Sir. · per la cena"),
            ("ieri sera ho fatto tardi, chiamami alle 10", "La chiamo domani alle 10:00, Sir."), ("chiamami alle 7 di mattina, stasera vado a letto presto", "La chiamo domani alle 7:00, Sir."),
            ("chiamami tra due giorni alle 9", "La chiamo mercoledì alle 9:00, Sir."), ("chiamami domani l'altro alle 9", "La chiamo mercoledì alle 9:00, Sir."),
            ("per favore chiamami alle 8 per la riunione", "La chiamo domani alle 8:00, Sir. · per la riunione"), ("chiamami per domani alle 8", "La chiamo domani alle 8:00, Sir."),
            // lo stesso, detto in un altro ordine
            ("domani mi puoi chiamare alle 8?", "La chiamo domani alle 8:00, Sir."), ("svegliami alle 7 con una chiamata", "La chiamo domani alle 7:00, Sir."), ("domani fammi una chiamata alle 9", "La chiamo domani alle 9:00, Sir."),
            ("vorrei che mi chiamassi alle 9", "La chiamo domani alle 9:00, Sir."), ("a che ora mi chiami domani?", "ELENCO"), ("annulla la telefonata delle 8", "ANNULLA 8"), ("annulla la chiamata di mezzogiorno", "ANNULLA 12"),
            ("annulla la chiamata delle 14:30 con Simonetti", "cervello"), ("annulla la chiamata, grazie", "ANNULLA tutte"), ("non chiamarmi, sono in riunione", "ANNULLA tutte"),
        ]
        for (frase, atteso) in frasi26 { controlla(frase, atteso, chiamata(frase)) }
        // a tappeto: quello che si dice prima × come lo si chiede × quando. La risposta giusta la decide l'elenco, non il codice
        func tappeto(_ nome: String, _ frasi: [(String, String)]) {
            let sbagliate = frasi.filter { chiamata($0.0) != $0.1 }
            controlla("a tappeto, \(nome): \(frasi.count) frasi", "tutte giuste", sbagliate.isEmpty ? "tutte giuste" : "\(sbagliate.count) sbagliate, come «\(sbagliate[0].0)» → \(chiamata(sbagliate[0].0))")
        }
        let quandi: [(String, String)] = [("alle 8", "La chiamo domani alle 8:00, Sir."), ("alle 18:30", "La chiamo oggi alle 18:30, Sir."), ("alle 9 di sera", "La chiamo oggi alle 21:00, Sir."),
                                          ("alle 9 meno un quarto", "La chiamo domani alle 8:45, Sir."), ("alle dieci e venti", "La chiamo domani alle 10:20, Sir."), ("domani mattina alle 7", "La chiamo domani alle 7:00, Sir."),
                                          ("stasera alle 9", "La chiamo oggi alle 21:00, Sir."), ("venerdì alle 9", "La chiamo venerdì alle 9:00, Sir."), ("a mezzogiorno", "La chiamo domani alle 12:00, Sir."),
                                          ("tra cinque minuti", "La chiamo alle 16:59, Sir."), ("fra mezz'ora", "La chiamo alle 17:24, Sir."), ("tra un'ora e mezza", "La chiamo alle 18:24, Sir.")]
        let inizi = ["", "Jarvis, ", "per favore ", "buonanotte, ", "vado a dormire, ", "esco a cena, ", "non ho sonno, ", "non ora Jarvis, ", "ho una riunione alle 10, ", "Bea ha chiamato, ", "devo scrivere a Matteo, ",
                     "so che è tardi, ", "non posso parlare, ", "non è tardi, ", "ho detto a Bea che arrivo, ", "ho mandato un messaggio a Bea, ", "ieri sera ho fatto tardi, ", "scrivi a Bea che arrivo e ", "apri il meteo e "]
        let modi = ["chiamami", "telefonami", "richiamami", "puoi chiamarmi", "devi chiamarmi", "mi puoi chiamare", "mi chiami", "ricordati di chiamarmi", "non dimenticarti di chiamarmi", "voglio che mi chiami",
                    "ho bisogno che mi chiami", "fammi una chiamata", "mi raccomando chiamami", "ti va di chiamarmi", "vorrei che mi chiamassi"]
        tappeto("per JARVIS", inizi.flatMap { i in modi.flatMap { m in quandi.map { ("\(i)\(m) \($0.0)", $0.1) } } })
        let altri = ["scrivi a # di chiamarmi", "scrivi a # che può chiamarmi", "scrivi a #: chiamami", "di' a # di chiamarmi", "di' a # che mi chiami", "chiedi a # se può chiamarmi", "rispondi a # che può chiamarmi", "ricorda a # di chiamarmi",
                     "avvisa # di chiamarmi", "ricordami che # deve chiamarmi", "# deve chiamarmi", "# può chiamarmi", "voglio che # mi chiami", "# ha detto di chiamarmi", "digli di chiamarmi", "dille che mi chiami", "# non deve chiamarmi"]
        tappeto("per un altro", ["", "Jarvis, ", "per favore "].flatMap { i in altri.flatMap { a in ["Matteo", "Bea", "mio padre"].flatMap { chi in quandi.map { (i + a.replacingOccurrences(of: "#", with: chi) + " " + $0.0, "cervello") } } } })
        let no = ["non chiamarmi", "non mi chiamare", "non mi chiami", "non voglio che mi chiami", "non serve che mi chiami", "non devi chiamarmi", "non c'è bisogno che mi chiami", "non chiamarmi più", "evita di chiamarmi"]
        tappeto("col non", ["", "Jarvis, ", "no, ", "domani ", "per favore ", "sono già sveglio, "].flatMap { i in no.flatMap { n in [("alle 8", "ANNULLA 8"), ("alle 9 e mezza", "ANNULLA 9:30"), ("alle 8 meno dieci", "ANNULLA 7:50")].map { ("\(i)\(n) \($0.0)", $0.1) } } })
        // 22 dic (approvato dal signore): «alle 3» di pomeriggio è alle 15:00; di notte, o quando le 15 sono passate, come prima
        for (ore, minuti, frase, atteso) in [(14, 0, "chiamami alle 3", "La chiamo oggi alle 15:00, Sir."), (9, 0, "chiamami alle 3", "La chiamo oggi alle 15:00, Sir."),
                                             (2, 0, "chiamami alle 3", "La chiamo oggi alle 3:00, Sir."), (17, 0, "chiamami alle 3", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami oggi alle 3 e mezza", "La chiamo oggi alle 15:30, Sir."), (14, 0, "chiamami alle 3 di notte", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami domani alle 3", "La chiamo domani alle 3:00, Sir."), (14, 0, "chiamami alle 03:00", "La chiamo domani alle 3:00, Sir."),
                                             (12, 30, "chiamami all'una", "La chiamo oggi alle 13:00, Sir."), (14, 0, "chiamami alle 7 meno un quarto", "La chiamo oggi alle 18:45, Sir."),
                                             (14, 0, "chiamami alle 7", "La chiamo domani alle 7:00, Sir."), (14, 0, "chiamami alle 8", "La chiamo domani alle 8:00, Sir."),
                                             (14, 0, "mi puoi chiamare alle 5?", "La chiamo oggi alle 17:00, Sir."), (23, 0, "chiamami alle 3", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami a mezzanotte", "La chiamo domani alle 0:00, Sir."), (14, 0, "chiamami venerdì alle 3", "La chiamo venerdì alle 3:00, Sir."),
                                             (0, 40, "chiamami tra mezz'ora", "La chiamo all'1:10, Sir."), (9, 40, "chiamami tra un'ora", "La chiamo alle 10:40, Sir."),
                                             // 26 dic: di notte «domani» è dopo aver dormito (la regola del cervello); prima delle 6, no
                                             (2, 0, "chiamami domani alle 10", "La chiamo oggi alle 10:00, Sir."), (2, 0, "svegliami domani mattina alle 9 con una chiamata", "La chiamo oggi alle 9:00, Sir."),
                                             (2, 0, "chiamami domani alle 3", "La chiamo domani alle 3:00, Sir."), (7, 0, "chiamami domani alle 10", "La chiamo domani alle 10:00, Sir."),
                                             (11, 0, "chiamami all'una meno un quarto", "La chiamo oggi alle 12:45, Sir."), (9, 0, "chiamami oggi alle 8", "La chiamo oggi alle 20:00, Sir."),
                                             (22, 0, "chiamami stasera all'una", "La chiamo domani all'1:00, Sir."), (22, 0, "chiamami alle 11 di notte", "La chiamo oggi alle 23:00, Sir.")] {
            let ora = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: ore, minute: minuti))!
            var avuto = "nil"
            if case .chiama(let q, _, let tra)? = ComandoChiamata.capisci(frase, adesso: ora, fuso: roma) {
                avuto = ComandoChiamata.frasePresa(q, traMinuti: tra, adesso: ora, fuso: roma)
            }
            controlla("ore \(ore): \(frase)", atteso, avuto)
        }
        // «A che ora, Sir?»: la risposta completa la chiamata; se dice altro, la frase è una frase qualsiasi
        for (sospesa, risposta, atteso) in [("chiamami stasera", "alle 9", "La chiamo oggi alle 21:00, Sir."), ("chiamami domani per la riunione", "otto e mezza", "La chiamo domani alle 8:30, Sir. · per la riunione"),
                                            // 26 dic: anche quando la frase aveva un'ora di un'altra cosa
                                            ("domani alle 9 ho la riunione, chiamami", "alle 8 e mezza", "La chiamo domani alle 8:30, Sir."), ("chiamami dopo cena", "alle 10", "La chiamo oggi alle 22:00, Sir."),
                                            ("domani mi chiami?", "le 8", "La chiamo domani alle 8:00, Sir."), ("chiamami", "dieci minuti", "La chiamo alle 17:04, Sir."), ("non dimenticarti di chiamarmi", "alle 8", "La chiamo domani alle 8:00, Sir."),
                                            ("chiamami", "tra un'ora", "La chiamo alle 17:54, Sir."), ("chiamami", "facciamo alle 8", "La chiamo domani alle 8:00, Sir."),
                                            ("chiamami", "domattina alle 7", "La chiamo domani alle 7:00, Sir."), ("chiamami", "venerdì alle 9", "La chiamo venerdì alle 9:00, Sir."), ("chiamami", "va bene, alle 9", "La chiamo domani alle 9:00, Sir."), ("chiamami", "facciamo alle 9 per l'università", "La chiamo domani alle 9:00, Sir. · per l'università"), ("chiamami", "domani alle 7", "La chiamo domani alle 7:00, Sir."),
                                            ("chiamami", "che tempo fa?", "nil"), ("chiamami", "apri il meteo", "nil"), ("chiamami.", "a mezzogiorno", "La chiamo domani alle 12:00, Sir.")] {
            var avuto = "nil"
            if case .chiama(let q, let motivo, let tra)? = ComandoChiamata.completa(sospesa, con: risposta, adesso: adesso, fuso: roma) {
                avuto = ComandoChiamata.frasePresa(q, traMinuti: tra, adesso: adesso, fuso: roma) + (motivo.isEmpty ? "" : " · per \(motivo)")
            }
            controlla("\(sospesa) → \(risposta)", atteso, avuto)
        }
        let congedi: [(String, Bool)] = [
            ("grazie, Jarvis, a dopo", true), ("ciao", true), ("a dopo", true), ("basta così", true), ("è tutto", true), ("niente, grazie", true),
            ("ok grazie", true), ("perfetto, a dopo", true), ("metti giù", true), ("sì", false), ("no", false), ("tutto bene", false),
            ("va bene", false), ("grazie, e domani che tempo fa?", false), ("a che ora è la riunione?", false),
            ("più giù", false), ("chiudi tutto", false), ("buona serata", true), ("serata", false), ("chiudi", true), ("non chiamare", false),
        ]
        for (frase, atteso) in congedi {
            controlla("AL TELEFONO «\(frase)»", atteso ? "SALUTA" : "ASCOLTA", ComandoChiamata.congedo(frase) ? "SALUTA" : "ASCOLTA")
        }
        let ottoDomani = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 8))!
        let ventiDomani = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 20))!
        let unaDomani = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 1, minute: 10))!
        let annulli: [(String, String)] = [
            (ComandoChiamata.fraseAnnulla(ora: 8, minuti: nil, annullate: [ottoDomani], restano: [], fuso: roma), "Chiamata delle 8:00 annullata, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: 8, minuti: nil, annullate: [], restano: [], fuso: roma), "Non ho una chiamata alle 8, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: 8, minuti: nil, annullate: [ottoDomani, ventiDomani], restano: [], fuso: roma), "Chiamate delle 8:00 e delle 20:00 annullate, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: [], restano: [], fuso: roma), "Non ho chiamate in programma, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: [], restano: [ottoDomani, ventiDomani], fuso: roma),
             "Ne ho due in programma, Sir: alle 8:00 e alle 20:00. Mi dica l'ora di quella da annullare."),
            // 25 dic (debug): l'una di notte
            (ComandoChiamata.fraseAnnulla(ora: 1, minuti: nil, annullate: [unaDomani], restano: [], fuso: roma), "Chiamata dell'1:10 annullata, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: 1, minuti: nil, annullate: [], restano: [], fuso: roma), "Non ho una chiamata all'1, Sir."),
            (ComandoChiamata.fraseAnnulla(ora: nil, minuti: nil, annullate: [unaDomani, ottoDomani], restano: [], fuso: roma), "Chiamate dell'1:10 e delle 8:00 annullate, Sir."),
        ]
        for (avuto, atteso) in annulli { controlla("ANNULLA (la frase)", atteso, avuto) }
        controlla("ELENCO vuoto", "Non ho chiamate in programma, Sir.", ComandoChiamata.fraseElenco([], adesso: adesso, fuso: roma))
        controlla("ELENCO una", "La chiamo domani alle 8:00, Sir, per la riunione.",
                  ComandoChiamata.fraseElenco([(quando: ottoDomani, motivo: "la riunione")], adesso: adesso, fuso: roma))
        controlla("ELENCO due", "Ne ho due in programma, Sir: domani alle 8:00 e domani alle 20:00.",
                  ComandoChiamata.fraseElenco([(quando: ottoDomani, motivo: ""), (quando: ventiDomani, motivo: "")], adesso: adesso, fuso: roma))
        controlla("ELENCO l'una di notte", "Ne ho due in programma, Sir: domani all'1:10 e domani alle 8:00.",
                  ComandoChiamata.fraseElenco([(quando: unaDomani, motivo: ""), (quando: ottoDomani, motivo: "")], adesso: adesso, fuso: roma))
        controlla("la data di jarvis-app", "8:00", ComandoChiamata.data("2026-12-22T07:00:00+00:00").map { ComandoChiamata.oraDetta($0, fuso: roma) } ?? "nil")

        // 22 dic (debug): i comandi generali, le frasi che aprivano la sezione sbagliata e quelle vicine che devono restare uguali
        print("\n== i comandi generali (ComandoDedicato, ComandoOcchi, ComandoVocale): chi prende la frase ==")
        func generale(_ frase: String, _ dentro: Reparto? = nil) -> String {
            if let d = ComandoDedicato.riconosci(frase) { return "\(d)" }
            if let o = ComandoOcchi.riconosci(frase) { return "occhi \(o)" }
            return ComandoVocale.riconosci(frase, dentro: dentro).map { "\($0)" } ?? "cervello"
        }
        let generali: [(String, Reparto?, String)] = [
            ("non aprire il meteo", nil, "cervello"), ("apri il meteo", nil, "meteo"), ("puoi aprire il meteo?", nil, "meteo"),
            ("metti la musica in cucina", nil, "cervello"), ("accendi la luce in cucina", nil, "cervello"), ("apri la cucina", nil, "cucina"),
            ("modalità cucina", nil, "cucina"), ("vai in cucina", nil, "cucina"), ("vai a cucina", nil, "cucina"), ("portami alla cucina", nil, "cucina"), ("cucina", nil, "cucina"),
            ("traduci ciao in inglese", nil, "cervello"), ("traduci questa frase in inglese", nil, "cervello"), ("traduci in inglese", nil, "interprete"),
            ("traduci tutto in inglese", nil, "interprete"), ("interprete spagnolo", nil, "interprete"),
            ("cerca un volo per Ibiza", nil, "cervello"), ("che volo prendo per Ibiza?", nil, "cervello"), ("che aereo è quello?", nil, "occhi aereo"),
            ("guarda l'aereo, per favore", nil, "occhi aereo"), ("trova un volo da Milano a Ibiza", nil, "cervello"),
            ("come ci arrivo coi mezzi", nil, "travel(\"\", \"mezzi\")"), ("come arrivo con i mezzi in Duomo", nil, "travel(\"Duomo\", \"mezzi\")"),
            ("come arrivo in centro", nil, "travel(\"Centro\", \"mezzi\")"), ("guidami lì", nil, "cervello"), ("guidami allo studio", nil, "guida(\"Studio\")"),
            ("apri la mail", .email, "apriMail"), ("apri la mail di Marco", .briefing, "Reparto.email"),
        ]
        for (frase, dentro, atteso) in generali {
            let a = generale(frase, dentro)
            controlla(frase + (dentro.map { " [\($0)]" } ?? ""), atteso, a.contains(atteso) ? atteso : a)
        }

        print("\n== il sì (Regia.eAssenso) ==")
        for (detto, atteso) in [("sì", true), ("va bene", true), ("sì, va bene", true), ("va bene, Jarvis", true), ("va bene così", false), ("bene", false), ("no", false),
                                ("sì, mandalo", true), ("aspetta", false), ("sì ma cambia l'ora", false)] {
            controlla(detto, atteso ? "SÌ" : "no", Regia.eAssenso(detto) ? "SÌ" : "no")
        }

        print("\n== la posizione detta (Regia.ordinale) ==")
        for (detto, atteso) in [("la prima", "1"), ("seconda", "2"), ("3", "3"), ("l'ultima", "-1"), ("la penultima", "-2"), ("lavori", "nil")] {
            controlla(detto, atteso, Regia.ordinale(detto).map { String($0) } ?? "nil")
        }

        print(errori == 0 ? "\nTutte le \(prove) prove della voce superate." : "\n\(errori) prove della voce su \(prove) NON superate.")
        exit(errori == 0 ? 0 : 1)
    }
}
