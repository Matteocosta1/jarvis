import Foundation
// MARK XVI · LE FRASI PER MUOVERSI NELL'INTERFACCIA (ComandoPalco.swift), sul codice vero: quelle che devono andare e quelle che devono restare a JARVIS.
@main struct ProvaFrasiPalco {
    static func main() {
        var ko = 0, tot = 0
        func ck(_ f: String, _ a: ComandoPalco?, _ esp: Bool? = nil) { tot += 1; let r = ComandoPalco.capisci(f); if r?.comando != a || (esp != nil && r?.esplicito != esp) { ko += 1; print("KO «\(f)» →", r as Any, "atteso", a as Any) } }
        for f in ["mostra le icone", "Jarvis, mostrami le icone", "torna alle icone", "Fuori le icone.", "vista a icone", "rimetti le icone", "apri le icone", "fammi vedere le icone, per favore"] { ck(f, .icone) }
        ck("icone", .icone, false); ck("cerchi", .cerchi, false); ck("perception", .apri("PERCEPTION"), false)
        for f in ["nascondi le icone", "via le icone", "chiudi le icone", "solo il reattore", "lascia solo il reattore", "reattore da solo", "togli tutte le icone"] { ck(f, .reattore, true) }
        for f in ["apri i cerchi", "mostrami i cerchi", "vista a cerchi", "passa alla vista a cerchi", "torna ai cerchi", "vai ai cerchi", "fammi vedere i cinque cerchi", "ok Jarvis, apri i cerchi"] { ck(f, .cerchi) }
        for f in ["chiudi il cerchio", "chiudi i cerchi", "richiudi il cerchio", "chiudi questo cerchio", "togli i cerchi", "chiudi tutti i cerchi"] { ck(f, .chiudi(nil), true) }
        for f in ["cambia vista", "cambia la vista", "altra vista"] { ck(f, .vista, true) }
        for (n, l) in [("PERCEPTION", ["apri Perception", "Apri perception.", "mostrami perception", "apri il cerchio perception", "vai a perception", "apri la percezione", "apri percezione", "riapri perception", "entra in perception", "apri persepscion"]),
                       ("BIOMETRICS", ["apri biometrics", "apri biometria", "apri la biometria", "apri bio metrics", "mostrami il cerchio biometrics", "apri il gruppo biometrics"]),
                       ("OPERATIONS", ["apri operations", "apri le operazioni", "mostrami il cerchio delle operazioni", "passa a operations"]),
                       ("ENGINEERING", ["apri engineering", "apri ingegneria", "vai su engineering"]),
                       ("INTELLIGENCE", ["apri intelligence", "apri l'intelligence", "apri intelligenza", "fammi vedere intelligence"])] { for f in l { ck(f, .apri(n), true) } }
        for (n, l) in [("PERCEPTION", ["chiudi perception", "richiudi perception", "chiudi il cerchio perception"]), ("OPERATIONS", ["chiudi operations", "chiudi le operazioni", "via operations"]), ("INTELLIGENCE", ["chiudi intelligence"])] { for f in l { ck(f, .chiudi(n), true) } }
        // queste NON sono dell'interfaccia
        for f in ["che icone hai?", "quante icone ci sono", "cambia l'icona dell'app", "apri la vista satellite", "apri visione raggi x", "cerchi un ristorante", "mi cerchi un volo per Roma", "cerchi le foto di Bea",
                  "cos'è l'intelligenza artificiale", "parlami di intelligence", "mostrami le operazioni", "fammi vedere le operazioni di oggi", "le operazioni in banca", "che intelligenza", "apri il meteo", "chiudi", "indietro",
                  "chiudi tutto", "chiudi la tab", "apri la tab", "a prima vista", "vista mare", "in vista", "dalla vista", "ho cambiato vista", "il reattore", "come funziona il reattore", "accendi il reattore", "apri LiDAR",
                  "crea un'icona per il progetto", "mostrami l'icona del Workshop", "apri il progetto icone nuove", "ingegneria gestionale", "apri un cerchio di fiducia", "fai un cerchio", "disegna i cerchi nell'acqua", "percezione del rischio",
                  "chiudi il meteo", "chiudi gli occhi", "apri gli occhi", "intelligenza", "operazione"] { ck(f, nil) }
        print(ko == 0 ? "TUTTE VERDI" : "KO \(ko)", tot)
        exit(ko == 0 ? 0 : 1)
    }
}
