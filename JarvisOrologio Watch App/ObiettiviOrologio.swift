import Foundation
import SwiftUI
import WatchKit

// MARK: - OBIETTIVI AL POLSO (15.0 (35), 21 dic 2026) — come «OBI_POLSO» del mockup MARK XV
// Il signore (20 dic): sul polso solo le buone nuove e gli obiettivi; si creano e si gestiscono sull'iPhone. Come le altre sezioni
// del polso: in testa l'ologramma (RADAR, FILTRO o GIRI, quello scelto sull'iPhone) con ATTIVI e quante nuove; la frase di JARVIS;
// le carte: prima le buone nuove (accese), poi ogni obiettivo con lo stato (cerca, acceso, spento) e l'orario.
// Solo letture (obi_elenco): gratis.

struct VistaObiettiviOrologio: View {
    @State private var obiettivi: [Obiettivo] = []
    @State private var caricato = false
    @State private var errore: String?
    @State private var prove = ProveObiettivi()
    private let ciano = TintaOrologio.ciano

    private var attivi: Int { obiettivi.filter { $0.accesa }.count }
    private var nuove: Int { obiettivi.reduce(0) { $0 + $1.nuoveBuone.count } }
    /// Un giro in corso: si rilegge ogni 5 secondi finché finisce (come la sezione dell'iPhone); se no fermo.
    private var inGiro: Bool { obiettivi.contains { $0.gira } }

    var body: some View {
        CorniceOrologio(titolo: "Obiettivi", pronto: caricato) {
            HStack(spacing: 8) {
                ProvaOloPiccola(sezione: .obiettivi) { k, gc, W, H, t, M in prove.disegna(k, &gc, W, H, t, M, datiOlo, piccolo: true) }
                    .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 1) {
                    Text("ATTIVI").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(ciano)
                    Text("\(attivi)").font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("\(nuove) \(nuove == 1 ? "nuova" : "nuove")").font(.system(size: 8, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
                }
            }
            if errore == nil || !obiettivi.isEmpty {          // 25 dic (debug): senza rete diceva «Nessun obiettivo acceso, Sir.»
                Text(TestiObiettivi.fraseTutti(obiettivi)).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let errore {
                Text(errore).font(.footnote).foregroundStyle(.orange)
            }
            ForEach(obiettivi) { o in
                ForEach(o.nuoveBuone) { v in cartaNuova(o, v) }
            }
            ForEach(obiettivi) { o in carta(o) }
        }
        .task { await carica() }
        .task(id: inGiro) {
            guard inGiro else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                await carica()
                if !inGiro { return }
            }
        }
    }

    /// Una buona nuova: l'obiettivo e il numero, sotto quello che ha trovato (`.wz-c.nuova` del mockup).
    private func cartaNuova(_ o: Obiettivo, _ v: VoceObiettivo) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(o.nome).font(.system(size: 11, weight: .bold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(v.v.map { o.num($0) } ?? "").font(.system(size: 8, design: .monospaced)).foregroundStyle(ciano)
            }
            Text(v.n).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(6).background(ciano.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(ciano.opacity(0.5), lineWidth: 1))
    }

    /// Un obiettivo: il nome e lo stato a destra, sotto l'orario.
    private func carta(_ o: Obiettivo) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 6) {
                Text(o.nome).font(.system(size: 11, weight: .bold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(o.gira ? "cerca" : o.accesa ? "acceso" : "spento").font(.system(size: 8, design: .monospaced)).foregroundStyle(Color.secondary)
            }
            Text(o.orario).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(6).background(Color.white.opacity(0.05)).clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// Quello che l'ologramma legge (sul polso non si tocca: gli obiettivi si aprono sull'iPhone).
    private var datiOlo: DatiObiOlo {
        DatiObiOlo(obiettivi: obiettivi, scelto: nil, ora: Date(), scegli: { _ in }, apri: { _ in })
    }

    // MARK: la funzione jarvis-app (come l'iPhone, con la parola d'ordine dell'orologio)

    private static var indirizzo: URL? {
        let base = ImpostazioniOrologio.indirizzo
        return URL(string: base.hasSuffix("/jarvis") ? String(base.dropLast(7)) + "/jarvis-app" : base.replacingOccurrences(of: "/jarvis", with: "/jarvis-app"))
    }

    static func chiama(_ corpo: [String: Any], attesa: TimeInterval) async -> [String: Any]? {   // 16.0 (35): anche le chiamate a voce dal polso
        let token = PortachiaviOrologio.leggi()
        guard !token.isEmpty, let url = indirizzo else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = attesa
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(token, forHTTPHeaderField: "x-jarvis-token")
        req.httpBody = try? JSONSerialization.data(withJSONObject: corpo)
        guard let (d, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }

    private func carica() async {
        defer { caricato = true }
        guard !PortachiaviOrologio.leggi().isEmpty else { errore = "Manca la parola d'ordine, Sir: apra JARVIS sull'iPhone."; return }
        guard let o = await Self.chiama(["azione": "obi_elenco"], attesa: 20) else {
            if obiettivi.isEmpty { errore = "Non raggiungo gli obiettivi, Sir." }
            return
        }
        if let e = o["errore"] as? String { errore = e; return }
        let nuovi = (o["obiettivi"] as? [[String: Any]] ?? []).map { Obiettivo($0) }.filter { $0.id > 0 }
        if nuovi != obiettivi { obiettivi = nuovi }
        errore = nil
    }
}
