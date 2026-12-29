import Foundation

// La mano finta sul cielo vero dell'app: il dito, il lancio, il tocco, la freccia, i nomi. Niente schermo.
// Le stesse prove girano a 120 e a 60 fotogrammi: il cielo deve finire nello stesso posto.
struct ProvaScena {
    static var bene = 0, male: [String] = []
    static func v(_ che: String, _ ok: Bool, _ dato: Any = "") { if ok { bene += 1 } else { male.append("\(che) → \(dato)"); print("  ✗", che, "→", dato) } }

    final class Mano {
        let s: ScenaCielo, m: MotoreCielo
        var t = 100.0, ms: Double, hz = 120.0
        var scatti = 0, scelti = 0, arrivi: [Astro] = [], mani: [Bool] = [], allineati = 0, altrove = 0, pronte = 0
        /// Il telefono finto: dove punta davvero (nil: niente sensori).
        var telefono: (az: Double, alt: Double, rollio: Double)?
        var storta = 0.0
        init(_ d: DatiCielo, _ m: MotoreCielo, _ ms: Double, schermo: (Double, Double) = (393, 852), alto: Double = 130, basso: Double = 640) async {
            s = ScenaCielo(dati: d); self.m = m; self.ms = ms
            s.schermo(schermo.0, schermo.1); s.alto = alto; s.basso = basso
            s.ascolti = ScenaCielo.Ascolti(scatto: { [unowned self] in scatti += 1 }, scelto: { [unowned self] in scelti += 1 }, mano: { [unowned self] in mani.append($0) },
                                           arrivato: { [unowned self] in arrivi.append($0) }, pronta: { [unowned self] in pronte += 1 },
                                           allineato: { [unowned self] _ in allineati += 1 }, altrove: { [unowned self] _, _ in altrove += 1 })
            await conti()
        }
        func conti() async { s.imposta(await m.aggiorna(ms), orbite: await m.orbite, lat: await m.lat, lon: await m.lon, metri: await m.metri) }
        func assetto() { if let q = telefono { s.telefono(GiroCamera(az: q.az + storta, alt: q.alt, rollio: q.rollio), gira: V3(0, 0, 0), vecchio: 0, dt: 1 / hz) } }
        func passa(_ secondi: Double) { let n = Int((secondi * hz).rounded()); for _ in 0..<n { t += 1 / hz; ms += 1000 / hz; assetto(); s.passo(ora: t, ms: ms) } }
        func accendi(_ che: ScenaCielo.SpecieCercata = .tutto) { assetto(); s.accendi(che, ora: t); passa(0.8) }
        /// Un trascinamento a mano, da un punto dello schermo. `lancia`: il dito si alza in corsa.
        func trascina(_ dx: Double, _ dy: Double, in secondi: Double = 0.25, lancia: Bool = false, da q: P2? = nil) {
            let p = q ?? P2(s.W / 2, s.H / 2)
            s.ditoGiu(); let n = max(2, Int((secondi * hz).rounded()))
            for i in 1...n { t += 1 / hz; ms += 1000 / hz; assetto(); s.trascina(da: p, a: p + P2(dx, dy) * (Double(i) / Double(n)), ora: t); s.passo(ora: t, ms: ms) }
            if !lancia { passa(0.1) }
            s.ditoSu(ora: t)
        }
    }

    static func guarda(_ s: ScenaCielo, _ dove: String) {
        for f in s.pennello.forme { for x in [f.p.x, f.p.y, f.p.z, f.p.w, f.q.x, f.q.y, f.c.w] where !x.isFinite { v("numeri buoni · " + dove, false, f); return } }
        let n = s.nomiPosati
        for i in n.indices { for j in n.indices where j > i { let a = n[i], b = n[j]; if a.x < b.z - 0.01, a.z > b.x + 0.01, a.y < b.w - 0.01, a.w > b.y + 0.01 { v("nomi mai uno sull'altro · " + dove, false, (a, b)); return } } }
        let S = ScenaCielo.scheda
        for a in n { if s.agganciata, a.x < S.x + S.w, a.z > S.x, a.y < S.y + S.h, a.w > S.y { v("nomi mai sulla scheda · " + dove, false, a); return }
            if a.y < s.alto - 0.01 || a.w > s.basso + 0.01 || a.x < 0 || a.z > s.W { v("nomi fra la testata e i tasti · " + dove, false, a); return } }
        bene += 1
    }

    static func tutte(_ d: DatiCielo, _ m: MotoreCielo) async {
        let sera = 1798576200000.0                                            // 29 dicembre 2026, 21:30 a Milano
        // 1 · senza sensori: a mano, si apre dove c'è da vedere, aggancia
        for hz in [120.0, 60] {
            let k = "\(Int(hz)) Hz", a = await Mano(d, m, sera); a.hz = hz; a.accendi()
            v("\(k): si apre a mano e aggancia da solo", a.s.pronta && a.s.aMano && a.s.sel != nil && a.pronte == 1, (a.s.pronta, a.s.aMano, a.s.sel as Any)); guarda(a.s, "apertura")
            v("\(k): senza sensori niente SEGUI", a.mani == [false], a.mani)
            // 2 · la stella resta sotto il dito
            let i = d.stellaDi["Betelgeuse"]!; a.s.aggancia(.stella(i)); _ = a.s.cerca(.stella(i)); a.passa(1.2)
            let p0 = a.s.punto(a.s.vettore(.stella(i))!)!; v("\(k): il cielo vola da solo al centro", (p0 - P2(196.5, 426)).lungo < 1.5, p0)
            v("\(k): arrivato una volta sola", a.arrivi.count <= 2, a.arrivi)
            a.trascina(120, 60); let p1 = a.s.punto(a.s.vettore(.stella(i))!)!
            v("\(k): trascinata di 120 × 60 punti, la stella resta sotto il dito", (p1 - p0 - P2(120, 60)).lungo < 0.5, p1 - p0)
            a.trascina(-250, -130, da: p1); let p2 = a.s.punto(a.s.vettore(.stella(i))!)!; v("\(k): e di 250 × 130 al contrario", (p2 - p1 + P2(250, 130)).lungo < 0.5, p2 - p1)
            let az0 = a.s.az; a.passa(1); v("\(k): dito fermo e alzato, il cielo sta fermo", abs(a.s.az - az0) < 0.001, a.s.az - az0)
            // 3 · il lancio
            a.trascina(-160, 0, in: 0.12, lancia: true); let l0 = a.s.az; a.passa(0.3); let l1 = a.s.az; a.passa(1.7); let l2 = a.s.az; a.passa(0.6)
            v("\(k): lanciato, scivola nello stesso verso e si ferma", l1 - l0 > 2 && l2 >= l1 && abs(a.s.az - l2) < 0.02, (l0, l1, l2, a.s.az))
            lanci[hz] = l2 - l0
            // 4 · un dito che si appoggia ferma il lancio
            a.trascina(-160, 0, in: 0.12, lancia: true); a.passa(0.1); a.s.ditoGiu(); let f0 = a.s.az; a.passa(0.5); v("\(k): il dito appoggiato ferma il cielo", abs(a.s.az - f0) < 0.001, a.s.az - f0)
        }
        v("lo stesso lancio a 120 e a 60 fotogrammi arriva allo stesso punto", abs(lanci[120]! - lanci[60]!) < 0.6, lanci)

        // 5 · toccare: ogni astro sullo schermo si prende col dito, anche un po' storto
        do {
            let a = await Mano(d, m, sera); a.accendi(); var giusti = 0, tutti = 0, sbagli: [String] = []
            for (az, alt) in stride(from: 0.0, to: 360, by: 24).flatMap({ q in [(q, 25.0), (q + 12, 50), (q, 72)] }) {
                a.trascina(0, 0); a.s.vai(az, alt); a.passa(0.4)
                for q in d.nominate.prefix(60).map({ Astro.stella($0) }) + [Pianeta.luna, .giove, .marte, .saturno].map({ Astro.pianeta($0) }) {
                    guard let h = a.s.vettore(q), h.z > 0.05, let p = a.s.punto(h), p.x > 30, p.x < 363, p.y > 345, p.y < 620 else { continue }
                    if [Pianeta.luna, .giove, .marte, .saturno].contains(where: { if q == .pianeta($0) { return false }; guard let w = a.s.vettore(.pianeta($0)), let z = a.s.punto(w) else { return false }; return (z - p).lungo < 30 }) { continue }      // un pianeta accanto ha la precedenza
                    let qui = P2(p.x + 5, p.y - 6), suo = (qui - p).lungo; if d.nominate.contains(where: { j in if q == .stella(j) || d.mag[j] > 3 { return false }; let w = a.s.vettore(.stella(j))!; return w.z > 0 && (a.s.punto(w).map { ($0 - qui).lungo < suo + 2.5 } ?? false) }) { continue }      // due stelle vicine: vince quella più vicina al dito
                    if case .stella(let i) = q, d.mag[i] > (d.note[d.nome[i]!] != nil ? 3 : 2) { continue }
                    tutti += 1; a.s.tocco(p.x + 5, p.y - 6); if a.s.sel == q { giusti += 1 } else { sbagli.append("\(a.s.nomeDi(q))→\(a.s.sel.map { a.s.nomeDi($0) } ?? "-")") }
                    a.passa(0.02); guarda(a.s, "tocco")
                }
            }
            v("toccate \(tutti) stelle e pianeti col dito storto di 8 punti: prese tutte", tutti > 25 && giusti == tutti, sbagli)
            // toccato al bordo dello schermo resta: non scappa a quello che sta al centro. Portato via col dito, lo lascia
            var restati = 0, quanti = 0, scappati: [String] = [], lasciati = 0
            for (az, alt) in stride(from: 0.0, to: 360, by: 30).flatMap({ [($0, 32.0), ($0 + 15, 58)] }) {
                a.s.vai(az, alt); a.passa(0.5)
                for q in d.nominate.prefix(40).map({ Astro.stella($0) }) {
                    a.s.vai(az, alt); a.passa(0.1)
                    guard let h = a.s.vettore(q), h.z > 0.05, let p = a.s.punto(h), p.x > 14, p.x < 379, p.y > 140, p.y < 636, MotoreCielo.angolo(a.s.cam.F, h) > 13 else { continue }
                    a.s.tocco(p.x, p.y); guard let preso = a.s.sel, let vp = a.s.vettore(preso), MotoreCielo.angolo(a.s.cam.F, vp) > 13 else { continue }
                    quanti += 1; a.passa(1.5); if a.s.sel == preso { restati += 1 } else { scappati.append(a.s.nomeDi(preso)) }
                    let g = a.s.az; a.s.vai(g + (p.x < 196 ? 34 : -34) / max(0.3, cos(a.s.alt * MotoreCielo.G)), a.s.alt); a.passa(1.2); if a.s.sel != preso { lasciati += 1 }
                }
            }
            v("toccati \(quanti) astri lontani dal centro: restano agganciati", quanti > 20 && restati == quanti, scappati)
            v("e girato il cielo altrove li lascia", lasciati == quanti, (lasciati, quanti))
            do {
                let k = d.figuraDi["Ori"]!; a.s.vai(100, 45); a.passa(0.5); a.s.aggancia(.costellazione(k)); a.s.tieni(true); a.passa(0.3); a.s.vai(280, 45); a.passa(0.5); a.s.tieni(false); a.passa(1.2)
                v("chiuso MITO con la figura alle spalle, la lascia", a.s.sel != .costellazione(k), a.s.sel as Any)
            }
            // i nomi si toccano: ognuno prende il suo astro, e lo tiene (anche quello di una figura mezza tramontata)
            var nn = 0, ng = 0, ns: [String] = [], nr = 0, basse = 0
            for (az, al) in stride(from: 0.0, to: 360, by: 30).flatMap({ [($0, 12.0), ($0, 30), ($0 + 15, 55), ($0, 75)] }) {
                a.s.vai(az, al); a.passa(0.8)
                for x in a.s.etichette {
                    a.s.vai(az, al); a.s.filtra(nil); a.passa(0.5); guard let y = a.s.etichette.first(where: { $0.astro == x.astro }) else { continue }
                    nn += 1; a.s.tocco((y.rett.x + y.rett.z) / 2, (y.rett.y + y.rett.w) / 2); if a.s.sel == x.astro { ng += 1 } else { ns.append(a.s.nomeDi(x.astro)) }
                    if let v = a.s.vettore(x.astro), v.z < -0.02 { basse += 1 }
                    a.passa(1.2); if a.s.sel == x.astro { nr += 1 } else { ns.append(a.s.nomeDi(x.astro) + " scappa") }
                }
            }
            v("toccati \(nn) nomi: ognuno prende il suo", nn > 60 && ng == nn, ns)
            v("e tutti restano, anche le \(basse) figure col centro sotto l'orizzonte", nr == nn && basse > 0, ns)
            // un tocco su una riga di Orione prende Orione
            let k = d.figuraDi["Ori"]!; _ = a.s.cerca(.costellazione(k)); a.passa(1.4); let l = d.figure[k].linee.first { $0.count > 1 }!
            let p = a.s.punto(a.s.vettore(.stella(l[0]))!)!, q = a.s.punto(a.s.vettore(.stella(l[1]))!)!; a.s.tocco((p.x + q.x) / 2, (p.y + q.y) / 2); a.passa(0.1)
            v("toccata una riga di Orione: Orione, o una sua stella", a.s.sel.map { x in switch x { case .costellazione(let c): return c == k; case .stella(let i): return d.casa[i] == k; default: return false } } ?? false, a.s.sel as Any)
        }
        // 6 · il telefono: segue, il dito stacca, SEGUI torna
        do {
            let a = await Mano(d, m, sera); a.telefono = (az: 150, alt: 40, rollio: 0.2); a.accendi(); a.passa(0.5)
            let q = MotoreCielo.azAlt(a.s.cam.F); v("col telefono guarda dove punta", !a.s.aMano && abs(q.az - 150) < 0.2 && abs(q.alt - 40) < 0.2, q)
            v("l'orizzonte segue il telefono storto", abs(atan2(a.s.cam.R.z, a.s.cam.U.z) - 0.2) < 0.02, atan2(a.s.cam.R.z, a.s.cam.U.z)); v("la ripresa non è coperta", a.s.velo == 0, a.s.velo)
            a.telefono!.az = 170; a.passa(0.1); let r1 = MotoreCielo.azAlt(a.s.cam.F).az; a.passa(0.5); let r2 = MotoreCielo.azAlt(a.s.cam.F).az; v("il telefono gira e il cielo lo segue subito", r1 > 158 && abs(r2 - 170) < 0.3, (r1, r2))
            a.mani = []; a.trascina(-90, 0); v("il dito stacca il cielo dal telefono", a.s.aMano && a.mani == [true] && a.s.az > 174, (a.mani, a.s.az)); a.passa(1); v("a mano il cielo disegnato copre la ripresa", a.s.velo == 1, a.s.velo)
            v("a mano l'orizzonte torna dritto", abs(a.s.cam.R.z) < 0.002, a.s.cam.R.z); a.telefono!.az = 60; a.passa(0.5); v("a mano il telefono non lo muove", abs(MotoreCielo.azAlt(a.s.cam.F).az - a.s.az) < 0.01, a.s.az)
            a.s.segui(); a.passa(0.6); let q2 = MotoreCielo.azAlt(a.s.cam.F); v("SEGUI: torna dove punta il telefono", !a.s.aMano && a.mani == [true, false] && abs(q2.az - 60) < 0.3, (a.mani, q2)); a.passa(0.6); v("e la ripresa si scopre", a.s.velo == 0, a.s.velo)
            // i sensori arrivati dopo l'apertura: il cielo resta dov'è, e SEGUI lo porta al telefono
            let r = await Mano(d, m, sera); r.accendi(); let az0 = r.s.az; r.telefono = (az: 210, alt: 30, rollio: 0); r.passa(1)
            v("sensori in ritardo: a mano non si muove", r.s.aMano && r.s.velo == 1 && abs(r.s.az - az0) < 0.001, (r.s.aMano, r.s.az - az0)); guarda(r.s, "sensori in ritardo")
            r.mani = []; r.s.segui(); r.passa(1.2); let q3 = MotoreCielo.azAlt(r.s.cam.F); v("sensori in ritardo: SEGUI porta dove punta il telefono", !r.s.aMano && r.mani == [false] && r.s.velo == 0 && abs(q3.az - 210) < 0.3 && abs(q3.alt - 30) < 0.3, (r.mani, q3))
            // 7 · «dov'è Giove?»: la freccia, e arriva quando ci si gira
            let sat = Astro.pianeta(.saturno), vero = [Pianeta.giove, .marte, .saturno, .luna].first { a.s.vettore(.pianeta($0))!.z > 0.15 }.map { Astro.pianeta($0) } ?? sat
            a.telefono = (az: 0, alt: 20, rollio: 0); a.passa(0.4); a.arrivi = []; let c = a.s.cerca(vero); a.passa(0.2); v("col telefono «dov'è» dà la freccia", c == .freccia && a.s.guida == vero && !a.s.agganciata, c); guarda(a.s, "freccia")
            let g = MotoreCielo.azAlt(a.s.vettore(vero)!), da = a.telefono!; for u in 1...120 { let k = Double(u) / 120; a.telefono = (az: da.az + ((g.az - da.az + 540).truncatingRemainder(dividingBy: 360) - 180) * k, alt: da.alt + (g.alt - da.alt) * k, rollio: 0); a.passa(1 / 120.0) }; a.passa(0.3)
            v("girato il telefono, lo aggancia e lo dice una volta", a.s.sel == vero && a.s.agganciata && a.arrivi == [vero] && a.s.guida == nil, (a.s.sel as Any, a.arrivi)); guarda(a.s, "arrivato")
            v("sotto l'orizzonte non parte nessuna freccia", a.s.cerca(.pianeta(.sole)) == .sotto && a.s.guida == nil)
            // 8 · la mano trema: niente salti di aggancio
            a.telefono = (az: 150, alt: 50, rollio: 0); a.passa(1.2); let prima = a.scelti; var x = 7.0; for _ in 0..<600 { x = (x * 16807).truncatingRemainder(dividingBy: 2147483647); let r = x / 2147483647 - 0.5; a.telefono = (az: 150 + r * 0.7, alt: 50 - r * 0.6, rollio: r * 0.01); a.passa(1 / 120.0) }
            v("cinque secondi di mano che trema: l'aggancio cambia al massimo una volta", a.scelti - prima <= 1, a.scelti - prima)
        }
        // 9 · allineare la bussola: storta di 14 gradi, si tocca l'astro vero nella ripresa
        do {
            let a = await Mano(d, m, sera); a.storta = 14; a.telefono = (az: 120, alt: 40, rollio: 0); a.accendi(); let x = a.s.perAllineare()!; a.s.chiediAllinea(x)
            let vero = MotoreCielo.azAlt(a.s.vettore(x)!); a.telefono = (az: vero.az, alt: vero.alt, rollio: 0); a.passa(1)                // punta davvero l'astro: nella ripresa sta al centro
            a.s.tocco(196.5, 426); a.passa(0.8); let q = MotoreCielo.azAlt(a.s.cam.F); v("bussola storta di 14 gradi: toccato l'astro vero, torna giusta", a.allineati == 1 && abs((q.az - vero.az + 540).truncatingRemainder(dividingBy: 360) - 180) < 0.3 && a.s.sel == x, (q.az, vero.az, a.s.correzione))
            a.s.chiediAllinea(x); a.passa(0.2); let c = a.s.correzione; a.s.tocco(196.5, 426 + 260); a.passa(0.1); v("toccato un lampione più in basso: non si allinea", a.altrove == 1 && a.s.correzione == c, (a.altrove, a.s.correzione))
        }
        // 10 · ovunque si guardi: nomi al loro posto, numeri buoni, ogni zoom, ogni schermo
        var tempi: [Double] = [], forme = 0
        for (w, h, al, ba) in [(393.0, 852.0, 130.0, 640.0), (375, 667, 118, 430), (430, 932, 130, 720), (393, 852, 130, 470), (1024, 1366, 130, 1120), (820, 1180, 130, 900)] {
            let a = await Mano(d, m, sera, schermo: (w, h), alto: al, basso: ba); a.accendi(); var x = 11.0; func r() -> Double { x = (x * 16807).truncatingRemainder(dividingBy: 2147483647); return x / 2147483647 }
            for g in 0..<60 {
                if g % 12 == 0 { a.ms += 2.7 * 3600e3; await a.conti() }
                a.s.campo = [106, 71, 39, 26.6, 12][g % 5]; a.s.vai(r() * 360, r() * 95 - 10); a.passa(0.45); guarda(a.s, "\(Int(w)) × \(Int(h)) campo \(a.s.campo)"); a.trascina(r() * 200 - 100, r() * 200 - 100, in: 0.1, lancia: true); a.passa(0.1); guarda(a.s, "in corsa")
                a.s.tocco(r() * w, al + r() * (ba - al)); a.passa(0.1); guarda(a.s, "toccato")
                for _ in 0..<4 { let t0 = DispatchTime.now().uptimeNanoseconds; a.passa(1 / 120.0); tempi.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1000) }; forme = max(forme, a.s.pennello.forme.count)
            }
        }
        tempi.sort(); print(String(format: "  il lavoro di un fotogramma: metà sotto %.0f µs, 99 su 100 sotto %.0f µs, il più lungo %.0f µs (a 120 Hz ce ne sono 8333) · forme al massimo %d", tempi[tempi.count / 2], tempi[tempi.count * 99 / 100], tempi.last!, forme))
        // 11 · filtri e pannello fermo
        do {
            let a = await Mano(d, m, sera); a.accendi(); a.s.vai(150, 45); a.passa(1); a.s.filtra(.costellazione); a.passa(1.2); v("COSTELLAZIONI aperto: aggancia solo figure", a.s.sel?.specie == .costellazione, a.s.sel as Any)
            a.s.filtra(nil); a.s.tieni(true); let q = a.s.sel; a.s.vai(200, 60); a.passa(1.5); v("MITO aperto: l'agganciato resta anche girando il cielo", a.s.sel == q || a.s.vettore(q!)!.z < 0, a.s.sel as Any); a.s.tieni(false); a.passa(2); v("chiuso MITO torna ad agganciare quello al centro", a.s.sel != nil, a.s.sel as Any)
            let e = a.s.sel, n = a.s.altra(); v("«un'altra»: cambia", n != nil && n != e, n as Any)
            // dopo una stella una stella, sempre nuova finché ce ne sono; dopo una figura una figura
            for (az, alt) in [(135.0, 42.0), (75, 40), (0, 45), (300, 55), (230, 50)] {
                a.s.vai(az, alt); a.passa(0.4)
                let su = d.nominate.filter { i in d.mag[i] <= (d.note[d.nome[i]!] != nil ? 3 : 2) && a.s.vettore(.stella(i)).flatMap { $0.z > 0.01 ? a.s.punto($0) : nil }.map { $0.x > 16 && $0.x < a.s.W - 16 && $0.y > a.s.alto && $0.y < a.s.basso } ?? false }
                guard su.count > 3 else { continue }
                a.s.aggancia(.stella(su[0])); var giro: [Astro] = [.stella(su[0])]
                for _ in 1..<su.count { if let q = a.s.altra() { giro.append(q) }; a.passa(0.6); if a.s.sel != giro.last { giro.append(.pianeta(.sole)) } }
                v("«un'altra» a \(Int(az))°: tutte le \(su.count) stelle sullo schermo, una volta sola", Set(giro) == Set(su.map { Astro.stella($0) }) && giro.count == su.count, giro.map { a.s.nomeDi($0) })
                let q = a.s.altra(); v("«un'altra» a \(Int(az))°: finite, ricomincia da un'altra stella", q?.specie == .stella && q != giro.last, q as Any)
            }
            a.s.vai(135, 42); a.passa(0.4); a.s.aggancia(.costellazione(d.figuraDi["Ori"]!)); let f1 = a.s.altra(), f2 = a.s.altra(); v("«un'altra» dopo una figura: un'altra figura", f1?.specie == .costellazione && f2?.specie == .costellazione && f1 != f2 && f1 != .costellazione(d.figuraDi["Ori"]!), (f1 as Any, f2 as Any))
            if let g = a.s.vettore(.pianeta(.giove)), g.z > 0 { let h = MotoreCielo.azAlt(g); a.s.vai(h.az, h.alt); a.passa(0.4); a.s.aggancia(.pianeta(.giove)); let q = a.s.altra(); v("«un'altra» dopo l'unico pianeta: quello che c'è vicino", q != nil && q != .pianeta(.giove), q as Any) }
            // lo scatto svelto: iOS se ne accorge tardi, il punto toccato torna sotto il dito al primo movimento
            do {
                a.s.vai(150, 45); a.passa(0.4); let tocco = P2(190, 470), vero = a.s.raggioDi(P2(200, 470))
                a.s.ditoGiu(); a.t += 1 / a.hz; a.s.trascina(da: P2(200, 470), a: P2(247, 473), ora: a.t); a.s.passo(ora: a.t, ms: a.ms); let p = a.s.punto(vero) ?? P2(-1, -1); v("scatto svelto: il cielo raggiunge subito il dito", (p - P2(247, 473)).lungo < 0.5, (p, tocco)); a.s.ditoSu(ora: a.t)
            }
            v("«un'altra» e lo scatto non sporcano niente", a.s.pronta && a.s.acceso); v("«che costellazione è?» con una stella agganciata: la sua", { a.s.aggancia(.stella(d.stellaDi["Betelgeuse"]!)); return a.s.scegli(.solo(.costellazione)) == .costellazione(d.figuraDi["Ori"]!) }())
            a.s.spegni(); v("spento: niente in mano", !a.s.acceso && a.s.sel == nil && !a.s.aMano)
        }
    }
    static var lanci: [Double: Double] = [:]
}

private extension ScenaCielo {
    /// La direzione sotto un punto dello schermo (la stessa della scena, che la tiene per sé).
    func raggioDi(_ q: P2) -> V3 { (cam.F + cam.R * ((q.x - W / 2) / cam.f) - cam.U * ((q.y - H / 2) / cam.f)).unitario }
}
