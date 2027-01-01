#if os(iOS)
import SwiftUI
import Contacts
import UIKit
import AppIntents
import Combine

// MARK: - La rubrica, condivisa da Messaggi e Telefono

nonisolated struct Contatto: Identifiable, Hashable, Sendable {
    let id: String
    let nome: String
    let numeri: [(etichetta: String, numero: String)]
    var iniziale: String { String(nome.prefix(1)).uppercased() }
    var primoNumero: String? { numeri.first?.numero }

    static func == (a: Contatto, b: Contatto) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

@MainActor
enum Rubrica {
    private static let negozio = CNContactStore()
    private static var cache: [Contatto] = []

    static func autorizza() async -> Bool {
        await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            negozio.requestAccess(for: .contacts) { @Sendable ok, _ in c.resume(returning: ok) }
        }
    }

    /// 14 nov: in rubrica c'è qualcuno che si chiama proprio così (il nome, o nome e cognome)? Solo coi contatti già letti (la
    /// regia lo chiede senza aspettare: «mandalo a Foto» è la sezione, a meno che Foto non sia una persona).
    static func chiamatoCosi(_ detto: String) -> Bool {
        let k = Regia.chiave(detto)
        guard !k.isEmpty else { return false }
        return cache.contains { c in Regia.chiave(c.nome) == k || Regia.chiave(String(c.nome.split(separator: " ").first ?? "")) == k }
    }

    /// Tutti i contatti con almeno un numero, in ordine alfabetico (letti una volta, poi dalla cache).
    static func tutti() async -> [Contatto] {
        if !cache.isEmpty { return cache }
        guard await autorizza() else { return [] }
        let chiavi = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactOrganizationNameKey, CNContactPhoneNumbersKey] as [CNKeyDescriptor]
        let richiesta = CNContactFetchRequest(keysToFetch: chiavi)
        richiesta.sortOrder = .givenName
        var out: [Contatto] = []
        try? negozio.enumerateContacts(with: richiesta) { c, _ in
            guard !c.phoneNumbers.isEmpty else { return }
            var nome = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            if nome.isEmpty { nome = c.nickname.isEmpty ? c.organizationName : c.nickname }
            guard !nome.isEmpty else { return }
            let numeri = c.phoneNumbers.map { n -> (String, String) in
                (n.label.map { CNLabeledValue<NSString>.localizedString(forLabel: $0) } ?? "", n.value.stringValue)
            }
            out.append(Contatto(id: c.identifier, nome: nome, numeri: numeri))
        }
        cache = out
        return out
    }

    /// Numero pulito per tel:, sms: e WhatsApp.
    static func pulisci(_ numero: String) -> String {
        var n = numero.filter { "+0123456789".contains($0) }
        if n.hasPrefix("00") { n = "+" + n.dropFirst(2) }
        return n
    }

    /// Il numero in formato internazionale per WhatsApp (senza +; i numeri italiani senza prefisso prendono 39).
    static func internazionale(_ numero: String) -> String {
        let n = pulisci(numero)
        if n.hasPrefix("+") { return String(n.dropFirst()) }
        return (n.hasPrefix("3") && n.count == 10) || n.hasPrefix("0") ? "39" + n : n
    }
}

/// Le chiamate e i messaggi fatti da JARVIS, ricordati sul telefono (iOS non lascia leggere il registro del sistema).
nonisolated struct VoceRegistro: Codable, Identifiable, Sendable {
    var id = UUID()
    let nome: String
    let numero: String
    let quando: Date
    let tipo: String        // "chiamata", "imessage", "whatsapp"
    var testo: String? = nil
}

enum Registro {
    static func leggi(_ chiave: String) -> [VoceRegistro] {
        guard let d = UserDefaults.standard.data(forKey: chiave) else { return [] }
        return (try? JSONDecoder().decode([VoceRegistro].self, from: d)) ?? []
    }
    static func aggiungi(_ v: VoceRegistro, a chiave: String) {
        var voci = leggi(chiave)
        voci.insert(v, at: 0)
        if let d = try? JSONEncoder().encode(Array(voci.prefix(100))) { UserDefaults.standard.set(d, forKey: chiave) }
    }
    static func svuota(_ chiave: String) { UserDefaults.standard.removeObject(forKey: chiave) }
}

extension Notification.Name {
    /// Un messaggio nuovo nel registro (mandato da JARVIS o ricevuto): l'ologramma di Messaggi si rilegge.
    nonisolated static let messaggiCambiati = Notification.Name("jarvisMessaggiCambiati")
}

/// 7 nov sera (il signore: «vorrei si vedessero almeno gli ultimi 5 ricevuti, poi sostituiti da quelli nuovi»): iOS non lascia
/// leggere Messaggi a nessuna app, quindi i messaggi li porta l'automazione di Comandi «Quando ricevo un messaggio» (iMessage e
/// SMS) con l'azione «Messaggio ricevuto» di JARVIS. Restano sul telefono (registroRicevuti, gli ultimi 100). Anche i messaggi
/// mandati da JARVIS da ogni parte (a voce, Ti penso di Bea) entrano nel registro di Messaggi: prima solo quelli della sezione.
enum RegistroMessaggi {
    static let ricevuti = "registroRicevuti"
    static let mandati = "registroMessaggi"

    static func ricevuto(da mittente: String, testo: String) async {
        let m = mittente.trimmingCharacters(in: .whitespacesAndNewlines)
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !m.isEmpty || !t.isEmpty else { return }
        let nome = await nome(di: m)
        let voce = VoceRegistro(nome: nome, numero: m, quando: Date(), tipo: "imessage", testo: t)
        Registro.aggiungi(voce, a: ricevuti)
        NotificationCenter.default.post(name: .messaggiCambiati, object: nil)
        Iniziativa.condivisa.messaggio(voce)          // 14 nov: con JARVIS davanti lo dice lui («Bea le ha scritto mentre parlavamo»)
    }

    /// Un messaggio mandato da JARVIS fuori dalla sezione Messaggi (a voce, Bea): il nome dalla rubrica, se c'è.
    static func mandato(a numero: String, testo: String, whatsapp: Bool) async {
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !numero.isEmpty, !t.isEmpty else { return }
        let nome = await nome(di: numero)
        Registro.aggiungi(VoceRegistro(nome: nome, numero: numero, quando: Date(), tipo: whatsapp ? "whatsapp" : "imessage", testo: t), a: mandati)
        NotificationCenter.default.post(name: .messaggiCambiati, object: nil)
    }

    /// Il nome in rubrica di un numero (le ultime 9 cifre); un nome già scritto resta com'è.
    static func nome(di mittente: String) async -> String {
        let cifre = mittente.filter(\.isNumber)
        guard cifre.count >= 6 else { return mittente.isEmpty ? "Sconosciuto" : mittente }
        let coda = String(cifre.suffix(9))
        for c in await Rubrica.tutti() where c.numeri.contains(where: { $0.numero.filter(\.isNumber).hasSuffix(coda) }) {
            return c.nome
        }
        return mittente
    }
}

/// L'azione per l'automazione di Comandi: «Quando ricevo un messaggio» (Mittente: chiunque) → «Messaggio ricevuto» di JARVIS, con
/// il mittente e il contenuto del messaggio. Non apre l'app.
struct MessaggioRicevuto: AppIntent {
    nonisolated static var title: LocalizedStringResource { "Messaggio ricevuto" }
    nonisolated static var description: IntentDescription {
        IntentDescription("Passa a Jarvis un messaggio appena arrivato (chi lo manda e il testo): resta sul telefono e compare nell'ologramma di Messaggi.")
    }
    @Parameter(title: "Mittente") var mittente: String
    @Parameter(title: "Testo") var testo: String

    func perform() async throws -> some IntentResult {
        let m = mittente, t = testo
        await RegistroMessaggi.ricevuto(da: m, testo: t)
        return .result()
    }
}

/// La riga di un contatto, con l'iniziale nel cerchio.
struct RigaContatto: View {
    let c: Contatto
    var sotto: String? = nil
    let tinta: Color
    var body: some View { let _ = RegistaTocco.conta("RigaContatto");
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(tinta.opacity(0.18))
                Text(c.iniziale).font(.system(size: 15, weight: .bold)).foregroundStyle(tinta)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.nome).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Text(sotto ?? c.primoNumero ?? "").font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue).lineLimit(1)
            }
            Spacer()
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Le bozze (4 nov, il signore)

/// Le bozze restano, come in Messaggi e Mail di iOS: il messaggio che sta scrivendo (con il contatto) e la conversazione
/// incollata nel Confidente si ritrovano riaprendo, anche dopo aver chiuso l'app. Solo sul telefono, in un file protetto
/// (cifrato quando l'iPhone è bloccato); con l'invio, o con «Cancella», la bozza sparisce.
nonisolated enum Bozze {
    nonisolated struct Messaggio: Codable, Sendable { var contatto: String; var nome: String; var numero: String?; var testo: String }
    nonisolated struct Confidente: Codable, Sendable { var testo: String; var domanda: String }

    private static func file(_ nome: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let u = base.appendingPathComponent("Bozze", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u.appendingPathComponent(nome + ".json")
    }

    static func leggi<T: Decodable>(_ nome: String, come: T.Type) -> T? {
        guard let u = file(nome), let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    static func scrivi<T: Encodable>(_ nome: String, _ valore: T) {
        guard let u = file(nome), let d = try? JSONEncoder().encode(valore) else { return }
        try? d.write(to: u, options: [.atomic, .completeFileProtection])
    }

    static func cancella(_ nome: String) {
        guard let u = file(nome) else { return }
        try? FileManager.default.removeItem(at: u)
    }
}

// MARK: - MESSAGGI: si detta a voce, si manda su iMessage o WhatsApp

struct VistaMessaggi: View {
    let chiedi: (String) -> Void
    private let tinta = Color.ciano
    enum Canale: String, CaseIterable, Identifiable { case imessage = "iMessage", whatsapp = "WhatsApp"; var id: String { rawValue } }

    @StateObject private var dettatura = Wiretap()
    @State private var contatti: [Contatto] = []
    @State private var cerca = ""
    @State private var scelto: Contatto?
    @State private var numeroScelto: String?
    @AppStorage("messaggiCanale") private var canale: Canale = .imessage
    @State private var testo = ""
    @State private var registro: [VoceRegistro] = Registro.leggi("registroMessaggi")
    @State private var ricevuti: [VoceRegistro] = Registro.leggi(RegistroMessaggi.ricevuti)   // 7 nov: dall'automazione di Comandi
    @State private var esito: String?
    @State private var caricato = false
    @State private var giroBozza = 0
    @State private var apertoTab: String?             // 14.0 (37): il messaggio toccato nella 3V (LEGGI · RISPONDI)
    @FocusState private var scrivendo: Bool

    var body: some View { let _ = RegistaTocco.conta("Canale");
        CorniceScheda(titolo: "Messaggi", sottotitolo: scelto.map { "a \($0.nome) · \(canale.rawValue)" } ?? "scelga a chi scrivere", icona: "message", tinta: tinta, pronto: caricato) {
            OlogrammaMessaggi(dati: messaggiOlo).corniceOlo(tinta)          // v267: BOLLE, in testa come nelle altre sezioni
            if let s = scelto {
                destinatario(s)
                dettatore
                    .id("messaggiTesto")                     // 12 nov (CampoInAlto): scrivendo, in cima con i canali e Invia sotto
                canali
                TastoJarvis(testo: "Invia su \(canale.rawValue)", icona: "paperplane.fill", tinta: tinta) { invia() }
                    .disabled(testo.trimmingCharacters(in: .whitespaces).isEmpty || numeroScelto == nil)
                    .opacity(testo.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                if let esito { Text(esito).font(.footnote).foregroundStyle(tinta) }
            } else {
                rubrica
            }
            if !registro.isEmpty && scelto == nil {
                Pannello(titolo: "ULTIMI MESSAGGI DI JARVIS", tinta: tinta) {
                    ForEach(registro.prefix(8)) { v in
                        Button { riprendi(v) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: v.tipo == "whatsapp" ? "phone.bubble" : "message").foregroundStyle(tinta).frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(v.nome).font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                                    Text(v.testo ?? "").font(.system(size: 12)).foregroundStyle(Color.tenue).lineLimit(1)
                                }
                                Spacer()
                                Text(v.quando.formatted(date: .numeric, time: .shortened)).font(.system(size: 9, design: .monospaced)).foregroundStyle(Color.tenue)
                            }
                            .contentShape(Rectangle())                                     // tutta la riga, anche il vuoto in mezzo
                        }
                        .buttonStyle(.plain)
                    }
                    Button(role: .destructive) { Registro.svuota("registroMessaggi"); registro = [] } label: { Label("Svuota", systemImage: "trash").font(.footnote) }.tint(.red)
                }
            }
        }
        .task {
            contatti = await Rubrica.tutti()
            caricato = true
            riprendiBozza()
        }
        // 7 nov: un messaggio arrivato (o mandato da JARVIS altrove) mentre la sezione è aperta: l'ologramma lo fa nascere subito
        .onReceive(NotificationCenter.default.publisher(for: .messaggiCambiati)) { _ in
            registro = Registro.leggi(RegistroMessaggi.mandati)
            ricevuti = Registro.leggi(RegistroMessaggi.ricevuti)
        }
        .onDisappear { dettatura.ferma() }
        // 1 gen 2027: con un'altra sezione davanti (o JARVIS) la dettatura si ferma, le parole restano nel messaggio. Prima il microfono restava acceso da
        // dietro: JARVIS non sentiva più, e toccando il reattore diceva che era del Wiretap
        .chiudiFoglioDietro { dettatura.ferma() }
        // 4 nov (il signore): la bozza resta, come in Messaggi di iOS
        .onChange(of: testo) { salvaBozza() }
        .onChange(of: numeroScelto) { salvaBozza() }
        .onChange(of: scelto) { salvaBozza() }
        // 12 nov (CampoInAlto): toccato il campo, la pagina lo porta in cima: la rubrica (o Invia) resta sopra la tastiera
        .onChange(of: scrivendo) { _, su in if su { CampoInAlto.porta(scelto == nil ? "messaggiCerca" : "messaggiTesto") } }
        .regia("Messaggi", stato: testoSchermo, azioni: azioniRegia)     // 12.0 (10): la regia
        // 14.0 (33): la scheda nella 3V (come la pagina di prova): gli ultimi ricevuti; un tocco e risponde a voce (JARVIS chiede cosa
        // scrivere, poi «lo mando?» come sempre)
        // 14.0 (37) (il signore, 10 dic: «dargli una logica, fargli fare qualcosa»): un tocco su un messaggio mostra LEGGI (JARVIS lo
        // legge, senza cervello) e RISPONDI (la risposta dettata a JARVIS); con la bozza pronta INVIA · ANNULLA qui, senza aprire Messaggi
        .schedaTab("Messaggi", perLaTab) { id in
            switch id {
            case "leggi":
                guard let v = ricevuti.first(where: { $0.id.uuidString == apertoTab }) else { return nil }
                MiniSezioni.annuncia?("\(v.nome) scrive: \(v.testo ?? "")", false)
                return nil
            case "rispondi":
                guard let v = ricevuti.first(where: { $0.id.uuidString == apertoTab }) else { return nil }
                MiniSezioni.chiedi?("Jarvis, voglio rispondere a \(v.nome): chiedimi cosa scrivere, poi mandalo.")
                return "Mi detti la risposta per \(v.nome)…"
            case "invia":
                guard let s = scelto, numeroScelto != nil, !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                let c = canale
                invia()
                apertoTab = nil
                return c == .imessage ? "Inviato a \(s.nome)" : "WhatsApp è aperto col messaggio per \(s.nome): tocchi Invia"
            case "annulla":
                testo = ""
                return "Annullato"
            default:
                guard ricevuti.contains(where: { $0.id.uuidString == id }) else { return nil }
                apertoTab = apertoTab == id ? nil : id
                return nil
            }
        }
    }

    private var perLaTab: MiniSezioni.Dati {
        let n = ricevuti.count
        let grande: String = n == 0 ? "Nessun messaggio" : (n == 1 ? "1 messaggio" : "\(n) messaggi")
        let piccole: [String] = n == 0 ? [] : ["Un tocco: LEGGI o RISPONDI qui"]
        let voci: [MiniSezioni.Voce] = ricevuti.prefix(3).map { v in
            let quando: String = v.quando.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated))
            return MiniSezioni.Voce(id: v.id.uuidString, testo: "\(v.nome): \(v.testo ?? "")", coda: quando)
        }
        let bozza = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        if let s = scelto, numeroScelto != nil, !bozza.isEmpty {
            return MiniSezioni.Dati(grande: grande, piccole: piccole, voci: voci,
                                    tasti: [MiniSezioni.Tasto(id: "invia", testo: "INVIA", frasi: ["invia", "mandalo"]),
                                            MiniSezioni.Tasto(id: "annulla", testo: "ANNULLA", frasi: ["annulla il messaggio"])],
                                    nota: "Per \(s.nome): «\(bozza)»")
        }
        let tasti: [MiniSezioni.Tasto] = apertoTab == nil ? [] : [MiniSezioni.Tasto(id: "leggi", testo: "LEGGI", frasi: ["leggimelo", "leggi il messaggio"]),
                                                                   MiniSezioni.Tasto(id: "rispondi", testo: "RISPONDI", frasi: ["rispondi", "rispondigli", "rispondile"])]
        return MiniSezioni.Dati(grande: grande, piccole: piccole, voci: voci, tasti: tasti)
    }

    // MARK: 12.0 (10) · La regia

    /// Cosa sa fare Messaggi per JARVIS: scegliere a chi scrivere, scrivere o completare il testo, il canale, e inviare (solo col
    /// sì del signore: l'invio lo controlla l'app, come la conferma di tutte le azioni che escono verso il mondo).
    private var azioniRegia: [AzioneRegia] {
        [
            AzioneRegia("a", "sceglie a chi scrivere (nome in rubrica)", valore: "chi",
                        frasi: ["scrivi a *", "messaggio a *", "scrivi un messaggio a *", "manda un messaggio a *", "scriviamo a *"]) { v in
                regiaA(v["chi"] ?? "")
            },
            AzioneRegia("testo", "scrive il testo del messaggio (al posto di quello che c'è)", valore: "testo") { v in
                let t = (v["testo"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard scelto != nil else { return .no("prima scegli a chi scrivere (azione a)") }
                testo = t
                return .fatto("bozza: «\(t)»")
            },
            AzioneRegia("aggiungi", "aggiunge in fondo al testo", valore: "testo") { v in
                let t = (v["testo"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard scelto != nil, !t.isEmpty else { return .no("niente da aggiungere") }
                testo = (testo + " " + t).trimmingCharacters(in: .whitespaces)
                return .fatto("bozza: «\(testo)»")
            },
            AzioneRegia("canale", "iMessage o WhatsApp", valore: "nome",
                        frasi: ["su whatsapp", "con whatsapp", "whatsapp", "su imessage", "con imessage", "imessage", "sms", "con un sms"]) { v in
                regiaCanale(v["nome"] ?? "")
            },
            AzioneRegia("cambia", "torna alla rubrica per scegliere un altro destinatario", frasi: ["cambia destinatario", "un altro contatto"]) { _ in
                dettatura.ferma()
                scelto = nil
                esito = nil
                return .fatto("rubrica: scegli a chi scrivere", battuta: { Battute.lampo() })
            },
            AzioneRegia("svuota", "cancella il testo scritto", conferma: true) { _ in
                testo = ""
                return .fatto("testo cancellato")
            },
            AzioneRegia("invia", "manda il messaggio così com'è", conferma: true) { _ in
                guard let s = scelto, numeroScelto != nil, !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return .no("manca il destinatario o il testo")
                }
                let mandato = testo
                let c = canale
                if let dopo = Regia.condivisa.dopoLaVoce { dopo { invia() } } else { invia() }
                return .fatto(c == .imessage ? "inviato a \(s.nome): «\(mandato)»" : "WhatsApp si apre col messaggio pronto per \(s.nome): tocca Invia lui")
            },
        ]
    }

    private func regiaA(_ chi: String) -> EsitoRegia {
        let nome = chi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nome.isEmpty, FineFrase.paroleNude(nome).count <= 3 else { return .no("«\(chi)»: troppo lungo per un nome") }
        guard let c = Regia.scegli(nome, fra: contatti, testo: { $0.nome }) else {
            cerca = nome
            return .no("\(nome) non è in rubrica", battuta: { "Non trovo \(nome) in rubrica, Sir. Ho messo il nome nella ricerca." })
        }
        scegli(c)
        return .fatto("destinatario: \(c.nome) (\(numeroScelto ?? "senza numero")), canale \(canale.rawValue)", battuta: { Battute.messaggioA(c.nome) })
    }

    private func regiaCanale(_ nome: String) -> EsitoRegia {
        let k = Regia.chiave(nome)
        let nuovo: Canale = k.contains("whats") ? .whatsapp : .imessage
        Suoni.tocco()
        canale = nuovo
        return .fatto("canale \(nuovo.rawValue)", battuta: { Battute.messaggioCanale(nuovo.rawValue) })
    }

    /// 8 nov notte: cosa vede JARVIS dei Messaggi (a chi scrive, il canale, la bozza; senza nessuno scelto, la ricerca e gli ultimi).
    private var testoSchermo: String {
        if let s = scelto {
            var chi = "destinatario scelto: \(s.nome)"
            if let n = numeroScelto { chi += " (\(n))" }
            let bozza: String = Schermo.campo("bozza scritta (non ancora inviata)", testo, massimo: 1500) ?? "bozza vuota"
            return Schermo.unisci("Messaggi", [chi, "canale: \(canale.rawValue)", bozza, esito.map { "esito: \($0)" }])
        }
        let ultimi: [String] = registro.prefix(5).map { "a \($0.nome): «\(($0.testo ?? "").prefix(120))»" }
        let arrivati: [String] = ricevuti.prefix(5).map { "da \($0.nome): «\(($0.testo ?? "").prefix(120))»" }
        let mandati: String? = ultimi.isEmpty ? nil : "ultimi mandati da JARVIS: " + ultimi.joined(separator: "; ")
        let arrivo: String? = arrivati.isEmpty ? nil : "ultimi arrivati: " + arrivati.joined(separator: "; ")
        return Schermo.unisci("Messaggi", ["nessun destinatario scelto", Schermo.campo("cerca", cerca), mandati, arrivo])
    }

    /// v267: i messaggi per l'ologramma BOLLE (i più nuovi, la persona scelta, il canale). 7 nov: mandati da JARVIS e ricevuti,
    /// gli ultimi 5 fra tutti.
    private var messaggiOlo: MessaggiOlo {
        let mandati = registro.prefix(5).map { MessaggiOlo.Voce(id: $0.id, nome: $0.nome, testo: $0.testo ?? "", quando: $0.quando, tipo: $0.tipo) }
        let arrivati = ricevuti.prefix(5).map { MessaggiOlo.Voce(id: $0.id, nome: $0.nome, testo: $0.testo ?? "", quando: $0.quando, tipo: $0.tipo, ricevuto: true) }
        let tutti = (mandati + arrivati).sorted { ($0.quando ?? .distantPast) > ($1.quando ?? .distantPast) }
        return MessaggiOlo(voci: Array(tutti.prefix(5)), totale: registro.count + ricevuti.count, scelto: scelto?.nome, canale: canale.rawValue)
    }

    /// Riaprendo: il messaggio lasciato a metà, con il suo contatto.
    private func riprendiBozza() {
        guard scelto == nil, testo.isEmpty, let b = Bozze.leggi("messaggio", come: Bozze.Messaggio.self),
              !b.testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let numeri: [(etichetta: String, numero: String)] = b.numero.map { [(etichetta: "", numero: $0)] } ?? []
        let c = contatti.first(where: { $0.id == b.contatto }) ?? Contatto(id: b.contatto, nome: b.nome, numeri: numeri)
        scelto = c
        numeroScelto = b.numero ?? c.primoNumero
        testo = b.testo
    }

    /// La bozza si scrive un attimo dopo l'ultimo tasto; senza testo (inviato, «Cancella», contatto tolto) sparisce.
    private func salvaBozza() {
        giroBozza += 1
        let mio = giroBozza
        guard let s = scelto, !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { Bozze.cancella("messaggio"); return }
        let b = Bozze.Messaggio(contatto: s.id, nome: s.nome, numero: numeroScelto, testo: testo)
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            if mio == giroBozza { Bozze.scrivi("messaggio", b) }
        }
    }

    private var filtrati: [Contatto] {
        let c = cerca.trimmingCharacters(in: .whitespaces).lowercased()
        return c.isEmpty ? contatti : contatti.filter { $0.nome.lowercased().contains(c) || $0.numeri.contains { $0.numero.contains(c) } }
    }

    @ViewBuilder private var rubrica: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(tinta)
            TextField("Cerchi un contatto", text: $cerca).foregroundStyle(.white).focused($scrivendo)
                .campoRegia("contatto", testo: $cerca, cerca: true)      // 12.0 (12) · B2
            if !cerca.isEmpty { Button { cerca = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) } }
        }
        .padding(12).background(tinta.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 12))
        .id("messaggiCerca")                                 // 12 nov (CampoInAlto): con la tastiera su, in cima con i contatti sotto
        TastoJarvis(testo: "Detti a JARVIS: «scrivi a Marco…»", icona: "waveform", tinta: tinta) { chiedi("Jarvis, voglio mandare un messaggio: dimmi tu a chi e cosa, poi lo mandi.") }
        if contatti.isEmpty && caricato {
            Text("Rubrica vuota o non autorizzata: Impostazioni › JARVIS › Contatti.").font(.footnote).foregroundStyle(Color.tenue)
        }
        ForEach(filtrati.prefix(cerca.isEmpty ? 40 : 60)) { c in
            Button { scegli(c) } label: { RigaContatto(c: c, tinta: tinta) }.buttonStyle(.plain)
            Divider().overlay(tinta.opacity(0.12))
        }
    }

    private func destinatario(_ s: Contatto) -> some View {
        Pannello(tinta: tinta) {
            HStack {
                RigaContatto(c: s, sotto: numeroScelto, tinta: tinta)
                Button { Suoni.tocco(); dettatura.ferma(); scelto = nil; testo = ""; esito = nil } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Color.tenue).areaDito(9)
                }
            }
            if s.numeri.count > 1 {
                Picker("Numero", selection: Binding(get: { numeroScelto ?? "" }, set: { numeroScelto = $0 })) {
                    ForEach(s.numeri, id: \.numero) { n in Text("\(n.etichetta) \(n.numero)").tag(n.numero) }
                }
                .pickerStyle(.menu).tint(tinta)
            }
        }
    }

    /// Dettatura: tocchi il microfono, parli, il testo compare; si può correggere a mano.
    private var dettatore: some View {
        Pannello(titolo: dettatura.attivo ? "LA ASCOLTO…" : "IL MESSAGGIO", tinta: tinta) {
            TextEditor(text: $testo)
                .campoRegia("messaggio", testo: $testo)                // 12.0 (12) · B2 (l'invio resta «invia», col sì)
                .scrollContentBackground(.hidden)
                .font(.system(size: 17))
                .foregroundStyle(.white)
                .frame(minHeight: 90)
                .focused($scrivendo)
                .overlay(alignment: .topLeading) {
                    if testo.isEmpty && !dettatura.attivo {
                        Text("Tocchi il microfono e detti, oppure scriva qui.").font(.system(size: 15)).foregroundStyle(Color.tenue).padding(.top, 8).padding(.leading, 4).allowsHitTesting(false)
                    }
                }
            HStack(spacing: 12) {
                Button {
                    if dettatura.attivo { fermaDettatura() } else { Task { await avviaDettatura() } }
                } label: {
                    ZStack {
                        Circle().fill(dettatura.attivo ? Color.red : tinta).frame(width: 58, height: 58)
                            .shadow(color: (dettatura.attivo ? Color.red : tinta).opacity(0.6), radius: dettatura.attivo ? 14 : 6)
                        Image(systemName: dettatura.attivo ? "stop.fill" : "mic.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(Color.fondo)
                    }
                }
                .buttonStyle(StileStark())
                if dettatura.attivo {
                    OndaWiretap(livello: dettatura.livello, attivo: true).frame(height: 40)
                } else {
                    Text(testo.isEmpty ? "Dettatura sul telefono, in italiano" : "\(testo.count) caratteri").font(.system(size: 11)).foregroundStyle(Color.tenue)
                    Spacer()
                    if !testo.isEmpty { Button { testo = ""; Suoni.tocco() } label: { Text("Cancella").font(.system(size: 12)) }.tint(tinta) }
                }
            }
        }
        .onChange(of: dettatura.testo) { _, nuovo in if dettatura.attivo { testo = (base + " " + nuovo).trimmingCharacters(in: .whitespaces) } }
    }

    @State private var base = ""

    private var canali: some View {
        HStack(spacing: 8) {
            ForEach(Canale.allCases) { c in
                Button { Suoni.tocco(); canale = c } label: {
                    Label(c.rawValue, systemImage: c == .imessage ? "message.fill" : "phone.bubble.fill")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity).frame(height: 40)
                        .foregroundStyle(canale == c ? Color.fondo : tinta)
                        .background(canale == c ? tinta : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(tinta.opacity(0.6), lineWidth: 1))
                        .areaDito(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))     // tutto il tasto, anche quello non scelto
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func scegli(_ c: Contatto) {
        Suoni.tocco()
        scrivendo = false
        scelto = c
        numeroScelto = c.primoNumero
        esito = nil
    }

    private func avviaDettatura() async {
        scrivendo = false
        base = testo
        Suoni.ascolto()
        await dettatura.avvia()
    }

    private func fermaDettatura() {
        dettatura.ferma()
        testo = (base + " " + dettatura.testo).trimmingCharacters(in: .whitespaces)
        Suoni.pronto()
    }

    private func riprendi(_ v: VoceRegistro) {
        if let c = contatti.first(where: { $0.nome == v.nome }) { scegli(c) } else {
            scegli(Contatto(id: v.numero, nome: v.nome, numeri: [("", v.numero)]))
        }
        canale = v.tipo == "whatsapp" ? .whatsapp : .imessage
    }

    /// iMessage/SMS: il Comando rapido «JARVIS invia» lo manda senza conferma. WhatsApp: si apre con il testo pronto, l'invio è suo.
    private func invia() {
        guard let s = scelto, let numero = numeroScelto else { return }
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        dettatura.ferma()
        let url: URL?
        switch canale {
        case .imessage:
            let dati = try? JSONSerialization.data(withJSONObject: ["numero": Rubrica.pulisci(numero), "testo": t])
            let ingresso = Strumenti.codifica(String(decoding: dati ?? Data(), as: UTF8.self))
            url = URL(string: "shortcuts://run-shortcut?name=\(Strumenti.codifica(Strumenti.comandoInvio))&input=text&text=\(ingresso)")
        case .whatsapp:
            url = URL(string: "https://wa.me/\(Rubrica.internazionale(numero))?text=\(Strumenti.codifica(t))")
        }
        guard let url else { esito = "Non riesco a preparare il messaggio."; return }
        Suoni.pronto()
        Aptica.tocca(.medium)
        Registro.aggiungi(VoceRegistro(nome: s.nome, numero: numero, quando: Date(), tipo: canale == .whatsapp ? "whatsapp" : "imessage", testo: t), a: "registroMessaggi")
        registro = Registro.leggi("registroMessaggi")
        esito = canale == .imessage ? "Inviato con il Comando rapido «\(Strumenti.comandoInvio)»." : "WhatsApp si apre con il messaggio pronto: tocchi Invia."
        UIApplication.shared.open(url)
        testo = ""
    }
}

// MARK: - TELEFONO: tastiera, rubrica, chiamate di JARVIS

struct VistaTelefono: View {
    let chiedi: (String) -> Void
    private let tinta = Color.ciano
    enum Pagina: String, CaseIterable, Identifiable { case tastiera = "Tastiera", rubrica = "Rubrica", recenti = "Recenti"; var id: String { rawValue } }

    @Environment(\.sezioneDietro) private var dietro
    @State private var pagina: Pagina = .tastiera              // build 22: i PROTOCOLLI non stanno più qui, ma nella tendina dall'alto
    @State private var numero = ""
    @State private var contatti: [Contatto] = []
    @State private var cerca = ""
    @State private var registro: [VoceRegistro] = Registro.leggi("registroChiamate")
    @State private var caricato = false
    @State private var daChiamare: (String, String)?
    @FocusState private var cercaAttiva: Bool                       // 12 nov (CampoInAlto): la ricerca nella rubrica ha la tastiera
    @State private var premuto: (k: String, quando: Date)?        // 9 nov: per l'ologramma (il tasto appena premuto)
    @State private var chiamata: Date?                               // e quando è partita l'ultima chiamata

    var body: some View { let _ = RegistaTocco.conta("Pagina");
        CorniceScheda(titolo: "Telefono", sottotitolo: pagina.rawValue.lowercased(), icona: "phone", tinta: tinta, pronto: caricato) {
            // 9 nov (build 19, il signore: «un ologramma per la sezione telefono e farla un po' più carina»): in testa l'ologramma con
            // le prove (ANTENNA, STARKPHONE, SATELLITI) e sotto le schede a chip come Musica, al posto del selettore di iOS
            OlogrammaTelefono(dati: datiOlo).corniceOlo(tinta)
            schede
            switch pagina {
            case .tastiera: tastiera
            case .rubrica: rubrica
            case .recenti: recenti
            }
            Text("La chiamata parte dall'app Telefono: iOS chiede un tocco di conferma, e riattacca lei da lì. Dica anche «Jarvis, chiama Marco».")
                .font(.system(size: 11)).foregroundStyle(Color.tenue)
        }
        .task { contatti = await Rubrica.tutti(); caricato = true }
        .onAppear { prendiRichiesta() }
        .onChange(of: dietro) { _, d in if !d { prendiRichiesta() } }
        .confirmationDialog(daChiamare.map { "Chiamo \($0.0)?" } ?? "", isPresented: Binding(get: { daChiamare != nil }, set: { if !$0 { daChiamare = nil } }), titleVisibility: .visible) {
            Button("Chiama") { if let d = daChiamare { chiama(nome: d.0, numero: d.1) } }
            Button("Annulla", role: .cancel) {}
        }
        .regia("Telefono", stato: testoSchermo, azioni: azioniRegia)     // 12.0 (10): la regia
        // 14.0 (33): la scheda nella 3V (come la pagina di prova): gli ultimi chiamati, un tocco e chiama (iOS chiede la conferma)
        .schedaTab("Telefono", perLaTab) { id in
            guard let v = registro.first(where: { Rubrica.pulisci($0.numero) == id }) else { return nil }
            chiama(nome: v.nome, numero: v.numero)
            return "Chiamo \(v.nome)…"
        }
    }

    private var perLaTab: MiniSezioni.Dati {
        var visti = Set<String>()
        let ultimi = registro.filter { visti.insert(Rubrica.pulisci($0.numero)).inserted }.prefix(4)
        let voci: [MiniSezioni.Voce] = ultimi.map { MiniSezioni.Voce(id: Rubrica.pulisci($0.numero), testo: $0.nome, coda: $0.numero) }
        return MiniSezioni.Dati(grande: "Recenti", piccole: [ultimi.isEmpty ? "Nessuna chiamata" : "Un tocco e chiama"], voci: voci)
    }

    // MARK: 12.0 (10) · La regia

    /// Cosa sa fare il Telefono per JARVIS: le pagine, comporre un numero, cercare in rubrica, chiamare (solo col sì del signore; i
    /// numeri d'emergenza mai a voce: li chiama lui col dito).
    private var azioniRegia: [AzioneRegia] {
        [
            AzioneRegia("pagina", "tastiera, rubrica o recenti", valore: "nome",
                        frasi: ["vai alla *", "vai in *", "apri la *", "mostrami la *", "apri i recenti", "vai ai recenti", "mostrami i recenti",
                                "apri le chiamate recenti", "mostrami le chiamate recenti", "le chiamate recenti"]) { v in
                guard let p = Self.paginaDetta(v["nome"] ?? "") else { return .no("pagina sconosciuta") }
                Suoni.tocco()
                pagina = p
                return .fatto("pagina \(p.rawValue)", battuta: { Battute.lampo() })
            }
            .solo(conTutto: false) { Self.paginaDetta($0) != nil },      // 1 gen 2027: «vai in fondo» scorre, «apri la mappa» non è del Telefono
            AzioneRegia("componi", "scrive un numero sulla tastiera", valore: "numero", frasi: ["componi *", "fai il numero *"]) { v in
                let n = Rubrica.pulisci(v["numero"] ?? "")
                guard n.count >= 3 else { return .no("numero non valido") }
                pagina = .tastiera
                numero = n
                return .fatto("numero sulla tastiera: \(n)" + (contattoDelNumero.map { " (\($0.nome))" } ?? ""), battuta: { Battute.telefonoComposto(n) })
            },
            AzioneRegia("cerca", "cerca in rubrica", valore: "chi", frasi: ["cerca *", "cercami *", "trova *"]) { v in
                pagina = .rubrica
                cerca = v["chi"] ?? ""
                return .fatto("rubrica: \(filtrati.prefix(5).map(\.nome).joined(separator: ", "))", battuta: { Battute.lampo() })
            },
            AzioneRegia("chiama", "chiama un contatto (per nome) o il numero sulla tastiera", valore: "chi", conferma: true) { v in
                let chi = (v["chi"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                var bersaglio: (nome: String, numero: String)?
                if chi.isEmpty, !numero.isEmpty { bersaglio = (contattoDelNumero?.nome ?? numero, numero) }
                else if let c = Regia.scegli(chi, fra: contatti, testo: { $0.nome }), let n = c.primoNumero { bersaglio = (c.nome, n) }
                else if Rubrica.pulisci(chi).count >= 3 { bersaglio = (chi, Rubrica.pulisci(chi)) }
                guard let b = bersaglio else { return .no("non trovo «\(chi)» in rubrica") }
                let emergenza: Set<String> = ["112", "113", "115", "118", "1515", "1530", "911", "999"]
                guard !emergenza.contains(Rubrica.pulisci(b.numero)) else { return .no("i numeri d'emergenza li chiama il signore col dito, mai JARVIS a voce") }
                if let dopo = Regia.condivisa.dopoLaVoce { dopo { chiama(nome: b.nome, numero: b.numero) } } else { chiama(nome: b.nome, numero: b.numero) }
                return .fatto("chiamata a \(b.nome) (\(b.numero)): iOS chiede un tocco di conferma")
            },
        ]
    }

    /// La pagina detta («rubrica», «tastiera», «le chiamate recenti»); nil: non è una pagina del Telefono.
    static func paginaDetta(_ detto: String) -> Pagina? {
        let k = Regia.chiave(detto)
        return Pagina.allCases.first { k.contains(Regia.chiave($0.rawValue)) } ?? (k.contains("chiamate") ? .recenti : nil)
    }

    /// 1 gen 2027: la pagina chiesta con l'apertura («apri la rubrica» da fuori apriva il Telefono sulla tastiera): la prende appena si apre o
    /// torna davanti, entro 8 secondi (come CercaWeb).
    static var richiesta: (pagina: Pagina, quando: Date)?
    private func prendiRichiesta() {
        guard let r = Self.richiesta else { return }
        Self.richiesta = nil
        if Date().timeIntervalSince(r.quando) < 8 { pagina = r.pagina }
    }

    /// 8 nov notte: cosa vede JARVIS del Telefono (la pagina, il numero sulla tastiera e di chi è, la ricerca, le ultime chiamate).
    private var testoSchermo: String {
        let ultime: [String] = registro.prefix(5).map { "\($0.nome) (\($0.numero)) \($0.quando.formatted(date: .numeric, time: .shortened))" }
        var composto = Schermo.campo("numero sulla tastiera", numero)
        if let n = composto, let c = contattoDelNumero { composto = n + " (è \(c.nome) in rubrica)" }
        let ricerca: String? = pagina == .rubrica ? Schermo.campo("cerca", cerca) : nil
        let chiamate: String? = pagina == .recenti && !ultime.isEmpty ? "ultime chiamate: " + ultime.joined(separator: "; ") : nil
        return Schermo.unisci("Telefono", ["pagina \(pagina.rawValue)", composto, ricerca, chiamate])
    }

    /// Le schede TASTIERA · RUBRICA · RECENTI, a chip come Musica (.mu-schede del mockup).
    private var schede: some View {
        HStack(spacing: 6) {
            ForEach(Pagina.allCases) { p in
                let attiva = p == pagina
                Button { Suoni.tocco(); pagina = p } label: {
                    Text(p.rawValue.uppercased())
                        .font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(attiva ? Color(red: 0, green: 0.094, blue: 0.125) : Color.ciano)
                        .padding(.vertical, 8).padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .background(attiva ? Color.ciano : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(attiva ? Color.ciano : Color.ciano.opacity(0.3), lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(StileStark())
                .accessibilityAddTraits(attiva ? .isSelected : [])
            }
        }
    }

    /// I dati per l'ologramma: il numero, di chi è, la rubrica, le chiamate di JARVIS, il tasto appena premuto, la chiamata.
    private var datiOlo: DatiTelefonoOlo {
        var d = DatiTelefonoOlo()
        d.numero = numero
        d.chi = contattoDelNumero?.nome
        d.contatti = contatti.prefix(60).map { (nome: $0.nome, numero: $0.primoNumero ?? "") }
        d.recenti = registro.prefix(20).map { (nome: $0.nome, numero: $0.numero, quando: $0.quando.formatted(date: .numeric, time: .shortened)) }
        d.premuto = premuto
        d.chiamata = chiamata
        d.premi = { t in premi(t) }
        return d
    }

    private var contattoDelNumero: Contatto? {
        let n = Rubrica.pulisci(numero)
        guard n.count >= 6 else { return nil }
        return contatti.first { $0.numeri.contains { Rubrica.pulisci($0.numero).hasSuffix(n.suffix(9)) } }
    }

    @ViewBuilder private var tastiera: some View {
        VStack(spacing: 6) {
            Text(numero.isEmpty ? " " : numero)
                .font(.system(size: 34, weight: .light, design: .rounded)).foregroundStyle(.white)
                .minimumScaleFactor(0.5).lineLimit(1).frame(maxWidth: .infinity).frame(height: 46)
            Text(contattoDelNumero?.nome ?? " ").font(.system(size: 13)).foregroundStyle(tinta)
        }
        let tasti = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["*", "0", "#"]]
        let lettere = ["2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL", "6": "MNO", "7": "PQRS", "8": "TUV", "9": "WXYZ", "0": "+"]
        VStack(spacing: 10) {
            ForEach(tasti, id: \.self) { riga in
                HStack(spacing: 18) {
                    ForEach(riga, id: \.self) { t in
                        Button { premi(t) } label: {
                            VStack(spacing: 0) {
                                Text(t).font(.system(size: 28, weight: .light, design: .rounded))
                                Text(lettere[t] ?? " ").font(.system(size: 8, weight: .bold)).tracking(1.5)
                            }
                            .foregroundStyle(.white)
                            .frame(width: 74, height: 74)
                            .background(tinta.opacity(0.1))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(tinta.opacity(0.3), lineWidth: 1))
                        }
                        .buttonStyle(StileStark())
                        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in if t == "0" { numero += "+"; Suoni.tocco() } })
                    }
                }
            }
            HStack(spacing: 18) {
                Color.clear.frame(width: 74, height: 74)
                Button { if !numero.isEmpty { daChiamare = (contattoDelNumero?.nome ?? numero, numero) } } label: {
                    Image(systemName: "phone.fill").font(.system(size: 28)).foregroundStyle(.white)
                        .frame(width: 74, height: 74).background(Color(red: 0.2, green: 0.75, blue: 0.4)).clipShape(Circle())
                        .shadow(color: Color.green.opacity(0.4), radius: 8)
                }
                .buttonStyle(StileStark()).disabled(numero.isEmpty).opacity(numero.isEmpty ? 0.4 : 1)
                .accessibilityLabel("Chiama")
                Button { if !numero.isEmpty { numero.removeLast(); Suoni.tocco() } } label: {
                    Image(systemName: "delete.left").font(.system(size: 22)).foregroundStyle(tinta).frame(width: 74, height: 74)
                        .contentShape(Circle())                                            // grande come gli altri tasti, non solo il disegno
                }
                .buttonStyle(StileStark())
                .accessibilityLabel("Cancella")
                .accessibilityHint("Tenga premuto per cancellare tutto il numero")
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in numero = ""; Suoni.tocco() })
                .opacity(numero.isEmpty ? 0 : 1)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func premi(_ t: String) {
        Suoni.tocco()
        Aptica.tocca(.light)
        numero += t
        premuto = (k: t, quando: Date())
    }

    private var filtrati: [Contatto] {
        let c = cerca.trimmingCharacters(in: .whitespaces).lowercased()
        return c.isEmpty ? contatti : contatti.filter { $0.nome.lowercased().contains(c) || $0.numeri.contains { $0.numero.contains(c) } }
    }

    @ViewBuilder private var rubrica: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(tinta)
            TextField("Cerchi un contatto", text: $cerca).foregroundStyle(.white).focused($cercaAttiva)
                .campoRegia("contatto", testo: $cerca, cerca: true)      // 12.0 (12) · B2
            if !cerca.isEmpty { Button { cerca = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.tenue).areaDito(12) } }
        }
        .padding(12).background(tinta.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 12))
        .id("telefonoCerca")                                 // 12 nov (CampoInAlto): con la tastiera su, in cima con i contatti sotto
        .onChange(of: cercaAttiva) { _, su in if su { CampoInAlto.porta("telefonoCerca") } }
        if contatti.isEmpty && caricato {
            Text("Rubrica vuota o non autorizzata: Impostazioni › JARVIS › Contatti.").font(.footnote).foregroundStyle(Color.tenue)
        }
        ForEach(filtrati.prefix(cerca.isEmpty ? 60 : 80)) { c in
            HStack {
                RigaContatto(c: c, tinta: tinta)
                Button { daChiamare = (c.nome, c.primoNumero ?? "") } label: {
                    Image(systemName: "phone.fill").foregroundStyle(Color(red: 0.2, green: 0.75, blue: 0.4)).frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Chiama \(c.nome)")
            }
            .contextMenu {
                ForEach(c.numeri, id: \.numero) { n in Button("Chiama \(n.etichetta) \(n.numero)") { daChiamare = (c.nome, n.numero) } }
            }
            Divider().overlay(tinta.opacity(0.12))
        }
    }

    @ViewBuilder private var recenti: some View {
        if registro.isEmpty {
            Text("Nessuna chiamata fatta da JARVIS. Il registro dell'app Telefono resta nell'app Telefono: iOS non lo condivide.")
                .font(.footnote).foregroundStyle(Color.tenue)
        }
        ForEach(registro) { v in
            Button { daChiamare = (v.nome, v.numero) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "phone.arrow.up.right").foregroundStyle(tinta).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(v.nome).font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
                        Text(v.numero).font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue)
                    }
                    Spacer()
                    Text(v.quando.formatted(date: .numeric, time: .shortened)).font(.system(size: 9, design: .monospaced)).foregroundStyle(Color.tenue)
                }
                .contentShape(Rectangle())                                                 // tutta la riga, anche il vuoto in mezzo
            }
            .buttonStyle(.plain)
            Divider().overlay(tinta.opacity(0.12))
        }
        if !registro.isEmpty {
            Button(role: .destructive) { Registro.svuota("registroChiamate"); registro = [] } label: { Label("Svuota", systemImage: "trash").font(.footnote) }.tint(.red)
        }
    }

    private func chiama(nome: String, numero n: String) {
        let pulito = Rubrica.pulisci(n)
        guard !pulito.isEmpty, let url = URL(string: "tel://\(pulito)") else { return }
        Suoni.pronto()
        chiamata = Date()
        Registro.aggiungi(VoceRegistro(nome: nome, numero: n, quando: Date(), tipo: "chiamata"), a: "registroChiamate")
        registro = Registro.leggi("registroChiamate")
        UIApplication.shared.open(url)
    }
}
#endif
