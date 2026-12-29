import Foundation

// 29 dic 2026 · CIELO negli Occhi: le prove sul codice VERO dell'app (cartella «Untitled Project/Cielo»), senza schermo e gratis.
//   1. la verità: dove stanno Sole, Luna, pianeti e stelle, confrontati con un'altra libreria di un altro autore (PyEphem): al massimo 0,05°;
//   2. i limiti: ogni latitudine fino ai poli, estate e inverno, senza orbite, orbite rotte: mai un «nan», mai una frase vuota;
//   3. la mano finta (ProvaScena.swift): il dito, il lancio, il tocco, la freccia, SEGUI, i nomi, a 120 e a 60 fotogrammi;
//   4. la luce (ProvaLuce.swift, solo dove c'è Metal): il programma della scheda grafica compilato e fotografato davvero.
// Uso: prova-cielo <cartella del repository> <dove salvare le fotografie>
@main struct ProvaCielo {
    static var bene = 0, male = 0
    static func v(_ che: String, _ ok: Bool, _ dato: Any = "") { if ok { bene += 1 } else { male += 1; print("  ✗ \(che) → \(dato)") } }

    /// Azimut, alzo e (la Luna) la fase in centesimi, da PyEphem.
    static let verita: [(quando: String, lat: Double, lon: Double, metri: Double, astri: [(String, Double, Double, Double)])] = [
        ("2026-12-29T20:30:00Z", 45.4642, 9.19, 120, [
            ("sole", 287.134, -48.209, -1.0), ("luna", 67.988, -23.001, 60.0), ("mercurio", 286.901, -50.488, -1.0), ("venere", 9.731, -59.082, -1.0),
            ("marte", 69.941, -4.051, -1.0), ("giove", 77.568, 6.763, -1.0), ("saturno", 236.548, 29.718, -1.0), ("Sirio", 133.976, 14.834, -1.0),
            ("Vega", 326.863, 3.247, -1.0), ("Betelgeuse", 131.596, 41.867, -1.0), ("Polare", 359.879, 46.077, -1.0), ("Arturo", 21.328, -22.790, -1.0),
            ("Antares", 327.413, -68.459, -1.0),
        ]),
        ("2027-03-15T19:00:00Z", 43.8657, 10.2504, 2, [
            ("sole", 284.960, -17.823, -1.0), ("luna", 235.432, 65.274, 51.4), ("mercurio", 298.068, -43.066, -1.0), ("venere", 306.664, -51.309, -1.0),
            ("marte", 117.275, 48.692, -1.0), ("giove", 124.608, 51.087, -1.0), ("saturno", 275.416, -0.198, -1.0), ("Sirio", 187.471, 29.057, -1.0),
            ("Vega", 7.010, -6.936, -1.0), ("Betelgeuse", 210.456, 49.852, -1.0), ("Polare", 359.242, 44.155, -1.0), ("Arturo", 65.535, 2.302, -1.0),
            ("Antares", 75.654, -53.016, -1.0),
        ]),
        ("2027-06-21T22:00:00Z", 38.1157, 13.3615, 14, [
            ("sole", 342.470, -26.389, -1.0), ("luna", 131.209, 13.263, 92.6), ("mercurio", 338.978, -29.380, -1.0), ("venere", 357.884, -29.632, -1.0),
            ("marte", 271.239, 7.803, -1.0), ("giove", 291.935, -3.913, -1.0), ("saturno", 55.271, -25.752, -1.0), ("Sirio", 302.828, -57.240, -1.0),
            ("Vega", 79.853, 69.512, -1.0), ("Betelgeuse", 338.480, -42.115, -1.0), ("Polare", 0.352, 37.556, -1.0), ("Arturo", 251.697, 51.200, -1.0),
            ("Antares", 185.392, 25.189, -1.0),
        ]),
        ("2027-08-02T08:30:00Z", 45.4642, 9.19, 120, [
            ("sole", 111.649, 43.693, -1.0), ("luna", 112.043, 43.886, 0.0), ("mercurio", 118.790, 52.617, -1.0), ("venere", 112.389, 46.501, -1.0),
            ("marte", 83.963, -11.631, -1.0), ("giove", 98.603, 24.854, -1.0), ("saturno", 254.175, 26.318, -1.0), ("Sirio", 164.808, 26.466, -1.0),
            ("Vega", 350.587, -5.028, -1.0), ("Betelgeuse", 177.172, 51.918, -1.0), ("Polare", 359.417, 45.939, -1.0), ("Arturo", 50.099, -9.487, -1.0),
            ("Antares", 46.223, -65.398, -1.0),
        ]),
        ("2028-01-12T04:15:00Z", 43.8657, 10.2504, 2, [
            ("sole", 94.399, -27.611, -1.0), ("luna", 275.052, 27.525, 100.0), ("mercurio", 78.753, -39.460, -1.0), ("venere", 54.131, -48.073, -1.0),
            ("marte", 80.979, -37.919, -1.0), ("giove", 190.406, 47.875, -1.0), ("saturno", 340.271, -38.201, -1.0), ("Sirio", 253.502, -7.055, -1.0),
            ("Vega", 57.661, 23.113, -1.0), ("Betelgeuse", 279.503, 0.823, -1.0), ("Polare", 359.431, 43.411, -1.0), ("Arturo", 126.352, 55.275, -1.0),
            ("Antares", 127.393, -0.685, -1.0),
        ]),
        ("2029-10-05T03:00:00Z", 38.1157, 13.3615, 14, [
            ("sole", 75.261, -25.391, -1.0), ("luna", 90.257, 8.178, 10.4), ("mercurio", 78.687, -8.467, -1.0), ("venere", 48.408, -68.014, -1.0),
            ("marte", 20.959, -73.889, -1.0), ("giove", 65.771, -43.963, -1.0), ("saturno", 224.383, 62.192, -1.0), ("Sirio", 147.857, 28.675, -1.0),
            ("Vega", 338.971, -9.151, -1.0), ("Betelgeuse", 149.459, 55.759, -1.0), ("Polare", 359.680, 38.678, -1.0), ("Arturo", 39.258, -22.539, -1.0),
            ("Antares", 19.907, -77.743, -1.0),
        ]),
    ]

    static func main() async {
        let radice = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
        guard let byte = try? Data(contentsOf: URL(fileURLWithPath: radice + "/Untitled Project/Cielo/Cielo.json")), let d = DatiCielo(byte) else { print("✗ Cielo.json non si legge"); exit(1) }
        let roma = TimeZone(identifier: "Europe/Rome")!, m = MotoreCielo(dati: d, fuso: roma), iso = ISO8601DateFormatter()
        guard let g = try? JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: radice + "/.github/prove/cielo/orbite.json"))) as? [[Any]] else { print("✗ orbite.json non si legge"); exit(1) }
        func n(_ x: Any) -> Double { (x as? NSNumber)?.doubleValue ?? .nan }

        print("== la verità ==")
        var peggio = 0.0
        for q in verita {
            guard let quando = iso.date(from: q.quando) else { continue }
            await m.imposta(lat: q.lat, lon: q.lon, metri: q.metri)
            let S = await m.aggiorna(quando.timeIntervalSince1970 * 1000)
            for (nome, az, alt, fase) in q.astri {
                let vero = MotoreCielo.daAzAlt(az, alt)
                let nostro: V3?
                if let p = Pianeta.allCases.first(where: { "\($0)" == nome }) {
                    nostro = S.corpo(p)?.v
                    if fase >= 0, let c = S.corpo(p) { v("\(q.quando) la fase della \(nome)", abs(c.fase * 100 - fase) < 1, (c.fase * 100, fase)) }
                } else { nostro = d.stellaDi[nome].map { S.gira(d.dir[$0]) } }
                guard let nostro else { v("\(q.quando) \(nome)", false, "non c'è"); continue }
                let scarto = MotoreCielo.angolo(vero, nostro)
                peggio = max(peggio, scarto)
                v("\(q.quando) \(nome) a meno di 0,05° da PyEphem", scarto < 0.05, scarto)
            }
        }
        print("  scarto più grande: \(String(format: "%.4f", peggio))°")
        // le eclissi dei prossimi anni (NASA): il Sole il 2 agosto 2027, la Luna il 31 dicembre 2028
        await m.imposta(lat: 45.4642, lon: 9.19, metri: 120)
        for (giorno, nome, sigla) in [("2027-07-20T20:00:00Z", "Eclissi di Sole", "2 AGO"), ("2028-12-20T20:00:00Z", "Eclissi di Luna", "31 DIC")] {
            _ = await m.aggiorna((iso.date(from: giorno) ?? Date()).timeIntervalSince1970 * 1000)
            let e = await m.eventi().voci
            v("\(nome) del \(sigla)", e.contains { $0.nome == nome && $0.sotto.contains(sigla) }, e.map { $0.nome + " " + $0.sotto })
        }

        print("== i limiti ==")
        // le stesse orbite scritte come le manda CelesTrak (CSV, a capo di Windows)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        var csv = "OBJECT_NAME,OBJECT_ID,EPOCH,MEAN_MOTION,ECCENTRICITY,INCLINATION,RA_OF_ASC_NODE,ARG_OF_PERICENTER,MEAN_ANOMALY,EPHEMERIS_TYPE,CLASSIFICATION_TYPE,NORAD_CAT_ID,ELEMENT_SET_NO,REV_AT_EPOCH,BSTAR,MEAN_MOTION_DOT,MEAN_MOTION_DDOT\r\n"
        for e in g { csv += "\(e[1]),\(Int(n(e[2])))-067A,\(f.string(from: Date(timeIntervalSince1970: n(e[10]) / 1000)))000,\(n(e[3])),\(n(e[4])),\(n(e[5])),\(n(e[6])),\(n(e[7])),\(n(e[8])),0,U,\(Int(n(e[0]))),999,12345,\(n(e[9])),.0001,0\r\n" }
        let orbite = Orbita.daCSV(csv)
        v("le orbite di CelesTrak si leggono tutte", orbite.count == g.count, (orbite.count, g.count))
        v("un file rotto non dà orbite", Orbita.daCSV("").isEmpty && Orbita.daCSV("<html>errore</html>").isEmpty && Orbita.daCSV("OBJECT_NAME,OBJECT_ID\nA,B").isEmpty && Orbita.daCSV(csv.replacingOccurrences(of: ",0,U,", with: ",0,")).isEmpty)
        var viste = 0
        func guarda(_ s: String, _ dove: String) {
            viste += 1
            let t = s.lowercased()
            if s.trimmingCharacters(in: .whitespaces).isEmpty || (t.contains("nan") && !t.contains("anan")) || s.contains("inf ") || s.contains("Optional") || s.contains("  ") || s.contains("..") { v(dove, false, s) }
        }
        for (la, lo, me) in [(45.46, 9.19, 120.0), (0, 0, 0), (69.65, 18.96, 10), (78.2, 15.6, 0), (-33.9, 151.2, 30), (89.9, 0, 0), (-89.9, 100, 2800), (43.87, 10.25, 2), (21.3, -157.8, 4000)] {
            let l = MotoreCielo(dati: d, fuso: roma)
            await l.imposta(lat: la, lon: lo, metri: me)
            for (i, q) in [1782000000000.0, 1798503000000, 1790121600000, 1806000000000, 1814400000000, 1774742400000].enumerated() {
                if i == 1 { await l.imposta(orbite: orbite) }
                if i == 5 { await l.imposta(orbite: []) }
                let S = await l.aggiorna(q), k = "\(la)° data \(i)"
                v(k + " numeri", S.corpi.allSatisfy { $0.alt.isFinite && $0.mag.isFinite && $0.fase.isFinite })
                if i % 2 == 1 { await l.nottata() }
                for e in ElencoCielo.allCases { for x in await l.elenco(e) { guarda(x.nome + " · " + x.sotto, k + " elenco") }; guarda(await l.dettaElenco(e), k + " detta l'elenco") }
                var astri: [Astro] = Pianeta.allCases.map { .pianeta($0) }
                astri += ["Polare", "Sirio", "Vega"].compactMap { d.stellaDi[$0] }.map { .stella($0) }
                astri += ["Ori", "UMi", "Cru", "Gem", "Oct", "Sgr"].compactMap { d.figuraDi[$0] }.map { .costellazione($0) }
                if i > 0, i < 5 { astri += [.satellite(Orbita.stazione), .satellite(Orbita.tiangong)] }
                for a in astri {
                    let s = await l.scheda(a), p = await l.posizione(a), t = await l.pagina(mito: a)
                    guarda(([s.titolo, s.sotto].filter { !$0.isEmpty } + s.righe.map { $0.k + " " + $0.v }).joined(separator: " · "), k + " scheda \(a)")
                    guarda(p.righe.map { $0.k + " " + $0.v }.joined(separator: " · "), k + " posizione \(a)")
                    if let g = p.giro { v(k + " giro \(a)", !g.punti.isEmpty && g.a > g.da && g.max.isFinite, (g.da, g.a)) }
                    v(k + " mito e senso diversi \(a)", t.mito != t.senso, t.mito)
                    for x in [t.mito, t.senso, await l.dettaPosizione(a), await l.dettaQuanto(a), await l.dettaSenso(a), await l.detta(a), await l.assente(a), await l.eccolo(a), await l.segua(a)] { guarda(x, k + " \(a)") }
                }
                let s = await l.stanotte(), e = await l.eventi()
                guarda(s.detto, k + " stanotte"); guarda(e.detto, k + " eventi")
                for x in s.voci + e.voci { guarda(x.nome + " " + x.sotto, k + " voci") }
            }
        }
        v("frasi guardate ai limiti", viste > 5000, viste)

        print("== le nuvole ==")
        let ms = (iso.date(from: "2026-12-29T15:00:00Z") ?? Date()).timeIntervalSince1970 * 1000
        _ = await m.aggiorna(ms)
        for (c, atteso) in [([0.1], "Sereno tutta la notte"), ([0.95], "Coperto tutta la notte"), ([0.6], "Nuvoloso tutta la notte"), ([0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.9], "Sereno fino alle 22"), ([0.9, 0.9, 0.9, 0.9, 0.9, 0.9, 0.05], "Sereno dalle 22 all'alba")] {
            let ore: [(ms: Double, quanto: Double)] = (0..<25).map { (ms: ms + Double($0) * 3600e3, quanto: c[min($0, c.count - 1)]) }
            let r = await m.nuvole(ore)
            v(atteso, r?.nome == atteso, r?.nome ?? "niente")
        }
        v("senza ore, niente riga", await m.nuvole([]) == nil)

        print("== la mano finta ==")
        let s = MotoreCielo(dati: d, fuso: roma)
        await s.imposta(orbite: orbite)
        await ProvaScena.tutte(d, s)
        bene += ProvaScena.bene
        male += ProvaScena.male.count

        #if canImport(Metal)
        print("== la luce ==")
        await ProvaLuce.tutte(d, CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "foto-cielo")
        bene += ProvaLuce.bene
        male += ProvaLuce.male
        #endif

        print(male == 0 ? "Tutte le \(bene) prove del cielo superate." : "\(male) prove del cielo su \(bene + male) NON superate.")
        exit(male == 0 ? 0 : 1)
    }
}
