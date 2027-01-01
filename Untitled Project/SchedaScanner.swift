#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import Vision
import VisionKit

// MARK: - SCANNER: il codice a barre di un prodotto, e JARVIS dice se è buono (stile Yuka, dati Open Food Facts)
// La fotocamera legge il codice, il cervello prende i dati aperti di Open Food Facts e calcola il voto.

struct VistaScanner: View {
    let chiedi: (String) -> Void
    private let tinta = Color.ciano

    /// Un prodotto già scansionato, per la cronologia (salvata sul telefono).
    nonisolated struct Passato: Codable, Identifiable, Sendable {
        var id: String { codice }
        let codice: String
        let nome: String
        let marca: String
        let voto: Int
        let immagine: String
    }

    @State private var leggo = true              // la fotocamera cerca un codice
    @State private var carico = false
    @State private var prodotto: Voce?
    @State private var errore: String?
    @State private var codiceAMano = ""
    @FocusState private var codiceAttivo: Bool          // 12 nov: la tastiera numerica non ha «Invio»: la chiude la freccia
    @State private var storico: [Passato] = []
    @State private var mostraIngredienti = false
    @State private var chiediCancella = false         // 7 nov: «Cancella la cronologia», come in Shazam
    @State private var daEliminare: String?           // 8 nov: il prodotto (codice) che aspetta CONFERMA, 3 s
    @State private var giroElimina = 0
    @State private var inPausa = false                // 7 nov: dietro (MARK XI) la fotocamera si ferma e davanti riparte
    @Environment(\.sezioneAperta) private var io
    @State private var orecchio = OrecchioComandi()   // «Jarvis, un altro», «Jarvis, fa bene?», «Jarvis, cosa c'è dentro?»
    @State private var nellaSpesa: (id: Int, testo: String)?   // 14.0 (34): il prodotto scansionato è da comprare nella Spesa

    private var perLaTab: MiniSezioni.Dati {
        let scansiona = MiniSezioni.Tasto(id: "scansiona", testo: "SCANSIONA", frasi: ["scansiona", "scansiona un codice", "leggi il codice"])
        guard let p = prodotto else { return MiniSezioni.Dati(grande: "Pronto", piccole: ["SCANSIONA apre la fotocamera"], tasti: [scansiona]) }
        let sotto: String = ["Voto \(p.n("voto"))/100", p.s("marca")].filter { !$0.isEmpty }.joined(separator: " · ")
        let tasti: [MiniSezioni.Tasto] = [scansiona] + (nellaSpesa == nil ? []
            : [MiniSezioni.Tasto(id: "spunta", testo: "È NELLA SPESA: SPUNTA", frasi: ["spuntalo", "spuntalo dalla spesa", "spuntala", "e nella spesa"])])
        return MiniSezioni.Dati(grande: p.s("nome"), piccole: [sotto], tasti: tasti)
    }

    /// 14.0 (34): il prodotto appena letto è fra le cose da comprare? (la lista della Spesa aperta, se no quella del cervello)
    private func cercaNellaSpesa() async {
        nellaSpesa = nil
        guard let p = prodotto else { return }
        let nome = p.s("nome")
        if let lista = MiniSezioni.condivise.spesa {
            if let v = lista.first(where: { !$0.presa && VistaScanner.combacia(prodotto: nome, voce: $0.testo) }) { nellaSpesa = (v.id, v.testo) }
            return
        }
        guard let o = await VistaVitals.chiama(["ricordi": true]), prodotto?.s("nome") == nome else { return }
        for r in o["spesa"] as? [[String: Any]] ?? [] {
            guard let id = (r["id"] as? NSNumber)?.intValue, let t = r["testo"] as? String, VistaScanner.combacia(prodotto: nome, voce: t) else { continue }
            nellaSpesa = (id, t)
            return
        }
    }

    /// «Latte d'avena» nella lista e «Latte d'avena Alpro» scansionato; «Caffè in grani» e «Caffè Lavazza»: la voce intera dentro il nome,
    /// o la prima parola uguale (almeno 4 lettere).
    static func combacia(prodotto: String, voce: String) -> Bool {
        let p = Regia.chiave(prodotto), v = Regia.chiave(voce)
        guard v.count >= 3, !p.isEmpty else { return false }
        if p.contains(v) { return true }
        let prima: (String) -> String = { s in
            Regia.chiave(String(s.split(separator: " ").first ?? ""))
        }
        let pv = prima(voce), pp = prima(prodotto)
        return pv.count >= 4 && pv == pp
    }
    @Environment(\.chiudiOVia) private var chiudiScheda

    var body: some View { let _ = RegistaTocco.conta("Passato");
        CorniceScheda(titolo: "Scanner", sottotitolo: sottotitolo, icona: "barcode.viewfinder", tinta: tinta, fotocamera: true) {
            if leggo { lettore } else { Button { ricomincia() } label: { scansionaAncora }.buttonStyle(StileStark()) }
            if carico {
                HStack(spacing: 10) {
                    ProgressView().tint(tinta)
                    Text("Leggo l'etichetta…").font(.system(size: 13, design: .monospaced)).foregroundStyle(tinta)
                }
                .frame(maxWidth: .infinity)
            }
            if let errore {
                AvvisoJarvis(testo: errore, errore: true)   // 15.0 (20)
            }
            if let p = prodotto { scheda(p) }
            if !storico.isEmpty {
                Pannello(titolo: "SCANSIONATI · \(storico.count)", tinta: tinta) {
                    ForEach(storico) { s in rigaStorico(s) }
                    // 8 nov (il signore: «cancellare i singoli prodotti, non tutti»): ogni riga ha ELIMINA › CONFERMA, come
                    // l'archivio di LiDAR, Studio e Satellite (resta anche tenendo premuto); tutti insieme da qui
                    Button(role: .destructive) { Suoni.schedaApre(); withAnimation(.salitaFoglio) { chiediCancella = true } } label: {
                        Label("Cancella la cronologia", systemImage: "trash").font(.footnote)
                    }
                    .tint(.red).padding(.top, 4)
                }
            }
        }
        .onAppear { storico = VistaScanner.leggi() }
        .task {
            // i comandi a voce, come nella Sentinella: l'ascolto parte a suono d'apertura finito
            orecchio.sezione = io
            orecchio.dentro = .scanner
            orecchio.comando = { c in voce(c) }
            try? await Task.sleep(for: .seconds(Apertura.orecchio))
            guard !Task.isCancelled else { return }
            orecchio.avvia()
        }
        .onDisappear { orecchio.congeda() }
        // MARK XI: dietro i comandi a voce in pausa; 7 nov (screenshot del signore: tornato davanti il lettore era nero) anche la
        // fotocamera si ferma e davanti riparte da capo
        .pausaDietro(ferma: { orecchio.vaDietro(); inPausa = true }, riprendi: { inPausa = false; orecchio.tornaDavanti(); orecchio.avvia() })
        // 14.0 (34): la scheda nella 3V (come la pagina di prova): l'ultimo prodotto e il voto; se è nella Spesa, SPUNTA lo spunta lì
        .onChange(of: prodotto?.s("codice")) { Task { await cercaNellaSpesa() } }
        .schedaTab("Scanner", perLaTab) { id in
            if id == "scansiona" {                                     // 14.0 (44): a tutto schermo, poi torna nella tab alta da solo
                withAnimation { prodotto = nil; errore = nil; leggo = true }
                MiniSezioni.condivise.dallaTabAlta.insert("scanner")
                _ = await Regia.condivisa.esegui(["sezione": "Scanner", "azione": "apri"])
                return nil
            }
            guard id == "spunta", let v = nellaSpesa else { return nil }
            if MiniSezioni.condivise.spesa?.contains(where: { $0.id == v.id && !$0.presa }) == true {
                MiniSezioni.condivise.toccaSpesa?(v.id)                                  // la Spesa è aperta: si spunta anche lì
            } else {
                Suoni.fatto()
                _ = await VistaVitals.chiama(["ricordo_fatto": v.id])
            }
            nellaSpesa = nil
            return "Spuntato nella Spesa: «\(v.testo)»"
        }
        // 8 nov (controllo): «CANCELLARE TUTTO?» olografico come il mockup v277 (prima la domanda di iOS)
        .domandaCancella($chiediCancella, sotto: Battute.quanti(storico.count, "prodotto scansionato", "prodotti scansionati"),
                         nota: "Si cancella solo la cronologia di Scanner sull'iPhone. Per uno solo: ELIMINA sulla sua riga.") {
            Suoni.pronto()
            withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.28)) { storico = [] }
            VistaScanner.salva([])
        }
    }

    /// Un comando detto a voce, come il tasto corrispondente.
    private func voce(_ c: ComandoVocale) {
        switch c {
        case .torna: orecchio.ferma(); chiudiScheda()
        case .scheda(.scannerAltro): if !leggo { ricomincia() }
        case .scheda(.scannerIngredienti): if prodotto != nil { withAnimation { mostraIngredienti = true } }
        case .scheda(.scannerGiudizio):
            if let p = prodotto {
                orecchio.ferma()
                chiedi("Ho scansionato «\(p.s("nome"))» (codice \(p.s("codice"))): è una buona scelta? Dimmi cosa pesa nel voto e che alternativa cercare.")
            }
        default: break
        }
    }

    private var sottotitolo: String {
        if carico { return "leggo l'etichetta" }
        if let p = prodotto { return p.s("giudizio") }
        return leggo ? "inquadri il codice a barre" : "pronto"
    }

    // MARK: lettore

    @ViewBuilder private var lettore: some View {
        if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
            ZStack {
                LettoreCodici(attivo: leggo && !carico && !inPausa) { codice in trovato(codice) }
                RoundedRectangle(cornerRadius: 14).stroke(tinta.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [10, 6]))
                    .frame(width: 230, height: 120)
                    .shadow(color: tinta.opacity(0.6), radius: 8)
                VStack {
                    Spacer()
                    Text("INQUADRI IL CODICE A BARRE").font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(2)
                        .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.black.opacity(0.55)).clipShape(Capsule()).padding(.bottom, 10)
                }
            }
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(tinta.opacity(0.3), lineWidth: 1))
        } else {
            AvvisoJarvis(testo: "La fotocamera non può leggere i codici in questo momento (permesso negato o dispositivo non compatibile). Può scrivere il numero qui sotto.",
                         errore: true)                                                   // 15.0 (20)
        }
        HStack(spacing: 8) {
            TextField("oppure scriva il numero del codice", text: $codiceAMano)
                .campoRegia("codice", testo: $codiceAMano, cerca: true) { if codiceAMano.filter(\.isNumber).count >= 6 { trovato(codiceAMano) } }   // 12.0 (12) · B2
                .keyboardType(.numberPad)
                .focused($codiceAttivo)
                .font(.system(size: 14, design: .monospaced))
                .padding(.horizontal, 12).frame(height: 42)
                .background(tinta.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(tinta.opacity(0.25), lineWidth: 1))
            Button { codiceAttivo = false; trovato(codiceAMano) } label: {
                Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold)).foregroundStyle(Color.fondo)
                    .frame(width: 42, height: 42).background(tinta).clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(StileStark())
            .disabled(codiceAMano.filter(\.isNumber).count < 6)
        }
    }

    private var scansionaAncora: some View {
        Label("Scansiona un altro prodotto", systemImage: "barcode.viewfinder")
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .frame(maxWidth: .infinity).frame(height: 46)
            .foregroundStyle(tinta)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(tinta.opacity(0.6), lineWidth: 1))
            .contentShape(Rectangle())                                                     // tutto il tasto, non solo la scritta
    }

    // MARK: scheda del prodotto

    private func coloreVoto(_ v: Int) -> Color {
        v >= 75 ? Color(red: 0.2, green: 0.85, blue: 0.45) : v >= 50 ? Color(red: 0.6, green: 0.85, blue: 0.3) : v >= 25 ? .orange : .red
    }

    private func coloreLivello(_ l: String) -> Color {
        switch l { case "basso": return Color(red: 0.2, green: 0.85, blue: 0.45); case "moderato": return .orange; case "alto": return .red; default: return Color.tenue }
    }

    @ViewBuilder private func scheda(_ p: Voce) -> some View {
        let voto = p.n("voto"), colore = coloreVoto(voto)
        Pannello(tinta: colore) {
            HStack(alignment: .center, spacing: 14) {
                AsyncImage(url: URL(string: p.s("immagine"))) { img in img.resizable().scaledToFit() } placeholder: { Color.white.opacity(0.06) }
                    .frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.s("nome")).font(.system(size: 17, weight: .bold)).foregroundStyle(.white).lineLimit(2)
                    Text([p.s("marca"), p.s("quantita")].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 12)).foregroundStyle(Color.tenue).lineLimit(1)
                }
                Spacer(minLength: 0)
                ZStack {
                    Circle().stroke(colore.opacity(0.2), lineWidth: 6)
                    Circle().trim(from: 0, to: CGFloat(voto) / 100).stroke(colore, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                    VStack(spacing: -2) {
                        Text("\(voto)").font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(colore)
                        Text("/100").font(.system(size: 9, design: .monospaced)).foregroundStyle(Color.tenue)
                    }
                }
                .frame(width: 70, height: 70)
                .shadow(color: colore.opacity(0.5), radius: 8)
            }
            HStack(spacing: 8) {
                Text(p.s("giudizio").uppercased()).font(.system(size: 12, weight: .bold, design: .monospaced)).tracking(1.5)
                    .foregroundStyle(Color.fondo).padding(.horizontal, 10).padding(.vertical, 5).background(colore).clipShape(Capsule())
                if !p.s("nutriscore").isEmpty { etichetta("NUTRI-SCORE \(p.s("nutriscore"))") }
                if p.n("nova") > 0 { etichetta("NOVA \(p.n("nova"))") }
                if p.b("biologico") { etichetta("BIO") }
            }
        }
        .transition(.scale(scale: 0.95).combined(with: .opacity))

        let nutrienti = p.lista("nutrienti")
        if !nutrienti.isEmpty {
            Pannello(titolo: "VALORI · PER 100 G", tinta: tinta) {
                ForEach(Array(nutrienti.enumerated()), id: \.offset) { _, x in
                    HStack {
                        Circle().fill(coloreLivello(x.s("livello"))).frame(width: 7, height: 7)
                        Text(x.s("nome")).font(.system(size: 13)).foregroundStyle(.white)
                        Spacer()
                        if !x.s("livello").isEmpty { Text(x.s("livello")).font(.system(size: 10, design: .monospaced)).foregroundStyle(coloreLivello(x.s("livello"))) }
                        Text("\(x.s("valore")) \(x.s("unita"))").font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(tinta)
                            .frame(minWidth: 70, alignment: .trailing)
                    }
                }
            }
        }

        let additivi = p.lista("additivi")
        Pannello(titolo: "ADDITIVI · \(additivi.count)", tinta: additivi.contains { $0.s("rischio") == "alto" } ? .red : tinta) {
            if additivi.isEmpty {
                Label("Nessun additivo, Sir.", systemImage: "checkmark.seal").font(.system(size: 13)).foregroundStyle(Color(red: 0.2, green: 0.85, blue: 0.45))
            }
            ForEach(Array(additivi.enumerated()), id: \.offset) { _, a in
                HStack {
                    Circle().fill(coloreLivello(a.s("rischio"))).frame(width: 7, height: 7)
                    Text(a.s("codice")).font(.system(size: 13, weight: .semibold, design: .monospaced)).foregroundStyle(.white)
                    if !a.s("nome").isEmpty { Text(a.s("nome")).font(.system(size: 12)).foregroundStyle(Color.tenue).lineLimit(1) }
                    Spacer()
                    Text("rischio \(a.s("rischio"))").font(.system(size: 10, design: .monospaced)).foregroundStyle(coloreLivello(a.s("rischio")))
                }
            }
        }

        if !p.s("ingredienti").isEmpty || !p.stringhe("allergeni").isEmpty {
            Pannello(titolo: "INGREDIENTI", tinta: tinta) {
                if !p.stringhe("allergeni").isEmpty {
                    Text("Allergeni: " + p.stringhe("allergeni").joined(separator: ", ")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.orange)
                }
                if !p.s("ingredienti").isEmpty {
                    Text(p.s("ingredienti")).font(.system(size: 12)).foregroundStyle(.white.opacity(0.85))
                        .lineLimit(mostraIngredienti ? nil : 4)
                    Button { withAnimation { mostraIngredienti.toggle() } } label: {
                        Text(mostraIngredienti ? "Meno" : "Tutti gli ingredienti").font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(tinta)
                    }
                }
            }
        }

        TastoJarvis(testo: "Chieda a JARVIS", tinta: tinta) {
            chiedi("Ho scansionato «\(p.s("nome"))» (codice \(p.s("codice"))): è una buona scelta? Dimmi cosa pesa nel voto e che alternativa cercare.")
        }
        Text("Voto calcolato da JARVIS su Nutri-Score, additivi e biologico · dati Open Food Facts · non è un consiglio medico.")
            .font(.system(size: 9)).foregroundStyle(Color.tenue)
    }

    private func etichetta(_ t: String) -> some View {
        Text(t).font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(tinta).padding(.horizontal, 8).padding(.vertical, 4)
            .overlay(Capsule().stroke(tinta.opacity(0.5), lineWidth: 1))
    }

    private func rigaStorico(_ s: Passato) -> some View {
        HStack(spacing: 12) {
            Button { trovato(s.codice) } label: {
                HStack(spacing: 12) {
                    AsyncImage(url: URL(string: s.immagine)) { img in img.resizable().scaledToFit() } placeholder: { Color.white.opacity(0.06) }
                        .frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 8))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.nome).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text(s.marca).font(.system(size: 11)).foregroundStyle(Color.tenue).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text("\(s.voto)").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(coloreVoto(s.voto))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(StileStark())
            // 8 nov: ELIMINA › CONFERMA (3 s), lo stesso tasto dell'archivio di LiDAR
            let sicuro = daEliminare == s.codice
            let rosso = Color(red: 1, green: 107 / 255, blue: 107 / 255)                                    // #ff6b6b
            Button { elimina(s) } label: {
                Text(sicuro ? "CONFERMA" : "ELIMINA")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1)
                    .foregroundStyle(sicuro ? rosso : Color.ciano)
                    .padding(.vertical, 6).padding(.horizontal, 8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(sicuro ? rosso.opacity(0.6) : Color.ciano.opacity(0.3), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(StileStark())
            .accessibilityLabel(sicuro ? "Conferma: elimina \(s.nome)" : "Elimina \(s.nome)")
        }
        .transition(.opacity.combined(with: .move(edge: .leading)))
        .contextMenu {
            Button(role: .destructive) {
                storico.removeAll { $0.codice == s.codice }
                VistaScanner.salva(storico)
            } label: { Label("Elimina", systemImage: "trash") }
        }
    }

    /// Il primo tocco su ELIMINA chiede CONFERMA per 3 secondi (come LiDAR), il secondo elimina il prodotto, solo quello.
    private func elimina(_ s: Passato) {
        guard daEliminare == s.codice else {
            Suoni.tocco()
            daEliminare = s.codice
            giroElimina += 1
            let mio = giroElimina
            Task { try? await Task.sleep(for: .seconds(3)); if giroElimina == mio { daEliminare = nil } }
            return
        }
        Suoni.pronto()
        Aptica.tocca(.rigid, 0.6)
        daEliminare = nil
        withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.28)) { storico.removeAll { $0.codice == s.codice } }
        VistaScanner.salva(storico)
    }

    // MARK: azioni

    private func ricomincia() {
        Suoni.tocco()
        withAnimation { prodotto = nil; errore = nil; leggo = true }
    }

    private func trovato(_ grezzo: String) {
        let codice = grezzo.filter(\.isNumber)
        guard codice.count >= 6, !carico else { return }
        Suoni.tocco()
        Aptica.tocca(.medium)
        withAnimation { leggo = false; carico = true; errore = nil; prodotto = nil }
        codiceAMano = ""
        Task {
            let o = await VistaVitals.chiama(["prodotto": codice])
            carico = false
            guard let o else { errore = "Non raggiungo il cervello, Sir."; return }
            let v = Voce(o)
            if !v.b("trovato") {
                withAnimation { errore = v.s("errore").isEmpty ? "Prodotto non trovato, Sir." : "\(v.s("errore").prefix(1).uppercased())\(v.s("errore").dropFirst()), Sir (codice \(codice))." }
                return
            }
            Suoni.pronto()                                   // prodotto trovato: la conferma, come le altre
            withAnimation(.spring(duration: 0.4)) { prodotto = v }
            if MiniSezioni.condivise.dallaTabAlta.contains("scanner") {   // 14.0 (44): partito dalla tab alta: ci torna col risultato
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(1400))
                    MiniSezioni.tornaNellaTab("Scanner")
                }
            }
            let nuovo = Passato(codice: v.s("codice"), nome: v.s("nome"), marca: v.s("marca"), voto: v.n("voto"), immagine: v.s("immagine"))
            let giaVisto = storico.contains { $0.codice == nuovo.codice }
            storico = [nuovo] + storico.filter { $0.codice != nuovo.codice }.prefix(29)
            VistaScanner.salva(storico)
            // 11 nov (approvato il 10 nov): il prodotto nuovo anche nell'Archivio centrale, cartella scanner
            if !giaVisto {
                let titolo = [nuovo.nome, nuovo.marca].filter { !$0.isEmpty }.joined(separator: " · ")
                ArchivioCentrale.copiaTesto(nome: titolo.isEmpty ? "Prodotto \(nuovo.codice)" : titolo, cartella: "scanner",
                                            testo: ["SCANNER · \(titolo)", ArchivioCentrale.quando(), "", "Codice a barre: \(nuovo.codice)",
                                                    "Voto: \(nuovo.voto)/100", "Scheda: https://world.openfoodfacts.org/product/\(nuovo.codice)"].joined(separator: "\n"),
                                            descrizione: "Scanner · voto \(nuovo.voto)/100")
            }
        }
    }

    private static let chiave = "scannerStorico"
    static func leggi() -> [Passato] {
        guard let d = UserDefaults.standard.data(forKey: chiave) else { return [] }
        return (try? JSONDecoder().decode([Passato].self, from: d)) ?? []
    }
    static func salva(_ s: [Passato]) {
        if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: chiave) }
    }
}

/// La fotocamera che legge i codici a barre (VisionKit): al primo codice riconosciuto chiama `trovato`.
struct LettoreCodici: UIViewControllerRepresentable {
    let attivo: Bool
    /// I codici che legge: quelli dei prodotti (Scanner, come sempre); 15.0 (15) lo SCANSIONA delle app del Workshop anche i seriali
    /// (Code 39, Code 93, ITF, Data Matrix, PDF417).
    var simbologie: [VNBarcodeSymbology] = LettoreCodici.prodotti
    let trovato: (String) -> Void

    static let prodotti: [VNBarcodeSymbology] = [.ean13, .ean8, .upce, .code128, .qr]
    static let tutte: [VNBarcodeSymbology] = prodotti + [.code39, .code93, .itf14, .i2of5, .dataMatrix, .pdf417]

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: simbologie)],
            qualityLevel: .balanced, recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false, isPinchToZoomEnabled: true, isGuidanceEnabled: false, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {
        let c = context.coordinator
        c.trovato = trovato
        c.attivo = attivo
        if attivo {
            // la fotocamera parte solo quando la vista è davvero sullo schermo (e se nel frattempo non è andata dietro)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                if c.attivo, !vc.isScanning { try? vc.startScanning() }
            }
        } else if vc.isScanning {
            vc.stopScanning()
        }
    }

    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(trovato: trovato) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var trovato: (String) -> Void
        var attivo = false                            // 7 nov: l'ultimo stato voluto (la partenza ritardata lo ricontrolla)
        init(trovato: @escaping (String) -> Void) { self.trovato = trovato }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let b) = item, let valore = b.payloadStringValue {
                    dataScanner.stopScanning()
                    trovato(valore)
                    return
                }
            }
        }
    }
}
#endif
