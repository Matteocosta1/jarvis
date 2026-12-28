import Foundation
// MARK XVI · LE DITA FINTE SUL MOTORE VERO (FisicaCerchi.swift), senza schermo: la scala (un pizzico, un gradino), un suono per passaggio, il
// tasto VISTA, le ruote dentro i cerchi, le due tab che lasciano il posto, l'avvio, e 60.000 gesti a caso senza stati impossibili.
@main struct Prova {
  static func main() {
    func lista(_ n: String, _ q: Int) -> [String] { Array(repeating: n, count: q) }
    let gruppi: [String] = lista("BIOMETRICS", 6) + lista("OPERATIONS", 5) + lista("PERCEPTION", 5) + lista("ENGINEERING", 6) + lista("INTELLIGENCE", 5)
    let inizio = 0.75 * Double.pi, fine = 2.25 * Double.pi, vuoto = 0.04 * 2 * Double.pi, utile = (fine - inizio) - vuoto * 3, passo = utile / 21
    var ang: [Double] = [], a = inizio
    for k in 0..<22 { if k > 0 && gruppi[k] != gruppi[k-1] { a += vuoto }; ang.append(a); a += passo }
    for j in 0..<5 { ang.append(2.5 * Double.pi + (Double(j) - 2) * passo) }
    let f = FisicaCerchi(gruppi: gruppi, angoli: ang)
    var suoni: [String] = []; f.suona = { suoni.append("\($0)") }
    var ora = 100.0, ko = 0, tot = 0
    func corri(_ s: Double) { let n = Int((s * 120).rounded()); for _ in 0..<n { ora += 1.0/120; _ = f.passo(1.0/120, ora) } }
    func ck(_ n: String, _ v: Bool) { tot += 1; if !v { ko += 1; print("KO ", n, "| v", f.vista, f.cerchi.map { ($0.e * 100).rounded() / 100 }, "att", f.attiva, "fuori", f.fuori, "p0", f.presenza[0], suoni) } }
    func gesto(_ cx: Double, _ cy: Double, _ d0: Double, _ d1: Double, _ n: Int = 24, _ ids: (Int, Int) = (1, 2), lascia: Bool = true) {
      let ux = 0.82, uy = -0.57; func p(_ s: Double, _ d: Double) -> (Double, Double) { (cx + s * ux * d / 2, cy + s * uy * d / 2) }
      let a = p(1, d0), b = p(-1, d0); _ = f.dito(giu: ids.0, a.0, a.1, ora); _ = f.dito(giu: ids.1, b.0, b.1, ora)
      for i in 1...n { let d = d0 + (d1 - d0) * Double(i) / Double(n), a = p(1, d), b = p(-1, d); _ = f.dito(muove: ids.0, a.0, a.1, ora); _ = f.dito(muove: ids.1, b.0, b.1, ora); corri(1.0/120) }
      if lascia { corri(0.12); _ = f.dito(su: ids.0, ora); _ = f.dito(su: ids.1, ora); corri(1.1) }
    }
    func tocco(_ x: Double, _ y: Double) -> FisicaCerchi.Tocco { _ = f.dito(giu: 9, x, y, ora); corri(0.05); let r = f.dito(su: 9, ora); return r }
    func S() -> [String] { let s = suoni; suoni = []; return s }
    let apr = 1.0
    // ── le icone restano fuori da sole ──
    corri(30); ck("dopo 30 s le icone ci sono ancora", f.presenza.allSatisfy { $0 == 1 } && f.fuori && !f.attiva && S().isEmpty)
    ck("a riposo il tempo si ferma", f.riposa(ora))
    _ = f.dito(giu: 9, 113, -113, ora); corri(0.5); ck("il dito sull'anello non fa niente", f.dito(su: 9, ora) == .niente && f.presenza.allSatisfy { $0 == 1 } && S().isEmpty)
    // ── la scala, un gradino per pizzico ──
    gesto(0, 0, 200, 40); ck("icone > reattore", !f.fuori && f.presenza.allSatisfy { $0 == 0 }); ck("suono dentro, uno", S() == ["iconeDentro"])
    corri(20); ck("restano dentro", f.presenza.allSatisfy { $0 == 0 } && S().isEmpty && f.riposa(ora))
    _ = f.dito(giu: 9, 113, -113, ora); corri(0.7); _ = f.dito(su: 9, ora); corri(3); ck("il dito non le fa uscire", f.presenza.allSatisfy { $0 == 0 } && S().isEmpty)
    gesto(0, 0, 200, 30); ck("piu' dentro non c'e' niente", !f.fuori && S().isEmpty)
    gesto(0, 0, 40, 300); ck("reattore > icone, mai due gradini", f.fuori && !f.attiva && f.presenza.allSatisfy { $0 == 1 }); ck("suono fuori, uno", S() == ["iconeFuori"])
    gesto(0, 0, 40, 300); ck("icone > cerchi, mai due gradini", f.vista == 1 && f.cerchi.allSatisfy { $0.e == 0 }); ck("suono cerchi", S() == ["cerchi"])
    corri(30); ck("i cerchi restano", f.vista == 1)
    for i in 0..<5 {
      let g = f.cerchi[i]; gesto(g.x, g.y, 40, 200); ck("\(g.nome) si apre", g.e == apr && g.accensione.allSatisfy { $0 == 1 }); ck("\(g.nome) suono uno", S() == ["apre"])
      corri(20); ck("\(g.nome) resta aperto", g.e == apr)
      gesto(g.x, g.y, 200, 30); ck("\(g.nome) si chiude, non torna alle icone", g.e == 0 && f.vista == 1); ck("\(g.nome) suono chiude uno", S() == ["chiude"])
    }
    gesto(0, 0, 200, 40); ck("cerchi > icone", !f.attiva && f.presenza.allSatisfy { $0 == 1 }); ck("suono via", S() == ["cerchiVia"])
    corri(20); ck("le icone restano dopo i cerchi", f.presenza.allSatisfy { $0 == 1 })
    // ── mezzo pizzico, poi torna ──
    gesto(0, 0, 100, 118); ck("quasi niente torna indietro", !f.attiva && f.fuori && f.presenza.allSatisfy { $0 == 1 }); _ = S()
    gesto(0, 0, 100, 60, 24, (1, 2), lascia: false); let mezzo = f.presenza[0]; ck("a meta' sotto le dita", mezzo > 0.02 && mezzo < 0.98)
    corri(2); ck("fermo sotto le dita", f.presenza[0] == mezzo)
    _ = f.dito(su: 1, ora); let p0 = f.presenza[0]; corri(1.0/120); ck("lasciato, niente salto", abs(f.presenza[0] - p0) < 0.12); _ = f.dito(su: 2, ora); corri(1); ck("finisce da solo", f.presenza.allSatisfy { $0 == 0 || $0 == 1 }); _ = S()
    if !f.fuori { f.cambiaVista(ora); corri(1) }
    // ── il tasto VISTA ──
    _ = S(); f.cambiaVista(ora); corri(1); ck("VISTA > cerchi", f.vista == 1); f.cambiaVista(ora); corri(1); ck("VISTA > icone", !f.attiva && f.fuori)
    f.porta(fuori: false, ora); corri(1); ck("dentro", f.presenza[3] == 0); f.cambiaVista(ora); corri(1); ck("VISTA dal reattore > icone", f.fuori && !f.attiva && f.presenza.allSatisfy { $0 == 1 })
    // ── aprire e chiudere col dito, la ruota di dentro ──
    f.vai(1, ora); corri(1); _ = S()
    let b = f.cerchi[0]; ck("casa", abs(b.x + 138) < 0.6 && abs(b.y - 148) < 0.6 && b.r == 54)
    ck("tocco apre", tocco(b.x, b.y) == .consumato); corri(1); ck("aperto", b.e == 1 && S() == ["apre"])
    let r = b.r * 0.66; _ = f.dito(giu: 5, b.x + r, b.y, ora); var sel: [Int] = []
    for i in 1...40 { let th = Double(i) * 0.07; _ = f.dito(muove: 5, b.x + r * cos(th), b.y + r * sin(th), ora); corri(1.0/60); if sel.last != b.scelta { sel.append(b.scelta) } }
    ck("la ruota di dentro sceglie", sel.count >= 2 && S().allSatisfy { $0 == "scatto" }); _ = f.dito(su: 5, ora); corri(1); let sc = b.scelta
    ck("ferma su un'icona", sc >= 0 && abs(FisicaCerchi.giro(b.giro + Double(sc) / 6 * 2 * .pi)) < 0.01)
    ck("il centro apre la scelta", tocco(b.x, b.y) == .apri(b.icone[sc])); corri(4); ck("dopo 3 s torna al gruppo", b.scelta == -1 && abs(b.giro) < 0.001 && b.e == 1); _ = S()
    let q = f.nelCerchio(b, 2); ck("tocco su un'icona", tocco(q.x, q.y) == .apri(b.icone[2]))
    ck("il centro chiude", tocco(b.x, b.y) == .consumato); corri(1); ck("chiuso", b.e == 0 && S() == ["chiude"])
    // ── quattro dita: due cerchi insieme ──
    let p = f.cerchi[2]; let cp = (p.x, p.y), cb = (b.x, b.y)
    func quattro(_ v: Double) -> [(Int, Double, Double)] { [(1, cp.0 - v, cp.1), (2, cb.0, cb.1 - v), (3, cp.0 + v * 0.5, cp.1), (4, cb.0 + 4, cb.1 + v * 0.6)] }
    for i in [0, 2, 1, 3] { let q = quattro(18)[i]; _ = f.dito(giu: q.0, q.1, q.2, ora) }
    for i in 1...14 { for q in quattro(18 + Double(i) * 4.5) { _ = f.dito(muove: q.0, q.1, q.2, ora) }; corri(0.02) }
    for i in 1...4 { _ = f.dito(su: i, ora) }; corri(1.2); ck("quattro dita", p.e == 1 && b.e == 1); _ = S()
    // tutti aperti: nessuno si sovrappone, nessuno esce
    for g in f.cerchi where g.e == 0 { _ = tocco(g.x, g.y); corri(1) }
    var peggio = 99.0; for i in 0..<5 { for j in (i+1)..<5 { let a = f.cerchi[i], b = f.cerchi[j]; peggio = min(peggio, hypot(a.x-b.x, a.y-b.y) - a.r - b.r) } }
    ck("cinque aperti, nessuno si sovrappone (\(peggio))", f.cerchi.allSatisfy { $0.e == 1 } && peggio > -3)
    ck("dentro lo schermo", f.cerchi.allSatisfy { abs($0.x) + $0.r < 193 && $0.y - $0.r > -174 && $0.y + $0.r < 245 })
    // chat, voce, sezione
    f.intorno.chat = true; corri(1); ck("chat: rientrano", f.rientro == 1 && f.cerchi.allSatisfy { $0.e == 0 }); f.intorno.chat = false; corri(1); ck("chiusa la chat: tornano i cerchi", f.vista == 1 && f.rientro == 0)
    f.intorno.voce = true; corri(1); ck("voce: si ritirano", f.ritiro == 1); f.intorno.voce = false; corri(1); ck("tornano", f.ritiro == 0)
    f.subito(ora); corri(0.1); ck("subito", !f.attiva && f.presenza.allSatisfy { $0 == 1 })
    // ── le tab: chi tocca chi ──
    f.vai(1, ora); corri(1); _ = S()
    f.intorno.alta = FisicaCerchi.Riquadro(x0: -25, y0: -175, x1: 187, y1: -40); f.intorno.bassa = FisicaCerchi.Riquadro(x0: -187, y0: 90, x1: -70, y1: 215); corri(1)
    ck("tab aperte: nessuno le tocca", f.premeAlta == 0 && f.premeBassa == 0 && f.viaBassa == 0); ck("i cerchi fanno posto", f.cerchi[2].y > 0 && f.cerchi[0].y < 60)
    for (i, n) in ["BIOMETRICS", "OPERATIONS", "PERCEPTION", "ENGINEERING", "INTELLIGENCE"].enumerated() {
      f.tocca(cerchio: i, ora); corri(1); let va = f.premeAlta, vb = f.premeBassa
      ck("\(n) aperto: \(va) \(vb)", va == (n == "PERCEPTION" ? 1 : 0) && vb == (n == "BIOMETRICS" || n == "INTELLIGENCE" ? 1 : 0) && f.viaBassa == 0)
      f.tocca(cerchio: i, ora); corri(1); ck("\(n) chiuso: tornano", f.premeAlta == 0 && f.premeBassa == 0)
    }
    f.intorno.alta = nil; f.tocca(cerchio: 2, ora); corri(1); f.intorno.alta = FisicaCerchi.Riquadro(x0: -25, y0: -175, x1: 187, y1: -40); corri(1); ck("chi arriva dopo vince", f.cerchi[2].e == 0 && f.premeAlta == 0)
    f.vai(0, ora); corri(1); f.intorno.ruotaViva = true; corri(0.6); ck("ruota in mano: spariscono tutte e due, la bassa non diventa piccola", f.premeAlta == 1 && f.viaBassa == 1 && f.premeBassa == 0); f.intorno.ruotaViva = false; corri(0.6); ck("ruota ferma: tornano", f.premeAlta == 0 && f.viaBassa == 0 && f.premeBassa == 0)
    f.porta(fuori: false, ora); corri(1); f.porta(fuori: true, ora); corri(1); ck("icone dentro e fuori: ferme", f.premeAlta == 0 && f.premeBassa == 0 && f.viaBassa == 0 && f.riposa(ora))
    f.intorno.alta = nil; f.intorno.bassa = nil; corri(1)
    // ── l'avvio: ognuna sul suo click ──
    _ = S(); f.azzeraAvvio(ora); corri(0.5); ck("avvio: buio", f.presenza.allSatisfy { $0 == 0 } && !f.avviata)
    for k in 0..<27 { f.accendi(k, ora); corri(0.12); ck("avvio \(k)", f.presenza[k] > 0.6 && (k == 26 || f.presenza[k + 1] == 0)) }
    corri(0.3); ck("avvio finito da solo", f.avviata && f.presenza.allSatisfy { $0 == 1 } && S().isEmpty)
    // ── nessuna icona salta mai: la strada di ogni icona, fotogramma per fotogramma, per tutta la scala ──
    var salto = 0.0, dove = "", prima = (0..<27).map { f.posto($0, angolo: ang[$0], lente: 1) }
    func guarda(_ s: Double, _ n: String) { let q = Int(s * 120); for _ in 0..<q { ora += 1.0/120; _ = f.passo(1.0/120, ora)
      for k in 0..<27 { let z = f.posto(k, angolo: ang[k], lente: 1), p = prima[k]; if min(z.opaca, p.opaca) > 0.12 { let d = hypot(z.x - p.x, z.y - p.y); if d > salto { salto = d; dove = "\(n) icona \(k)" } }; prima[k] = z } } }
    f.porta(fuori: false, ora); guarda(1, "dentro"); f.porta(fuori: true, ora); guarda(1, "fuori"); f.porta(fuori: false, ora); guarda(0.15, "dentro interrotto"); f.porta(fuori: true, ora); guarda(1, "ripreso")
    f.vai(1, ora); guarda(1, "cerchi"); f.vai(0, ora); guarda(1, "via"); print("  salto piu' lungo in un fotogramma:", (salto * 10).rounded() / 10, dove); ck("nessun salto", salto < 40)
    // ── la scimmia: 60.000 gesti a caso, mai uno stato impossibile ──
    var seme: UInt64 = 7; func caso() -> Double { seme = seme &* 6364136223846793005 &+ 1442695040888963407; return Double(seme >> 33) / Double(1 << 31) }
    var giu: Set<Int> = [], male = 0
    for _ in 0..<60_000 {
      let id = Int(caso() * 5), x = (caso() - 0.5) * 390, y = -180 + caso() * 430, c = caso()
      if c < 0.3 { _ = f.dito(giu: id, x, y, ora); giu.insert(id) } else if c < 0.75 { _ = f.dito(muove: id, x, y, ora) } else if c < 0.95 { _ = f.dito(su: id, ora, annullato: c > 0.93); giu.remove(id) }
      else if c < 0.965 { f.cambiaVista(ora) } else if c < 0.98 { f.intorno.chat.toggle() } else { f.intorno.voce.toggle() }
      corri(1.0/60)
      for g in f.cerchi { if !g.x.isFinite || !g.e.isFinite || g.e < -0.3 || g.e > 1.6 || abs(g.x) > 260 { male += 1 } }
      for k in 0..<27 { let z = f.posto(k, angolo: ang[k], lente: 1); if !z.x.isFinite || !z.scala.isFinite || z.opaca < -0.001 || z.opaca > 1.001 || z.scala > 2 { male += 1 } }
    }
    for id in giu { _ = f.dito(su: id, ora) }; f.intorno.chat = false; f.intorno.voce = false; corri(3)
    ck("scimmia: nessuno stato impossibile (\(male))", male == 0); ck("scimmia: alla fine tutto posato", (f.vista == 0 || f.vista == 1) && f.cerchi.allSatisfy { $0.e == 0 || $0.e == 1 } && f.presenza.allSatisfy { $0 == 0 || $0 == 1 })
    // ── A VOCE e col tasto VISTA: la stessa scala, un suono per gradino ──
    f.intorno.alta = nil; f.intorno.bassa = nil; f.intorno.voce = false; f.intorno.chat = false; f.intorno.ruotaViva = false; corri(4)
    f.mostraIcone(ora); corri(2); f.porta(fuori: true, ora); corri(2); _ = S()
    f.apriCerchio(2, ora); corri(0.05); ck("a voce, apri PERCEPTION dalle icone: prima i cerchi", f.cerchi[2].meta == 0 && f.metaVista == 1)
    corri(2); ck("a voce: PERCEPTION aperto, gli altri no", f.vista == 1 && f.cerchi[2].e == 1 && f.cerchi.filter { $0.e > 0 }.count == 1); ck("a voce: cerchi poi apre", S() == ["cerchi", "apre"])
    f.apriCerchio(2, ora); corri(1); ck("a voce: già aperto, niente", S() == [] && f.cerchi[2].e == 1)
    f.apriCerchio(0, ora); corri(1.5); ck("a voce: anche BIOMETRICS", f.cerchi[0].e == 1 && f.cerchi[2].e == 1); ck("a voce: apre uno", S() == ["apre"])
    ck("a voce: chiudi BIOMETRICS", f.chiudiCerchio(0, ora)); corri(1); ck("a voce: solo lui", f.cerchi[0].e == 0 && f.cerchi[2].e == 1 && S() == ["chiude"])
    ck("a voce: chiudi un cerchio già chiuso: no", !f.chiudiCerchio(0, ora) && S() == [])
    f.mostraCerchi(ora); corri(1); ck("a voce: i cerchi, quello aperto si chiude", f.vista == 1 && f.cerchi.allSatisfy { $0.e == 0 } && S() == ["chiude"])
    f.mostraCerchi(ora); corri(1); ck("a voce: già i cerchi, niente", S() == [] && f.vista == 1)
    f.apriCerchio(3, ora); corri(1); _ = S(); ck("indietro: dal cerchio ai cerchi", f.indietro(ora)); corri(1); ck("indietro: cerchi", f.vista == 1 && f.cerchi[3].e == 0 && S() == ["chiude"])
    ck("indietro: dai cerchi alle icone", f.indietro(ora)); corri(1.5); ck("indietro: icone", !f.attiva && f.fuori && S() == ["cerchiVia"]); ck("indietro: dalle icone no", !f.indietro(ora) && f.fuori)
    f.soloReattore(ora); corri(1); ck("solo il reattore, dalle icone", !f.fuori && f.presenza.allSatisfy { $0 == 0 } && S() == ["iconeDentro"])
    f.apriCerchio(4, ora); corri(2); ck("dal reattore solo ad INTELLIGENCE", f.vista == 1 && f.cerchi[4].e == 1 && S() == ["cerchi", "apre"])
    f.soloReattore(ora); corri(2.5); ck("solo il reattore, da un cerchio aperto", !f.attiva && !f.fuori && f.presenza.allSatisfy { $0 == 0 }); ck("solo il reattore: due gradini, due suoni", S() == ["cerchiVia", "iconeDentro"])
    ck("tutto fermo", f.riposa(ora))
    f.mostraIcone(ora); corri(1); ck("mostra le icone", f.fuori && f.presenza.allSatisfy { $0 == 1 } && S() == ["iconeFuori"])
    f.apriCerchio(1, ora); corri(0.1); _ = f.dito(giu: 900, 0, 0, ora); _ = f.dito(su: 900, ora); corri(2); ck("un dito annulla quello che aspettava", f.vista == 1 && f.cerchi.allSatisfy { $0.e == 0 })
    f.soloReattore(ora); corri(0.05); f.posa(ora); ck("coperto a metà strada: posato", !f.attiva && !f.fuori && f.presenza.allSatisfy { $0 == 0 }); f.mostraIcone(ora); corri(1); _ = S()
    f.cambiaVista(ora); corri(1); ck("VISTA: suono all'andata", S() == ["cerchi"]); f.cambiaVista(ora); corri(1.5); ck("VISTA: suono al ritorno", S() == ["cerchiVia"])
    f.intorno.voce = true; corri(0.5); f.apriCerchio(2, ora); corri(2); ck("mentre JARVIS sente: il cerchio chiesto si vede", f.cerchi[2].e == 1 && f.ritiro == 0); f.intorno.voce = false; corri(1)
    f.intorno.chat = true; corri(1); f.apriCerchio(1, ora); corri(1); ck("con la chat niente si apre", f.cerchi.allSatisfy { $0.e == 0 }); f.intorno.chat = false; corri(2)
    f.mostraIcone(ora); corri(2); _ = S()
    // ── la misura dei fotogrammi persi: ogni movimento col suo nome, da fermi niente ──
    func scene(_ s: Double, _ fai: () -> Void) -> [String] { fai(); var v: [String] = []; for _ in 0..<Int(s * 120) { corri(1.0/120); let n = f.scena ?? "-"; if v.last != n { v.append(n) } }; return v }
    ck("misura: ferme, niente", f.scena == nil)
    ck("misura: icone", scene(1.5) { f.soloReattore(ora) }.filter { $0 != "-" } == ["palco-icone"]); ck("misura: poi niente", f.scena == nil)
    ck("misura: cerchi, poi il cerchio", scene(2.5) { f.apriCerchio(2, ora) }.filter { $0 != "-" } == ["palco-cerchi", "palco-cerchio"]); ck("misura: aperto e fermo, niente", f.scena == nil)
    let gg = f.cerchi[2], rr = gg.r * 0.66; _ = f.dito(giu: 77, gg.x + rr, gg.y, ora)
    ck("misura: la ruota di dentro", scene(0.3) { for i in 1...9 { _ = f.dito(muove: 77, gg.x + rr * cos(Double(i) * 0.07), gg.y + rr * sin(Double(i) * 0.07), ora) } }.last == "palco-ruota"); _ = f.dito(su: 77, ora); corri(5)
    f.mostraIcone(ora); corri(2.5); ck("misura: alla fine niente", f.scena == nil && f.riposa(ora))
    print(ko == 0 ? "TUTTE VERDI" : "KO \(ko)", tot)
    exit(ko == 0 ? 0 : 1)
  }
}
