import Foundation
import EventKit
import Contacts
import UIKit
import CoreLocation
import AVFoundation

/// Gli strumenti che il cervello chiede di eseguire sull'iPhone.
/// Ogni strumento restituisce un testo (di solito JSON) per il cervello e un flag di errore.
@MainActor
final class Strumenti {
    /// Gli strumenti di questo dispositivo; sul Mac in più «mac_comando» (il Comando rapido «JARVIS Mac»).
    static var nomi: [String] { ProcessInfo.processInfo.isiOSAppOnMac ? nomiBase + ["mac_comando"] : nomiBase }
    private static let nomiBase = ["calendario_crea", "calendario_leggi", "promemoria_crea", "contatti_cerca", "chiama", "messaggio", "naviga",
                       "invia_messaggio", "riconosci_musica", "apri_apple_music", "foto_cerca", "apri_pagina",
                       "musica_riproduci", "musica_controllo", "meteo_qui", "salute_riepilogo", "conversazione_pulisci", "guarda", "interprete_avvia",
                       "telefono_torcia", "telefono_luminosita", "telefono_batteria", "telefono_comando", "comando_app", "documento"]

    /// Nome del Comando rapido che invia SMS e iMessage senza conferma.
    static let comandoInvio = "JARVIS invia"

    static func descrizione(_ nome: String) -> String {
        switch nome {
        case "calendario_crea": return "segno in calendario"
        case "calendario_leggi": return "guardo il calendario"
        case "promemoria_crea": return "creo il promemoria"
        case "contatti_cerca": return "cerco in rubrica"
        case "chiama": return "preparo la chiamata"
        case "messaggio": return "preparo il messaggio"
        case "naviga": return "preparo il percorso"
        case "invia_messaggio": return "invio il messaggio"
        case "riconosci_musica": return "ascolto la musica"
        case "apri_apple_music": return "preparo Apple Music"
        case "foto_cerca": return "cerco tra le sue foto"
        case "apri_pagina": return "apro la pagina"
        case "musica_riproduci": return "metto la musica"
        case "musica_controllo": return "un attimo"
        case "meteo_qui": return "guardo il cielo"
        case "salute_riepilogo": return "guardo l'app Salute"
        case "conversazione_pulisci": return "faccio pulizia"
        case "guarda": return "guardo"
        case "interprete_avvia": return "preparo l'interprete"
        case "telefono_torcia": return "torcia"
        case "telefono_luminosita": return "regolo lo schermo"
        case "telefono_batteria": return "controllo la batteria"
        case "telefono_comando": return "comando il telefono"
        case "comando_app": return "subito"
        case "documento": return "preparo il documento"
        case "mac_comando": return "comando il Mac"
        case "regia": return "all'opera"                            // 12.0 (10)
        case "raggi_x": return "raggi X"                            // 16 dic
        case "piano": return "seguo il piano"                       // 14 nov
        case "mano": return "all'opera"
        case "schermo": return "controllo"
        default: return "un attimo"
        }
    }

    private let eventi = EKEventStore()
    private let rubrica = CNContactStore()
    /// App da aprire (telefono, Messaggi, WhatsApp, Mappe): si aprono quando JARVIS ha finito di parlare,
    /// così la risposta non viene tagliata dal passaggio all'altra app.
    private var daAprire: [URL] = []
    /// Immagini trovate dagli strumenti (copertina di Shazam, foto della galleria): Jarvis le mette sotto la risposta.
    private var immaginiNuove: [Immagine] = []
    /// Pagina web da aprire nel browser interno (la imposta Jarvis).
    var apriPagina: ((URL) -> Void)?
    /// «Jarvis, cancella la conversazione»: la chat si pulisce appena JARVIS ha finito di rispondere.
    var pulireChat = false
    /// Gli occhi di JARVIS: apre la fotocamera (automatica o manuale; foto o giro) e restituisce le foto, vuoto se chiusa.
    /// 15.0 (23) (issue 47): l'ultimo è `frontale` (selfie).
    var apriOcchi: ((Bool, Bool, Double, Bool) async -> [Data])?
    /// 14.0 (18): il video vero di 10 secondi per «guarda» con registra (la imposta Jarvis): fotogrammi e parlato, nil se non c'è.
    var registraOcchi: ((Double) async -> VideoBreve.Letto?)?
    /// La frase che il signore ha detto mentre la fotocamera era aperta (lo scatto è partito a voce).
    var domandaOcchi: (() -> String?)?
    /// 13.9 (20) · issue 23: «apri gli occhi» senza una domanda: gli Occhi si aprono a mano e aspettano «scatta» (la imposta Jarvis).
    /// 15.0 (23) (issue 47): con `true` si aprono sulla fotocamera frontale.
    var apriOcchiManuali: ((Bool) -> Void)?
    /// Le foto scattate da «guarda» (una, o i fotogrammi del giro): Jarvis le allega al risultato, così il cervello le vede.
    private var fotoOcchi: [Data] = []
    /// «Jarvis, traduci in spagnolo»: la lingua dell'interprete da aprire appena JARVIS ha finito di parlare.
    var interpreteDaAprire: Lingua?
    /// Un comando dell'app capito dal cervello in una frase storpiata («rito» o un reparto): parte appena JARVIS ha finito di parlare.
    var comandoDaEseguire: String?
    /// 16 dic: gli X-RAY degli Occhi chiesti al cervello (strumento «raggi_x»): SELFIE, CORPO o OFF, appena JARVIS ha finito di parlare.
    var raggiXDaEseguire: String?
    /// 26 nov · DOCUMENTI: il documento preparato dal cervello; l'anteprima si apre appena JARVIS ha finito di parlare.
    var documentoDaAprire: DocumentoJarvis?
    /// 5 dic: la frase del signore che ha fatto partire la richiesta in corso (per sapere se vuole le foto nella tab).
    var fraseInCorso = ""
    /// La frase chiede la tab: «aprimela nella tab», «mettile nella tab», «nella TAB» (anche trascritto «tap»).
    nonisolated static func vuoleLaTab(_ frase: String) -> Bool {
        frase.lowercased().range(of: #"\bta[bp]\b|\b(nella|sulla) tavola\b"#, options: .regularExpression) != nil
    }

    func prendiFotoOcchi() -> [Data] {
        defer { fotoOcchi = [] }
        return fotoOcchi
    }

    func prendiImmagini() -> [Immagine] {
        defer { immaginiNuove.removeAll() }
        return immaginiNuove
    }

    func apriInSospeso() {
        guard let url = daAprire.first else { return }
        daAprire.removeAll()
        AperturaFuori.apri(url, chi: nil)       // 13.1 (2): col telefono in tasca ci pensa l'orologio, o parte appena sblocca
    }

    /// 13.1 (2): la nota per il cervello quando il telefono è in tasca (JARVIS dietro): così non dice «mandato» a vuoto.
    private func notaFuori(_ url: URL, _ normale: String) -> String {
        switch AperturaFuori.via(url) {
        case .subito: return normale
        case .polso: return "il telefono è in tasca: è pronto sull'orologio del signore, che lo conferma con un tocco. Diglielo in breve"
        case .allaSblocco: return "il telefono è bloccato: parte appena il signore lo sblocca. Diglielo in breve"
        }
    }

    func annullaInSospeso() { daAprire.removeAll(); comandoDaEseguire = nil; raggiXDaEseguire = nil; documentoDaAprire = nil }

    // MARK: Permessi
    // Versioni a callback con chiusura @Sendable: i callback arrivano su un thread qualsiasi e non devono
    // ereditare il MainActor (crash in Swift 6); niente invio di EKEventStore/CNContactStore fuori dal MainActor.

    private func accessoEventi(promemoria: Bool) async -> Bool {
        await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            let fine: @Sendable (Bool, (any Error)?) -> Void = { ok, _ in c.resume(returning: ok) }
            if promemoria { eventi.requestFullAccessToReminders(completion: fine) }
            else { eventi.requestFullAccessToEvents(completion: fine) }
        }
    }

    private func accessoRubrica() async -> Bool {
        await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            rubrica.requestAccess(for: .contacts) { @Sendable ok, _ in c.resume(returning: ok) }
        }
    }

    func esegui(_ nome: String, _ i: [String: Any]) async -> (String, Bool) {
        do {
            switch nome {
            case "calendario_crea": return (try await calendarioCrea(i), false)
            case "calendario_leggi": return (try await calendarioLeggi(i), false)
            case "promemoria_crea": return (try await promemoriaCrea(i), false)
            case "contatti_cerca": return (try await contattiCerca(i), false)
            case "chiama": return (try chiama(i), false)
            case "messaggio": return (try messaggio(i), false)
            case "naviga": return (try naviga(i), false)
            case "invia_messaggio": return (try inviaMessaggio(i), false)
            case "riconosci_musica": return (await riconosciMusica(i), false)
            case "apri_apple_music": return (try apriAppleMusic(i), false)
            case "foto_cerca": return (try await fotoCerca(i), false)
            case "apri_pagina": return (try apriPaginaWeb(i), false)
            case "musica_riproduci": return await MusicaApple.riproduci(cerca: i["cerca"] as? String ?? "", tipo: i["tipo"] as? String ?? "brano")
            case "musica_controllo": return await MusicaApple.controllo(azione: i["azione"] as? String ?? "")
            case "conversazione_pulisci":
                pulireChat = true
                return (json(["ok": true, "nota": "la chat sullo schermo si pulisce appena hai finito di rispondere; memoria e note restano"]), false)
            case "guarda": return await guarda(video: (i["video"] as? Bool) ?? false, zoom: (i["zoom"] as? NSNumber)?.doubleValue ?? 1,
                                               registra: (i["registra"] as? Bool) ?? false, frontale: (i["frontale"] as? Bool) ?? false)
            case "interprete_avvia":
                guard let l = Lingua.trova(i["lingua"] as? String ?? "") else {
                    return (json(["errore": "lingua non disponibile; scegli tra: \(Lingua.tutte.map(\.codice).joined(separator: ", "))"]), true)
                }
                interpreteDaAprire = l
                return (json(["ok": true, "nota": "l'interprete per \(l.nome) si apre appena hai finito di parlare: di' solo una frase breve"]), false)
            case "salute_riepilogo": return await Benessere.riepilogo(giorni: (i["giorni"] as? NSNumber)?.intValue ?? 2)
            case "meteo_qui": return await MeteoQui.adesso(ore: (i["ore"] as? Int) ?? (i["ore"] as? Double).map { Int($0) } ?? 6)
            case "telefono_torcia": return (try torcia(i), false)
            case "telefono_luminosita": return (try luminosita(i), false)
            case "telefono_batteria": return (batteria(), false)
            case "telefono_comando": return (try comandoTelefono(i), false)
            case "mac_comando": return (try comandoMac(i), false)
            case "regia":                                              // 12.0 (10): la regia dell'app (Regia.swift)
                Regia.condivisa.cervelloAttivo += 1                    // 14.0 (36): le sezioni nella 3V non si spostano
                defer { Regia.condivisa.cervelloAttivo -= 1 }
                return await Regia.condivisa.esegui(i)
            case "piano": return Piano.condiviso.esegui(i)              // 14 nov: più passi senza guida (Piano.swift)
            case "mano": return await ManiJarvis.esegui(i)              // 14 nov: le mani su tutto JARVIS (ManiJarvis.swift)
            case "schermo": return (Regia.condivisa.catalogo(rigaVecchia: Regia.condivisa.rigaVecchia?()), false)
            case "documento":                                          // 26 nov: ritenuta, prestazione occasionale, fattura (Documenti.swift)
                let (esito, errore, d) = Documenti.prepara(i)
                if let d { documentoDaAprire = d }
                return (esito, errore)
            case "raggi_x":                                            // 16 dic: gli X-RAY degli Occhi (Regia.definizioneRaggiX)
                let m = (i["modo"] as? String ?? "").lowercased()
                guard let p = ["selfie": "SELFIE", "corpo": "CORPO", "spegni": "OFF"][m] else { return (json(["errore": "modo: selfie, corpo o spegni"]), true) }
                if p != "OFF", !SupportoRaggiX.almenoUno { return (json(["errore": "su questo iPhone i raggi X non ci sono"]), true) }
                raggiXDaEseguire = p
                return (json(["ok": true, "nota": p == "OFF" ? "si spengono appena hai finito di parlare: una frase brevissima"
                    : "gli Occhi si aprono coi raggi X appena hai finito di parlare: rispondi con una frase brevissima"]), false)
            case "comando_app":
                let c = i["comando"] as? String ?? ""
                guard c == "rito" || Reparto(rawValue: c) != nil else { return (json(["errore": "comando sconosciuto"]), true) }
                comandoDaEseguire = c
                return (json(["ok": true, "nota": c == "rito"
                    ? "il rito parte appena hai finito di parlare (i Clash e poi il saluto): rispondi soltanto «Subito, Sir.»"
                    : "la sezione si apre appena hai finito di parlare: rispondi con una frase brevissima"]), false)
            default: return (json(["errore": "strumento \(nome) non disponibile sull'iPhone"]), true)
            }
        } catch {
            return (json(["errore": error.localizedDescription]), true)
        }
    }

    // MARK: Calendario e promemoria

    private func calendarioCrea(_ i: [String: Any]) async throws -> String {
        guard await accessoEventi(promemoria: false) else { throw Problema("Il signore non ha dato accesso al calendario.") }
        guard let titolo = i["titolo"] as? String, let inizio = Strumenti.data(i["inizio"]) else { throw Problema("Mancano titolo o data di inizio.") }
        let e = EKEvent(eventStore: eventi)
        e.title = titolo
        e.isAllDay = i["tutto_il_giorno"] as? Bool ?? false
        e.startDate = inizio
        e.endDate = Strumenti.data(i["fine"]) ?? inizio.addingTimeInterval(e.isAllDay ? 86_400 : 3_600)
        e.location = i["luogo"] as? String
        e.notes = i["note"] as? String
        e.calendar = eventi.defaultCalendarForNewEvents
        try eventi.save(e, span: .thisEvent, commit: true)
        return json(["ok": true, "creato": titolo, "quando": Strumenti.leggibile(inizio)])
    }

    private func calendarioLeggi(_ i: [String: Any]) async throws -> String {
        guard await accessoEventi(promemoria: false) else { throw Problema("Il signore non ha dato accesso al calendario.") }
        let da = Strumenti.data(i["da"]) ?? Calendar.current.startOfDay(for: Date())
        let a = Strumenti.data(i["a"]) ?? da.addingTimeInterval(86_400)
        let trovati = eventi.events(matching: eventi.predicateForEvents(withStart: da, end: a, calendars: nil))
            .sorted { $0.startDate < $1.startDate }
            .prefix(30)
            .map { e -> [String: Any] in
                ["titolo": e.title ?? "", "inizio": e.isAllDay ? "tutto il giorno" : Strumenti.leggibile(e.startDate),
                 "fine": Strumenti.leggibile(e.endDate), "luogo": e.location ?? ""]
            }
        return json(["eventi": Array(trovati)])
    }

    private func promemoriaCrea(_ i: [String: Any]) async throws -> String {
        guard await accessoEventi(promemoria: true) else { throw Problema("Il signore non ha dato accesso ai Promemoria.") }
        guard let titolo = i["titolo"] as? String else { throw Problema("Manca il titolo.") }
        let r = EKReminder(eventStore: eventi)
        r.title = titolo
        r.notes = i["note"] as? String
        guard let lista = eventi.defaultCalendarForNewReminders() else { throw Problema("Nessuna lista Promemoria predefinita.") }
        r.calendar = lista
        var quando = "senza orario"
        if let d = Strumenti.data(i["quando"]) {
            r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: d)
            r.addAlarm(EKAlarm(absoluteDate: d))
            quando = Strumenti.leggibile(d)
        }
        try eventi.save(r, commit: true)
        return json(["ok": true, "creato": titolo, "avviso": quando])
    }

    // MARK: Rubrica, chiamate, messaggi, mappe

    private func contattiCerca(_ i: [String: Any]) async throws -> String {
        guard await accessoRubrica() else { throw Problema("Il signore non ha dato accesso alla rubrica.") }
        guard let nome = i["nome"] as? String, !nome.isEmpty else { throw Problema("Manca il nome da cercare.") }
        let chiavi = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        let trovati = try rubrica.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: nome), keysToFetch: chiavi)
            .prefix(5)
            .map { c -> [String: Any] in
                var nomeCompleto = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                if !c.nickname.isEmpty { nomeCompleto += " («\(c.nickname)»)" }
                let numeri: [[String: String]] = c.phoneNumbers.map { n in
                    let etichetta = n.label.map { CNLabeledValue<NSString>.localizedString(forLabel: $0) } ?? ""
                    return ["etichetta": etichetta, "numero": n.value.stringValue]
                }
                return ["nome": nomeCompleto, "numeri": numeri]
            }
        return json(["contatti": Array(trovati)])
    }

    private func chiama(_ i: [String: Any]) throws -> String {
        let numero = Strumenti.pulisci(i["numero"] as? String ?? "")
        guard !numero.isEmpty, let url = URL(string: "tel://\(numero)") else { throw Problema("Numero non valido.") }
        daAprire.append(url)
        return json(["ok": true, "nota": notaFuori(url, "la chiamata parte quando hai finito di parlare; l'iPhone chiede conferma")])
    }

    private func messaggio(_ i: [String: Any]) throws -> String {
        let numero = Strumenti.pulisci(i["numero"] as? String ?? "")
        let testo = Strumenti.codifica(i["testo"] as? String ?? "")
        guard !numero.isEmpty else { throw Problema("Numero non valido.") }
        let whatsapp = (i["app"] as? String) == "whatsapp"
        let indirizzo = whatsapp
            ? "https://wa.me/\(numero.replacingOccurrences(of: "+", with: ""))?text=\(testo)"
            : "sms:\(numero)&body=\(testo)"
        guard let url = URL(string: indirizzo) else { throw Problema("Non riesco a preparare il messaggio.") }
        daAprire.append(url)
        let testoVero = i["testo"] as? String ?? ""                        // 7 nov: anche questo nell'ologramma di Messaggi
        Task { await RegistroMessaggi.mandato(a: numero, testo: testoVero, whatsapp: whatsapp) }
        return json(["ok": true, "nota": notaFuori(url, "il messaggio si apre pronto in \(whatsapp ? "WhatsApp" : "Messaggi") quando hai finito di parlare: lo invia il signore")])
    }

    private func naviga(_ i: [String: Any]) throws -> String {
        guard let dest = i["destinazione"] as? String, !dest.isEmpty else { throw Problema("Manca la destinazione.") }
        let flag = ["auto": "d", "piedi": "w", "mezzi": "r"][i["mezzo"] as? String ?? "auto"] ?? "d"
        guard let url = URL(string: "https://maps.apple.com/?daddr=\(Strumenti.codifica(dest))&dirflg=\(flag)") else { throw Problema("Destinazione non valida.") }
        daAprire.append(url)
        return json(["ok": true, "nota": "Mappe si apre con il percorso quando hai finito di parlare"])
    }

    // MARK: Messaggi automatici (Comando rapido «JARVIS Invia»)

    private func inviaMessaggio(_ i: [String: Any]) throws -> String {
        let numero = Strumenti.pulisci(i["numero"] as? String ?? "")
        let testo = (i["testo"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !numero.isEmpty else { throw Problema("Numero non valido.") }
        guard !testo.isEmpty else { throw Problema("Manca il testo del messaggio.") }
        let dati = try JSONSerialization.data(withJSONObject: ["numero": numero, "testo": testo])
        let ingresso = Strumenti.codifica(String(decoding: dati, as: UTF8.self))
        guard let url = URL(string: "shortcuts://run-shortcut?name=\(Strumenti.codifica(Strumenti.comandoInvio))&input=text&text=\(ingresso)") else {
            throw Problema("Non riesco a preparare il messaggio.")
        }
        daAprire.append(url)
        Task { await RegistroMessaggi.mandato(a: numero, testo: testo, whatsapp: false) }   // 7 nov: anche questo nell'ologramma di Messaggi
        return json(["ok": true, "nota": notaFuori(url, "il Comando rapido «\(Strumenti.comandoInvio)» lo invia appena hai finito di parlare, senza conferma")])
    }

    // MARK: Telefono: torcia, schermo, batteria e i comandi che passano dai Comandi rapidi

    private func torcia(_ i: [String: Any]) throws -> String {
        guard let d = AVCaptureDevice.default(for: .video), d.hasTorch else { throw Problema("Questo iPhone non ha la torcia.") }
        let azione = (i["azione"] as? String ?? "accendi").lowercased()
        let accendi = azione == "accendi" || azione == "on" || azione == "accesa"
        let livello = min(1, max(0.05, (i["livello"] as? Double) ?? (i["livello"] as? Int).map(Double.init) ?? 1))
        try d.lockForConfiguration()
        defer { d.unlockForConfiguration() }
        if accendi { try d.setTorchModeOn(level: Float(livello)) } else { d.torchMode = .off }
        return json(["ok": true, "torcia": accendi ? "accesa" : "spenta", "livello": accendi ? Int(livello * 100) : 0])
    }

    private func luminosita(_ i: [String: Any]) throws -> String {
        guard let v = (i["livello"] as? Double) ?? (i["livello"] as? Int).map(Double.init) else { throw Problema("Manca il livello (0-100).") }
        let livello = min(100, max(0, v))
        UIScreen.main.brightness = livello / 100
        return json(["ok": true, "luminosita": Int(livello)])
    }

    private func batteria() -> String {
        let d = UIDevice.current
        d.isBatteryMonitoringEnabled = true
        let livello = d.batteryLevel < 0 ? nil : Int((d.batteryLevel * 100).rounded())
        let stato: String
        switch d.batteryState {
        case .charging: stato = "in carica"
        case .full: stato = "carica completa"
        case .unplugged: stato = "a batteria"
        default: stato = "sconosciuto"
        }
        var out: [String: Any] = ["stato": stato, "risparmio_energetico": ProcessInfo.processInfo.isLowPowerModeEnabled]
        if let livello { out["percento"] = livello }
        return json(out)
    }

    /// Timer e sveglia: Comando rapido «JARVIS timer» / «JARVIS sveglia» con il valore come input.
    /// Non disturbare, Wi-Fi, Bluetooth: due comandi ciascuno, «JARVIS wifi on» e «JARVIS wifi off», senza input né condizioni.
    private func comandoTelefono(_ i: [String: Any]) throws -> String {
        let comando = (i["comando"] as? String ?? "").lowercased()
        let valore = String(describing: i["valore"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let nome: String
        var url: URL?
        switch comando {
        case "timer", "sveglia":
            nome = "JARVIS \(comando)"
            guard !valore.isEmpty else { throw Problema("Manca il valore (\(comando == "timer" ? "minuti" : "ora HH:mm")).") }
            url = URL(string: "shortcuts://run-shortcut?name=\(Strumenti.codifica(nome))&input=text&text=\(Strumenti.codifica(valore))")
        case "non_disturbare", "wifi", "bluetooth":
            let acceso = ["on", "si", "sì", "attiva", "acceso", "true", "1"].contains(valore)
            nome = "JARVIS \(comando == "non_disturbare" ? "non disturbare" : comando) \(acceso ? "on" : "off")"
            url = URL(string: "shortcuts://run-shortcut?name=\(Strumenti.codifica(nome))")
        default:
            throw Problema("Comando sconosciuto: \(comando). Scegli tra timer, sveglia, non_disturbare, wifi, bluetooth.")
        }
        guard let url else { throw Problema("Non riesco a preparare il comando.") }
        daAprire.append(url)
        return json(["ok": true, "nota": "il Comando rapido «\(nome)» parte appena hai finito di parlare; se il signore non l'ha ancora creato, iOS glielo dirà"])
    }

    /// Sul Mac: il Comando rapido «JARVIS Mac» (uno solo, con uno script che conosce solo questi comandi).
    /// Al comando passa un testo tipo «volume 60» o «apri Spotify»; il valore viene ripulito qui e controllato di nuovo nello script.
    private func comandoMac(_ i: [String: Any]) throws -> String {
        guard ProcessInfo.processInfo.isiOSAppOnMac else { throw Problema("Questo comando funziona solo sul Mac.") }
        let comando = (i["comando"] as? String ?? "").lowercased()
        let ammessi: Set<String> = ["volume", "muto", "musica", "apri", "cartella", "scura", "blocca", "screenshot",
                                    "riordina_scrivania", "ordina_download", "svuota_cestino"]
        guard ammessi.contains(comando) else { throw Problema("Comando sconosciuto: \(comando).") }
        let grezzo = String(describing: i["valore"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let valore = String(grezzo.filter { $0.isLetter || $0.isNumber || " .-_".contains($0) }.prefix(40))
        let testo = valore.isEmpty ? comando : "\(comando) \(valore)"
        guard let url = URL(string: "shortcuts://run-shortcut?name=\(Strumenti.codifica("JARVIS Mac"))&input=text&text=\(Strumenti.codifica(testo))") else {
            throw Problema("Non riesco a preparare il comando.")
        }
        daAprire.append(url)
        return json(["ok": true, "nota": "il Comando rapido «JARVIS Mac» (\(testo)) parte appena hai finito di parlare: rispondi con una frase brevissima"])
    }

    // MARK: Musica (ShazamKit)

    private func riconosciMusica(_ i: [String: Any]) async -> String {
        let secondi = (i["secondi"] as? Double) ?? (i["secondi"] as? Int).map(Double.init) ?? 15
        switch await Musica.riconosci(secondi: secondi) {
        case .trovato(let b):
            immaginiNuove.append(Immagine(titolo: "\(b.artista) – \(b.titolo)", miniatura: b.copertina?.absoluteString,
                                          grande: b.copertina?.absoluteString, pagina: (b.appleMusic ?? b.web)?.absoluteString, fonte: "Shazam"))
            var out: [String: Any] = ["trovato": true, "titolo": b.titolo, "artista": b.artista]
            if let a = b.album { out["album_o_sottotitolo"] = a }
            if let u = b.appleMusic { out["apple_music"] = u.absoluteString }
            if !b.generi.isEmpty { out["generi"] = b.generi }
            return json(out)
        case .nessuno:
            return json(["trovato": false, "nota": "nessun brano riconosciuto: forse la musica è troppo bassa o c'è troppo rumore"])
        case .errore(let e):
            return json(["trovato": false, "errore": e])
        }
    }

    private func apriAppleMusic(_ i: [String: Any]) throws -> String {
        var url: URL?
        if let s = i["url"] as? String, let u = URL(string: s), u.scheme == "https", u.host?.hasSuffix("music.apple.com") == true { url = u }
        if url == nil, let r = i["ricerca"] as? String, !r.isEmpty { url = URL(string: "https://music.apple.com/it/search?term=\(Strumenti.codifica(r))") }
        guard let url else { throw Problema("Mi serve il link di Apple Music o cosa cercare.") }
        daAprire.append(url)
        return json(["ok": true, "nota": "Apple Music si apre quando hai finito di parlare"])
    }

    // MARK: Foto della galleria

    private func fotoCerca(_ i: [String: Any]) async throws -> String {
        guard await FotoLocali.autorizza() else { throw Problema("Il signore non ha dato accesso alle foto: Impostazioni › Jarvis › Foto.") }
        var luogo: CLLocation?
        if let nome = i["luogo"] as? String, !nome.isEmpty {
            let trovati = try? await CLGeocoder().geocodeAddressString(nome)
            guard let pos = trovati?.first?.location else { throw Problema("Non trovo il luogo «\(nome)».") }
            luogo = pos
        }
        let cosa: [String] = (i["cosa"] as? [String]) ?? ((i["cosa"] as? String).map { $0.components(separatedBy: ",") } ?? [])
        let quante = (i["quante"] as? Int) ?? (i["quante"] as? Double).map { Int($0) } ?? 12
        // 5 dic · RICERCA in tutto il rullino: la descrizione (inglese) con l'indice nuovo, foto e video, e «guarda»
        let descrizione = (i["descrizione"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let tipo = TipoMedia(rawValue: (i["tipo"] as? String) ?? "tutto") ?? .tutto
        let guarda = (i["guarda"] as? Bool) ?? false
        let esito = await FotoLocali.cerca(cosa: cosa, descrizione: descrizione?.isEmpty == false ? descrizione : nil, tipo: tipo,
                                           da: Strumenti.data(i["da"]), a: Strumenti.data(i["a"]), luogo: luogo,
                                           raggioKm: 5, album: i["album"] as? String, quante: quante)
        immaginiNuove.append(contentsOf: esito.trovate.map { Immagine(fonte: "Le sue foto", locale: $0, secondi: esito.durate[$0]) })
        let video = esito.durate.count, foto = esito.trovate.count - video
        // 5 dic · FOTO nella tab alta (il signore, 04:13–05:06), ma solo quando la chiede lui (06:20: «cerca la foto coi graffiti,
        // aprimela nella tab; non che ogni foto che cerco me la apre per forza»): se la frase dice «tab» vanno lì, il primo grande;
        // se no si ricordano, per «mettila nella tab». Tutte, così «+N» e il visore arrivano anche alle altre
        // 14.0 (25), 8 dic (il signore, 02:11: «la tab è dinamica e si aggiorna con i nuovi risultati»): se la voce FOTO è già sullo
        // schermo, la ricerca nuova prende il suo posto; e ogni ricerca resta tra le ultime, da rimettere («quella di prima»)
        if !esito.trovate.isEmpty {
            let tutte = esito.trovate.prefix(60).map { MediaFilo(id: $0, secondi: esito.durate[$0]) }
            let filo = Filo.condiviso
            let aggiorna = filo.fotoNellaTab
            filo.ricordaFoto(Array(tutte), totale: esito.trovate.count, video: video, etichetta: fraseInCorso)
            if Strumenti.vuoleLaTab(fraseInCorso) || aggiorna { filo.mettiFotoNellaTab() }
        }
        var out: [String: Any] = ["trovate": esito.trovate.count, "foto": esito.righe, "esaminate": esito.esaminate,
                                  "nota_per_te": video > 0 ? "\(foto) foto e \(video) video, già sullo schermo del signore" : "le foto trovate sono già sullo schermo del signore"]
        if esito.descrizione { out["ordine"] = "dalla più simile alla descrizione" }
        if let n = esito.nota { out["nota"] = n }
        if guarda, let primo = esito.trovate.first {
            if esito.durate[primo] != nil {
                // il primo è un video: fotogrammi e parlato, come un video mandato in chat (circa 1 centesimo)
                if let letto = await RullinoClip.guarda(primo) {
                    fotoOcchi = letto.fotogrammi
                    out["guardato"] = "il primo risultato è un \(letto.nota). I fotogrammi sono allegati qui, in ordine di tempo: raccontalo come un video (cosa succede dall'inizio alla fine e cosa si sente), non fotogramma per fotogramma"
                } else {
                    out["guardato"] = "il primo risultato è un video che non si apre (forse è solo su iCloud e la rete non risponde): l'ha sullo schermo, non l'hai visto"
                }
            } else {
                // le prime 3 foto (dalla più simile, o dalla più recente)
                var dati: [Data] = []
                for id in esito.trovate.filter({ esito.durate[$0] == nil }).prefix(3) {
                    if let img = await FotoLocali.immagine(id: id, lato: 768), let j = img.jpegData(compressionQuality: 0.7) { dati.append(j) }
                }
                fotoOcchi = dati
                if !dati.isEmpty { out["guardate"] = "le prime \(dati.count) foto trovate sono allegate qui, nell'ordine delle righe" }
            }
        }
        return json(out)
    }

    // MARK: Occhi (fotocamera)

    private func guarda(video: Bool, zoom: Double = 1, registra: Bool = false, frontale: Bool = false) async -> (String, Bool) {
        guard let apri = apriOcchi else { return (json(["errore": "fotocamera non disponibile"]), true) }
        // 15.0 (23), 15 dic (issue 47, il signore: «guardami», «fai un selfie»): il selfie è una foto della fotocamera frontale;
        // il giro e il video da 10 secondi restano della fotocamera dietro
        let video = video && !frontale
        // 14.0 (18), 6 dic (il signore: «guarda che film sto guardando, fai un video così capisci»): il video vero di 10 secondi
        if registra, !frontale, let rec = registraOcchi {
            guard let letto = await rec(min(max(zoom, 0.5), 15)) else {
                return (json(["visto": false, "nota": "nessun video: il signore ha chiuso gli Occhi o la registrazione non è riuscita"]), false)
            }
            fotoOcchi = letto.fotogrammi
            return (json(["visto": true, "video": true, "fotogrammi": letto.fotogrammi.count,
                          "nota": "qui sono allegati i fotogrammi di un \(letto.nota), registrato adesso con gli Occhi. Raccontalo come un video: cosa succede e cosa si sente, non fotogramma per fotogramma"]), false)
        }
        // 13.9 (20) · ISSUE 23 (il signore, 28 nov 04:57: «ho aperto occhi dicendogli: Jarvis, apri occhi. Lui ha aperto e ha
        // scattato subito»): se ha chiesto solo di aprirli, senza una domanda su cosa c'è davanti, gli Occhi si aprono a mano e la
        // foto parte quando dice «scatta». «Cosa sto guardando?», «guarda là» e il giro scattano da soli come sempre.
        if !video, let apriMano = apriOcchiManuali, let f = Regia.condivisa.ultimaFrase?(), Date().timeIntervalSince(f.quando) < 60,
           Strumenti.soloApriOcchi(f.testo) {
            apriMano(frontale)
            return (json(["aperto": true, "visto": false,
                          "nota": "gli Occhi sono aperti e aspettano la foto. Adesso non c'è nessuna foto. Rispondi esattamente «Sistemi ottici attivi.» e nient'altro: niente spiegazioni su come si scatta, niente domande"]), false)
        }
        let foto = await apri(true, video, min(max(zoom, 0.5), 15), frontale)
        guard !foto.isEmpty else {
            return (json(["visto": false, "nota": "il signore ha chiuso la fotocamera o non ha dato il permesso: nessuna foto"]), false)
        }
        fotoOcchi = foto
        if let detta = domandaOcchi?() {
            return (json(["visto": true, "il_signore_ha_detto": detta,
                          "nota": "la foto appena scattata è allegata qui: il signore l'ha scattata a voce dicendo la frase in il_signore_ha_detto; rispondi a quella"]), false)
        }
        if foto.count > 1 {
            return (json(["visto": true, "fotogrammi": foto.count,
                          "nota": "qui sono allegati \(foto.count) fotogrammi in ordine di tempo, presi durante un giro di 5 secondi mentre il signore muoveva il telefono: è una sola scena, mettili insieme e rispondi"]), false)
        }
        if frontale {
            return (json(["visto": true, "frontale": true,
                          "nota": "la foto appena scattata dalla fotocamera frontale (selfie) è allegata qui: c'è il signore, e chi gli sta dietro. Guardala e rispondi al signore"]), false)
        }
        return (json(["visto": true, "nota": "la foto appena scattata dalla fotocamera posteriore è allegata qui: guardala e rispondi al signore"]), false)
    }

    /// 13.9 (20): la frase chiede solo di aprire gli Occhi («apri gli occhi», «fammi un piacere, apri occhi», «accendi la fotocamera»),
    /// senza chiedere cosa c'è davanti («cosa vedi», «che cos'è», «guarda»…).
    nonisolated static func soloApriOcchi(_ frase: String) -> Bool {
        let t = frase.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "it_IT")).lowercased()
            .replacingOccurrences(of: "[^a-z0-9 ]", with: " ", options: .regularExpression)
            .split(separator: " ").map(String.init)
        guard !t.isEmpty, t.count <= 10 else { return false }
        let apre = t.contains { ["apri", "aprimi", "accendi", "attiva", "apra", "accenda"].contains($0) }
        let occhi = t.contains { ["occhi", "occhio", "fotocamera"].contains($0) }
        // («che», «come» no: «apri gli occhi che ti faccio vedere» è ancora un'apertura; nel dubbio a mano, aspettando «scatta»)
        let chiede = t.contains { ["cosa", "cos", "quale", "quanto", "quanti", "dove", "guarda", "guardami", "vedi", "dimmi", "leggi",
                                   "leggimi", "descrivi", "riconosci", "scatta", "giro"].contains($0) }
        if apre && occhi && !chiede { return true }
        // 13.9 (22) (il signore, 28 nov 07:05: «diciamo Jarvis guarda e va nell'app Occhi»; «in chat gli chiediamo di scattare una
        // foto e ci apre Occhi»): «guarda», «guarda qui», «guarda un po'», «scatta una foto», «fammi una foto», «fotografa» da soli
        // (senza una domanda su cosa c'è) aprono gli Occhi a mano: le foto si scattano e si scelgono, e partono insieme
        let riempitivi: Set<String> = ["jarvis", "sir", "qui", "qua", "un", "po", "una", "la", "mi", "per", "favore", "piacere", "fammi",
                                       "fai", "ora", "adesso", "subito", "dai", "ehi", "allora", "senti", "foto", "fotografia", "puoi", "potresti"]
        let ordini: Set<String> = ["guarda", "guardi", "scatta", "scatti", "fotografa", "fotografi"]
        let resto = t.filter { !riempitivi.contains($0) }
        let soloFoto = t.contains("foto") && t.contains { ["fai", "fammi", "scatta", "scatti", "fare"].contains($0) }
        return t.count <= 6 && (resto.count == 1 && ordini.contains(resto[0]) || resto.isEmpty && soloFoto
                                || resto == ["fare"] && soloFoto)
    }

    // MARK: Browser interno

    private func apriPaginaWeb(_ i: [String: Any]) throws -> String {
        guard var s = (i["url"] as? String)?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { throw Problema("Manca l'indirizzo.") }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        guard let url = URL(string: s), url.scheme == "https" || url.scheme == "http" else { throw Problema("Indirizzo non valido.") }
        apriPagina?(url)
        return json(["ok": true, "nota": "la pagina è aperta nel browser dell'app"])
    }

    // MARK: Utilità

    struct Problema: LocalizedError {
        let messaggio: String
        init(_ m: String) { messaggio = m }
        nonisolated var errorDescription: String? { messaggio }
    }

    private func json(_ o: [String: Any]) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: o) else { return "{}" }
        return String(decoding: d, as: UTF8.self)
    }

    static func data(_ valore: Any?) -> Date? {
        guard let s = valore as? String, !s.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: s) { return d }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: s) { return d }
        let solo = DateFormatter()
        solo.locale = Locale(identifier: "en_US_POSIX")
        solo.timeZone = .current
        for formato in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            solo.dateFormat = formato
            if let d = solo.date(from: s) { return d }
        }
        return nil
    }

    static func leggibile(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "EEEE d MMMM, HH:mm"
        return f.string(from: d)
    }

    static func pulisci(_ numero: String) -> String {
        numero.filter { $0.isNumber || $0 == "+" }
    }

    static func codifica(_ testo: String) -> String {
        // solo ASCII non riservato: lettere accentate, spazi, & e + vengono codificati
        let ammessi = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return testo.addingPercentEncoding(withAllowedCharacters: ammessi) ?? ""
    }
}
