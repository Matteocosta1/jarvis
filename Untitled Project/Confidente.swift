#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Combine

/// Il confidente: il signore incolla una conversazione (WhatsApp, messaggi) o racconta cosa è successo,
/// e JARVIS gli dice cosa ne pensa, schietto in entrambe le direzioni. Oppure glielo racconta a voce.
/// Quello che si dice qui non finisce nella memoria di JARVIS.
struct VistaConfidente: View {
    /// 14.0 (18): la chat esportata da WhatsApp si apre con lo stesso lettore della chat (`impostaFile`): pronta, parte con la domanda.
    @ObservedObject var jarvis: Jarvis
    /// Manda il testo a JARVIS (chiude la pagina); il secondo testo va al cervello ma non si vede in chat (lo stato fisico).
    let invia: (_ testo: String, _ nascosto: String) -> Void
    /// Apre l'ascolto a voce (chiude la pagina).
    let aVoce: () -> Void
    @State private var testo = ""
    @State private var stato: SaluteOggi?          // corpo e mente insieme: lo stato fisico di oggi accompagna ogni domanda
    @State private var domanda = ""
    @State private var giroBozza = 0
    @State private var sceltaChat = false            // 14.0 (18): il selettore dell'app File per la chat esportata
    @FocusState private var scrivendo: Bool
    @FocusState private var chiedendo: Bool          // 14.0 (19): anche il campo della domanda sale in cima (CampoInAlto)

    @Environment(\.chiudiOVia) private var chiudi

    /// La riga che JARVIS riceve insieme alla conversazione, così il confidente sa come sta il corpo.
    private var rigaStato: String {
        guard let s = stato else { return "" }
        var parti: [String] = []
        if let x = s.sonno { parti.append("sonno stanotte \(x)") }
        if let p = s.pisolini { parti.append("pisolino oggi \(p)\(s.riposoTotale.map { ", riposo totale \($0)" } ?? "")") }
        if let b = s.battito { parti.append("battito a riposo \(b)\(s.battitoMedia.map { " (media 7 giorni \($0))" } ?? "")") }
        if let p = s.passi { parti.append("passi oggi \(p)") }
        if !s.allenamenti.isEmpty { parti.append("allenamenti: \(s.allenamenti.joined(separator: "; "))") }
        return parti.isEmpty ? "" : "\n[Stato fisico di oggi: \(parti.joined(separator: ", "))]"
    }

    /// Una striscia discreta in alto: il corpo, oggi. JARVIS lo terrà presente nella risposta.
    @ViewBuilder private var statoFisico: some View {
        if let s = stato, s.sonno != nil || s.battito != nil {
            HStack(spacing: 14) {
                if let x = s.sonno { Label(x, systemImage: "bed.double.fill") }
                if let r = s.riposoTotale, s.pisolini != nil { Label("\(r) tot.", systemImage: "moon.zzz.fill") }
                if let b = s.battito {
                    let alto = (s.battitoMedia.map { b > $0 + 4 }) ?? false
                    Label("\(b) bpm", systemImage: "heart.fill").foregroundStyle(alto ? Color.orange : Color(red: 0.81, green: 0.91, blue: 0.95))
                }
                if let p = s.passi { Label(p.formatted(), systemImage: "figure.walk") }
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(Color(red: 0.81, green: 0.91, blue: 0.95))
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.ciano.opacity(0.06))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ciano.opacity(0.3), lineWidth: 0.6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("JARVIS terrà conto anche di come sta il suo corpo oggi.")
                .font(.footnote).foregroundStyle(Color.tenue)
        }
    }

    var body: some View { let _ = RegistaTocco.conta("VistaConfidente");
        ZStack {
            SfondoSezione()   // 7 nov: lo sfondo di tutte le sezioni
            ScrollViewReader { lettore in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Mi racconti, Sir. Le dico quello che penso davvero, anche quando non le darò ragione. Vedo solo la sua metà della storia: il mio è un parere, non una sentenza.")
                        .font(.system(size: 14))
                        .foregroundStyle(Color(red: 0.81, green: 0.91, blue: 0.95))

                    // v267: la BILANCIA, sotto le parole di JARVIS: la conversazione sui piatti, il cuore di oggi nel perno
                    OlogrammaConfidente(dati: ConfidenteOlo(testo: testo, battito: stato?.battito)).corniceOlo(Color.ciano)

                    statoFisico

                    Button { Suoni.tocco(); aVoce() } label: {
                        Label("Preferisco raccontarlo a voce", systemImage: "waveform")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundStyle(Color.fondo).background(Color.ciano2)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(StileStark())

                    // 14.0 (18), 6 dic (il signore: «anche confidente potesse… leggere le conversazioni esportate»; «cerca nel layout
                    // lo spazio migliore»): «Chat» sulla riga della conversazione, a destra. La chat esportata (WhatsApp › Esporta chat ›
                    // Salva in File) prende il posto del riquadro da incollare; la x la toglie e torna il riquadro
                    HStack(alignment: .center, spacing: 8) {
                        Text("OPPURE INCOLLI LA CONVERSAZIONE")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced)).tracking(2)
                            .foregroundStyle(Color.ciano)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Button { Suoni.tocco(); sceltaChat = true } label: {
                            Label("Chat", systemImage: "square.and.arrow.down")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Color.ciano)
                                .padding(.horizontal, 12).frame(height: 30)
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.ciano.opacity(0.7), lineWidth: 1))
                                .areaDito(EdgeInsets(top: 7, leading: 4, bottom: 7, trailing: 4))
                        }
                        .buttonStyle(StileStark())
                        .accessibilityLabel("Apri una chat esportata da WhatsApp")
                    }

                    if jarvis.fileInLettura != nil || jarvis.filePronto != nil {
                        chatImportata
                    } else {
                        ZStack(alignment: .topLeading) {
                            if testo.isEmpty {
                                Text("Su WhatsApp: tenga premuto un messaggio › Inoltra o Copia, poi incolli qui. Oppure scriva cosa è successo.")
                                    .font(.system(size: 14)).foregroundStyle(Color.tenue)
                                    .padding(.horizontal, 5).padding(.vertical, 8)
                            }
                            TextEditor(text: $testo)
                                .campoRegia("conversazione", testo: $testo)   // 12.0 (12) · B2
                                .focused($scrivendo)
                                .scrollContentBackground(.hidden)
                                .font(.system(size: 15))
                                .foregroundStyle(.white)
                                .frame(minHeight: 200)
                        }
                        .padding(8)
                        .background(Color.ciano.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.35), lineWidth: 0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(AngoliOlo(tinta: Color.ciano).padding(-1).allowsHitTesting(false))   // 27 ott: la cornice olografica
                        .id("confidenteTesto")                    // 12 nov (CampoInAlto)
                    }

                    // 4 nov (il signore): la bozza resta riaprendo; «Cancella», come in Messaggi, la svuota
                    if !conChat, !testo.isEmpty || !domanda.isEmpty {   // 14.0 (18): con la chat importata la toglie la sua x
                        HStack {
                            Spacer()
                            Button { Suoni.tocco(); svuota() } label: { Text("Cancella").font(.system(size: 12)) }.tint(Color.ciano)
                        }
                        .padding(.top, -8)
                    }

                    TextField("Cosa vuole sapere? (es. ho esagerato io?)", text: $domanda, axis: .vertical)
                        .campoRegia("domanda", testo: $domanda)   // 12.0 (12) · B2
                        .focused($chiedendo)
                        .id("confidenteDomanda")
                        .lineLimit(1...3)
                        .padding(12)
                        .foregroundStyle(.white)
                        .background(Color.ciano.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.35), lineWidth: 0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button {
                        Suoni.tocco()
                        let d = domanda.trimmingCharacters(in: .whitespacesAndNewlines)
                        // 14.0 (18): con la chat importata il testo incollato resta nella bozza (torna togliendo la chat)
                        let t = conChat ? "" : testo.trimmingCharacters(in: .whitespacesAndNewlines)
                        if conChat { domanda = "" } else { svuota() }           // mandata: la bozza non serve più
                        invia("Modalità confidente. \(d.isEmpty ? "Cosa ne pensi? Dimmi la verità." : d)\(t.isEmpty ? "" : "\n\n\(t)")", rigaStato)
                    } label: {
                        Label("Chieda a JARVIS", systemImage: "person.2.wave.2")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .foregroundStyle(Color.ciano)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.7), lineWidth: 1))
                            .contentShape(Rectangle())                                      // tutto il tasto, non solo la scritta
                    }
                    .buttonStyle(StileStark())
                    .disabled(!puoChiedere)
                    .opacity(puoChiedere ? 1 : 0.4)

                    Text("Resta tra voi: JARVIS non lo salva nella memoria, a meno che non glielo chieda lei.")
                        .font(.footnote).foregroundStyle(Color.tenue)
                }
                .padding(16)
                // 12 nov (CampoInAlto, come le altre schede): con la tastiera su, lo spazio perché il testo possa salire in cima
                // 14.0 (19): la pagina non si accorcia più con la tastiera (vedi sotto), quindi lo spazio è quello della tastiera
                if scrivendo || chiedendo { Color.clear.frame(height: 420).accessibilityHidden(true) }
            }
            .scrollDismissesKeyboard(.interactively)
            // 12 nov: toccato il testo, la pagina lo porta in cima: sotto restano la domanda e «Chieda a JARVIS», sopra la tastiera
            .onChange(of: scrivendo) { _, su in
                guard su else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.32)) { lettore.scrollTo("confidenteTesto", anchor: .top) }
                }
            }
            .onChange(of: chiedendo) { _, su in
                guard su else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    withAnimation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.32)) { lettore.scrollTo("confidenteDomanda", anchor: .top) }
                }
            }
            }
            .modifier(ConBarraChiudi(tinta: Color.ciano, testata: DatiTestata(titolo: "Confidente", sottotitolo: "mi racconti", icona: "person.2.wave.2")) { chiudi() })   // 7 nov sera: la testata nella riga di «Chiudi»
        }
        // 14.0 (19) (il signore, video 21:44: «quando clicco sulla tastiera sale su e va a confondersi con le scritte»): toccato il
        // riquadro, iOS spingeva in su TUTTA la pagina, testata compresa, e il riquadro finiva sotto l'ora e l'isola. La pagina ora
        // resta ferma sotto la tastiera (come il reattore): sale solo il contenuto che scorre, sotto la testata che non si muove.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .task { stato = await SaluteOggi.leggi() }
        // 14.0 (18): la chat esportata (zip; un .txt da Android), aperta col lettore della chat: vocali, foto e video compresi
        .fileImporter(isPresented: $sceltaChat, allowedContentTypes: [.zip, .plainText]) { esito in
            guard case .success(let url) = esito else { return }
            jarvis.impostaFile(url)
        }
        .tastiAVoce { a in
            switch a {
            case .confidenteIncolla:
                if let c = UIPasteboard.general.string, !c.isEmpty { testo = testo.isEmpty ? c : testo + "\n" + c; Suoni.tocco() }
            case .confidenteAVoce: Suoni.tocco(); aVoce()
            default: break
            }
        }
        .onAppear {
            // con la conversazione incollata, quello che dice a voce è la sua domanda («Jarvis, ho esagerato io?»)
            ConfidenteAperto.domanda = { frase in
                // 14.0 (18): con la chat importata pronta, la frase detta è la domanda sulla chat
                if jarvis.filePronto != nil {
                    let d = frase.trimmingCharacters(in: .whitespacesAndNewlines)
                    domanda = ""
                    invia("Modalità confidente. \(d.isEmpty ? "Cosa ne pensi? Dimmi la verità." : d)", rigaStato)
                    return true
                }
                guard jarvis.fileInLettura == nil else { return false }
                var t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
                // niente incollato, ma parla di «questo messaggio», «questa chat»…: prende quello che ha copiato
                let basso = frase.lowercased()
                if t.isEmpty, ["messaggio", "questo", "questa", "conversazione", "chat", "whatsapp", "ha scritto", "mi ha detto", "copiato"].contains(where: { basso.contains($0) }),
                   let copiato = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !copiato.isEmpty {
                    testo = copiato
                    t = copiato
                }
                guard !t.isEmpty else { return false }
                let d = frase.trimmingCharacters(in: .whitespacesAndNewlines)
                svuota()                                      // mandata: la bozza non serve più
                invia("Modalità confidente. \(d.isEmpty ? "Cosa ne pensi? Dimmi la verità." : d)\n\n\(t)", rigaStato)
                return true
            }
            // riaprendo: la conversazione incollata e la domanda di prima
            if testo.isEmpty, domanda.isEmpty, let b = Bozze.leggi("confidente", come: Bozze.Confidente.self) {
                testo = b.testo
                domanda = b.domanda
            }
        }
        .onDisappear { ConfidenteAperto.domanda = nil }
        .onChange(of: testo) { salvaBozza() }
        .onChange(of: domanda) { salvaBozza() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .preferredColorScheme(.dark)
        .aperturaHUD("Confidente", icona: "person.2.wave.2")
        // 14.0 (33): la scheda nella 3V. 14.0 (36) (il signore, 10 dic: «non è chiaro, è fatto male, rifallo in modo che funzioni»):
        // in alto cosa c'è (niente, la conversazione incollata, la chat importata), sotto cosa fare; INCOLLA spiega perché non incolla
        // (niente di copiato, o iOS che non ha dato il permesso); con la conversazione dentro, COSA NE PENSI? chiede a JARVIS come il
        // tasto «Chieda a JARVIS» di qui. Due tocchi, senza aprire la sezione
        .schedaTab("Confidente", perLaTab) { id in
            switch id {
            case "incolla":
                guard UIPasteboard.general.hasStrings else {
                    return "Non c'è niente di copiato: in WhatsApp tenga premuto il messaggio › Copia, poi di nuovo INCOLLA"
                }
                guard let c = UIPasteboard.general.string, !c.isEmpty else {
                    return "iOS non ha dato il permesso di incollare: tocchi «Consenti» (o Impostazioni › JARVIS › Incolla da altre app)"
                }
                testo = testo.isEmpty ? c : testo + "\n" + c
                let righe = testo.split(separator: "\n").count
                return "Incollata · \(righe) \(righe == 1 ? "riga" : "righe")"
            case "pensi":
                guard puoChiedere else { return "Prima incolli la conversazione" }
                let t = conChat ? "" : testo.trimmingCharacters(in: .whitespacesAndNewlines)
                if conChat { domanda = "" } else { svuota() }           // mandata: la bozza non serve più
                // dalla 3V senza chiudere la sezione (l'invio di qui la chiude: va bene solo dalla pagina)
                MiniSezioni.chiedi?("Modalità confidente. Cosa ne pensi? Dimmi la verità.\(t.isEmpty ? "" : "\n\n\(t)")")
                return "Chiesto a JARVIS: le risponde a voce"
            default:
                return nil
            }
        }
    }

    /// 14.0 (36): la scheda nella 3V di Confidente.
    private var perLaTab: MiniSezioni.Dati {
        let incollato = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        let righe = incollato.split(separator: "\n").count
        let grande: String = conChat ? (jarvis.filePronto?.titolo ?? "Chat in lettura…")
            : (incollato.isEmpty ? "Nessuna conversazione" : "Incollata · \(righe) \(righe == 1 ? "riga" : "righe")")
        let piccola: String = puoChiedere ? "COSA NE PENSI? e JARVIS le dice la sua"
            : "Copi la chat (in WhatsApp: tenga premuto › Copia), poi INCOLLA"
        var tasti: [MiniSezioni.Tasto] = [MiniSezioni.Tasto(id: "incolla", testo: "INCOLLA LA CONVERSAZIONE",
                                                            frasi: ["incolla", "incollala", "incolla la conversazione", "incolla la chat"])]
        if puoChiedere {
            tasti.append(MiniSezioni.Tasto(id: "pensi", testo: "COSA NE PENSI?", frasi: ["cosa ne pensi", "dimmi cosa ne pensi"]))
        }
        return MiniSezioni.Dati(grande: grande, piccole: [piccola], tasti: tasti)
    }

    /// 14.0 (18): c'è una chat esportata (in lettura o pronta) al posto del testo incollato.
    private var conChat: Bool { jarvis.filePronto != nil || jarvis.fileInLettura != nil }
    /// «Chieda a JARVIS»: col testo incollato, o con la chat importata pronta.
    private var puoChiedere: Bool {
        conChat ? jarvis.filePronto != nil : !testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 14.0 (18): la chat importata, nello stesso riquadro del testo da incollare: il foglio con la sigla, il nome, i conti
    /// («1.240 messaggi · dal 3 novembre al 5 dicembre · 12 vocali trascritti, 6 foto»); mentre il telefono la apre, la frase
    /// («Trascrivo i vocali… 3 di 12»); la x la toglie.
    private var chatImportata: some View {
        HStack(alignment: .top, spacing: 12) {
            IconaFile(sigla: jarvis.filePronto?.sigla ?? jarvis.siglaInLettura)
            VStack(alignment: .leading, spacing: 4) {
                if let f = jarvis.filePronto {
                    Text(f.titolo)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(f.dettaglio)
                        .font(.footnote).foregroundStyle(Color.tenue)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini).tint(Color.ciano)
                        Text(jarvis.fileInLettura ?? "")
                    }
                    .font(.footnote).foregroundStyle(Color.tenue)
                }
            }
            Spacer(minLength: 0)
            Button { Suoni.tocco(); jarvis.togliFile() } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 20)).foregroundStyle(Color.tenue).areaDito(10)
            }
            .accessibilityLabel("Togli la chat")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color.ciano.opacity(0.05))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ciano.opacity(0.35), lineWidth: 0.8))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(AngoliOlo(tinta: Color.ciano).padding(-1).allowsHitTesting(false))
        .id("confidenteTesto")
    }

    /// La bozza si scrive un attimo dopo l'ultimo tasto (sul telefono, protetta); vuota, sparisce.
    private func salvaBozza() {
        giroBozza += 1
        let mio = giroBozza
        guard !testo.isEmpty || !domanda.isEmpty else { Bozze.cancella("confidente"); return }
        let b = Bozze.Confidente(testo: testo, domanda: domanda)
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            if mio == giroBozza { Bozze.scrivi("confidente", b) }
        }
    }

    /// «Cancella», o mandata a JARVIS: via la conversazione, la domanda e la bozza.
    private func svuota() {
        giroBozza += 1
        testo = ""
        domanda = ""
        Bozze.cancella("confidente")
    }
}
#endif
