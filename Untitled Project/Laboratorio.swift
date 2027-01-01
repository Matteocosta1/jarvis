import Foundation
import SwiftUI
import Combine
import UIKit

// MARK: - IL LABORATORIO DEL WORKSHOP (30 dic 2026) — come `workshop/officina.js` del mockup «JARVIS Avvio»
// Il signore, 07:50: «procedi con massima competenza ed estendi lo sviluppo anche a tutta la sezione compresa le automazioni», «voglio
// che jarvis mi chiami/notifichi l'andamento della produzione (e anche la possibilità di disattivare la chiamata/notifica)»; 07:56:
// «espandi a tutti i servizi della sezione, deve diventare un vero laboratorio efficiente e preciso».
// Quello che JARVIS costruisce o cambia lo apre e lo usa davvero una macchina di GitHub (jarvis-programmi); il risultato lo decidono le
// prove, non chi ha scritto l'app: mai «Pronta» con una prova fallita. Se non ci riesce, si apre lo stesso con scritto NON FINITA.
// Qui: le chiamate alla funzione, le leve degli avvisi e i pezzi che si disegnano uguali in più posti (passi, prove, notifica).

/// Com'è finito l'ultimo lavoro su un progetto (dalla funzione, azione «stato»).
nonisolated struct EsitoLavoro: Equatable {
    let corsa: String
    let lavoro: String           // modifica, riprova, correggi
    let versione: Int?
    let fatto: String
    let errore: String
    let costo: Double
    /// La frase di JARVIS, la stessa della notifica e della telefonata.
    let frase: String
    /// Finito da pochi secondi (se no l'ha già saputo da una telefonata o da una notifica: non si ripete).
    let appena: Bool

    init?(_ d: Any?) {
        guard let d = d as? [String: Any], let c = d["corsa"] as? String else { return nil }
        corsa = c
        lavoro = d["lavoro"] as? String ?? ""
        versione = (d["versione"] as? NSNumber)?.intValue
        fatto = d["fatto"] as? String ?? ""
        errore = d["errore"] as? String ?? ""
        costo = (d["costo"] as? NSNumber)?.doubleValue ?? 0
        frase = d["frase"] as? String ?? ""
        appena = ((d["da"] as? NSNumber)?.intValue ?? 0) < 12
    }
}

/// Come risponde MODIFICA: ci lavora (le prove vanno avanti sul server), già fatta, o no col motivo.
enum EsitoModifica: Equatable {
    case lavora
    case fatta(versione: Int, testo: String, costo: Double)
    case no(testo: String, costo: Double)
}

extension ProgettoApp {
    /// Il progetto con le novità di «stato» (che porta solo quello che cambia mentre JARVIS lavora).
    func con(_ n: ProgettoApp) -> ProgettoApp {
        var a = self
        a.stato = n.stato; a.pct = n.pct; a.passo = n.passo; a.versione = n.versione; a.fase = n.fase; a.prove = n.prove
        a.lavora = n.lavora; a.passi = n.passi; a.costo = n.costo; a.aggiornata = n.aggiornata
        return a
    }

    /// «Non finita: SCHERMO, CONTATTI», per la riga dell'elenco.
    var nonPassano: String { (prove?.no ?? []).map(\.nome).joined(separator: ", ") }
}

extension OfficinaApp {
    /// Com'è adesso un progetto, con tutte le prove (l'elenco porta solo quelle che non passano): riletto ogni secondo e mezzo mentre
    /// JARVIS ci lavora e la sua pagina è aperta (gratis). `esito`: com'è finito l'ultimo lavoro.
    func stato(_ id: String, guarda: Bool = true) async -> (progetto: ProgettoApp, esito: EsitoLavoro?)? {
        var corpo: [String: Any] = ["azione": "stato", "id": id]
        if !guarda { corpo["guarda"] = false }
        guard let o = await chiamaApp(corpo, attesa: 12), let a = o["app"] as? [String: Any] else { return nil }
        return (ProgettoApp(a), EsitoLavoro(o["esito"]))
    }

    /// PROVA (gratis: un minuto di GitHub) e CORREGGI (circa 0,03 $): partono e vanno avanti sul server. Nil: partita; "" la funzione non
    /// risponde; se no il motivo.
    func riprova(_ id: String, correggi: Bool) async -> String? {
        guard let o = await chiamaApp(["azione": correggi ? "correggi" : "prova", "id": id], attesa: 40) else { return "" }
        if let e = o["errore"] as? String { return e }
        cambia(id) { p in
            var a = p
            a.lavora = LavoroInCorso(cosa: correggi ? "correggi" : "riprova", fase: "prova", passo: "Prova", pct: 30)
            a.passi = PassoLavoro.primi(correggi ? ["PROVA", "CODICE", "PRONTA"] : ["PROVA", "PRONTA"])
            return a
        }
        return nil
    }

    /// MODIFICA: con il laboratorio acceso risponde subito e il lavoro va avanti sul server; con quello spento aspetta la versione nuova.
    func modifica(_ id: String, richiesta: String) async -> EsitoModifica? {
        guard let o = await chiamaApp(["azione": "modifica", "id": id, "richiesta": richiesta, "subito": true], attesa: 170) else { return nil }
        let costo = (o["costo"] as? NSNumber)?.doubleValue ?? 0
        segnaSpesa(costo)
        if o["lavora"] as? Bool == true {
            cambia(id) { p in
                var a = p
                a.lavora = LavoroInCorso(cosa: "modifica", fase: "capisco", passo: "Capisco", pct: 10)
                a.passi = PassoLavoro.primi(["CAPISCO", "CODICE", "PROVA", "PRONTA"])
                return a
            }
            return .lavora
        }
        if let e = o["errore"] as? String { return .no(testo: e, costo: costo) }
        return .fatta(versione: (o["versione"] as? NSNumber)?.intValue ?? 1, testo: o["fatto"] as? String ?? "fatto", costo: costo)
    }

    /// PROVA di un'automazione: un giro finto (niente mandato, niente avviato), circa 0,001 $ se chiede al modello. Nil: non risponde.
    func provaAutomazione(_ a: AutomazioneApp) async -> AutomazioneApp? {
        guard let n = Int(a.id), let o = await chiamaApp(["azione": "auto_prova", "id": n], attesa: 90), let p = EsitoProve(o["prove"]) else { return nil }
        segnaSpesa(p.costo)
        var nuova = a
        nuova.prove = p
        if let v = o["prossime"] as? [String], a.accesa { nuova.prossime = v }
        sostituisci(nuova)
        return nuova
    }

    /// Non sta più guardando (un'altra sezione, un'altra app) mentre JARVIS lavora: da qui in poi il server lo chiama o lo avvisa. Con
    /// qualche secondo chiesto a iOS, se l'app sta uscendo.
    func esco() {
        let compito = CompitoSfondo()
        compito.id = UIApplication.shared.beginBackgroundTask(withName: "workshop-esco") { compito.chiudi() }
        Task {
            _ = await chiamaApp(["azione": "guarda", "su": false], attesa: 8)
            compito.chiudi()
        }
    }

    /// L'isola accesa per un lavoro: da qui in poi la aggiorna il server (vuoto: l'ha nascosta lui).
    func isola(_ id: String, gettone: String) async {
        _ = await chiamaApp(["azione": "isola", "id": id, "gettone": gettone], attesa: 15)
    }
}

// MARK: - Quello che JARVIS dice (le frasi del server: `fraseFine`, qui per quando l'app è davanti)

enum FrasiLab {
    /// «non va «SCHERMO»», «non vanno «SCHERMO», «TOCCO» e «CONTATTI»», e da quattro in su «non vanno «SCHERMO», «TOCCO» e altre 2».
    static func nonVa(_ no: [ProvaFatta]) -> String {
        let nomi: [String] = no.map { "«\($0.nome)»" }
        let quali = no.count > 3 ? nomi.prefix(2).joined(separator: ", ") + " e altre \(no.count - 2)" : Battute.elenco(nomi)
        return "non \(no.count == 1 ? "va" : "vanno") \(quali)"
    }

    /// PUBBLICA con delle prove non passate: «2 prove non passano: «SCHERMO» e «CONTATTI». La metto online lo stesso, Sir?».
    static func pubblicaLoStesso(_ no: [ProvaFatta]) -> String {
        let quante = no.count == 1 ? "Una prova non passa" : "\(no.count) prove non passano"
        return "\(quante)\(no.count > 3 ? ", tra cui" : ":") \(Battute.elenco(no.prefix(3).map { "«\($0.nome)»" })). La metto online lo stesso, Sir?"
    }

    /// « Quello che mi manca: mail e telefono. Me lo dica e lo metto.» (da cinque cose in su ne dice tre: l'elenco intero sta in PROVE).
    static func manca(_ m: [String]) -> String {
        let quali = m.count > 4 ? m.prefix(3).joined(separator: ", ") + " e altre \(m.count - 3) cose" : Battute.elenco(m)
        return " Quello che mi manca: \(quali). Me lo dica e lo metto."
    }

    /// METTI: MODIFICA si apre già scritta, manca solo il dato: «Metti la mail e il telefono: », «Metti gli orari e l'indirizzo: ». Una parola che non conosce
    /// resta senza articolo.
    static func metti(_ cose: [String]) -> String { "Metti \(Battute.elenco(cose.map { articolo($0) + $0 })): " }
    private static func articolo(_ cosa: String) -> String {
        switch cosa.lowercased().split(separator: " ").first.map(String.init) ?? "" {
        case "mail", "via", "password", "descrizione", "biografia", "data", "partita", "città": return "la "
        case "telefono", "cellulare", "numero", "nome", "cognome", "prezzo", "link", "logo", "testo", "listino", "profilo", "sito": return "il "
        case "indirizzo", "orario", "email", "e-mail": return "l'"
        case "orari", "indirizzi": return "gli "
        case "prezzi", "contatti", "numeri", "nomi", "testi", "titoli", "recapiti": return "i "
        case "foto", "misure", "date", "tecniche", "descrizioni": return "le "
        default: return ""
        }
    }

    /// Finita una costruzione: pronta, non finita o da provare.
    static func finita(_ a: ProgettoApp) -> String {
        guard let p = a.prove, p.tot > 0 else {
            return a.storta ? "\(a.nome) è scritta ma non l'ho provata, Sir: \(perche(a)). Si apre lo stesso." : "Pronta: \(a.nome). La apro, Sir?"
        }
        guard a.storta else {
            return "Pronta: \(a.nome). \(p.detto)." + (p.manca.isEmpty ? " La apro, Sir?" : manca(p.manca))
        }
        return "Non finita: \(a.nome). \(p.detto), \(nonVa(p.no)). Si apre lo stesso, Sir."
    }

    /// Perché non è stata provata.
    static func perche(_ a: ProgettoApp) -> String {
        let m = a.prove?.motivo ?? ""
        return m.isEmpty ? "GitHub non è partito" : m
    }

    /// «Jarvis, a che punto è Magazzino?»
    static func punto(_ a: ProgettoApp, _ ora: Date = Date()) -> String {
        if a.alLavoro {
            let adesso: String
            switch a.faseOra {
            case "correggo": adesso = (a.proveOra.map { "\($0.detto), sto correggendo" }) ?? "sto correggendo"
            case "prova": adesso = "la sto provando"
            case "codice": adesso = "scrivo il codice"
            default: adesso = "leggo la richiesta"
            }
            return "\(a.nome) è al \(a.pctOra(ora))%, Sir: \(adesso)."
        }
        if a.inAttesa { return "\(a.nome) la faccio stanotte, Sir: alle 7 è pronta." }
        if a.inErrore { return "Non sono riuscito a finire \(a.nome), Sir: \(a.passo.isEmpty ? "il file non era completo" : a.passo)." }
        if a.daProvare { return "\(a.nome) è scritta ma non provata, Sir." }
        guard let p = a.prove, p.tot > 0 else { return "\(a.nome) è pronta, Sir." }
        return a.storta ? "\(a.nome) non è finita, Sir: \(p.detto), \(nonVa(p.no))." : "\(a.nome) è pronta, Sir: \(p.detto)."
    }
}

/// Cosa guarda ogni prova uguale per tutti (toccata, lo dice): quelle nate dalla sua richiesta si spiegano da sole.
enum CosaProva {
    private static let cose: [String: String] = [
        "APERTURA": "Si apre senza errori.", "SCHERMO": "Niente esce dai bordi del telefono.", "TOCCO": "Ogni tasto si tocca bene e risponde.",
        "RETE": "Funziona anche senza internet.", "CONTATTI": "Nessuna mail e nessun numero inventato.",
        "MEMORIA": "Chiusa e riaperta, i dati ci sono ancora.", "PESO": "Con 300 voci resta veloce.",
        "SCRITTURA": "Il file si legge senza errori.", "PARTENZA": "Parte e finisce il lavoro.", "ORIGINALI": "I suoi file restano come sono.",
        "REGISTRO": "Dice cosa ha fatto, coi numeri.", "RIPETE": "Fatto due volte, non rilavora i suoi risultati.",
        "VUOTA": "Con la cartella vuota non si rompe.",
        "ORARIO": "Le prossime tre volte tornano.", "PASSI": "Quello che legge c'è e risponde.",
        "AVVISO": "Con una novità arriva l'avviso giusto.", "SILENZIO": "Senza novità sta zitta.",
    ]
    static func dice(_ nome: String) -> String { cose[nome] ?? "Dalla sua richiesta: fatto e ricontrollato coi numeri." }
}

// MARK: - I pezzi che si disegnano

/// I passi di un lavoro (`.lab-passi` del mockup): la riga sopra e il nome; quello di adesso con la luce che scorre, quello con prove non
/// passate in arancione («10 SU 12»).
struct PassiLab: View {
    let passi: [PassoLavoro]
    var ferma = false
    @Environment(\.accessibilityReduceMotion) private var riduci

    var body: some View { let _ = RegistaTocco.conta("PassiLab");
        HStack(alignment: .top, spacing: 6) {
            ForEach(passi) { p in uno(p) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passo: " + (passi.first(where: { $0.stato == "fa" })?.testo.lowercased() ?? "fatto"))
    }

    private func uno(_ p: PassoLavoro) -> some View {
        let adesso = p.stato == "fa", no = p.stato == "no", fatto = p.stato == "ok"
        let riga: Color = adesso ? .ciano : no ? .arancioLab : .ciano.opacity(fatto ? 0.6 : 0.18)
        let testo: Color = adesso ? ColoriHUD.chiaro : no ? .arancioLab : fatto ? .ciano : .tenue
        return VStack(alignment: .leading, spacing: 7) {
            Rectangle().fill(riga).frame(height: 2)
                .overlay { if adesso && !riduci && !ferma { LucePasso() } }
            Text(p.testo).font(.system(size: 8.5, weight: .bold, design: .monospaced)).tracking(0.3)
                .foregroundStyle(testo).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.2), value: p.stato)
    }
}

/// La luce che scorre sul passo di adesso (1,2 s).
private struct LucePasso: View {
    var body: some View { let _ = RegistaTocco.conta("LucePasso");
        TimelineView(.animation(minimumInterval: nil)) { t in
            GeometryReader { g in
                let u = CGFloat(t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2), w = g.size.width * 0.45
                LinearGradient(colors: [.clear, .white, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: w)
                    .offset(x: -w + (g.size.width + w) * u)
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

/// Una prova che non passa (`.lab-no`): la croce, il nome in arancione, la frase che dice cosa succede.
struct RigaNonPassa: View {
    let prova: ProvaFatta
    var body: some View { let _ = RegistaTocco.conta("RigaNonPassa");
        HStack(alignment: .top, spacing: 10) {
            SegnoLab(si: false).stroke(Color.arancioLab, style: StrokeStyle(lineWidth: 1.75, lineCap: .round))
                .frame(width: 16, height: 16).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(prova.nome.uppercased()).font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(Color.arancioLab)
                Text(FrasiLab.frase(prova.detto)).font(.system(size: 13.5)).foregroundStyle(ColoriHUD.chiaro).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.ciano.opacity(0.1)).frame(height: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(prova.nome): non passa. \(prova.detto)")
    }
}

extension FrasiLab {
    /// La frase con la maiuscola e il punto («il menu esce dallo schermo» → «Il menu esce dallo schermo.»).
    static func frase(_ t: String) -> String {
        guard let c = t.first else { return "" }
        let f = String(c).uppercased() + String(t.dropFirst())
        return f.hasSuffix(".") ? f : f + "."
    }
}

/// La spunta e la croce (SVG 24×24 del mockup, `IC.si` e `IC.no`).
struct SegnoLab: Shape {
    let si: Bool
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * k, y: r.minY + y * k) }
        var d = Path()
        if si {
            d.move(to: p(5, 12.5)); d.addLine(to: p(9.6, 17.1)); d.addLine(to: p(19, 7.6))
        } else {
            d.move(to: p(6.5, 6.5)); d.addLine(to: p(17.5, 17.5)); d.move(to: p(17.5, 6.5)); d.addLine(to: p(6.5, 17.5))
        }
        return d
    }
}

/// Le prove passate, una pillola per una (`.lab-si`): toccata, dice cosa guarda.
struct ProvePassate: View {
    let prove: [ProvaFatta]
    @Binding var guardata: String

    var body: some View { let _ = RegistaTocco.conta("ProvePassate");
        let si = prove.filter(\.ok)
        if !si.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                FlussoObiettivi(spazio: 6) {
                    ForEach(si) { p in pillola(p) }
                }
                if !guardata.isEmpty, si.contains(where: { $0.nome == guardata }) {
                    Text(CosaProva.dice(guardata)).font(.system(size: 13)).foregroundStyle(ColoriHUD.chiaro.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func pillola(_ p: ProvaFatta) -> some View {
        let scelta = guardata == p.nome
        return Button {
            Suoni.tocco()
            guardata = scelta ? "" : p.nome
        } label: {
            HStack(spacing: 5) {
                SegnoLab(si: true).stroke(Color.ciano, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)).frame(width: 11, height: 11)
                Text(p.nome.uppercased()).font(.system(size: 9.5, weight: .semibold, design: .monospaced)).tracking(0.7)
                    .foregroundStyle(scelta ? .white : ColoriHUD.chiaro.opacity(0.86)).lineLimit(1)
            }
            .padding(.leading, 7).padding(.trailing, 10).frame(minHeight: 28)
            .overlay(Capsule().stroke(Color.ciano.opacity(scelta ? 1 : 0.28), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(StileStark())
        .accessibilityLabel("\(p.nome), passata")
    }
}

/// La notifica (o la telefonata) che manderà un'automazione, com'è uscita dal giro di prova (`.lab-not`).
struct AnteprimaAvviso: View {
    let testo: String
    let chiama: Bool
    var body: some View { let _ = RegistaTocco.conta("AnteprimaAvviso");
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: chiama ? "phone" : "bell").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.ciano)
                .frame(width: 30, height: 30)
                .background(Color.ciano.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.ciano.opacity(0.4), lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(chiama ? "CHIAMATA" : "NOTIFICA").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1.6).foregroundStyle(Color.ciano)
                Text(testo).font(.system(size: 13.5)).foregroundStyle(ColoriHUD.chiaro).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9).padding(.horizontal, 12)
        .background(Color.white.opacity(0.04)).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.ciano.opacity(0.22), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// AVVISI: le due leve del Workshop (la notifica con l'andamento e l'isola; la telefonata a lavoro finito). Sono le stesse voci di
/// Impostazioni › CHIAMATE, sul server.
struct AvvisiWorkshop: View {
    let tinta: Color
    @ObservedObject private var voci = VociChiamate.condivise

    var body: some View { let _ = RegistaTocco.conta("AvvisiWorkshop");
        Pannello(titolo: "AVVISI", tinta: tinta) {
            HStack(spacing: 10) {
                una("bell", "Notifiche", VociChiamate.workshopAvvisi)
                una("phone", "Chiamata", VociChiamate.workshop)
            }
            if let e = voci.errore { Text(e).font(.system(size: 12)).foregroundStyle(Color.arancioLab) }
        }
        .task { await voci.carica() }
    }

    private func una(_ icona: String, _ nome: String, _ voce: String) -> some View {
        let accesa = voci.accese[voce] ?? true
        return HStack(spacing: 8) {
            Image(systemName: icona).font(.system(size: 15, weight: .regular)).foregroundStyle(tinta).frame(width: 18, height: 18)
            Text(nome).font(.system(size: 14, weight: .medium)).foregroundStyle(ColoriHUD.chiaro).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            LevaApp(accesa: accesa, tinta: tinta) { Suoni.tocco(); voci.cambia(voce, !accesa) }
                .accessibilityLabel(voce == VociChiamate.workshop ? "Chiamata a lavoro finito, \(accesa ? "accesa" : "spenta")" : "Notifiche del Workshop, \(accesa ? "accese" : "spente")")
        }
        .frame(maxWidth: .infinity)
    }
}
