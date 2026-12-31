// Le risposte vere del server (racconta.mjs) lette col codice vero dell'app: cosa comparirebbe a schermo, e che niente si perda per strada
// (un campo che cambia nome da una parte sola). Lo compila prova.py.
import Foundation

@main struct Contratto {
    nonisolated(unsafe) static var si = 0
    nonisolated(unsafe) static var no = 0
    static func vedi(_ cosa: String, _ ok: Bool, _ x: String = "") { if ok { si += 1 } else { no += 1; print("  ✗ \(cosa) · \(x)") } }

    static func main() throws {
        let righe = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n")
        var scena = "", ultima = "", conta = 0, primo: ProgettoApp?, visti = Set<String>()
        for r in righe {
            guard let d = try JSONSerialization.jsonObject(with: Data(r.utf8)) as? [String: Any], let s = d["scena"] as? String, let azione = d["azione"] as? String, let o = d["risposta"] as? [String: Any] else { vedi("riga leggibile", false, String(r.prefix(80))); continue }
            if s != scena { scena = s; ultima = ""; primo = nil; print("── \(s)"); }
            conta += 1
            vedi("\(s) · \(azione): nessun errore", o["errore"] == nil, "\(o["errore"] ?? "")")
            switch azione {
            case "elenco":
                let app = (o["app"] as? [[String: Any]] ?? []).map { ProgettoApp($0) }
                vedi("elenco non vuoto", !app.isEmpty)
                let mese = CostiMeseApp(o["mese"] as? [String: Any] ?? [:]); vedi("il mese si legge", mese.totale >= 0)
                for a in app {
                    vedi("id, nome e tipo", !a.id.isEmpty && !a.nome.isEmpty && !a.tipo.isEmpty)
                    let passi = a.passi.map { $0.testo + ["ok": "✓", "fa": "▸", "no": "✕"][$0.stato, default: ""] }.joined(separator: " ")
                    if a.alLavoro {
                        vedi("\(s): i passi ci sono mentre lavora", !a.passi.isEmpty, a.passoOra); vedi("uno solo acceso", a.passi.filter { $0.stato == "fa" }.count == 1, passi)
                        vedi("la fase si legge", !a.faseOra.isEmpty || a.passo == "Capisco", a.passoOra); vedi("la percentuale sale", (0...99).contains(a.pctOra()), "\(a.pctOra())")
                    }
                    if a.storta { vedi("non finita: cosa non passa", a.daProvare || !a.nonPassano.isEmpty); visti.insert(a.daProvare ? "daprovare" : "nonfinita") }
                    if a.pronta, a.prove?.tutte == true { visti.insert("pronta") }
                    let riga = a.alLavoro ? "\(a.pctOra())% \(a.passoOra) · \(passi)" : a.inAttesa ? "stanotte" : "\(a.stato) \(a.prove.map { "\($0.ok) su \($0.tot)" } ?? "mai provata")\(a.nonPassano.isEmpty ? "" : " · " + a.nonPassano)"
                    if a.id + riga != ultima { print("   \(a.nome): \(riga)   «\(FrasiLab.punto(a))»"); ultima = a.id + riga }
                    if let p = primo, p.id == a.id, p.inCostruzione, !a.alLavoro { print("   fine: «\(FrasiLab.finita(a))»") }
                    primo = a
                }
            case "stato":
                guard let x = o["app"] as? [String: Any] else { vedi("stato con l'app", false); break }
                let a = ProgettoApp(x)
                if !a.alLavoro, let p = a.prove, p.tot > 0 { vedi("stato: tutte le prove, anche quelle passate", p.elenco.count == p.tot, "\(p.elenco.count) di \(p.tot)"); vedi("una casella per prova", p.caselle.count == p.tot && p.caselle.filter { $0 }.count == p.ok) }
                if let e = EsitoLavoro(o["esito"]) {
                    vedi("com'è finito: la frase", !e.frase.isEmpty); vedi("appena finito", e.appena)
                    if ultima != e.corsa { print("   esito \(e.lavoro): «\(e.frase)»\(e.errore.isEmpty ? "" : " (\(e.errore))") fatto «\(e.fatto)» v\(e.versione.map(String.init) ?? "-")"); ultima = e.corsa }
                    visti.insert(e.lavoro + (e.errore.isEmpty ? "" : " no"))
                } else if o["esito"] is [String: Any] { vedi("l'esito si legge", false, "\(o["esito"]!)") }
            case "leggi":
                vedi("il codice arriva", !(o["codice"] as? String ?? "").isEmpty); vedi("i dati sono un oggetto", o["dati"] is [String: Any])
            case "versioni":
                let v = (o["versioni"] as? [[String: Any]] ?? []); vedi("versioni con le prove", !v.isEmpty)
                print("   versioni: " + v.map { "v\(($0["numero"] as? NSNumber)?.intValue ?? 0) «\($0["nota"] as? String ?? "")» \(EsitoProve($0["prove"]).map { "\($0.ok) su \($0.tot)" } ?? "—")" }.joined(separator: " · "))
            case "avvio":
                vedi("\(s): parte", o["app"] is [String: Any] || o["lavora"] as? Bool == true, "\(o)")
            default: break
            }
        }
        // METTI: la richiesta già scritta, con gli articoli giusti (31 dic: diceva «il orari»)
        for (m, f) in [(["mail"], "Metti la mail: "), (["mail", "telefono"], "Metti la mail e il telefono: "), (["orari", "indirizzo"], "Metti gli orari e l'indirizzo: "),
                       (["prezzi delle tele", "foto", "partita iva"], "Metti i prezzi delle tele, le foto e la partita iva: "), (["ritiro in studio"], "Metti ritiro in studio: ")] as [([String], String)] {
            vedi("METTI \(m)", FrasiLab.metti(m) == f, FrasiLab.metti(m))
        }
        for x in ["pronta", "nonfinita", "daprovare", "modifica", "modifica no", "riprova", "correggi"] { vedi("vista anche «\(x)»", visti.contains(x), "\(visti.sorted())") }
        print(no == 0 ? "\nTUTTO TORNA: \(si) controlli su \(conta) risposte" : "\n\(no) NON tornano, \(si) sì")
        exit(no == 0 ? 0 : 1)
    }
}
