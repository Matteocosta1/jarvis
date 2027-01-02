import Foundation
// 2 gen 2027 · IL RULLO È UN MENU: il dito vero (ManoRullo, MotoreRullo, LenteDock dell'app) sulla zona del vetro, con il palco, la 3V e le altre dita della finestra.

/// Le attese dell'app sull'orologio del banco.
@MainActor var ATTESE: [(quando: Double, fai: @MainActor () -> Void)] = []
@MainActor func dopo(_ d: Duration, _ fai: @escaping @MainActor () -> Void) {
  let s = Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
  ATTESE.append((quando: OROLOGIO + s, fai: fai))
}
@MainActor func scadono() { while let i = ATTESE.firstIndex(where: { $0.quando <= OROLOGIO }) { let a = ATTESE.remove(at: i); a.fai() } }
extension MotoreRullo: Battibile { func batte(_ s: String, _ l: CADisplayLink) { scandisci(l) } }

@MainActor final class BancoRullo {
  static let nomi = ["WORKSHOP", "OBIETTIVI", "SOCIAL", "MUSICA", "STUDIO", "SISTEMI", "PULIZIA", "IMPOSTAZIONI"]
  let b: Banco, dock = LenteDock(), m = MotoreRullo(BancoRullo.nomi), mano: ManoRullo
  var aperte: [Int] = [], sulRullo: [Int: UITouch] = [:]
  let xc: Double = 393 - 86 - 8, cima: Double = 67 + 1.5 * 26 - 2                // iPhone 15 Pro: icone da 34 punti, da 67
  init(_ b: Banco) {
    self.b = b; mano = ManoRullo(m)
    for k in 0..<8 { dock.misura(k, riquadro: CGRect(x: 187.0 + Double(k) * 24.4, y: 67, width: 24, height: 34)) }
    let z = ManoRullo.zona; mano.origine = CGPoint(x: xc + z.minX, y: cima + z.minY); mano.bounds = CGRect(x: 0, y: 0, width: z.width, height: z.height)
    m.dock = dock; dock.seguito = { [unowned self] x in m.segui(x, centri: dock.fila) }
    m.apri = { [unowned self] k in aperte.append(k); dock.lascia() }                // azioneDock: la lente si spegne sempre, poi la sezione
  }
  func passa(_ s: Double) { let n = Int((s * 120).rounded()); for _ in 0..<n { b.passa(1.0/120); scadono() } }
  var qui: Double { m.fila.qui(m.u ?? 0) }
  func sul(_ k: Int) -> Double { let d = m.fila.pos[k] - qui; return xc + (abs(d) < 86 * 0.775 ? 86 * sin(d / 86) : (d < 0 ? -1 : 1) * (86 * 0.7 + (abs(d) - 86 * 0.7754) / 1.4)) }   // dove si vede il nome k
  /// Il dito come lo consegna iOS: alla vista che sta sotto, e a tutti i riconoscitori della finestra.
  func giu(_ id: Int, _ x: Double, _ y: Double? = nil) { let p = CGPoint(x: x, y: y ?? cima + 26); b.giu(id, p)
    if mano.point(inside: mano.convert(p, from: nil), with: nil) { let t = UITouch(p); sulRullo[id] = t; mano.touchesBegan([t], with: nil) } }
  func muove(_ id: Int, _ x: Double, _ y: Double? = nil) { let p = CGPoint(x: x, y: y ?? cima + 26); b.muove(id, p); if let t = sulRullo[id] { t.p = p; mano.touchesMoved([t], with: nil) } }
  func su(_ id: Int, perso: Bool = false) { b.su(id, cancella: perso); if let t = sulRullo.removeValue(forKey: id) { if perso { mano.touchesCancelled([t], with: nil) } else { mano.touchesEnded([t], with: nil) } } }
  func apre(_ k: Int) { dock.mostra(k); passa(0.5) }
  func tocca(_ x: Double, _ y: Double? = nil, tiene: Double = 0.06) { giu(1, x, y); passa(tiene); su(1) }
  /// Trascina di `d` punti in `passi` fotogrammi e lascia.
  func trascina(_ da: Double, _ d: Double, passi: Int, fermo: Double = 0) { giu(1, da); passa(1.0/60); for i in 1...passi { muove(1, da + d * Double(i) / Double(passi)); passa(1.0/120) }; if fermo > 0 { passa(fermo); muove(1, da + d) }; su(1) }
  var chiuso: Bool { dock.x == nil && m.u == nil && !m.aperto }
  func casa() { for id in Array(sulRullo.keys) { su(id) }; dock.lascia(); passa(1.2); ATTESE = []; aperte = []; b.casa() }
}

@MainActor func rullo(_ b: Banco) -> (tot: Int, ko: Int) {
  let r = BancoRullo(b); var ko = 0, tot = 0
  func ck(_ n: String, _ v: Bool, _ extra: String = "") { tot += 1; if !v { ko += 1; print("KO rullo:", n, extra, r.aperte, DIARIO.suffix(6)) } }
  let f = r.m.fila
  // i conti: andata e ritorno, e i capi
  for i in 0...140 { let u = Double(i) / 20; ck("il posto sul bordo torna (\(u))", abs(f.u(f.qui(u)) - u) < 1e-9) }
  ck("l'elastico non supera 34 punti", f.elastico(-5000) > f.pos[0] - 34.01 && f.elastico(f.pos[7] + 5000) < f.pos[7] + 34.01 && f.elastico(100) == 100)
  for d in stride(from: -90.0, through: 90, by: 3) { ck("il punto sotto il dito è dispari (\(d))", abs(FilaRullo.arco(d) + FilaRullo.arco(-d)) < 1e-9); if d < 90 { ck("e cresce sempre", FilaRullo.arco(d + 3) > FilaRullo.arco(d)) } }

  for inverso in [false, true] { b.ordineInverso = inverso; let s = inverso ? " (ordine inverso)" : ""
    // chiuso: il dito è di quello che sta sotto
    r.casa(); ck("chiuso non prende niente" + s, !ManoRullo.prende(CGPoint(x: r.xc, y: r.cima + 26)) && !r.mano.point(inside: CGPoint(x: 90, y: 19), with: nil))
    // il tocco: ogni nome che si vede, da ogni icona di partenza, apre la sua sezione e solo quella; sotto, PERCEPTION non si muove
    for da in 0..<8 { for k in max(0, da - 1)...min(7, da + 1) { r.casa(); r.apre(da); let x = r.sul(k); guard abs(x - r.xc) < 84 else { continue }; DIARIO = []
      r.tocca(x); let subito = r.aperte; r.passa(0.3); ck("da \(da), il tocco su \(BancoRullo.nomi[k])" + s, r.aperte == [k] && b.aperte.isEmpty && !DIARIO.contains("scatto") && !DIARIO.contains("TAB ALTA"), "x \(x)")
      if k == da { ck("quello davanti si apre subito" + s, subito == [k]) }; r.passa(1); ck("dopo l'apertura il rullo è chiuso" + s, r.chiuso); ck("il palco è pulito" + s, b.pulita()) } }
    // tenuto premuto a lungo, e scivolato di poco: è un tocco
    for (t, dx, dy) in [(1.2, 0.0, 0.0), (0.1, 5.0, 3.0), (0.1, -5.0, 9.0), (3.0, 2.0, 2.0)] { r.casa(); r.apre(3); r.giu(1, r.xc); r.passa(t); r.muove(1, r.xc + dx, r.cima + 26 + dy); r.su(1); r.passa(0.3); ck("premuto \(t) s e scivolato di \(dx), \(dy): apre" + s, r.aperte == [3]) }
    // scivolato in giù o in su: non è un tocco, e il rullo torna a posto
    for dy in [-20.0, 20, 60] { r.casa(); r.apre(3); r.giu(1, r.xc); r.passa(0.05); r.muove(1, r.xc + 2, r.cima + 26 + dy); r.passa(0.05); r.su(1); r.passa(0.6); ck("scivolato di \(dy) in verticale: niente" + s, r.aperte.isEmpty && b.aperte.isEmpty && r.m.aperto && r.m.u == 3); r.passa(2.6); ck("poi si richiude" + s, r.chiuso) }
    // trascinato piano: la superficie resta sotto il dito, lasciato si ferma su un nome, non apre niente, e dopo 2,5 s si richiude
    for (da, d) in [(3, -60.0), (3, 60), (5, 100), (2, -130), (6, -30), (1, 25)] { r.casa(); r.apre(da); let x0 = r.xc - d / 2; r.giu(1, x0); r.passa(0.02); DIARIO = []
      var q0 = 0.0, a0 = 0.0, peggio = 0.0, mosso = false
      for i in 1...60 { let x = x0 + d * Double(i) / 60; r.muove(1, x); r.passa(1.0/120); if abs(x - x0) >= 6 { if !mosso { mosso = true; q0 = r.qui; a0 = FilaRullo.arco(x - r.xc) } else { let t = q0 - (FilaRullo.arco(x - r.xc) - a0); if t > f.pos[0], t < f.pos[7] { peggio = max(peggio, abs(r.qui - t)) } } } }
      ck("il vetro resta sotto il dito da \(da) di \(Int(d)): \(peggio)" + s, peggio < 0.01); r.passa(0.15); r.muove(1, x0 + d); let arrivo = f.vicino(r.qui); r.su(1); r.passa(0.9)
      ck("lasciato fermo va al nome vicino" + s, r.m.u == Double(arrivo) && r.aperte.isEmpty && b.aperte.isEmpty, "\(String(describing: r.m.u)) \(arrivo)"); ck("le icone sono lì" + s, abs((r.dock.x ?? 0) - r.dock.fila[arrivo]) < 0.01 && r.dock.sopra == arrivo)
      ck("i click: uno per nome passato" + s, DIARIO.filter { $0 == "click" }.count == abs(arrivo - da), "\(DIARIO.filter { $0 == "click" }.count) da \(da) a \(arrivo)"); ck("il palco non ha sentito" + s, !DIARIO.contains("scatto") && b.pulita())
      r.passa(1.2); ck("resta aperto" + s, r.m.aperto && r.dock.trattenuta); r.passa(1.5); ck("dopo 2,5 s si richiude" + s, r.chiuso) }
    // lanciato: prosegue, rallenta e si ferma su un nome, senza tornare indietro oltre
    for (da, d, passi) in [(6, 70.0, 6), (1, -70.0, 6), (7, 110, 5), (0, -110, 5), (4, 40, 4)] { r.casa(); r.apre(da); r.trascina(r.xc - d / 2, d, passi: passi); let lasciato = r.m.u ?? 0; var u = [lasciato]; for _ in 0..<150 { r.passa(1.0/120); u.append(r.m.u ?? -1) }
      let v = d < 0 ? 1.0 : -1.0, fine = u.last ?? 0; ck("lanciato da \(da) di \(Int(d)): prosegue" + s, (fine - lasciato) * v >= 0.3 || fine == 0 || fine == 7, "\(lasciato) → \(fine)"); ck("si ferma su un nome" + s, fine == fine.rounded() && r.aperte.isEmpty)
      let oltre = u.map { ($0 - fine) * v }.max() ?? 0; ck("senza rimbalzi: \(oltre)" + s, oltre < 0.02 || fine == 0 || fine == 7) }
    // oltre i capi: tira e torna
    for (da, d) in [(0, 150.0), (7, -150)] { r.casa(); r.apre(da); r.giu(1, r.xc - d / 2); r.passa(0.02); for i in 1...40 { r.muove(1, r.xc - d / 2 + d * Double(i) / 40); r.passa(1.0/120) }; let tirato = r.m.u ?? 0; ck("oltre il capo tira" + s, da == 0 ? tirato < -0.1 && tirato > -0.6 : tirato > 7.1 && tirato < 7.6, "\(tirato)"); r.su(1); r.passa(0.8); ck("e torna al capo" + s, r.m.u == Double(da)) }
    // preso al volo: si ferma e non apre; il tocco dopo apre
    r.casa(); r.apre(7); r.trascina(r.xc - 40, 100, passi: 5); r.passa(0.06); let v0 = r.m.u ?? 0; r.giu(1, r.xc); r.passa(0.2); ck("preso al volo si ferma" + s, abs((r.m.u ?? 9) - v0) < 0.35); r.su(1); r.passa(0.6); ck("e non apre" + s, r.aperte.isEmpty); if let q = r.m.u { r.tocca(r.xc); r.passa(0.3); ck("il tocco dopo apre quello davanti" + s, r.aperte == [Int(q)]) }
    // dal bordo destro: il rullo gira, la 3V non esce (chiuso sì)
    r.casa(); r.apre(5); DIARIO = []; r.giu(1, 391 - 4); r.passa(0.02); for i in 1...12 { r.muove(1, 387 - Double(i) * 8); r.passa(1.0/120) }; r.su(1); r.passa(0.8); ck("dal bordo destro gira lui" + s, !DIARIO.contains("TAB ALTA") && (r.m.u ?? 0) > 5.5 && b.pulita(), "\(String(describing: r.m.u))")
    r.casa(); DIARIO = []; r.giu(1, 387); r.passa(0.02); for i in 1...12 { r.muove(1, 387 - Double(i) * 8); r.passa(1.0/120) }; r.su(1); r.passa(0.3); ck("chiuso, dal bordo destro esce la 3V" + s, DIARIO.contains("TAB ALTA") && r.chiuso)
    // iOS si prende il dito, o la sezione si apre a voce col dito giù: niente resta appeso
    for come in 0..<3 { r.casa(); r.apre(4); r.giu(1, r.xc - 20); r.passa(0.03); for i in 1...8 { r.muove(1, r.xc - 20 + Double(i) * 5); r.passa(1.0/120) }
      if come == 0 { r.su(1, perso: true); r.passa(0.8); ck("perso: si ferma su un nome, non apre" + s, r.aperte.isEmpty && r.m.u == r.m.u?.rounded() && r.m.aperto); r.passa(2.6); ck("perso: si richiude" + s, r.chiuso) }
      if come == 1 { r.dock.lascia(); for i in 1...8 { r.muove(1, r.xc + 20 - Double(i) * 5); r.passa(1.0/120) }; r.su(1); r.passa(1); ck("una sezione a voce col dito giù: chiuso e libero" + s, r.chiuso && r.aperte.isEmpty) }
      if come == 2 { r.dock.segui(r.dock.fila[1]); r.passa(0.3); ck("un dito sulle icone comanda lui" + s, abs((r.m.u ?? 9) - 1) < 0.01); r.su(1); r.passa(0.3); ck("il primo, alzato, non fa niente" + s, r.aperte.isEmpty && abs((r.m.u ?? 9) - 1) < 0.01) }
      r.casa(); ck("dopo, tutto fermo" + s, r.chiuso && b.pulita()) }
    // il secondo dito sul rullo non conta; quello sull'anello è del palco
    r.casa(); r.apre(3); r.giu(1, r.xc); r.passa(0.05); r.giu(2, r.xc + 40); r.passa(0.05); r.su(2); r.passa(0.05); ck("il secondo dito sul rullo non apre" + s, r.aperte.isEmpty); r.su(1); r.passa(0.3); ck("il primo sì" + s, r.aperte == [3])
    r.casa(); r.apre(3); r.giu(1, r.xc - 30); r.passa(0.03); b.giu(5, b.icona(12)); r.passa(0.05); b.su(5); r.passa(0.05); ck("intanto un'icona dell'anello si tocca" + s, b.aperte == [12]); r.su(1); r.passa(0.3)
    // le icone ingrandite e il rullo: la riga fra i due è delle icone
    r.casa(); r.apre(3); ck("sopra il vetro è delle icone" + s, !ManoRullo.prende(CGPoint(x: r.xc, y: r.cima + 7)) && ManoRullo.prende(CGPoint(x: r.xc, y: r.cima + 10)) && ManoRullo.prende(CGPoint(x: r.xc, y: r.cima + 46)) && !ManoRullo.prende(CGPoint(x: r.xc, y: r.cima + 50)))
    // il puntatore del Mac: fuori dalle icone resta un attimo, poi torna; arrivato sul rullo resta
    r.casa(); r.dock.segui(r.dock.fila[2], mac: true); r.passa(0.3); r.dock.esce(); r.dock.esce(); r.passa(0.1); ck("il puntatore esce: ancora aperto" + s, r.m.aperto); r.passa(0.3); ck("poi chiuso" + s, !r.m.aperto)
    r.casa(); r.dock.segui(r.dock.fila[2], mac: true); r.passa(0.3); r.dock.esce(); r.passa(0.08); r.dock.prendi(); r.passa(4); ck("arrivato sul rullo resta" + s, r.m.aperto); r.dock.esce(); r.passa(0.4); ck("uscito anche da lì, chiuso" + s, !r.m.aperto)
  }
  // la scimmia sul rullo: 20.000 passi con due dita, icone, voce, dita perse; alla fine tutto fermo, e mai una sezione aperta senza un tocco
  var seme: UInt64 = 41; func caso() -> Double { seme ^= seme << 13; seme ^= seme >> 7; seme ^= seme << 17; return Double(seme % 1_000_000) / 1_000_000 }
  r.casa(); var vivi: [Int: CGPoint] = [:], n = 100, male = 0, aperture = 0
  for _ in 0..<20_000 { let c = caso()
    if c < 0.06, vivi.count < 3 { n += 1; let p = CGPoint(x: r.xc - 95 + caso() * 190, y: r.cima + caso() * 60); vivi[n] = p; r.giu(n, p.x, p.y) }
    else if c < 0.7 { for (id, p) in vivi { let q = CGPoint(x: p.x + (caso() - 0.5) * 30, y: p.y + (caso() - 0.5) * 8); vivi[id] = q; r.muove(id, q.x, q.y) } }
    else if c < 0.78, let id = vivi.keys.sorted().first { vivi[id] = nil; r.su(id, perso: caso() < 0.15) }
    else if c < 0.82 { r.dock.mostra(Int(caso() * 8)) }
    else if c < 0.825 { r.dock.lascia() }
    else if c < 0.84 { r.dock.segui(187 + caso() * 195) }
    for _ in 0...Int(caso() * 4) { r.passa(1.0/120); if let u = r.m.u, !u.isFinite || u < -1 || u > 8 { male += 1 }; if r.aperte.count > aperture { aperture = r.aperte.count; if r.m.aperto { male += 1 } } } }
  for id in Array(vivi.keys) { r.su(id) }; r.passa(4); ck("la scimmia: \(aperture) sezioni aperte, \(male) cose storte", male == 0 && aperture > 20); ck("dopo la scimmia tutto chiuso e fermo", r.chiuso && b.pulita(), "x \(String(describing: r.dock.x)) u \(String(describing: r.m.u))")
  r.casa(); b.ordineInverso = false
  return (tot: tot, ko: ko)
}
