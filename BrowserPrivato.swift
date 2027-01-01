#if os(iOS)
import SwiftUI
import Combine
import WebKit
import LocalAuthentication

/// 4 nov (il signore: «ok»): «Jarvis, cerca su Google …» detto col Browser chiuso o dietro: la frase (ComandoVocale.ricercaGoogle)
/// lascia qui cosa cercare; il Browser lo prende appena si apre o torna davanti (entro 8 s), come i video (CercaVideo).
enum CercaWeb {
    @MainActor static var richiesta: (testo: String, quando: Date)?
    @MainActor static func prendiRichiesta() -> String? {
        defer { richiesta = nil }
        guard let r = richiesta, Date().timeIntervalSince(r.quando) < 8 else { return nil }
        return r.testo
    }
}

/// Il Browser a voce: «Jarvis, scrivi …» scrive nel campo attivo (la barra degli indirizzi o un campo della pagina),
/// «Jarvis, invia» (o «vai», «cerca», «premi invio») lo manda. JARVIS non legge la pagina: scrive solo dove c'è il cursore.
enum BrowserVoce {
    static var aperto: Bool { scrivi != nil && sbloccato }    // prima del Face ID le frasi vanno a JARVIS come sempre
    static var sbloccato = false
    static var proprietario: UUID?                     // la pagina che ha registrato i comandi (Incognito ↔ Normale la ricrea)
    static var scrivi: ((String) -> Void)?
    static var invia: (() -> Void)?
    /// Muoversi nel Browser a voce: «indietro», «avanti», «ricarica», «scorri giù», «vai su repubblica.it». Vero se l'ha fatto.
    static var naviga: ((Movimento) -> Bool)?
    enum Movimento { case indietro, avanti, ricarica, giu, su, inCima, svuota, apri(String) }

    /// 1 gen 2027: «scrivi a Teo che arrivo», «scrivi una mail a Marco», «scrivimi una poesia» col Browser davanti sono per JARVIS, non testo per
    /// la pagina.
    private static func messaggioA(_ testo: String) -> Bool {
        if Insieme.eUnoScritto(Insieme.norma(testo)) { return true }
        let p = testo.split(separator: " ").map { String($0).trimmingCharacters(in: .punctuationCharacters) }
        guard p.count >= 2, ["a", "ad"].contains(p[0].lowercased()) else { return false }
        return Rubrica.chiamatoCosi(p[1]) || testo.lowercased().contains(" su whatsapp") || (p.count >= 4 && p[2].lowercased() == "che")
    }

    /// Vero se la frase era un comando del Browser (ed è stato eseguito).
    static func comando(_ frase: String) -> Bool {
        let t = frase.trimmingCharacters(in: .whitespacesAndNewlines)
        let basso = t.lowercased().trimmingCharacters(in: .punctuationCharacters)
        /// Quello che segue il verbo, senza punteggiatura finale e senza «su Google» in coda.
        func resto(_ verbo: String) -> String {
            var r = String(t.dropFirst(verbo.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ,:"))
            while let u = r.last, ".!?;".contains(u) { r.removeLast() }   // il punto finale del riconoscimento no
            for coda in [" su google", " in google", " con google", " su internet", " in rete"] where r.lowercased().hasSuffix(coda) { r = String(r.dropLast(coda.count)) }
            return r.trimmingCharacters(in: .whitespaces)
        }
        // muoversi: «indietro» qui torna alla pagina di prima (se non c'è, chiude il Browser come sempre)
        let mosse: [(Movimento, [String])] = [
            (.indietro, ["indietro", "pagina indietro", "torna indietro", "pagina precedente", "torna alla pagina di prima", "pagina di prima", "torna alla pagina precedente",
                         "vai indietro", "una pagina indietro"]),
            (.avanti, ["avanti", "pagina avanti", "pagina successiva", "vai avanti", "una pagina avanti"]),
            (.ricarica, ["ricarica", "ricarica la pagina", "aggiorna", "aggiorna la pagina", "ricaricala", "riprova", "non si carica"]),
            (.giu, ["scorri", "scorri giù", "giù", "vai giù", "più giù", "scendi", "scendi giù", "vai sotto", "fammi vedere sotto", "continua", "avanti a scorrere"]),
            (.su, ["scorri su", "su", "vai su", "più su", "sali", "torna un po' su", "un po' su"]),
            (.inCima, ["torna su", "in cima", "torna in cima", "all'inizio", "torna all'inizio", "vai in cima", "inizio pagina"]),
            (.svuota, ["cancella", "cancella tutto", "cancella quello che hai scritto", "svuota il campo", "pulisci il campo", "ricomincia a scrivere", "togli il testo"]),
        ]
        for (m, frasi) in mosse where frasi.contains(basso) { return naviga?(m) ?? false }
        // cercare o aprire un sito: «cerca ristoranti a Milano», «cerca su Google le serate di sabato», «vai su repubblica.it», «googla…»
        for verbo in ["cerca su google ", "cerca in google ", "cercami su google ", "scrivi su google ", "scrivi in google ", "scrivi nella ricerca ",
                      "scrivi nella barra ", "googla ", "googlami ", "vai su ", "apri il sito di ", "apri il sito ", "vai al sito ", "vai sul sito ",
                      "aprimi il sito ", "portami su ", "cercami ", "cerca ", "trovami ", "trova "] where basso.hasPrefix(verbo) {
            let r = resto(verbo)
            guard !r.isEmpty else { break }
            return naviga?(.apri(r)) ?? false
        }
        if ["invia", "manda", "vai", "cerca", "premi invio", "invio", "conferma", "ok vai", "vai pure", "cerca adesso", "avvia la ricerca", "fai la ricerca",
            "premi", "spingi", "inviala", "mandala", "manda pure", "fatto"].contains(basso) {
            invia?(); return true
        }
        // scrivere nel campo della pagina (o nella casella di Google se il cursore non è in un campo)
        for verbo in ["scrivi: ", "scrivi, ", "scrivi ", "scrivici ", "scrivimi ", "digita ", "inserisci ", "metti nel campo "] where basso.hasPrefix(verbo) {
            let r = resto(verbo)
            guard !r.isEmpty, !messaggioA(r) else { return false }
            scrivi?(r); return true
        }
        return false
    }

    /// Scrive nel campo attivo della pagina; se il cursore non è in un campo, nella casella di ricerca (Google & co.) o nel primo campo visibile.
    /// Scrive come una digitazione vera (anche le caselle «moderne» dei siti se ne accorgono). Se non trova dove scrivere, non fa niente.
    static func scriviNellaPagina(_ web: WKWebView, _ testo: String) {
        guard let dati = try? JSONSerialization.data(withJSONObject: [testo]), let lista = String(data: dati, encoding: .utf8) else { return }
        let js = """
        (function(t){
          function visibile(x){ var r = x.getBoundingClientRect(); return r.width > 0 && r.height > 0; }
          function campo(x){ return x && (x.isContentEditable || x.tagName === 'TEXTAREA' || (x.tagName === 'INPUT' && !/^(hidden|button|submit|checkbox|radio|file|image|reset)$/i.test(x.type))); }
          var e = document.activeElement;
          if (!campo(e)) {
            var cerca = 'textarea[name=q], input[name=q], input[type=search], [role=searchbox], [role=combobox][contenteditable=true], textarea[role=combobox], input[role=combobox]';
            e = Array.from(document.querySelectorAll(cerca)).find(visibile)
              || Array.from(document.querySelectorAll('input, textarea, [contenteditable=true]')).find(function(x){ return campo(x) && visibile(x) && !x.disabled && !x.readOnly; });
          }
          if (!e) return false;
          e.focus();
          if (e.isContentEditable) { document.execCommand('insertText', false, t); return true; }
          var prima = e.value || '';
          var nuovo = prima + (prima && !/\\s$/.test(prima) ? ' ' : '') + t;
          var proto = e.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
          var setter = Object.getOwnPropertyDescriptor(proto, 'value').set;
          setter.call(e, nuovo);
          try { e.setSelectionRange(nuovo.length, nuovo.length); } catch (x) {}
          e.dispatchEvent(new InputEvent('input', { bubbles: true, data: t, inputType: 'insertText' }));
          e.dispatchEvent(new Event('change', { bubbles: true }));
          return true;
        })(\(lista)[0]);
        """
        web.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Manda il campo attivo della pagina: il suo modulo, oppure un «Invio» sulla tastiera.
    static func inviaNellaPagina(_ web: WKWebView) {
        let js = """
        (function(){
          var e = document.activeElement;
          if (e && e.form) { if (e.form.requestSubmit) e.form.requestSubmit(); else e.form.submit(); return true; }
          if (e) {
            ['keydown','keypress','keyup'].forEach(function(k){
              e.dispatchEvent(new KeyboardEvent(k, { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true }));
            });
            return true;
          }
          return false;
        })();
        """
        web.evaluateJavaScript(js, completionHandler: nil)
    }
}

/// Browser di JARVIS: lo guida il signore con le dita, JARVIS non vede cosa c'è sullo schermo.
/// Due modalità: Incognito (niente cronologia, cookie o accessi salvati: sparisce tutto alla chiusura)
/// e Normale (ricorda gli accessi ai siti). I pop-up si aprono in una finestra sopra la pagina e si chiudono con la X.
/// Sblocco con Face ID facoltativo; schermo coperto quando l'app va in secondo piano.
/// Serve la frase NSFaceIDUsageDescription nelle Info dell'app.
final class Navigatore: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let web: WKWebView
    let incognito: Bool
    @Published var indirizzo = ""
    @Published var carica = false
    @Published var indietro = false
    @Published var avanti = false
    @Published var popup: WKWebView?          // finestra pop-up aperta dalla pagina
    @Published var titoloPopup = ""

    init(incognito: Bool) {
        self.incognito = incognito
        let c = WKWebViewConfiguration()
        c.websiteDataStore = incognito ? .nonPersistent() : .default()
        c.allowsInlineMediaPlayback = true
        c.preferences.javaScriptCanOpenWindowsAutomatically = true     // i pop-up dei siti sono permessi
        web = WKWebView(frame: .zero, configuration: c)
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
    }

    /// Un indirizzo (es. «sito.com») si apre; qualsiasi altra cosa si cerca su Google.
    func vai(_ testo: String) {
        let t = testo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var url: URL?
        if t.contains(" ") || !t.contains(".") {
            var c = URLComponents(string: "https://www.google.com/search")
            c?.queryItems = [URLQueryItem(name: "q", value: t)]
            url = c?.url
        } else {
            url = URL(string: t.lowercased().hasPrefix("http://") || t.lowercased().hasPrefix("https://") ? t : "https://" + t)
        }
        if let url { web.load(URLRequest(url: url)) }
    }

    func chiudiPopup() {
        popup?.stopLoading()
        popup = nil
        titoloPopup = ""
    }

    private func aggiorna() {
        if let u = web.url?.absoluteString { indirizzo = u }
        indietro = web.canGoBack
        avanti = web.canGoForward
        carica = web.isLoading
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { if webView === web { aggiorna() } }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { if webView === web { aggiorna() } }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if webView === web {
            aggiorna()
            // cronologia: solo in modalità Normale (l'incognito non lascia tracce)
            if !incognito, let u = webView.url { Cronologia.aggiungi(titolo: webView.title ?? "", url: u) }
        } else if webView === popup { titoloPopup = webView.title ?? webView.url?.host() ?? "" }
    }

    /// Apre un indirizzo preciso (dalla cronologia).
    func apri(_ url: URL) { web.load(URLRequest(url: url)) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { if webView === web { aggiorna() } }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) { if webView === web { aggiorna() } }

    // Il sito vuole aprire una nuova finestra (pop-up, accesso con Google, banner…): la mostro sopra la pagina.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if webView === popup {                      // un pop-up che apre un altro pop-up: resta nella stessa finestra
            webView.load(navigationAction.request)
            return nil
        }
        let nuova = WKWebView(frame: .zero, configuration: configuration)
        nuova.navigationDelegate = self
        nuova.uiDelegate = self
        nuova.allowsBackForwardNavigationGestures = true
        popup = nuova
        titoloPopup = navigationAction.request.url?.host() ?? "Finestra"
        return nuova
    }

    // Il sito chiude da solo il suo pop-up (es. dopo l'accesso): lo tolgo e la pagina sotto si aggiorna.
    func webViewDidClose(_ webView: WKWebView) {
        if webView === popup { chiudiPopup() }
    }

    // Avvisi e conferme JavaScript: senza risposta alcuni siti si bloccherebbero.
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async {
        _ = await Navigatore.mostraAvviso(message, conAnnulla: false)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await Navigatore.mostraAvviso(message, conAnnulla: true)
    }

    private static func mostraAvviso(_ testo: String, conAnnulla: Bool) async -> Bool {
        guard let scena = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              var sopra = scena.keyWindow?.rootViewController else { return !conAnnulla }
        while let p = sopra.presentedViewController { sopra = p }
        let finestra = sopra
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            let a = UIAlertController(title: nil, message: testo, preferredStyle: .alert)
            if conAnnulla { a.addAction(UIAlertAction(title: "Annulla", style: .cancel) { _ in c.resume(returning: false) }) }
            a.addAction(UIAlertAction(title: "OK", style: .default) { _ in c.resume(returning: true) })
            finestra.present(a, animated: true)
        }
    }
}

struct WebVista: UIViewRepresentable {
    let web: WKWebView
    /// 5 nov: nelle pagine olografiche il velo ciano lo mette la pagina web stessa (OloWeb), come Studio e Social.
    @Environment(\.tintaOlo) private var tintaOlo
    @Environment(\.materiaOlo) private var materiaOlo
    func makeCoordinator() -> VeloWeb { VeloWeb() }
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.metti(forza: tintaOlo, materia: materiaOlo, a: uiView)
    }
}

/// Contenitore: sblocco con Face ID e scelta Incognito/Normale (cambiando modalità si riapre una pagina nuova).
struct BrowserPrivato: View {
    @Environment(\.chiudiOVia) private var chiudi
    @Environment(\.scenePhase) private var fase
    @AppStorage("browserFaceID") private var conFaceID = true
    @AppStorage("browserIncognito") private var incognito = true
    @State private var sbloccato = false
    @State private var sblocco = false
    @State private var errore: String?

    var body: some View { let _ = RegistaTocco.conta("BrowserPrivato");
        PaginaBrowser(incognito: $incognito, conFaceID: $conFaceID, attivo: sbloccato || !conFaceID) { chiudi() }
            .id(incognito)
            .overlay { if (conFaceID && !sbloccato) || fase != .active { copertura } }
            .seCambia(fase) { _, f in
                if f == .background, conFaceID { sbloccato = false }
                if f == .active, conFaceID, !sbloccato { Task { await sblocca() } }
            }
            .task { if conFaceID { await sblocca() } else { sbloccato = true } }
            .aperturaHUD("Browser", icona: "globe")
    }

    private var copertura: some View {
        ZStack {
            SfondoSezione()
            VStack(spacing: 18) {
                Image(systemName: "lock.shield.fill").font(.system(size: 54))
                Text("BROWSER PRIVATO")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .tracking(4)
                if let errore {
                    Text(errore).font(.footnote).foregroundStyle(Color.tenue)
                }
                if fase == .active {
                    Button { Task { await sblocca() } } label: {
                        Label("Sblocca", systemImage: "faceid")
                            .padding(.horizontal, 22).padding(.vertical, 10)
                            .overlay(Capsule().stroke(Color.ciano))
                            .areaDito(4)
                    }
                    Button("Chiudi") { Suoni.tocco(); chiudi() }.foregroundStyle(Color.tenue)
                }
            }
            .foregroundStyle(Color.ciano)
        }
    }

    private func sblocca() async {
        guard !sblocco, !sbloccato else { return }
        sblocco = true
        defer { sblocco = false }
        let ctx = LAContext()
        var problema: NSError?
        // senza codice o Face ID impostati sull'iPhone non c'è niente da chiedere
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problema) else { sbloccato = true; return }
        do {
            sbloccato = try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Sbloccare il browser privato di JARVIS")
            errore = nil
        } catch {
            errore = "Non sbloccato. Tocchi «Sblocca» per riprovare."
        }
    }
}

struct PaginaBrowser: View {
    @Binding var incognito: Bool
    @Binding var conFaceID: Bool
    let attivo: Bool
    let chiudi: () -> Void
    @StateObject private var nav: Navigatore
    @State private var barra = ""
    @State private var mostraCronologia = false
    @State private var idVoce = UUID()
    @State private var visoreVideo: String?             // MARK X: il visore olografico dei video di YouTube (cosa si cerca)
    @FocusState private var scrivendo: Bool
    @Environment(\.sezioneDietro) private var dietro    // 4 nov: il Browser dietro (MARK XI) non prende più le frasi a voce

    init(incognito: Binding<Bool>, conFaceID: Binding<Bool>, attivo: Bool, chiudi: @escaping () -> Void) {
        _incognito = incognito
        _conFaceID = conFaceID
        self.attivo = attivo
        self.chiudi = chiudi
        _nav = StateObject(wrappedValue: Navigatore(incognito: incognito.wrappedValue))
    }

    private var accento: Color { incognito ? Color(red: 0.05, green: 0.36, blue: 0.44) : Color.ciano }   // 26 ott notte: Incognito ciano molto più scuro, non viola

    /// A voce: con la barra attiva si scrive lì, se no nel campo della pagina (o della finestra pop-up).
    private func registraVoce() {
        BrowserVoce.proprietario = idVoce
        // Face ID non ancora dato: niente. 4 nov (strada B): niente anche col Browser dietro un'altra sezione (MARK XI): «cerca …»,
        // «scorri giù», «scrivi …» non vanno più alla pagina che non si vede, e «fammi vedere dei video di …» lo riporta davanti
        let sbloccato = attivo && !dietro
        BrowserVoce.sbloccato = sbloccato
        BrowserVoce.scrivi = { testo in
            guard sbloccato else { return }
            if scrivendo { barra = barra.isEmpty ? testo : barra + " " + testo }
            else { BrowserVoce.scriviNellaPagina(nav.popup ?? nav.web, testo) }
        }
        BrowserVoce.invia = {
            guard sbloccato else { return }
            if scrivendo { if !barra.isEmpty { nav.vai(barra); scrivendo = false } }
            else { BrowserVoce.inviaNellaPagina(nav.popup ?? nav.web) }
        }
        BrowserVoce.naviga = { m in
            guard sbloccato else { return false }
            let w = nav.popup ?? nav.web
            switch m {
            case .indietro: guard w.canGoBack else { return false }; w.goBack()
            case .avanti: guard w.canGoForward else { return false }; w.goForward()
            case .ricarica: w.reload()
            case .giu: w.evaluateJavaScript("window.scrollBy({top: window.innerHeight * 0.8, behavior: 'smooth'})", completionHandler: nil)
            case .su: w.evaluateJavaScript("window.scrollBy({top: -window.innerHeight * 0.8, behavior: 'smooth'})", completionHandler: nil)
            case .inCima: w.evaluateJavaScript("window.scrollTo({top: 0, behavior: 'smooth'})", completionHandler: nil)
            case .svuota:
                if scrivendo { barra = "" }
                else {
                    w.evaluateJavaScript("""
                    (function(){ var e = document.activeElement;
                      if (!e || !(e.isContentEditable || e.tagName === 'TEXTAREA' || e.tagName === 'INPUT')) {
                        e = document.querySelector('textarea[name=q], input[name=q], input[type=search], [role=searchbox]'); }
                      if (!e) return;
                      if (e.isContentEditable) { e.textContent = ''; } else {
                        var proto = e.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
                        Object.getOwnPropertyDescriptor(proto, 'value').set.call(e, ''); }
                      e.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'deleteContentBackward' })); e.focus(); })();
                    """, completionHandler: nil)
                }
            case .apri(let dove): scrivendo = false; nav.vai(dove)
            }
            return true
        }
    }

    var body: some View { let _ = RegistaTocco.conta("PaginaBrowser");
        VStack(spacing: 0) {
            // 26 ott notte (il signore: «come le altre, stile olografico»): la testata di Studio, Sound e Social (icona animata,
            // J.A.R.V.I.S. · BROWSER, «Chiudi» sulla riga: niente fotocamera), poi la barra, la pagina nella cornice olografica
            // 7 nov sera (il signore: «metti icona, titolo e sottotitolo nel frame dove c'è Chiudi»): la testata nella riga di
            // «Chiudi», come tutte le sezioni (BarraSezione); sotto, a 16 punti, la barra degli indirizzi
            BarraSezione(testata: DatiTestata(titolo: "Browser", sottotitolo: incognito ? "incognito" : "web", icona: "globe", tinta: accento,
                                              titoloColorato: incognito),   // 27 ott: niente J.A.R.V.I.S.
                         tinta: accento, chiudi: { chiudi() })
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: incognito ? "eyeglasses" : "lock.shield").font(.footnote)
                    TextField(incognito ? "Incognito: cerchi o scriva un indirizzo" : "Cerchi o scriva un indirizzo", text: $barra)
                        .keyboardType(.webSearch)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($scrivendo)
                        .foregroundStyle(.white)
                        .onSubmit { nav.vai(barra); scrivendo = false }
                    if nav.carica { ProgressView().controlSize(.small).tint(accento) }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(accento.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(accento.opacity(0.35), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                // MARK X: VIDEO accanto alla barra (solo icona, stile JARVIS): cerca su YouTube quello che c'è scritto
                Button { apriVideo() } label: {
                    IconaVideoWeb().frame(width: 22, height: 22).frame(width: 36, height: 36).areaDito(4)
                }
                .accessibilityLabel("Video di YouTube")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .padding(.top, 8)

            WebVista(web: nav.web)
                // 5 nov pomeriggio (video del signore): nelle pagine olografiche la pagina web vuota (bianca) passava sopra il
                // visore spento e la sezione diventava un rettangolo bianco acceso. Senza indirizzo la pagina web non si vede.
                .opacity(nav.indirizzo.isEmpty && !nav.carica ? 0 : 1)
                .overlay {
                    if nav.indirizzo.isEmpty && !nav.carica {          // niente pagina bianca: il visore spento, in attesa
                        // 27 ott (il signore): come il mockup, la pagina tutta nera con il globo olografico che gira
                        // 7 nov (il signore: «le pagine devono avere tutte lo stesso sfondo, il Browser non ce l'ha»): il visore spento
                        // lascia vedere lo sfondo della sezione (quadrettatura e chiarore) invece del nero pieno
                        ZStack {
                            Color.clear
                            VStack(spacing: 14) {
                                GloboOlo(tinta: accento).frame(width: 162, height: 162)   // 8 nov (il signore: «ingrandisci un po' il globo»): 160 di globo, come il mockup
                                Text(incognito ? "INCOGNITO" : "BROWSER PRIVATO").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(3)
                                    .foregroundStyle(accento)
                                Text(incognito ? "Niente cronologia, cookie o accessi salvati: sparisce tutto alla chiusura." : "Cerchi o scriva un indirizzo. VIDEO cerca direttamente su YouTube.")
                                    .font(.system(size: 13)).foregroundStyle(ColoriHUD.testo).multilineTextAlignment(.center).padding(.horizontal, 40)
                            }
                        }
                    }
                }
                .overlay { if nav.popup != nil { finestraPopup } }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(accento.opacity(0.3), lineWidth: 1))
                .overlay(AngoliOlo(tinta: accento).padding(-1).allowsHitTesting(false))
                .padding(.horizontal, 10)

            HStack {
                Button { nav.web.goBack() } label: { Image(systemName: "chevron.left").modifier(IconaBarraWeb()) }
                    .disabled(!nav.indietro).accessibilityLabel("Indietro")
                Spacer()
                Button { nav.web.goForward() } label: { Image(systemName: "chevron.right").modifier(IconaBarraWeb()) }
                    .disabled(!nav.avanti).accessibilityLabel("Avanti")
                Spacer()
                Button { nav.web.reload() } label: { Image(systemName: "arrow.clockwise").modifier(IconaBarraWeb()) }
                    .accessibilityLabel("Ricarica")
                Spacer()
                Button { scrivendo = false; mostraCronologia = true } label: { Image(systemName: "clock.arrow.circlepath").modifier(IconaBarraWeb()) }
                    .accessibilityLabel("Cronologia")
                Spacer()
                Button { incognito.toggle() } label: {
                    VStack(spacing: 2) {
                        Image(systemName: incognito ? "eyeglasses" : "eye")
                        Text(incognito ? "INCOGNITO" : "NORMALE").font(.system(size: 7, weight: .bold, design: .monospaced))
                    }
                    .modifier(IconaBarraWeb())
                }
                .accessibilityLabel(incognito ? "Navigazione in incognito: tocchi per la normale" : "Navigazione normale: tocchi per l'incognito")
                Spacer()
                Button { conFaceID.toggle() } label: { Image(systemName: conFaceID ? "faceid" : "lock.open").modifier(IconaBarraWeb()) }
                    .accessibilityLabel(conFaceID ? "Blocco Face ID attivo" : "Blocco Face ID spento")
            }
            .font(.system(size: 19))
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
        }
        .foregroundStyle(accento)
        .background(SfondoSezione())                    // 7 nov (il signore: «tutte uguali»): lo sfondo di tutte le sezioni, anche in incognito
        .animation(.easeInOut(duration: 0.25), value: nav.popup != nil)
        .onChange(of: nav.indirizzo) { if !scrivendo { barra = nav.indirizzo } }
        .seCambia(attivo) { _, _ in
            if attivo, let q = CercaVideo.prendiRichiesta() { barra = q; visoreVideo = q }
            if attivo, let q = CercaWeb.prendiRichiesta() { scrivendo = false; nav.vai(q) }        // 4 nov: «cerca su Google …»
        }
        .onAppear {
            if attivo, let q = CercaVideo.prendiRichiesta() { barra = q; visoreVideo = q }      // «Jarvis, fammi vedere dei video di …»
            if attivo, let q = CercaWeb.prendiRichiesta() { scrivendo = false; nav.vai(q) }    // 4 nov: «Jarvis, cerca su Google …»
            registraVoce()
        }
        // 4 nov (il signore, strada B): il Browser già aperto (davanti o dietro) e «Jarvis, fammi vedere dei video di …» o «cerca
        // su Google …»: la ricerca nuova qui, sul posto (prima tornava com'era e non cercava). Ancora chiuso col Face ID: la prende
        // lo sblocco (sopra)
        .onReceive(NotificationCenter.default.publisher(for: .jarvisRichiestaSezione)) { n in
            guard (n.userInfo?["reparto"] as? String) == Reparto.browser.rawValue, attivo else { return }
            if let q = CercaWeb.prendiRichiesta() {                       // la pagina di Google: il visore aperto sopra si chiude
                scrivendo = false
                mostraCronologia = false
                nav.vai(q)
                if visoreVideo != nil { withAnimation(.easeOut(duration: 0.25)) { visoreVideo = nil } }
            }
            if let q = CercaVideo.prendiRichiesta() {
                scrivendo = false
                mostraCronologia = false
                barra = q
                withAnimation(.easeOut(duration: 0.3)) { visoreVideo = q }
            }
        }
        .overlay {
            if let q = visoreVideo {
                VisoreVideo(cerca: q, accento: accento) { withAnimation(.easeOut(duration: 0.25)) { visoreVideo = nil } }
                    .id(q)                                      // 4 nov (strada B): una ricerca nuova col visore aperto riparte da capo
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .seCambia(attivo) { _, _ in registraVoce() }              // Face ID dato: i comandi a voce si sbloccano
        .seCambia(dietro) { _, _ in registraVoce() }            // 4 nov: davanti di nuovo, i comandi a voce tornano
        .onDisappear {
            guard BrowserVoce.proprietario == idVoce else { return }
            BrowserVoce.scrivi = nil; BrowserVoce.invia = nil; BrowserVoce.naviga = nil; BrowserVoce.proprietario = nil; BrowserVoce.sbloccato = false
        }
        .sheet(isPresented: $mostraCronologia) {
            VistaCronologiaBrowser(incognito: incognito, accento: accento) { url in
                mostraCronologia = false
                nav.apri(url)
            }
        }
        .chiudiFoglioDietro { mostraCronologia = false }    // 4 nov: la cronologia (iOS) non resta sopra la sezione che sale
    }

    /// MARK X: VIDEO cerca quello che è scritto nella barra (non l'indirizzo della pagina aperta); se non c'è niente, si scrive.
    private func apriVideo() {
        let q = barra.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, q != nav.indirizzo, !q.hasPrefix("http") else { barra = ""; scrivendo = true; return }
        scrivendo = false
        withAnimation(.easeOut(duration: 0.3)) { visoreVideo = q }
    }

    /// Il pop-up del sito, in una finestra sopra la pagina: la X lo chiude.
    private var finestraPopup: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
                .onTapGesture { nav.chiudiPopup() }
            VStack(spacing: 0) {
                HStack {
                    Text(nav.titoloPopup.isEmpty ? "Finestra del sito" : nav.titoloPopup)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.white)
                    Spacer()
                    Button { Suoni.tocco(); nav.chiudiPopup() } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 26)).areaDito(7)
                    }
                    .accessibilityLabel("Chiudi il pop-up")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.fondo)
                if let p = nav.popup {
                    WebVista(web: p)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(accento.opacity(0.5), lineWidth: 1))
            .padding(.horizontal, 14)
            .padding(.vertical, 30)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
        }
    }
}
// MARK: - Cronologia del browser (solo modalità Normale, solo su questo iPhone)

nonisolated struct VoceCronologia: Codable, Identifiable, Sendable {
    var id = UUID()
    let titolo: String
    let url: URL
    let quando: Date
}

enum Cronologia {
    private static let chiave = "browserCronologia"
    static let massimo = 500

    static func leggi() -> [VoceCronologia] {
        guard let d = UserDefaults.standard.data(forKey: chiave) else { return [] }
        return (try? JSONDecoder().decode([VoceCronologia].self, from: d)) ?? []
    }

    static func salva(_ voci: [VoceCronologia]) {
        if let d = try? JSONEncoder().encode(Array(voci.prefix(massimo))) { UserDefaults.standard.set(d, forKey: chiave) }
    }

    static func aggiungi(titolo: String, url: URL) {
        guard url.scheme == "https" || url.scheme == "http" else { return }
        var voci = leggi()
        if let prima = voci.first, prima.url == url, Date().timeIntervalSince(prima.quando) < 600 { return }   // stessa pagina ricaricata
        voci.insert(VoceCronologia(titolo: titolo.isEmpty ? (url.host() ?? url.absoluteString) : titolo, url: url, quando: Date()), at: 0)
        salva(voci)
    }

    /// Cancella le voci più recenti di `da` (nil = tutto). Con `anchedati` toglie anche cookie e accessi ai siti.
    @MainActor static func cancella(da: Date?, ancheDati: Bool) async {
        if let da { salva(leggi().filter { $0.quando < da }) } else { UserDefaults.standard.removeObject(forKey: chiave) }
        if ancheDati {
            let negozio = WKWebsiteDataStore.default()
            await negozio.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: da ?? .distantPast)
        }
    }
}

struct VistaCronologiaBrowser: View {
    let incognito: Bool
    let accento: Color
    let apri: (URL) -> Void
    @Environment(\.chiudiOVia) private var chiudi
    @State private var voci: [VoceCronologia] = []
    @State private var cerca = ""
    @State private var chiediCancella = false
    @State private var ancheDati = false

    private var filtrate: [VoceCronologia] {
        let c = cerca.trimmingCharacters(in: .whitespaces).lowercased()
        return c.isEmpty ? voci : voci.filter { $0.titolo.lowercased().contains(c) || $0.url.absoluteString.lowercased().contains(c) }
    }

    /// Le voci raggruppate per giorno, dal più recente.
    private var giorni: [(Date, [VoceCronologia])] {
        let cal = Calendar.current
        let gruppi = Dictionary(grouping: filtrate) { cal.startOfDay(for: $0.quando) }
        return gruppi.keys.sorted(by: >).map { ($0, gruppi[$0] ?? []) }
    }

    var body: some View { let _ = RegistaTocco.conta("VistaCronologiaBrowser");
        NavigationStack {
            List {
                if incognito {
                    Label("In incognito non registro niente: qui c'è la cronologia della modalità Normale.", systemImage: "eyeglasses")
                        .font(.footnote).foregroundStyle(Color.tenue).listRowBackground(Color.clear)
                }
                if voci.isEmpty {
                    Text("Cronologia vuota.").font(.footnote).foregroundStyle(Color.tenue).listRowBackground(Color.clear)
                }
                ForEach(giorni, id: \.0) { giorno, lista in
                    Section {
                        ForEach(lista) { v in
                            Button { apri(v.url) } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(v.titolo).font(.system(size: 15)).foregroundStyle(.white).lineLimit(1)
                                    HStack {
                                        Text(v.url.host() ?? v.url.absoluteString).lineLimit(1)
                                        Spacer()
                                        Text(v.quando.formatted(date: .omitted, time: .shortened))
                                    }
                                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(Color.tenue)
                                }
                            }
                            .listRowBackground(accento.opacity(0.05))
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { togli(v) } label: { Label("Elimina", systemImage: "trash") }
                            }
                        }
                    } header: {
                        Text(Calendar.current.isDateInToday(giorno) ? "OGGI" : Calendar.current.isDateInYesterday(giorno) ? "IERI"
                             : giorno.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(accento)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(SfondoSezione())                          // 7 nov: lo sfondo di tutte le pagine
            .searchable(text: $cerca, prompt: "Cerca nella cronologia")
            .navigationTitle("Cronologia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Chiudi") { Suoni.tocco(); chiudi() }.tint(accento) }
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) { chiediCancella = true } label: { Label("Cancella…", systemImage: "trash") }
                        .tint(.red)
                }
                ToolbarItem(placement: .bottomBar) {
                    Toggle(isOn: $ancheDati) { Text("anche cookie e accessi").font(.system(size: 11)) }
                        .toggleStyle(.switch).tint(.red).fixedSize()
                }
            }
            .confirmationDialog(ancheDati ? "Cancellare la cronologia, i cookie e gli accessi ai siti?" : "Cancellare la cronologia?",
                                isPresented: $chiediCancella, titleVisibility: .visible) {
                Button("Ultima ora", role: .destructive) { Task { await cancella(Date().addingTimeInterval(-3600)) } }
                Button("Oggi", role: .destructive) { Task { await cancella(Calendar.current.startOfDay(for: Date())) } }
                Button("Ultima settimana", role: .destructive) { Task { await cancella(Date().addingTimeInterval(-7 * 86_400)) } }
                Button("Tutto", role: .destructive) { Task { await cancella(nil) } }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { voci = Cronologia.leggi() }
    }

    private func togli(_ v: VoceCronologia) {
        voci.removeAll { $0.id == v.id }
        Cronologia.salva(voci)
    }

    private func cancella(_ da: Date?) async {
        await Cronologia.cancella(da: da, ancheDati: ancheDati)
        Suoni.tocco()
        withAnimation { voci = Cronologia.leggi() }
    }
}
/// Gli angoli olografici del visore (come il mirino delle altre sezioni): quattro L ciano sui bordi della pagina.
struct AngoliOlo: View {
    let tinta: Color
    var body: some View { let _ = RegistaTocco.conta("AngoliOlo");
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, l: CGFloat = 18
            Path { p in
                p.move(to: CGPoint(x: 0, y: l)); p.addLine(to: .zero); p.addLine(to: CGPoint(x: l, y: 0))
                p.move(to: CGPoint(x: w - l, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: l))
                p.move(to: CGPoint(x: 0, y: h - l)); p.addLine(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: l, y: h))
                p.move(to: CGPoint(x: w - l, y: h)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w, y: h - l))
            }
            .stroke(tinta, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .shadow(color: tinta.opacity(0.7), radius: 4)
        }
    }
}
/// Il globo olografico del Browser (come il mockup): meridiani che ruotano e paralleli, linee sottili del colore del Browser.
struct GloboOlo: View {
    let tinta: Color
    @Environment(\.sezioneDietro) private var dietro    // 4 nov: il Browser dietro (MARK XI): il globo si ferma
    var body: some View { let _ = RegistaTocco.conta("GloboOlo");
        TimelineView(.animation(minimumInterval: nil, paused: dietro)) { t in
            Canvas { gc, size in
                let r = min(size.width, size.height) / 2 - 1, c = CGPoint(x: size.width / 2, y: size.height / 2)
                let giro = t.date.timeIntervalSinceReferenceDate * 0.6
                let tratto = GraphicsContext.Shading.color(tinta.opacity(0.75))
                gc.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: tratto, lineWidth: 1)
                for k in 0..<6 {                                            // i meridiani: ellissi che si stringono e si allargano girando
                    let a = giro + Double(k) * .pi / 6, w = r * abs(cos(a))
                    gc.stroke(Path(ellipseIn: CGRect(x: c.x - w, y: c.y - r, width: 2 * w, height: 2 * r)), with: .color(tinta.opacity(0.35 + 0.35 * abs(sin(a)))), lineWidth: 0.8)
                }
                for lat in [-60.0, -30, 0, 30, 60] {                          // i paralleli
                    let y = c.y + r * sin(lat * .pi / 180), w = r * cos(lat * .pi / 180)
                    gc.stroke(Path(ellipseIn: CGRect(x: c.x - w, y: y - w * 0.12, width: 2 * w, height: w * 0.24)), with: .color(tinta.opacity(0.45)), lineWidth: 0.8)
                }
            }
            .shadow(color: tinta.opacity(0.6), radius: 6)
        }
        .accessibilityHidden(true)
    }
}

/// Le icone della barra in basso del Browser: disegno e posto di sempre, il dito ha 44 punti (in su poco: sopra c'è la pagina).
private struct IconaBarraWeb: ViewModifier {
    func body(content: Content) -> some View { content.areaDito(EdgeInsets(top: 8, leading: 12, bottom: 14, trailing: 12)) }
}
#endif
