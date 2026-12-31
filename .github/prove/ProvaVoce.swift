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
        // 30 dic: le chiamate a voce («chiamami alle 8») vengono prima della regia: «chiamami quando è pronta» deve arrivare qui
        if ComandoChiamata.capisci(frase) != nil { return "chiamata" }
        let parole = Regia.paroleComando(frase)
        guard !parole.isEmpty else { return "cervello" }
        for (nome, frasi) in frasiWorkshop {
            for schema in frasi {
                // «ora», «apri», «punto», «prova» e «correggi» hanno il valore libero (`solo(se:)`): sono loro solo se il nome detto c'è davvero
                let libero = ["ora", "apri", "punto", "prova", "correggi"].contains(nome)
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
                case "punto":                                          // 30 dic · il laboratorio
                    let t = OfficinaApp.detti(v, fra: progetti)
                    guard let a = t.first else { continue }
                    return "PUNTO \(a.nome)"
                case "prova", "correggi":
                    let t = OfficinaApp.detti(v, fra: progetti.filter { $0.siApre })
                    guard !t.isEmpty else { continue }
                    return uno(t, nome == "prova" ? "PROVA" : "CORREGGE")
                case "chiama", "non_chiamare":
                    return nome == "chiama" ? "CHIAMA acceso" : "CHIAMA spento"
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

        // 30 dic · il laboratorio: a che punto è, prova, correggi, la telefonata a lavoro finito; e quello che resta agli altri
        print("\n== il laboratorio del Workshop: punto, prova, correggi, chiama, non chiamare ==")
        let laboratorio: [(String, String)] = [
            ("Jarvis, a che punto è Mostra?", "PUNTO Mostra"), ("a che punto è il sito di Bea", "PUNTO Sito Bea"), ("a che punto sei con Lavori?", "PUNTO Lavori"),
            ("com'è messa Mostra?", "PUNTO Mostra"), ("com'è messo il portfolio", "PUNTO Portfolio King Rusto"), ("a che punto è la mail di Pier?", "cervello"),
            ("a che punto è la partita?", "cervello"), ("a che punto siamo?", "cervello"), ("com'è messa la batteria?", "cervello"),
            ("Jarvis, prova Mostra", "PROVA Mostra"), ("riprova Meteo barca", "PROVA Meteo barca"), ("prova il sito di Bea", "PROVA Sito Bea"),
            ("collauda il portfolio", "PROVA Portfolio King Rusto"), ("prova il sito", "PROVA: chiede quale (Sito Bea, Mostra)"),
            // Lavori non è riuscita, Rinomina foto e Regali Bea sono di stanotte: non c'è ancora niente da provare
            ("prova Lavori", "cervello"), ("prova Rinomina foto", "cervello"), ("prova a chiamare Bea", "cervello"), ("prova la chiamata", "cervello"),
            ("prova", "cervello"), ("prova di nuovo", "cervello"), ("riprova", "cervello"), ("riprova più tardi", "cervello"),
            ("Jarvis, correggi Mostra", "CORREGGE Mostra"), ("sistema il sito di Bea", "CORREGGE Sito Bea"), ("aggiusta Meteo barca", "CORREGGE Meteo barca"),
            ("correggi la mail", "cervello"), ("sistema la stanza", "cervello"), ("correggi il testo della mostra di marzo", "cervello"), ("aggiusta il volume", "cervello"),
            ("chiamami quando è pronta", "CHIAMA acceso"), ("Jarvis, chiamami quando è pronta", "CHIAMA acceso"), ("chiamami quando hai finito", "CHIAMA acceso"),
            ("chiamami a lavoro finito", "CHIAMA acceso"), ("Jarvis, non chiamarmi per il Workshop", "CHIAMA spento"),
            ("niente telefonate dal Workshop", "CHIAMA spento"), ("non chiamarmi quando è pronta", "CHIAMA spento"), ("non chiamarmi quando hai finito", "CHIAMA spento"),
            ("niente chiamate dal Workshop", "CHIAMA spento"), ("non chiamarmi a lavoro finito", "CHIAMA spento"), ("non chiamarmi", "chiamata"),   // è delle chiamate in programma
            ("chiamami alle 8", "chiamata"), ("chiamami domani alle 9 per il sito", "chiamata"), ("chiamami tra dieci minuti", "chiamata"),
            ("annulla la chiamata", "chiamata"), ("non chiamarmi alle 8", "chiamata"),
        ]
        for (frase, atteso) in laboratorio { controlla(frase, atteso, workshop(frase)) }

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
            case .cielo?: return "CIELO"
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

        // 29 dic · CIELO (mockup «JARVIS Avvio»): le frasi sul cielo, col cielo spento e col cielo acceso negli Occhi, nell'ordine vero
        // (ComandoDedicato, poi ComandoOcchi). «non CIELO»: la frase resta a chi la prendeva prima (il meteo, la musica, il cervello…)
        print("\n== il cielo negli Occhi (ComandoCielo): cosa prende e cosa lascia agli altri ==")
        func delCielo(_ c: ComandoCielo) -> String {
            func con(_ v: String, _ n: String?) -> String { n.map { v + " " + $0 } ?? v }
            switch c {
            case .elenco(let e): return e.rawValue
            case .passa(let cinese): return cinese ? "passa cinese" : "passa"
            case .dove(let n): return "dove " + n
            case .posizione(let n): return con("posizione", n)
            case .quanto(let n): return con("quanto", n)
            case .mito(let n): return con("mito", n)
            case .senso(let n): return con("senso", n)
            default: return "\(c)"
            }
        }
        func alCielo(_ frase: String, acceso: Bool) -> String {
            ComandoCielo.acceso = acceso
            defer { ComandoCielo.acceso = false }
            if ComandoDedicato.riconosci(frase) != nil { return "non CIELO" }
            if case .cielo(let c, _)? = ComandoOcchi.riconosci(frase) { return "CIELO " + delCielo(c) }
            return "non CIELO"
        }
        let cieloSpento: [(String, String)] = [
            ("Jarvis, che stella è quella?", "CIELO stella"), ("che stella è?", "CIELO stella"), ("che stella è quella lassù?", "CIELO stella"),
            ("Che costellazione è", "CIELO costellazione"), ("quale costellazione sto guardando?", "CIELO costellazione"), ("che pianeta sto guardando?", "CIELO pianeta"),
            ("quale stella sto guardando?", "CIELO stella"), ("che film sto guardando?", "non CIELO"),
            ("che costellazione sto guardando?", "CIELO costellazione"), ("che pianeta è quello?", "CIELO pianeta"), ("che satellite è quello?", "CIELO satellite"),
            ("leggi le stelle", "CIELO apri"), ("guarda il cielo", "CIELO apri"), ("Jarvis, mostrami le stelle", "CIELO apri"), ("apri il cielo", "CIELO apri"),
            ("fammi vedere le costellazioni", "CIELO costellazioni"), ("modalità cielo", "CIELO apri"), ("Cosa si vede stanotte?", "CIELO stanotte"),
            ("cosa c'è in cielo?", "CIELO stanotte"), ("cosa si vede in cielo stasera?", "CIELO stanotte"), ("quali pianeti si vedono stasera?", "CIELO pianeti"),
            ("che satelliti passano stasera?", "CIELO satelliti"), ("che costellazioni ci sono?", "CIELO costellazioni"), ("mostrami i pianeti", "CIELO pianeti"),
            ("mostrami le stelle più luminose", "CIELO stelle"), ("che eventi ci sono in cielo?", "CIELO eventi"),
            ("quando è la prossima eclissi?", "CIELO eventi"), ("eventi astronomici", "CIELO eventi"), ("quando passa la Stazione spaziale?", "CIELO passa"),
            ("a che ora passa Tiangong?", "CIELO passa cinese"), ("quando passa la stazione spaziale cinese?", "CIELO passa cinese"),
            ("dov'è Giove?", "CIELO dove giove"), ("trovami Orione", "CIELO dove orione"), ("Jarvis dov'è la stella polare", "CIELO dove stella polare"),
            ("dove si trova Saturno?", "CIELO dove saturno"), ("dov'è la luna?", "CIELO dove luna"), ("dov'è la costellazione del Leone?", "CIELO dove leone"),
            ("mostrami Cassiopea", "CIELO dove cassiopea"), ("trova il Grande Carro", "CIELO dove grande carro"), ("dov'è il sole?", "CIELO dove sole"),
            ("spegni il cielo", "CIELO spegni"), ("allinea il cielo", "CIELO allinea"), ("calibra la bussola", "CIELO allinea"), ("com'è il cielo?", "non CIELO"),
            ("che cielo c'è domani?", "non CIELO"), ("scansiona il cielo", "non CIELO"), ("che aereo è quello?", "non CIELO"), ("dov'è Bea?", "non CIELO"),
            ("dove va?", "non CIELO"), ("quanto è lontano il ristorante?", "non CIELO"), ("apri il cielo del Meteo", "non CIELO"),
            ("che tempo fa stasera?", "non CIELO"), ("cosa faccio stasera?", "non CIELO"), ("cosa c'è stasera in televisione?", "non CIELO"),
            ("che si vede dalla telecamera?", "non CIELO"), ("mettimi la canzone Luna", "non CIELO"), ("cerca le foto della luna", "non CIELO"),
            ("trova un ristorante a Venere", "non CIELO"), ("chi è Orione?", "non CIELO"), ("raccontami una storia", "non CIELO"), ("che senso ha?", "non CIELO"),
            ("quanto è alto?", "non CIELO"), ("un'altra", "non CIELO"), ("allinea", "non CIELO"), ("chiudi tutto", "non CIELO"),
            ("dov'è il leone d'oro in via Savona?", "non CIELO"), ("cercami i video di Marte", "non CIELO"), ("quando passa il treno?", "non CIELO"),
            ("quando passa il corriere?", "non CIELO"), ("che eventi ci sono?", "non CIELO"), ("mostrami gli eventi", "non CIELO"), ("eventi", "non CIELO"),
            ("posizione", "non CIELO"), ("stelle", "non CIELO"), ("quante stelle ha il ristorante?", "non CIELO"), ("segui il telefono", "non CIELO"),
            ("chiudi la scheda", "non CIELO"), ("dov'è l'acquario di Genova?", "non CIELO"), ("mostrami i pesci", "non CIELO"), ("dov'è il cancro?", "non CIELO"),
            ("mostrami i satelliti", "non CIELO"), ("mostrami il satellite", "non CIELO"), ("dov'è Andromeda?", "non CIELO"), ("dov'è la mia macchina?", "non CIELO"),
            ("trova la bilancia", "non CIELO"), ("cerca Marte", "non CIELO"), ("quanto dista Milano da Roma?", "non CIELO"),
            ("che stella del cinema è quella?", "non CIELO"), ("che senso ha la vita?", "non CIELO"),
            ("ieri sera guardavo le stelle con Bea ed era bellissimo", "non CIELO"), ("dov'è Vega che non la vedo da ieri e devo parlarle?", "non CIELO"),
            ("a che ora passa la stazione il treno?", "non CIELO"), ("cosa si vede stanotte in televisione?", "non CIELO"), ("mostrami la mail di Marte", "non CIELO"),
            ("stasera cosa fanno al cinema?", "non CIELO"), ("quando passa Bea?", "non CIELO"), ("sole", "non CIELO"), ("Giove", "non CIELO"),
            ("domani c'è il sole?", "non CIELO"), ("buona notte", "non CIELO"), ("stanotte", "non CIELO"), ("la luna è bellissima stasera", "non CIELO"),
            ("spegni", "non CIELO"), ("chiudi", "non CIELO"), ("accendi le stelle di Natale", "non CIELO"), ("guarda", "non CIELO"),
        ]
        for (frase, atteso) in cieloSpento { controlla("spento · " + frase, atteso, alCielo(frase, acceso: false)) }
        let cieloAcceso: [(String, String)] = [
            ("quanto è lontana?", "CIELO quanto"), ("Jarvis, quanto è lontano da qui?", "CIELO quanto"), ("a che distanza è?", "CIELO quanto"),
            ("quanto è lontana Vega?", "CIELO quanto vega"), ("quanto dista dalla Terra?", "CIELO quanto"), ("quando tramonta?", "CIELO posizione"),
            ("a che ora tramonta Giove?", "CIELO posizione giove"), ("dov'è?", "CIELO posizione"), ("posizione", "CIELO posizione"),
            ("raccontami il mito", "CIELO mito"), ("raccontami la sua storia", "CIELO mito"), ("raccontami il mito di Orione", "CIELO mito orione"),
            ("mito", "CIELO mito"), ("che senso ha?", "CIELO senso"), ("cosa significa?", "CIELO senso"), ("cosa significa questa costellazione?", "CIELO senso"),
            ("aggancia un'altra stella", "CIELO altra"), ("un'altra", "CIELO altra"), ("mostrami un'altra stella", "CIELO altra"), ("allinea", "CIELO allinea"),
            ("segui il telefono", "CIELO segui"), ("pianeti", "CIELO pianeti"), ("le costellazioni", "CIELO costellazioni"), ("stelle", "CIELO stelle"),
            ("satelliti", "CIELO satelliti"), ("mostrami i satelliti", "CIELO satelliti"), ("eventi", "CIELO eventi"), ("stanotte", "CIELO stanotte"),
            ("Giove", "CIELO dove giove"), ("la Luna", "CIELO dove luna"), ("il Leone", "CIELO dove leone"), ("dov'è il Toro?", "CIELO dove toro"),
            ("chiudi l'elenco", "CIELO chiudi"), ("chiudi il pannello", "CIELO chiudi"), ("cos'è quella?", "CIELO stella"), ("cosa vedi?", "CIELO stella"),
            ("cosa sto guardando?", "CIELO stella"), ("che aereo è quello?", "non CIELO"), ("X-ray", "non CIELO"), ("cerca questo sul web", "non CIELO"),
            ("chiudi", "non CIELO"), ("scatta", "non CIELO"), ("raccontami la storia di Roma", "non CIELO"), ("che senso ha la vita?", "non CIELO"),
            ("quanto dista Milano da Roma?", "non CIELO"), ("dov'è la macchina?", "non CIELO"), ("dov'è Bea?", "non CIELO"), ("che ore sono?", "non CIELO"),
            ("un'altra birra", "non CIELO"), ("mandami un'altra foto", "non CIELO"), ("chiama Matteo", "non CIELO"), ("metti la musica", "non CIELO"),
            ("posizione della macchina", "non CIELO"), ("che tempo fa stanotte?", "non CIELO"), ("stasera piove?", "non CIELO"), ("cosa faccio stasera?", "non CIELO"),
            ("segui Matteo su Instagram", "non CIELO"), ("zoom", "non CIELO"), ("allarga", "non CIELO"), ("fai un selfie", "non CIELO"), ("grazie", "non CIELO"),
            ("ok", "non CIELO"), ("basta", "non CIELO"), ("distanza", "CIELO quanto"),
        ]
        for (frase, atteso) in cieloAcceso { controlla("acceso · " + frase, atteso, alCielo(frase, acceso: true)) }
        // tutte quelle del cielo spento valgono anche a cielo acceso («mostrami le stelle» lì è l'elenco: il cielo è già aperto)
        for (frase, atteso) in cieloSpento where atteso != "non CIELO" {
            controlla("acceso · " + frase, frase.hasSuffix("mostrami le stelle") ? "CIELO stelle" : atteso, alCielo(frase, acceso: true))
        }
        // quelle degli altri comandi degli Occhi restano loro anche col cielo acceso
        ComandoCielo.acceso = true
        for (frase, atteso) in comandiOcchi { controlla("col cielo acceso · " + frase, atteso, occhi(ComandoOcchi.riconosci(frase))) }
        ComandoCielo.acceso = false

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
            racconta(ComandoChiamata.capisci(frase, adesso: adesso, fuso: roma), adesso)
        }
        // quello che ha capito, come testo: la frase di JARVIS, o che cosa annulla e sposta («ANNULLA 8 il 28/12», «SPOSTA 8 → 9:00 il 29/12»)
        func racconta(_ r: ComandoChiamata.Richiesta?, _ adesso: Date) -> String {
            func ore(_ h: Int, _ m: Int?) -> String { "\(h)" + (m.map { ":" + String(format: "%02d", $0) } ?? "") }
            func il(_ d: Date) -> String { "il \(calRoma.component(.day, from: d))/\(calRoma.component(.month, from: d))" }
            func quale(_ q: ComandoChiamata.Quale) -> String {
                var x: [String] = q.ora.map { [ore($0, q.minuti)] } ?? []
                x += q.giorni.map { il($0) } + (q.fissa ? ["fissa"] : []) + q.nei.map { "del \(ComandoChiamata.nomiGiorni[$0])" } + (q.parte.map { [$0] } ?? []) + (q.salta ? ["la prossima"] : [])
                if let p = q.periodo {
                    x.append(p.dal.map { "dal" + String(il($0).dropFirst(2)) } ?? "da adesso")
                    if let n = p.quanti { x.append("per \(n) giorni") }
                    if let d = p.al { x.append("al" + String(il(d).dropFirst(2))) }
                    if p.aperto { x.append("in poi") }
                }
                return x.isEmpty ? "l'unica" : x.joined(separator: " ")
            }
            switch r {
            case .chiama(let q, let motivo, let tra, let conData)?:
                return ComandoChiamata.frasePresa(q, traMinuti: tra, conData: conData, adesso: adesso, fuso: roma) + (motivo.isEmpty ? "" : " · per \(motivo)")
            case .adesso(let motivo)?: return "SUBITO" + (motivo.isEmpty ? "" : " · per \(motivo)")
            case .ogni(let x)?: return ComandoChiamata.fraseFissa(x, adesso: adesso, fuso: roma) + " Dal" + il(x.prima).dropFirst(2) + (x.motivo.isEmpty ? "" : " · per \(x.motivo)")
            case .annulla(let ora, let minuti)?: return "ANNULLA " + (ora.map { ore($0, minuti) } ?? "tutte")
            case .annullaTutte?: return "ANNULLA TUTTE"
            case .togli(let q)?: return "ANNULLA " + quale(q)
            case .sposta(let q, let d)?:
                var x: [String] = d.ora.map { [ore($0, d.minuti)] } ?? []
                if let g = d.giorno { x.append(il(g)) }
                if let n = d.di { x.append((d.verso < 0 ? "-" : "+") + "\(n) minuti") }
                if let n = d.tra { x.append("tra \(n) minuti") }
                return "SPOSTA \(quale(q)) → \(x.joined(separator: " "))"
            case .piu(let x)?:
                let prima = x.compactMap { r -> String? in if case .togli = r { return racconta(r, adesso) } else { return nil } }
                return (prima + [ComandoChiamata.frasePiu(x, adesso: adesso, fuso: roma)]).joined(separator: " · ")
            case .invece(_, let r)?: return "AL SUO POSTO " + racconta(r, adesso)
            case .riprendi(let da)?: return "RIPRENDE" + (da.map { " dal" + String(il($0).dropFirst(2)) } ?? "")
            case .elenco?: return "ELENCO"
            case .mancaOra?: return "A CHE ORA"
            case .no(let perche)?: return "NO: " + perche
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
            ("chiamami lunedì alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."),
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
            ("domani non chiamarmi alle 8", "ANNULLA 8 il 22/12"), ("per favore non chiamarmi alle 8", "ANNULLA 8"), ("no, non chiamarmi alle 8", "ANNULLA 8"), ("alle 8 non chiamarmi", "ANNULLA 8"),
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
        tappeto("col non", ["", "Jarvis, ", "no, ", "domani ", "per favore ", "sono già sveglio, "].flatMap { i in no.flatMap { n in [("alle 8", "ANNULLA 8"), ("alle 9 e mezza", "ANNULLA 9:30"), ("alle 8 meno dieci", "ANNULLA 7:50")].map { ("\(i)\(n) \($0.0)", $0.1 + (i == "domani " ? " il 22/12" : "")) } } })
        // 22 dic (approvato dal signore): «alle 3» di pomeriggio è alle 15:00; di notte, o quando le 15 sono passate, come prima
        for (ore, minuti, frase, atteso) in [(14, 0, "chiamami alle 3", "La chiamo oggi alle 15:00, Sir."), (9, 0, "chiamami alle 3", "La chiamo oggi alle 15:00, Sir."),
                                             (2, 0, "chiamami alle 3", "La chiamo oggi alle 3:00, Sir."), (17, 0, "chiamami alle 3", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami oggi alle 3 e mezza", "La chiamo oggi alle 15:30, Sir."), (14, 0, "chiamami alle 3 di notte", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami domani alle 3", "La chiamo domani alle 3:00, Sir."), (14, 0, "chiamami alle 03:00", "La chiamo domani alle 3:00, Sir."),
                                             (12, 30, "chiamami all'una", "La chiamo oggi alle 13:00, Sir."), (14, 0, "chiamami alle 7 meno un quarto", "La chiamo oggi alle 18:45, Sir."),
                                             (14, 0, "chiamami alle 7", "La chiamo domani alle 7:00, Sir."), (14, 0, "chiamami alle 8", "La chiamo domani alle 8:00, Sir."),
                                             (14, 0, "mi puoi chiamare alle 5?", "La chiamo oggi alle 17:00, Sir."), (23, 0, "chiamami alle 3", "La chiamo domani alle 3:00, Sir."),
                                             (14, 0, "chiamami a mezzanotte", "La chiamo stanotte a mezzanotte, Sir."), (14, 0, "chiamami venerdì alle 3", "La chiamo venerdì alle 3:00, Sir."),
                                             (0, 40, "chiamami tra mezz'ora", "La chiamo all'1:10, Sir."), (9, 40, "chiamami tra un'ora", "La chiamo alle 10:40, Sir."),
                                             // 26 dic: di notte «domani» è dopo aver dormito (la regola del cervello); prima delle 6, no
                                             (2, 0, "chiamami domani alle 10", "La chiamo oggi alle 10:00, Sir."), (2, 0, "svegliami domani mattina alle 9 con una chiamata", "La chiamo oggi alle 9:00, Sir."),
                                             (2, 0, "chiamami domani alle 3", "La chiamo domani alle 3:00, Sir."), (7, 0, "chiamami domani alle 10", "La chiamo domani alle 10:00, Sir."),
                                             (11, 0, "chiamami all'una meno un quarto", "La chiamo oggi alle 12:45, Sir."), (9, 0, "chiamami oggi alle 8", "La chiamo oggi alle 20:00, Sir."),
                                             (22, 0, "chiamami stasera all'una", "La chiamo domani all'1:00, Sir."), (22, 0, "chiamami alle 11 di notte", "La chiamo oggi alle 23:00, Sir.")] {
            let ora = calRoma.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: ore, minute: minuti))!
            controlla("ore \(ore): \(frase)", atteso, racconta(ComandoChiamata.capisci(frase, adesso: ora, fuso: roma), ora))
        }
        // «A che ora, Sir?»: la risposta completa la chiamata; se dice altro, la frase è una frase qualsiasi
        for (sospesa, risposta, atteso) in [("chiamami stasera", "alle 9", "La chiamo oggi alle 21:00, Sir."), ("chiamami domani per la riunione", "otto e mezza", "La chiamo domani alle 8:30, Sir. · per la riunione"),
                                            // 26 dic: anche quando la frase aveva un'ora di un'altra cosa
                                            ("domani alle 9 ho la riunione, chiamami", "alle 8 e mezza", "La chiamo domani alle 8:30, Sir."), ("chiamami dopo cena", "alle 10", "La chiamo oggi alle 22:00, Sir."),
                                            ("domani mi chiami?", "le 8", "La chiamo domani alle 8:00, Sir."), ("chiamami", "dieci minuti", "La chiamo alle 17:04, Sir."), ("non dimenticarti di chiamarmi", "alle 8", "La chiamo domani alle 8:00, Sir."),
                                            ("chiamami", "tra un'ora", "La chiamo alle 17:54, Sir."), ("chiamami", "facciamo alle 8", "La chiamo domani alle 8:00, Sir."),
                                            ("chiamami", "domattina alle 7", "La chiamo domani alle 7:00, Sir."), ("chiamami", "venerdì alle 9", "La chiamo venerdì alle 9:00, Sir."), ("chiamami", "va bene, alle 9", "La chiamo domani alle 9:00, Sir."), ("chiamami", "facciamo alle 9 per l'università", "La chiamo domani alle 9:00, Sir. · per l'università"), ("chiamami", "domani alle 7", "La chiamo domani alle 7:00, Sir."),
                                            ("chiamami", "che tempo fa?", "nil"), ("chiamami", "apri il meteo", "nil"), ("chiamami.", "a mezzogiorno", "La chiamo domani alle 12:00, Sir.")] {
            let avuto = racconta(ComandoChiamata.completa(sospesa, con: risposta, adesso: adesso, fuso: roma), adesso)
            controlla("\(sospesa) → \(risposta)", atteso, avuto == "cervello" ? "nil" : avuto)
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
        func alle(_ giorno: Int, _ ora: Int, _ minuti: Int = 0, mese: Int = 12) -> Date { calRoma.date(from: DateComponents(year: mese == 12 ? 2026 : 2027, month: mese, day: giorno, hour: ora, minute: minuti))! }
        typealias Una = ComandoChiamata.InProgramma
        let ottoDomani = Una(id: 1, quando: alle(22, 8)), ventiDomani = Una(id: 2, quando: alle(22, 20)), unaDomani = Una(id: 3, quando: alle(22, 1, 10))
        let mattina = Una(id: 4, quando: alle(22, 8), giorni: [0, 1, 2, 3, 4, 5, 6]), lunedi = Una(id: 5, quando: alle(28, 9), motivo: "la riunione"), feriali = Una(id: 6, quando: alle(22, 8), giorni: [1, 2, 3, 4, 5])
        func annullo(_ ora: Int?, _ via: [Una], _ restano: [Una] = []) -> String { ComandoChiamata.fraseAnnulla(ora: ora, minuti: nil, annullate: via, restano: restano, adesso: adesso, fuso: roma) }
        let annulli: [(String, String)] = [
            (annullo(8, [ottoDomani]), "Chiamata delle 8:00 annullata, Sir."),
            (annullo(8, []), "Non ho una chiamata alle 8, Sir."),
            (annullo(8, [ottoDomani, ventiDomani]), "Chiamate delle 8:00 e delle 20:00 annullate, Sir."),
            (annullo(nil, []), "Non ho chiamate in programma, Sir."),
            // 26 dic: dice anche il giorno (due chiamate alle 8 di giorni diversi erano uguali) e aspetta la risposta
            (annullo(nil, [], [ottoDomani, ventiDomani]), "Ne ho due in programma, Sir: domani alle 8:00 e domani alle 20:00. Quale annullo?"),
            // 25 dic (debug): l'una di notte
            (annullo(1, [unaDomani]), "Chiamata dell'1:10 annullata, Sir."),
            (annullo(1, []), "Non ho una chiamata all'1, Sir."),
            (annullo(nil, [unaDomani, ottoDomani]), "Chiamate dell'1:10 e delle 8:00 annullate, Sir."),
            // 26 dic: di un altro giorno, e quelle fisse
            (annullo(9, [lunedi]), "Chiamata di lunedì 28 dicembre alle 9:00 annullata, Sir."),
            (annullo(8, [mattina]), "Annullata, Sir: non la chiamo più ogni mattina alle 8:00."),
            (annullo(nil, [mattina, ventiDomani]), "Annullate, Sir: ogni mattina alle 8:00 e domani alle 20:00."),
        ]
        for (avuto, atteso) in annulli { controlla("ANNULLA (la frase)", atteso, avuto) }
        func elenco(_ x: [Una]) -> String { ComandoChiamata.fraseElenco(x, adesso: adesso, fuso: roma) }
        controlla("ELENCO vuoto", "Non ho chiamate in programma, Sir.", elenco([]))
        controlla("ELENCO una", "La chiamo domani alle 8:00, Sir, per la riunione.", elenco([Una(id: 1, quando: alle(22, 8), motivo: "la riunione")]))
        controlla("ELENCO due", "Ne ho due in programma, Sir: domani alle 8:00 e domani alle 20:00.", elenco([ottoDomani, ventiDomani]))
        controlla("ELENCO l'una di notte", "Ne ho due in programma, Sir: domani all'1:10 e domani alle 8:00.", elenco([unaDomani, ottoDomani]))
        controlla("ELENCO una fissa", "La chiamo ogni mattina alle 8:00, Sir, per la riunione.", elenco([Una(id: 4, quando: alle(22, 8), motivo: "la riunione", giorni: [0, 1, 2, 3, 4, 5, 6])]))
        controlla("ELENCO una fissa che domani salta", "La chiamo ogni mattina alle 8:00, Sir, da mercoledì.", elenco([Una(id: 4, quando: alle(23, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-22"])]))
        controlla("ELENCO una fissa fino al 31", "La chiamo dal lunedì al venerdì alle 8:00, Sir, fino a giovedì 31 dicembre.", elenco([Una(id: 6, quando: alle(22, 8), giorni: [1, 2, 3, 4, 5], fino: "2026-12-31")]))
        controlla("ELENCO due, una fissa", "Ne ho due in programma, Sir: ogni mattina alle 8:00 e lunedì 28 dicembre alle 9:00.", elenco([mattina, lunedi]))
        controlla("IMPOSTAZIONI", "Domani 8:00 | Lunedì 28 dicembre 9:00 · la riunione | Ogni mattina 8:00 | Dal lunedì al venerdì 8:00",
                  [ottoDomani, lunedi, mattina, feriali].map { ComandoChiamata.riga($0, adesso: adesso, fuso: roma) }.joined(separator: " | "))

        // 26 dic (il signore: «falle tutte»): «chiamami adesso», «ogni mattina alle 8», una data, «sposta la chiamata»
        print("\n== le chiamate: adesso, ogni mattina, una data, sposta ==")
        let nonSa = "NO: " + ComandoChiamata.ripetereNonSo
        let nuove: [(String, String)] = [
            // adesso
            ("Jarvis, chiamami adesso", "SUBITO"), ("mi chiami subito?", "SUBITO"), ("chiamami adesso per la riunione", "SUBITO · per la riunione"), ("chiamami subito, alle 11 ho la riunione", "SUBITO"), ("ok, ora chiamami", "SUBITO"),
            ("fammi uno squillo adesso", "SUBITO"), ("chiamami appena puoi", "SUBITO"), ("chiamami ora che ho finito", "SUBITO"), ("chiamami subito alle 18", "La chiamo oggi alle 18:00, Sir."),
            ("chiamami subito dopo la riunione", "A CHE ORA"), ("non adesso, chiamami dopo", "A CHE ORA"), ("chiamami subito un taxi", "cervello"), ("chiamami adesso Bea", "cervello"), ("da adesso chiamami capo", "cervello"),
            ("da ora in poi chiamami Sir", "cervello"), ("scrivi a Bea: chiamami adesso", "cervello"), ("digli di chiamarmi subito", "cervello"), ("perché mi chiami adesso?", "cervello"), ("chiama subito Bea", "cervello"),
            // ogni mattina
            ("Jarvis, chiamami ogni mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("chiamami tutte le mattine alle 7 e mezza", "La chiamo ogni mattina alle 7:30, Sir. Dal 22/12"),
            ("alle 8 chiamami tutti i giorni", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("chiamami la mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("svegliami ogni mattina alle 7 con una chiamata", "La chiamo ogni mattina alle 7:00, Sir. Dal 22/12"),
            ("chiamami ogni sera alle 10", "La chiamo ogni sera alle 22:00, Sir. Dal 21/12"), ("chiamami ogni giorno alle 3", "La chiamo ogni giorno alle 15:00, Sir. Dal 22/12"), ("chiamami ogni lunedì alle 9 per la palestra", "La chiamo ogni lunedì alle 9:00, Sir. Dal 28/12 · per la palestra"),
            ("chiamami il lunedì alle 9", "La chiamo ogni lunedì alle 9:00, Sir. Dal 28/12"), ("chiamami ogni lunedì, mercoledì e venerdì alle 7", "La chiamo ogni lunedì, mercoledì e venerdì alle 7:00, Sir. Dal 23/12"),
            ("chiamami dal lunedì al venerdì alle 8", "La chiamo dal lunedì al venerdì alle 8:00, Sir. Dal 22/12"), ("chiamami nei giorni feriali alle 8", "La chiamo dal lunedì al venerdì alle 8:00, Sir. Dal 22/12"),
            ("chiamami tutti i giorni alle 8 tranne sabato e domenica", "La chiamo dal lunedì al venerdì alle 8:00, Sir. Dal 22/12"), ("chiamami ogni giorno tranne la domenica alle 8", "La chiamo ogni giorno tranne la domenica alle 8:00, Sir. Dal 22/12"),
            ("chiamami ogni weekend alle 10", "La chiamo ogni sabato e domenica alle 10:00, Sir. Dal 26/12"), ("chiamami ogni settimana il lunedì alle 9", "La chiamo ogni lunedì alle 9:00, Sir. Dal 28/12"),
            ("dal 7 gennaio chiamami ogni mattina alle 7", "La chiamo ogni mattina alle 7:00, Sir, da giovedì 7 gennaio. Dal 7/1"), ("chiamami ogni mattina alle 8 fino a giovedì", "La chiamo ogni mattina alle 8:00, Sir, fino a giovedì. Dal 22/12"),
            ("chiamami dal 2 al 6 gennaio alle 9", "La chiamo ogni mattina alle 9:00, Sir, da sabato 2 gennaio fino a mercoledì 6 gennaio. Dal 2/1"), ("da domani chiamami alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"),
            ("chiamami alle 8 per tre giorni", "La chiamo ogni mattina alle 8:00, Sir, fino a giovedì. Dal 22/12"), ("chiamami ogni venerdì a mezzanotte", "La chiamo ogni venerdì a mezzanotte, Sir. Dal 26/12"),
            ("chiamami ogni mattina", "A CHE ORA"), ("chiamami ogni ora", nonSa), ("chiamami ogni due settimane alle 9", nonSa), ("chiamami il 28 di ogni mese alle 9", nonSa), ("chiamami un giorno sì e uno no alle 8", nonSa),
            ("ogni mattina mi sveglio tardi, chiamami alle 10", "La chiamo domani alle 10:00, Sir."), ("ogni lunedì ho palestra, domani chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("il venerdì ho palestra, chiamami alle 8", "La chiamo venerdì alle 8:00, Sir."),
            ("Matteo deve chiamarmi ogni lunedì alle 9", "cervello"), ("chiamami ogni volta che piove", "cervello"), ("chiamami tutti i clienti", "cervello"), ("Bea mi chiama ogni mattina alle 8", "cervello"),
            // una data
            ("Jarvis, chiamami il 28 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."), ("il 28 chiamami alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."), ("chiamami il 28 dicembre alle 9 per la visita", "La chiamo lunedì 28 dicembre alle 9:00, Sir. · per la visita"),
            ("chiamami per la visita il 28 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir. · per la visita"), ("chiamami lunedì 28 sera alle 9", "La chiamo lunedì 28 dicembre alle 21:00, Sir."), ("chiamami il 28/12 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."),
            ("chiamami il 3 gennaio alle 10", "La chiamo domenica 3 gennaio alle 10:00, Sir."), ("chiamami l'8 alle 9", "La chiamo venerdì 8 gennaio alle 9:00, Sir."), ("chiamami il primo gennaio alle 11", "La chiamo venerdì primo gennaio alle 11:00, Sir."),
            ("chiamami il 22 alle 9", "La chiamo domani alle 9:00, Sir."), ("chiamami il 31 a mezzanotte", "La chiamo giovedì 31 dicembre a mezzanotte, Sir."), ("chiamami a mezzanotte di Capodanno", "La chiamo giovedì 31 dicembre a mezzanotte, Sir."),
            ("chiamami a Natale alle 10", "La chiamo venerdì 25 dicembre alle 10:00, Sir."), ("chiamami il 20 dicembre alle 9", "La chiamo lunedì 20 dicembre 2027 alle 9:00, Sir."), ("chiamami tra una settimana alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."),
            ("chiamami tra dieci giorni alle 9", "La chiamo giovedì 31 dicembre alle 9:00, Sir."), ("chiamami mercoledì della prossima settimana alle 9", "La chiamo mercoledì 30 dicembre alle 9:00, Sir."), ("chiamami il prossimo venerdì alle 9", "La chiamo venerdì alle 9:00, Sir."),
            ("il 28 ho la visita alle 10, chiamami alle 8", "La chiamo lunedì 28 dicembre alle 8:00, Sir."), ("chiamami alle 8 per la visita del 28", "La chiamo domani alle 8:00, Sir. · per la visita del 28"), ("chiamami sabato 2 alle 9", "La chiamo sabato 2 gennaio alle 9:00, Sir."),
            ("chiamami il 28", "A CHE ORA"), ("mi chiami il 28?", "A CHE ORA"), ("chiamami il 31 febbraio alle 9", "NO: Il 31 febbraio non esiste, Sir."), ("chiamami il 28 dicembre 2025 alle 9", "NO: Quel giorno è già passato, Sir."),
            ("prendo il 14 alle 8, chiamami alle 7", "La chiamo domani alle 7:00, Sir."), ("c'è il 20% di sconto, chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("scrivi a Matteo di chiamarmi il 28 alle 9", "cervello"), ("chiamami il dottore il 28 alle 9", "cervello"), ("chiamami il 118", "cervello"),
            // sposta
            ("Jarvis, sposta la chiamata alle 9", "SPOSTA l'unica → 9:00"), ("sposta la chiamata delle 8 alle 9 e mezza", "SPOSTA 8 → 9:30"), ("sposta la chiamata di domani alle 9", "SPOSTA il 22/12 → 9:00"), ("sposta la chiamata di domani alle 8 alle 9", "SPOSTA 8 il 22/12 → 9:00"),
            ("sposta la chiamata delle 8 a lunedì", "SPOSTA 8 → il 28/12"), ("sposta la chiamata da lunedì a martedì", "SPOSTA il 28/12 → il 22/12"), ("sposta la chiamata da mercoledì a venerdì", "SPOSTA il 23/12 → il 25/12"), ("sposta la chiamata al 28 alle 10", "SPOSTA l'unica → 10:00 il 28/12"), ("rimanda la chiamata a domani", "SPOSTA l'unica → il 22/12"),
            ("sposta la chiamata di mezz'ora", "SPOSTA l'unica → +30 minuti"), ("anticipa la chiamata di dieci minuti", "SPOSTA l'unica → -10 minuti"), ("sposta la chiamata un'ora prima", "SPOSTA l'unica → -60 minuti"), ("sposta la chiamata tra un'ora", "SPOSTA l'unica → tra 60 minuti"),
            ("sposta la chiamata di ogni mattina alle 9", "SPOSTA fissa mattina → 9:00"), ("la chiamata delle 8 spostala alle 9", "SPOSTA 8 → 9:00"), ("puoi spostare la chiamata alle 9?", "SPOSTA l'unica → 9:00"), ("cambia l'ora della chiamata alle 9", "SPOSTA l'unica → 9:00"),
            ("chiamami alle 9 invece che alle 8", "SPOSTA 8 → 9:00"), ("invece di chiamarmi alle 8, chiamami alle 9", "SPOSTA 8 → 9:00"), ("domani non chiamarmi alle 8 ma alle 9", "SPOSTA 8 il 22/12 → 9:00"), ("sposta la chiamata", "A CHE ORA"),
            ("sposta la chiamata con Simonetti alle 15", "cervello"), ("scrivi a Matteo di spostare la chiamata alle 9", "cervello"), ("Matteo ha spostato la chiamata alle 9", "cervello"), ("sposta la riunione alle 9", "cervello"), ("sposta la tab a sinistra", "cervello"),
            // annullare un giorno solo, o tutte le mattine
            ("domani non chiamarmi", "ANNULLA il 22/12"), ("sabato e domenica non chiamarmi", "ANNULLA il 26/12 il 27/12"), ("domani dormo, non chiamarmi", "ANNULLA il 22/12"), ("annulla la chiamata del 28", "ANNULLA il 28/12"), ("salta la chiamata di domani", "ANNULLA il 22/12"),
            ("domani niente chiamata", "ANNULLA il 22/12"), ("salta la chiamata", "ANNULLA la prossima"), ("annulla la chiamata di ogni mattina", "ANNULLA fissa mattina"), ("annulla la chiamata del lunedì", "ANNULLA fissa del lunedì"), ("non chiamarmi più la mattina", "ANNULLA mattina"),
            ("annulla la chiamata delle 8 di sera", "ANNULLA 20"), ("fino a lunedì non chiamarmi", "ANNULLA da adesso al 27/12"), ("scrivi a Matteo: annulla la chiamata delle 8", "cervello"), ("annulla la chiamata di domani con Simonetti", "cervello"),
            // trovati rileggendo il codice
            ("il 28 dicembre 2025 ho cambiato casa, chiamami alle 8", "La chiamo domani alle 8:00, Sir."), ("chiamami il dottore della prossima settimana", "cervello"), ("chiamami la prossima settimana", "NO: In quale giorno, Sir? Mi dica per esempio: lunedì alle 9."),
            ("chiamami ogni mattina alle 8 dal 28 dicembre 2028", "NO: " + ComandoChiamata.troppoLontano), ("chiamami lunedì a mezzanotte", "La chiamo stanotte a mezzanotte, Sir."), ("sarai il primo a chiamarmi", "cervello"), ("chiamami alle 9 e non alle 8", "SPOSTA 8 → 9:00"), ("chiamami alle 9 e non farmi fare tardi", "La chiamo domani alle 9:00, Sir."),
            ("chiamami ogni mattina alle 9 invece che alle 8", "SPOSTA 8 fissa → 9:00"), ("annulla le due chiamate di domani", "ANNULLA il 22/12"), ("annulla tutte le chiamate tranne quella delle 8", "NO: Non so annullarle tutte tranne una, Sir: mi dica quale annullare."),
        ]
        for (frase, atteso) in nuove { controlla(frase, atteso, chiamata(frase)) }
        // «A che ora, Sir?», con le risposte nuove
        for (sospesa, risposta, atteso) in [("chiamami", "adesso", "SUBITO"), ("chiamami per la riunione", "anche subito", "SUBITO · per la riunione"), ("chiamami", "il 28 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."), ("chiamami il 28", "alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."),
                                            ("chiamami ogni mattina", "alle 7 e mezza", "La chiamo ogni mattina alle 7:30, Sir. Dal 22/12"), ("chiamami", "ogni mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("sposta la chiamata", "alle 9", "SPOSTA l'unica → 9:00"),
                                            ("sposta la chiamata delle 8", "a domani", "SPOSTA 8 → il 22/12"), ("rimanda la chiamata", "di mezz'ora", "SPOSTA l'unica → +30 minuti"), ("sposta la chiamata", "9 e mezza", "SPOSTA l'unica → 9:30"), ("sposta la chiamata", "che tempo fa?", "nil")] {
            let avuto = racconta(ComandoChiamata.completa(sospesa, con: risposta, adesso: adesso, fuso: roma), adesso)
            controlla("\(sospesa) → \(risposta)", atteso, avuto == "cervello" ? "nil" : avuto)
        }
        // subito dopo «La chiamo domani alle 8:00, Sir.», e dopo «Quale annullo?», «Quale sposto?»
        for (risposta, atteso) in [("no, alle 9", "SPOSTA l'unica → 9:00"), ("anzi, facciamo alle 9 e mezza", "SPOSTA l'unica → 9:30"), ("no, chiamami alle 9", "SPOSTA l'unica → 9:00 il 22/12"), ("spostala a venerdì", "SPOSTA l'unica → il 25/12"), ("anticipala di un quarto d'ora", "SPOSTA l'unica → -15 minuti"),
                                   ("annullala", "ANNULLA l'unica"), ("lascia stare", "ANNULLA l'unica"), ("togli quella delle 8", "ANNULLA 8"), ("no, alle 9 ho il treno", "cervello"), ("alle 9 e mezza ho la riunione", "cervello"), ("grazie", "cervello"), ("che tempo fa?", "cervello"),
                                   // la stessa ora in altri giorni, e quelle in più
                                   ("no, ogni mattina", "AL SUO POSTO La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("tutti i giorni", "AL SUO POSTO La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("no, lunedì", "SPOSTA l'unica → il 28/12"),
                                   ("no, venerdì e sabato", "AL SUO POSTO La chiamo venerdì e sabato alle 8:00, Sir."), ("anche venerdì", "La chiamo venerdì alle 8:00, Sir."), ("e anche alle 9", "La chiamo domani alle 9:00, Sir."), ("fino a venerdì", "AL SUO POSTO La chiamo ogni mattina alle 8:00, Sir, fino a venerdì. Dal 22/12"),
                                   ("e venerdì?", "cervello"), ("domani", "cervello"), ("domani ho la visita", "cervello"), ("solo se piove", "cervello"), ("anche a Matteo", "cervello"), ("no", "cervello")] {
            controlla("La chiamo domani alle 8 → \(risposta)", atteso, racconta(ComandoChiamata.ripensa(risposta, su: ComandoChiamata.Appena(chiamate: [ottoDomani], nuove: true), adesso: adesso, fuso: roma), adesso))
        }
        for (risposta, atteso) in [("tranne la domenica", "AL SUO POSTO La chiamo ogni giorno tranne la domenica alle 8:00, Sir. Dal 22/12"), ("la domenica no", "AL SUO POSTO La chiamo ogni giorno tranne la domenica alle 8:00, Sir. Dal 22/12"), ("no, solo domani", "AL SUO POSTO La chiamo domani alle 8:00, Sir."),
                                   ("ma non il sabato e la domenica", "AL SUO POSTO La chiamo dal lunedì al venerdì alle 8:00, Sir. Dal 22/12"), ("no, dal lunedì al venerdì", "AL SUO POSTO La chiamo dal lunedì al venerdì alle 8:00, Sir. Dal 22/12"), ("domani no", "ANNULLA il 22/12"), ("no, alle 9", "SPOSTA l'unica → 9:00"),
                                   ("fino al 6 gennaio", "AL SUO POSTO La chiamo ogni mattina alle 8:00, Sir, fino a mercoledì 6 gennaio. Dal 22/12"), ("da lunedì", "AL SUO POSTO La chiamo ogni mattina alle 8:00, Sir, da lunedì 28 dicembre. Dal 28/12"), ("e anche alle 9", "La chiamo ogni mattina alle 9:00, Sir. Dal 22/12")] {
            controlla("La chiamo ogni mattina alle 8 → \(risposta)", atteso, racconta(ComandoChiamata.ripensa(risposta, su: ComandoChiamata.Appena(chiamate: [mattina], nuove: true), adesso: adesso, fuso: roma), adesso))
        }
        // «La chiamo domani alle 9:00, Sir, oltre che alle 8:00.»: quale resta. Con più d'una («annullale» tutte, «spostala» chiede quale); dopo un elenco «lascia stare» non annulla
        let noveDomani = Una(id: 9, quando: alle(22, 9))
        let dette: [(String, ComandoChiamata.Appena, String, String)] = [("oltre che alle 8", ComandoChiamata.Appena(chiamate: [noveDomani], nuove: true, oltre: [mattina]), "no, solo alle 9", "4 il 22/12"), ("oltre che alle 8", ComandoChiamata.Appena(chiamate: [noveDomani], nuove: true, oltre: [mattina]), "togli quella delle 8", "4 il 22/12"),
                                            ("oltre che alle 8", ComandoChiamata.Appena(chiamate: [noveDomani], nuove: true, oltre: [mattina]), "togli quella delle 9", "nessuna"), ("due insieme", ComandoChiamata.Appena(chiamate: [ottoDomani, noveDomani], nuove: true), "annullale", "1 9"),
                                            ("due insieme", ComandoChiamata.Appena(chiamate: [ottoDomani, noveDomani], nuove: true), "annullala", "chiede"), ("un elenco", ComandoChiamata.Appena(chiamate: [ottoDomani]), "lascia stare", "nessuna"), ("un elenco", ComandoChiamata.Appena(chiamate: [ottoDomani]), "annullala", "1"),
                                                                         ("domani non la chiamo", ComandoChiamata.Appena(saltate: [4]), "e neanche mercoledì", "4 il 23/12"), ("domani non la chiamo", ComandoChiamata.Appena(saltate: [4]), "e mercoledì che tempo fa", "nessuna")]
        for (nome, x, risposta, atteso) in dette {
            var avuto = "nessuna"
            if case .togli(let q)? = ComandoChiamata.ripensa(risposta, su: x, adesso: adesso, fuso: roma) { avuto = q.id.isEmpty ? "chiede" : (q.id.map { "\($0)" } + q.giorni.map { "il \(calRoma.component(.day, from: $0))/12" }).joined(separator: " ") }
            controlla("\(nome) → \(risposta)", atteso, avuto)
        }
        for (risposta, atteso) in [("quella delle 8", [4]), ("alle 8", [4]), ("la prima", [4]), ("la seconda", [5]), ("l'ultima", [5]), ("quella di lunedì", [5]), ("lunedì", [5]), ("quella di ogni mattina", [4]), ("tutte e due", [4, 5]), ("quella delle 11", []), ("che tempo fa?", []), ("sì", [])] {
            var id: [Int] = []
            if case .togli(let q)? = ComandoChiamata.scelta(.annulla(ora: nil, minuti: nil), con: risposta, fra: [mattina, lunedi], adesso: adesso, fuso: roma) { id = q.id }
            controlla("Quale annullo? → \(risposta)", "\(atteso)", "\(id)")
        }
        // dove finisce una chiamata spostata: la frase, quella che c'è, la risposta
        func sposta(_ c: Una, _ frase: String, _ ora: Date) -> String {
            guard case .sposta(let q, let d)? = ComandoChiamata.capisci(frase, adesso: ora, fuso: roma) else { return "non è uno spostamento" }
            let (trovate, giorni) = ComandoChiamata.sceglieUna([c], q, adesso: ora, calRoma)
            guard let c = trovate.first else { return ComandoChiamata.fraseNiente(q, [c], adesso: ora, fuso: roma) }
            switch ComandoChiamata.nuova(c, d, giorno: giorni.first(where: { ComandoChiamata.cade(c, $0, calRoma) != nil }), adesso: ora, calRoma) {
            case .no(let perche): return perche
            case .tutta(let quando, let giorni): return ComandoChiamata.fraseSpostata(Una(id: 1, quando: quando, giorni: giorni), adesso: ora, fuso: roma)
            case .unaVolta(let quando, let salta): return ComandoChiamata.fraseSpostata(Una(id: 1, quando: quando), fissa: c, adesso: ora, fuso: roma) + " Salta \(salta)"
            }
        }
        let stasera = Una(id: 7, quando: alle(21, 20)), soloLunedi = Una(id: 8, quando: alle(28, 9), giorni: [1])
        for (c, frase, atteso) in [(ottoDomani, "sposta la chiamata alle 9", "Spostata, Sir: la chiamo domani alle 9:00."), (ottoDomani, "sposta la chiamata alle 3", "Spostata, Sir: la chiamo domani alle 3:00."), (ottoDomani, "sposta la chiamata alle 2", "Spostata, Sir: la chiamo domani alle 14:00."),
                                   (stasera, "sposta la chiamata alle 9", "Spostata, Sir: la chiamo oggi alle 21:00."), (stasera, "anticipa la chiamata alle 7", "Spostata, Sir: la chiamo oggi alle 19:00."), (stasera, "anticipa la chiamata alle 4", "Quell'ora è già passata, Sir."),
                                   (stasera, "sposta la chiamata alle 4", "Spostata, Sir: la chiamo domani alle 16:00."), (stasera, "sposta la chiamata a domani", "Spostata, Sir: la chiamo domani alle 20:00."), (stasera, "sposta la chiamata di lunedì a venerdì", "Spostata, Sir: la chiamo venerdì alle 20:00."), (stasera, "sposta la chiamata a domani alle 9", "Spostata, Sir: la chiamo domani alle 9:00."),
                                   (stasera, "sposta la chiamata a mezzanotte", "Spostata, Sir: la chiamo stanotte a mezzanotte."), (ottoDomani, "rimanda la chiamata di un'ora e mezza", "Spostata, Sir: la chiamo domani alle 9:30."), (ottoDomani, "sposta la chiamata delle 10 alle 11", "Non ho una chiamata alle 10, Sir."),
                                   (mattina, "sposta la chiamata alle 9", "Spostata, Sir: la chiamo ogni mattina alle 9:00."), (mattina, "sposta la chiamata di domani alle 9", "Spostata, Sir: la chiamo domani alle 9:00, e poi di nuovo ogni mattina alle 8:00. Salta 2026-12-22"),
                                   (mattina, "venerdì chiamami alle 9 invece che alle 8", "Spostata, Sir: la chiamo venerdì alle 9:00, e poi di nuovo ogni mattina alle 8:00. Salta 2026-12-25"), (soloLunedi, "sposta la chiamata del lunedì al martedì", "Spostata, Sir: la chiamo ogni martedì alle 9:00."),
                                   (feriali, "sposta la chiamata di sabato alle 9", "Non ho chiamate sabato, Sir."), (mattina, "anticipa la chiamata di mezz'ora", "Spostata, Sir: la chiamo ogni mattina alle 7:30.")] {
            controlla("SPOSTA «\(frase)»", atteso, sposta(c, frase, adesso))
        }
        controlla("SALTA domani", "Domani non la chiamo, Sir. Riprendo mercoledì alle 8:00.", ComandoChiamata.fraseSaltata([alle(22, 0)], dopo: Una(id: 4, quando: alle(23, 8), giorni: [0, 1, 2, 3, 4, 5, 6]), adesso: adesso, fuso: roma))
        // 26 dic, rileggendo: «il 28 non chiamarmi» → «Lunedì non la chiamo, Sir. Riprendo domani alle 8:00.»
        let saltate: [(String, [Int], Una, String)] = [("il 28", [28], Una(id: 4, quando: alle(22, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-28"]), "Lunedì 28 dicembre non la chiamo, Sir. Riprendo martedì 29 dicembre alle 8:00."),
                                                       ("mercoledì e giovedì", [24, 23], Una(id: 4, quando: alle(22, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-23", "2026-12-24"]), "Mercoledì e giovedì non la chiamo, Sir. Riprendo venerdì alle 8:00."),
                                                       ("venerdì, dal lunedì al venerdì", [25], Una(id: 4, quando: alle(22, 8), giorni: [1, 2, 3, 4, 5], salta: ["2026-12-25"]), "Venerdì non la chiamo, Sir. Riprendo lunedì 28 dicembre alle 8:00."),
                                                       ("mercoledì e venerdì", [23, 25], Una(id: 4, quando: alle(22, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-23", "2026-12-25"]), "Mercoledì e venerdì non la chiamo, Sir."),
                                                       ("l'ultimo giorno", [25], Una(id: 4, quando: alle(22, 8), giorni: [0, 1, 2, 3, 4, 5, 6], fino: "2026-12-25", salta: ["2026-12-25"]), "Venerdì non la chiamo, Sir."),
                                                       ("venerdì a mezzanotte", [25], Una(id: 4, quando: alle(22, 0), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-26"]), "Venerdì non la chiamo, Sir. Riprendo sabato a mezzanotte.")]
        for (nome, giorni, c, atteso) in saltate {
            controlla("SALTA \(nome)", atteso, ComandoChiamata.fraseSaltata(giorni.map { alle($0, 0) }, dopo: c, adesso: adesso, fuso: roma))
        }
        // 26 dic: più giorni in cui non chiamare, più giorni o più ore in cui chiamare, i giorni detti alla larga
        let inQuali = "NO: In quale giorno, Sir? Mi dica per esempio: il 28 alle 9.", quali26 = "NO: In quali giorni, Sir? Mi dica per esempio: non chiamarmi fino a lunedì."
        let tratti: [(String, String)] = [
            ("non chiamarmi fino a lunedì", "ANNULLA da adesso al 27/12"), ("non chiamarmi fino a lunedì compreso", "ANNULLA da adesso al 28/12"), ("annulla le chiamate fino a lunedì", "ANNULLA da adesso al 28/12"), ("sono in ferie fino al 7 gennaio, non chiamarmi", "ANNULLA da adesso al 6/1"),
            ("da mercoledì a venerdì non chiamarmi", "ANNULLA dal 23/12 al 25/12"), ("da venerdì a martedì non chiamarmi", "ANNULLA dal 25/12 al 29/12"), ("non chiamarmi dal 2 al 6 gennaio", "ANNULLA dal 2/1 al 6/1"), ("non chiamarmi dal 28 al 3 gennaio", "ANNULLA dal 28/12 al 3/1"),
            ("non chiamarmi dal 2 al 6 febbraio", "ANNULLA dal 2/2 al 6/2"), ("per tre giorni non chiamarmi", "ANNULLA da adesso per 3 giorni"), ("non chiamarmi per una settimana", "ANNULLA da adesso per 7 giorni"), ("nei prossimi due giorni non chiamarmi", "ANNULLA da adesso per 2 giorni"),
            ("non chiamarmi per un paio di giorni", "ANNULLA da adesso per 2 giorni"), ("questa settimana non chiamarmi", "ANNULLA da adesso al 27/12"), ("la prossima settimana sono via, non chiamarmi", "ANNULLA dal 28/12 al 3/1"), ("annulla le chiamate della prossima settimana", "ANNULLA dal 28/12 al 3/1"),
            ("da domani per tre giorni non chiamarmi", "ANNULLA dal 22/12 per 3 giorni"), ("da lunedì non chiamarmi più", "ANNULLA dal 28/12 in poi"), ("sospendi le chiamate fino a lunedì", "ANNULLA da adesso al 27/12"), ("metti in pausa le chiamate per una settimana", "ANNULLA da adesso per 7 giorni"),
            ("il sabato non chiamarmi", "ANNULLA fissa del sabato"), ("il sabato e la domenica non chiamarmi", "ANNULLA fissa del domenica del sabato"), ("dal lunedì al mercoledì non chiamarmi", "ANNULLA fissa del lunedì del martedì del mercoledì"), ("annulla la chiamata delle 8 fino a lunedì", "ANNULLA 8 da adesso al 28/12"),
            ("fino a lunedì sono via, annulla la chiamata di domani", "ANNULLA il 22/12"), ("scrivi a Matteo di non chiamarmi fino a lunedì", "cervello"), ("non chiamarmi in questi giorni", quali26), ("non chiamarmi a gennaio", quali26), ("non chiamarmi per un po'", quali26), ("non chiamarmi fino a nuovo ordine", quali26),
            ("non chiamarmi per due mesi", "NO: Più di un mese non lo so saltare, Sir: la annulli, e poi me la richieda."), ("non chiamarmi fino alle 10", "NO: Le chiamate le salto a giorni interi, Sir: mi dica quale annullare."),
            ("sospendi le chiamate", "NO: Fino a quando, Sir? Mi dica per esempio: sospendi le chiamate fino a lunedì."), ("puoi annullare la chiamata delle 8?", "ANNULLA 8"), ("vorrei cancellare la chiamata di domani", "ANNULLA il 22/12"), ("devo annullare la chiamata con Simonetti", "cervello"),
            ("riprendi a chiamarmi", "RIPRENDE"), ("ricomincia a chiamarmi da lunedì", "RIPRENDE dal 28/12"), ("puoi riprendere a chiamarmi?", "RIPRENDE"), ("ricomincia a chiamarmi ogni mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("riprendi la musica", "cervello"), ("riprendi", "cervello"),
            ("non chiamarmi da mercoledì a venerdì, chiamami sabato alle 9", "ANNULLA dal 23/12 al 25/12 · La chiamo sabato alle 9:00, Sir."), ("non chiamarmi domani, chiamami il 28 alle 9", "SPOSTA il 22/12 → 9:00 il 28/12"),
            // più giorni, più ore
            ("chiamami domani e dopodomani alle 8", "La chiamo domani e mercoledì alle 8:00, Sir."), ("chiamami lunedì, mercoledì e venerdì alle 8 e mezza per la palestra", "La chiamo lunedì 28 dicembre, mercoledì 30 dicembre e venerdì primo gennaio alle 8:30, Sir."), ("chiamami mercoledì, giovedì e venerdì alle 8", "La chiamo mercoledì, giovedì e venerdì alle 8:00, Sir."), ("chiamami il 28 e il 29 alle 9", "La chiamo lunedì 28 dicembre e martedì 29 dicembre alle 9:00, Sir."),
            ("chiamami sabato e domenica alle 10", "La chiamo sabato e domenica alle 10:00, Sir."), ("chiamami il 2 e il 6 febbraio alle 9", "La chiamo martedì 2 febbraio e sabato 6 febbraio alle 9:00, Sir."), ("alle 9 chiamami domani e venerdì", "La chiamo domani e venerdì alle 9:00, Sir."),
            ("chiamami domani alle 8 e alle 9", "La chiamo domani alle 8:00 e alle 9:00, Sir."), ("chiamami domani alle 8 e venerdì alle 9", "La chiamo domani alle 8:00 e venerdì alle 9:00, Sir."), ("chiamami ogni mattina alle 8 e ogni sera alle 10", "La chiamo ogni mattina alle 8:00 e ogni sera alle 22:00, Sir."),
            ("chiamami domani sera alle 8 e alle 10", "La chiamo domani alle 20:00 e alle 22:00, Sir."), ("chiamami tra cinque minuti e poi alle 8", "La chiamo alle 16:59 e domani alle 8:00, Sir."), ("chiamami domani a mezzogiorno e a mezzanotte", "La chiamo domani alle 12:00 e a mezzanotte, Sir."),
            ("chiamami alle 8 e alle 9 ho il treno", "La chiamo domani alle 8:00, Sir."), ("chiamami ogni lunedì alle 9 e ogni giovedì alle 18", "La chiamo ogni lunedì alle 9:00 e ogni giovedì alle 18:00, Sir."),
            ("non sto bene, evita di chiamarmi domani", "ANNULLA il 22/12"), ("non smettere di chiamarmi alle 8", "La chiamo domani alle 8:00, Sir."), ("scrivi a Bea che arrivo e non chiamarmi domani", "ANNULLA il 22/12"), ("Matteo ha detto di non chiamarmi domani", "cervello"), ("scrivi a Matteo di aspettare e non chiamarmi", "cervello"),
            ("chiamami domani, lunedì ho l'esame", "A CHE ORA"), ("scrivi a Bea di chiamarmi domani e venerdì alle 9", "cervello"),
            // il giorno e la parte, i giorni alla larga, il telefono perso
            ("chiamami la mattina del 28 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."), ("chiamami la sera del 31 alle 11", "La chiamo giovedì 31 dicembre alle 23:00, Sir."), ("chiamami la mattina di Natale alle 10", "La chiamo venerdì 25 dicembre alle 10:00, Sir."), ("chiamami la sera di venerdì alle 9", "La chiamo venerdì alle 21:00, Sir."),
            ("annulla la chiamata della mattina del 28", "ANNULLA il 28/12 mattina"), ("chiamami la mattina alle 8 di venerdì", "La chiamo venerdì alle 8:00, Sir."), ("chiamami la prossima domenica alle 10", "La chiamo domenica alle 10:00, Sir."), ("chiamami a fine mese alle 9", inQuali), ("a fine mese chiamami alle 9", inQuali), ("chiamami i primi di gennaio alle 9", inQuali),
            ("chiamami a metà gennaio alle 9", inQuali), ("chiamami tra qualche giorno alle 9", inQuali), ("chiamami alle 9 per la riunione di fine mese", "La chiamo domani alle 9:00, Sir. · per la riunione di fine mese"), ("chiamami ogni mattina alle 8 da gennaio", "NO: Da quando a quando, Sir? Mi dica per esempio: dal 2 al 31 gennaio."),
            ("chiamami il primo lunedì del mese alle 9", nonSa), ("chiamami ogni 28 del mese alle 9", nonSa), ("chiamami, non trovo il telefono", "SUBITO"), ("chiamami che non trovo l'iPhone", "SUBITO"), ("fai squillare il telefono", "SUBITO"), ("fai squillare il telefono di Bea", "cervello"), ("non trovo il telefono", "cervello"),
            ("chiamami al telefono", "A CHE ORA"), ("chiamami all'ora di pranzo", "A CHE ORA"), ("chiamami tra qualche minuto", "A CHE ORA"), ("chiamami quando sono le 8", "La chiamo domani alle 8:00, Sir."), ("chiamami tra venti", "La chiamo alle 17:14, Sir."), ("chiamami tra 20.", "La chiamo alle 17:14, Sir."), ("chiamami quando arrivi", "cervello"),
            ("chiamami ogni mattina alle 8 dalla prossima settimana", "La chiamo ogni mattina alle 8:00, Sir, da lunedì 28 dicembre. Dal 28/12"), ("la prossima settimana chiamami ogni mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir, da lunedì 28 dicembre fino a domenica 3 gennaio. Dal 28/12"),
            ("sposta tutte le chiamate di un'ora", "SPOSTA l'unica → +60 minuti"),
            // il motivo, detto a lui
            ("chiamami ogni mattina alle 7 per svegliarmi", "La chiamo ogni mattina alle 7:00, Sir. Dal 22/12 · per svegliarla"), ("chiamami alle 8 per ricordarmi la pillola", "La chiamo domani alle 8:00, Sir. · per ricordarle la pillola"), ("chiamami alle 9 per la mia riunione", "La chiamo domani alle 9:00, Sir. · per la sua riunione"),
            ("chiamami alle 9 per farmi alzare", "La chiamo domani alle 9:00, Sir. · per farla alzare"), ("chiamami alle 9 per farmi compagnia", "La chiamo domani alle 9:00, Sir. · per farle compagnia"), ("chiamami alle 7 per prepararmi", "La chiamo domani alle 7:00, Sir. · per prepararsi"),
        ]
        for (frase, atteso) in tratti { controlla(frase, atteso, chiamata(frase)) }
        // le fisse ritoccate: meno giorni, fino a quando, i giorni di un periodo, riprendere
        let notte = Una(id: 5, quando: alle(22, 0), giorni: [0, 1, 2, 3, 4, 5, 6]), ferma = Una(id: 4, quando: alle(24, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-22", "2026-12-23"])
        func ritocca(_ c: Una, _ frase: String) -> String {
            guard case .togli(let q)? = ComandoChiamata.capisci(frase, adesso: adesso, fuso: roma) else { return "non è un annullo" }
            return ComandoChiamata.ridotta(c, q, adesso: adesso, calRoma).map { ComandoChiamata.fraseResta([$0], adesso: adesso, fuso: roma) } ?? "via"
        }
        let ritocchi: [(String, Una, String, String)] = [("ogni mattina", mattina, "il sabato non chiamarmi", "Va bene, Sir: la chiamo ogni giorno tranne il sabato alle 8:00."), ("ogni mattina", mattina, "il sabato e la domenica non chiamarmi", "Va bene, Sir: la chiamo dal lunedì al venerdì alle 8:00."),
                                         ("dal lunedì al venerdì", feriali, "nei giorni feriali non chiamarmi", "via"), ("ogni mattina", mattina, "da lunedì non chiamarmi più", "Va bene, Sir: la chiamo ogni mattina alle 8:00, fino a domenica."), ("ogni mattina", mattina, "da domani non chiamarmi più", "via"),
                                         ("ogni sera a mezzanotte", notte, "il sabato non chiamarmi", "Va bene, Sir: la chiamo ogni giorno tranne il sabato a mezzanotte."), ("ogni sera a mezzanotte", notte, "da venerdì non chiamarmi più", "Va bene, Sir: la chiamo ogni sera a mezzanotte, fino a giovedì.")]
        for (nome, c, frase, atteso) in ritocchi {
            controlla("\(nome): \(frase)", atteso, ritocca(c, frase))
        }
        func giorniDi(_ p: ComandoChiamata.Periodo, _ lista: [Una]) -> String { ComandoChiamata.giorniDi(p, lista, adesso: adesso, calRoma).map { "\(calRoma.component(.day, from: $0))" }.joined(separator: " ") }
        controlla("per tre giorni, e oggi ha già chiamato", "22 23 24", giorniDi(ComandoChiamata.Periodo(quanti: 3), [mattina]))
        controlla("per tre giorni, e stasera deve chiamare", "21 22 23", giorniDi(ComandoChiamata.Periodo(quanti: 3), [stasera, mattina]))
        controlla("riprende da domani", "22 8 []", ComandoChiamata.ripresa(ferma, da: nil, adesso: adesso, calRoma).map { "\(calRoma.component(.day, from: $0.quando)) \(calRoma.component(.hour, from: $0.quando)) \($0.salta)" } ?? "niente")
        controlla("riprende da mercoledì", "23 8 [\"2026-12-22\"]", ComandoChiamata.ripresa(ferma, da: alle(23, 0), adesso: adesso, calRoma).map { "\(calRoma.component(.day, from: $0.quando)) \(calRoma.component(.hour, from: $0.quando)) \($0.salta)" } ?? "niente")
        controlla("riprende: non ne saltava", "niente", ComandoChiamata.ripresa(mattina, da: nil, adesso: adesso, calRoma).map { _ in "qualcosa" } ?? "niente")
        controlla("SALTA da domani a venerdì", "Da domani a venerdì non la chiamo, Sir. Riprendo sabato alle 8:00.",
                  ComandoChiamata.fraseSaltata([22, 23, 24, 25].map { alle($0, 0) }, dopo: Una(id: 4, quando: alle(26, 8), giorni: [0, 1, 2, 3, 4, 5, 6], salta: ["2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25"]), adesso: adesso, fuso: roma))
        controlla("SALTA domani, ne resta un'altra", "Domani alle 8:00 non la chiamo, Sir. Riprendo mercoledì alle 8:00.", ComandoChiamata.fraseSaltata([alle(22, 0)], dopo: Una(id: 4, quando: alle(23, 8), giorni: [0, 1, 2, 3, 4, 5, 6]), ora: alle(22, 8), restano: [noveDomani], adesso: adesso, fuso: roma))
        controlla("SALTA domani, mercoledì una alle 7", "Domani non la chiamo, Sir. Riprendo mercoledì alle 7:00.", ComandoChiamata.fraseSaltata([alle(22, 0)], dopo: Una(id: 4, quando: alle(23, 8), giorni: [0, 1, 2, 3, 4, 5, 6]), restano: [Una(id: 3, quando: alle(23, 7))], adesso: adesso, fuso: roma))
        controlla("niente in quei giorni", "Non ho chiamate in quei giorni, Sir.", ComandoChiamata.fraseNiente(ComandoChiamata.Quale(periodo: ComandoChiamata.Periodo(quanti: 3)), [lunedi], adesso: adesso, fuso: roma))
        controlla("oltre che alle 8", "La chiamo domani alle 9:00, Sir, oltre che alle 8:00.", ComandoChiamata.oltreChe("La chiamo domani alle 9:00, Sir.", ComandoChiamata.vicine(noveDomani, [mattina, noveDomani, ventiDomani], calRoma), fuso: roma))
        controlla("solo dal lunedì al venerdì", "La chiamo solo dal lunedì al venerdì alle 8:00, Sir.", ComandoChiamata.fraseFissa(ComandoChiamata.Fissa(giorni: [1, 2, 3, 4, 5], prima: alle(22, 8)), solo: true, adesso: adesso, fuso: roma))
        // a tappeto, come sopra: la risposta giusta la decide l'elenco
        let ogniTanto: [(String, String)] = [("ogni mattina alle 8", "La chiamo ogni mattina alle 8:00, Sir. Dal 22/12"), ("tutti i giorni alle 18", "La chiamo ogni sera alle 18:00, Sir. Dal 21/12"), ("alle 9 ogni venerdì", "La chiamo ogni venerdì alle 9:00, Sir. Dal 25/12"),
                                             ("dal lunedì al venerdì alle 7 e mezza", "La chiamo dal lunedì al venerdì alle 7:30, Sir. Dal 22/12"), ("il 28 alle 9", "La chiamo lunedì 28 dicembre alle 9:00, Sir."), ("alle 9 del 3 gennaio", "La chiamo domenica 3 gennaio alle 9:00, Sir."),
                                             ("il 31 a mezzanotte", "La chiamo giovedì 31 dicembre a mezzanotte, Sir."), ("adesso", "SUBITO"), ("appena puoi", "SUBITO")]
        tappeto("adesso, ogni e date", inizi.filter { !$0.hasPrefix("non ora") }.flatMap { i in modi.flatMap { m in ogniTanto.map { ("\(i)\(m) \($0.0)", $0.1) } } })
        tappeto("adesso, ogni e date per un altro", altri.flatMap { a in ["Matteo", "Bea", "mio padre"].flatMap { chi in ogniTanto.dropLast().map { (a.replacingOccurrences(of: "#", with: chi) + " " + $0.0, "cervello") } } })
        let quali: [(String, String)] = [("", "l'unica"), (" delle 8", "8"), (" di domani", "il 22/12"), (" del 28", "il 28/12"), (" di ogni mattina", "fissa mattina"), (" di domani alle 8", "8 il 22/12")]
        let dove: [(String, String)] = [("alle 9", "9:00"), ("alle 9 di sera", "21:00"), ("a venerdì", "il 25/12"), ("al 29 alle 10", "10:00 il 29/12"), ("di mezz'ora", "+30 minuti"), ("un'ora prima", "-60 minuti"), ("tra un'ora", "tra 60 minuti")]
        tappeto("sposta", ["sposta la chiamata#", "Jarvis, puoi spostare la chiamata#", "per favore spostami la telefonata#", "alle 10 ho il treno, sposta la chiamata#"].flatMap { v in quali.flatMap { q in dove.flatMap { d in ["", " per favore", ", grazie", " che ho il treno"].map {
            (v.replacingOccurrences(of: "#", with: q.0) + " \(d.0)\($0)", "SPOSTA \(q.1) → \(d.1)") } } } })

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

        // 30 dic: le frasi del laboratorio non devono finire ai comandi generali (vengono prima della sezione davanti)
        for (frase, atteso) in laboratorio where !["cervello", "chiamata"].contains(atteso) {
            controlla(frase + " [app, comandi generali]", "cervello", generale(frase.replacingOccurrences(of: "Jarvis, ", with: ""), .app))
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
