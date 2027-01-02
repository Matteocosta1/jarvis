import Foundation
@MainActor final class Banco {
  let w = UIWindow(), palco = PalcoIcone(); var aperte: [Int] = [], ordineInverso = false; var mani: [Int: UITouch] = [:]
  var stato: [ObjectIdentifier: [UITouch: CGPoint]] = [:]; var falliti: Set<ObjectIdentifier> = []; var ultimo: [ObjectIdentifier: (CGPoint, Double)] = [:]
  init() {
    FasciaAlta.finestra = w
    func lista(_ n: String, _ q: Int) -> [String] { Array(repeating: n, count: q) }
    let gruppi: [String] = lista("BIOMETRICS", 6) + lista("OPERATIONS", 5) + lista("PERCEPTION", 5) + lista("ENGINEERING", 6) + lista("INTELLIGENCE", 5)
    let inizio = 0.75 * Double.pi, fine = 2.25 * Double.pi, vuoto = 0.04 * 2 * Double.pi, utile = (fine - inizio) - vuoto * 3, passo = utile / 21
    var ang: [Double] = [], a = inizio
    for k in 0..<22 { if k > 0 && gruppi[k] != gruppi[k-1] { a += vuoto }; ang.append(a); a += passo }
    for j in 0..<5 { ang.append(2.5 * Double.pi + (Double(j) - 2) * passo) }
    palco.prepara(gruppi.enumerated().map { (gruppo: $1, icona: "x", nome: "n\($0)") }, angoli: ang)
    palco.rett = CGRect(x: 196.5 - 186, y: 142, width: 372, height: 372); palco.lato = 372
    Pagine.condivisa.anello = (rett: palco.rett, raggio: 160, lato: 372)
    palco.apri = { [unowned self] k in aperte.append(k); palco.sezioneAperta(); palco.libera(false) }
    palco.installa(); palco.libera(true)
    GestoFascia.filo.rett = CGRect(x: 355, y: 118, width: 38, height: 120); GestoFascia.filo.installa()
    GestoFascia.pagine.rett = CGRect(x: 0, y: 384, width: 64, height: 240); GestoFascia.pagine.installa(); GestoFascia.pagine.apri = { DIARIO.append("TAB BASSA") }
  }
  func passa(_ s: Double) { let n = Int((s * 120).rounded()); for _ in 0..<n { OROLOGIO += 1.0/120; for l in CADisplayLink.vivi { l.timestamp = OROLOGIO; l.targetTimestamp = OROLOGIO + 1.0/120; (l.chi as? Battibile)?.batte(l.sel, l) } } }
  var gesti: [UIGestureRecognizer] { ordineInverso ? w.gesti.reversed() : w.gesti }
  func giu(_ id: Int, _ p: CGPoint) { let t = UITouch(p); mani[id] = t
    for g in gesti { guard g.delegate?.gestureRecognizer(g, shouldReceive: t) ?? true, !falliti.contains(ObjectIdentifier(g)) else { continue }
      if let m = g as? UIPanGestureRecognizer { if m.tocchi.count >= m.maximumNumberOfTouches || !g.allowedTouchTypes.isEmpty { continue }; if g === GestoFascia.filo.trackpadProva { continue } }
      g.tocchi.append(t); stato[ObjectIdentifier(g), default: [:]][t] = p; g.touchesBegan([t], with: UIEvent()) } }
  func muove(_ id: Int, _ p: CGPoint) { guard let t = mani[id] else { return }; t.p = p
    for g in gesti where g.tocchi.contains(t) { g.touchesMoved([t], with: UIEvent())
      if let m = g as? UIPanGestureRecognizer, let da = stato[ObjectIdentifier(g)]?[t] { m.tr = p - da
        let u = ultimo[ObjectIdentifier(g)] ?? (da, OROLOGIO - 1.0/120); let dt = max(1.0/240, OROLOGIO - u.1); m.vel = CGPoint(x: (p.x - u.0.x) / dt, y: (p.y - u.0.y) / dt); ultimo[ObjectIdentifier(g)] = (p, OROLOGIO)
        if g.state == .possible, hypot(m.tr.x, m.tr.y) >= 10 { let vero = m.tr; if CALMO { m.tr = .zero }; if g.delegate!.gestureRecognizerShouldBegin(g) { g.state = .began; if IOS27 { stato[ObjectIdentifier(g)]?[t] = p; m.tr = .zero } else { m.tr = vero }; m.manda() } else { g.state = .failed; falliti.insert(ObjectIdentifier(g)) } }
        else if g.state == .began || g.state == .changed { g.state = .changed; m.manda() } } } }
  func su(_ id: Int, cancella: Bool = false) { guard let t = mani.removeValue(forKey: id) else { return }
    for g in gesti where g.tocchi.contains(t) { if cancella { g.touchesCancelled([t], with: UIEvent()) } else { g.touchesEnded([t], with: UIEvent()) }
      g.fine = t.p; g.tocchi.removeAll { $0 == t }; stato[ObjectIdentifier(g)]?[t] = nil
      if g.tocchi.isEmpty { if g is UIPanGestureRecognizer { if g.state == .began || g.state == .changed { g.state = cancella ? .cancelled : .ended; g.manda() } }; g.reset(); g.state = .possible; ultimo[ObjectIdentifier(g)] = nil } }
    if mani.isEmpty { falliti = [] } }
  func corsa(_ id: Int, _ a: CGPoint, _ b: CGPoint, passi: Int) { giu(id, a); passa(1.0/60); for i in 1...passi { let k = CGFloat(i) / CGFloat(passi); muove(id, CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)); passa(1.0/120) }; su(id); passa(0.02) }
  func tocca(_ p: CGPoint) { giu(1, p); passa(0.06); su(1); passa(0.03) }
  func icona(_ k: Int) -> CGPoint { CGPoint(x: 196.5 + 160 * cos(palco.angoli[k]), y: 328 + 160 * sin(palco.angoli[k])) }
  func pulita() -> Bool { passa(0.2); return palco.dita == 0 && !palco.tiene && !palco.occupato && !palco.alLavoroColDito }
  func casa() { for id in Array(mani.keys) { su(id) }; PalcoIcone.pagineSopra = false; palco.libera(true); _ = palco.comando(.icone); passa(5); DIARIO = []; aperte = [] }
}
extension GestoFascia { var trackpadProva: UIPanGestureRecognizer? { nil } }
/// Il giro delle sezioni dai due bordi: il riconoscitore vero (GestoLatiSezioni) su tre sezioni finte, con le regole e i tempi di `preparaLati` (0,23 s per posarsi).
@MainActor final class GiroFinto: Battibile {
  enum Modo { case normale, bordo }
  let lati = GestoLatiSezioni(); var modo = Modo.normale, bordo: CGFloat = 0, davanti = 0, verso: Int?, posa: (quando: Double, arriva: Bool)?, inizi = 0, salto: CGFloat = 0; var orologio: CADisplayLink?
  init() {
    lati.puo = { _, _ in true }
    lati.inizia = { [unowned self] lato in guard modo == .normale else { return false }; modo = .bordo; verso = ((davanti + lato) % 3 + 3) % 3; inizi += 1; return true }
    lati.segue = { [unowned self] lato, dx in guard modo == .bordo else { return }; let p = max(-1, min(1, dx / 393)), n = lato > 0 ? min(0, p) : max(0, p); salto = max(salto, abs(n - bordo)); bordo = n }
    lati.finisce = { [unowned self] lato, previsto in let p = (previsto ?? 0) / 393, fatto = previsto != nil && (abs(bordo) > 0.35 || (lato > 0 ? p < -0.6 : p > 0.6)); posa = (OROLOGIO + (fatto ? 0.23 : 0.3), fatto) }
    lati.installa(); let o = CADisplayLink(target: self, selector: ""); o.add(to: .main, forMode: .common); orologio = o
  }
  func batte(_ s: String, _ l: CADisplayLink) { guard let q = posa, OROLOGIO >= q.quando else { return }; posa = nil; if q.arriva, let v = verso { davanti = v }; modo = .normale; bordo = 0; verso = nil }
  func daCapo() { davanti = 0; inizi = 0; salto = 0 }
}
/// iOS 27: riconosciuto lo swipe, `translation` riparte da zero (misurato sull'iPhone simulato); iOS 18: conta dall'inizio. Le prove dai bordi in tutti e due i modi.
@MainActor var IOS27 = false
/// 27 dic, col robot alla velocità di una mano (iOS 18.6 e 27.2): `translation` non conta i primi 10 punti. Riconosciuto proprio a 10 punti, quando iOS chiede se
/// lo swipe può cominciare è zero: succede tanto più spesso quanto più il dito è calmo.
@MainActor var CALMO = false
@MainActor func arena() {
  let b = Banco(); var ko = 0, tot = 0
  func ck(_ n: String, _ v: Bool, _ extra: String = "") { tot += 1; if !v { ko += 1; print("KO", n, extra, DIARIO, b.aperte) } }
  for inverso in [false, true] { b.ordineInverso = inverso; b.casa(); let s = inverso ? " (ordine inverso)" : ""
    for k in 0..<27 { b.tocca(b.icona(k)); ck("tocco icona \(k)" + s, b.aperte == [k], ""); ck("pulita \(k)", b.pulita()); b.casa() }
    // il tasto della vista, sulla riga di «IN ATTESA» (2 gen 2027): a destra, 215 punti sotto il centro con le icone, 257 coi cerchi: lì il dito non è di nessun altro
    for cerchi in [false, true] { for (dx, dy) in [(0.0, 0.0), (-20, 0), (20, 0), (0, -20), (0, 20), (-15, -15), (15, 15)] {
      if cerchi { _ = b.palco.comando(.cerchi); b.passa(2.2) }; b.aperte = []
      b.giu(1, CGPoint(x: 196.5 + 160 + dx, y: 328 + (cerchi ? 257.17 : 215.17) + dy)); let suo = b.palco.tiene; b.passa(0.06); b.su(1); b.passa(0.3)
      ck("il tasto della vista\(cerchi ? " coi cerchi" : "") a \(Int(dx)),\(Int(dy)): il palco non lo prende" + s, !suo && b.aperte.isEmpty && !b.palco.ruota.vivo && b.palco.fisica.cerchi.allSatisfy { $0.meta == 0 }); ck("pulita vista", b.pulita()); b.casa() } }
    // ogni icona: il dito che gira la ruota lungo il cerchio non apre niente e non chiama tab
    for k in stride(from: 0, to: 27, by: 1) { let a = b.palco.angoli[k]; b.giu(1, b.icona(k)); for i in 1...30 { let t = a + Double(i) * 0.03; b.muove(1, CGPoint(x: 196.5 + 160 * cos(t), y: 328 + 160 * sin(t))); b.passa(1.0/120) }; b.su(1); b.passa(0.1)
      ck("giro da \(k)" + s, b.aperte.isEmpty && !DIARIO.contains("TAB BASSA") && !DIARIO.contains("TAB ALTA") && DIARIO.contains("scatto")); ck("pulita giro", b.pulita()); b.casa() }
    // il dito che scivola mentre tocca (26 dic): fino a 9 punti apre l'icona, sull'anello e dentro i cerchi aperti; da 13 in su è la ruota
    for k in 0..<27 { for d in [4.0, 8, 9, 13] { var bene = 0; for v in 0..<4 { let a = Double(v) * .pi / 2 + 0.35, p = b.icona(k)
      b.corsa(1, p, CGPoint(x: p.x + d * cos(a), y: p.y + d * sin(a)), passi: 4); b.passa(0.05); if b.aperte == (d < 10 ? [k] : []) { bene += 1 }; b.casa() }
      ck("icona \(k) col dito che scivola di \(Int(d)): \(bene) su 4" + s, bene == 4) } }
    for (i, g) in b.palco.fisica.cerchi.enumerated() { for j in g.icone.indices { for d in [4.0, 8, 9] { var bene = 0; for v in 0..<4 { let a = Double(v) * .pi / 2 + 0.35
      _ = b.palco.comando(.apri(b.palco.fisica.cerchi[i].nome)); b.passa(2.5); b.aperte = []; let q = b.palco.fisica.nelCerchio(b.palco.fisica.cerchi[i], j), p = CGPoint(x: 196.5 + q.x, y: 328 + q.y)
      b.corsa(1, p, CGPoint(x: p.x + d * cos(a), y: p.y + d * sin(a)), passi: 4); b.passa(0.05); if b.aperte == [g.icone[j]] { bene += 1 }; b.casa() }
      ck("nel cerchio \(i) l'icona \(j) col dito che scivola di \(Int(d)): \(bene) su 4" + s, bene == 4) } } }
    // le pinzate (26 dic): dita larghe, due dita su due cerchi, il pollice che resta giù, il tocco subito dopo, due mani su due cerchi
    func stringi(_ a: CGPoint, _ z: CGPoint, _ q: Double) { b.giu(1, a); b.passa(0.03); b.giu(2, z); for i in 1...30 { let u = q * Double(i) / 30 / 2; b.muove(1, CGPoint(x: a.x + (z.x - a.x) * u, y: a.y + (z.y - a.y) * u)); b.muove(2, CGPoint(x: z.x + (a.x - z.x) * u, y: z.y + (a.y - z.y) * u)); b.passa(1.0/120) }; b.su(1); b.passa(0.03); b.su(2); b.passa(1.2) }
    for (a, z) in [(CGPoint(x: 20, y: 330), CGPoint(x: 372, y: 326)), (CGPoint(x: 60, y: 200), CGPoint(x: 330, y: 450)), (CGPoint(x: 300, y: 170), CGPoint(x: 90, y: 480))] {
      stringi(a, z, 0.4); ck("stringe a dita larghe: solo il reattore" + s, !b.palco.fisica.fuori && !b.palco.ruota.vivo && b.aperte.isEmpty); b.casa()
      _ = b.palco.comando(.cerchi); b.passa(2.2); stringi(a, z, 0.4); ck("dai cerchi, stringe a dita larghe: le icone" + s, !b.palco.fisica.attiva && b.palco.fisica.fuori && b.aperte.isEmpty); b.casa() }
    for ferma in [0.05, 0.3, 0.5, 1.2] { _ = b.palco.comando(.cerchi); b.passa(2.2); b.aperte = []; let g = b.palco.fisica.cerchi[1], c = CGPoint(x: 196.5 + g.x, y: 328 + g.y)
      b.giu(1, CGPoint(x: c.x, y: c.y + 50)); b.passa(0.02); b.giu(2, CGPoint(x: c.x + 20, y: c.y - 20)); for i in 1...24 { b.muove(2, CGPoint(x: c.x + 20 + Double(i) * 2.4, y: c.y - 20 - Double(i) * 2.4)); b.passa(1.0/120) }; b.su(2); b.passa(ferma); b.su(1); b.passa(0.6)
      ck("il pollice che resta giù \(ferma) s non apre niente" + s, b.aperte.isEmpty && g.meta == 1); ck("pulita pollice", b.pulita()); b.casa() }
    do { b.giu(1, CGPoint(x: 160, y: 328)); b.giu(2, CGPoint(x: 232, y: 328)); for i in 1...20 { b.muove(1, CGPoint(x: 160 - Double(i) * 3, y: 328)); b.muove(2, CGPoint(x: 232 + Double(i) * 3, y: 328)); b.passa(1.0/120) }; b.su(1); b.su(2); b.passa(0.12)
      let g = b.palco.fisica.cerchi[2]; b.tocca(CGPoint(x: 196.5 + g.x, y: 328 + g.y)); b.passa(1); ck("un tocco 0,12 s dopo il pizzico vale" + s, g.meta == 1); b.casa() }
    do { _ = b.palco.comando(.cerchi); b.passa(2.2); let g = b.palco.fisica.cerchi[1], h = b.palco.fisica.cerchi[3], c = CGPoint(x: 196.5 + g.x, y: 328 + g.y), k = CGPoint(x: 196.5 + h.x, y: 328 + h.y)
      b.giu(1, CGPoint(x: c.x - 15, y: c.y)); b.passa(0.02); b.giu(3, CGPoint(x: k.x - 15, y: k.y)); b.passa(0.03); b.giu(2, CGPoint(x: c.x + 15, y: c.y)); b.passa(0.02); b.giu(4, CGPoint(x: k.x + 15, y: k.y))
      for i in 1...24 { let e = Double(i) * 1.6; b.muove(1, CGPoint(x: c.x - 15 - e, y: c.y)); b.muove(2, CGPoint(x: c.x + 15 + e, y: c.y)); b.muove(3, CGPoint(x: k.x - 15 - e, y: k.y)); b.muove(4, CGPoint(x: k.x + 15 + e, y: k.y)); b.passa(1.0/120) }
      for id in 1...4 { b.su(id) }; b.passa(1); ck("due mani, due cerchi insieme" + s, g.meta == 1 && h.meta == 1 && b.aperte.isEmpty, "\(String(describing: g.meta)) \(String(describing: h.meta))"); ck("pulita due mani", b.pulita()); b.casa() }
    // dai bordi verso dentro: come conta iOS 18 e come conta iOS 27; anche il colpo svelto, arrivato in uno o due passi
    for (nuovo, calmo) in [(false, false), (false, true), (true, false), (true, true)] { IOS27 = nuovo; CALMO = calmo; let s = s + (nuovo ? " (iOS 27)" : " (iOS 18)") + (calmo ? " dito calmo" : "")
    for (lungo, passi) in [(80.0, 1), (45, 1), (45, 2), (30, 3), (120, 2)] {
      b.corsa(1, CGPoint(x: 391, y: 150), CGPoint(x: 391 - lungo, y: 153), passi: passi); ck("colpo svelto da destra, \(Int(lungo)) punti in \(passi)" + s, DIARIO.filter { $0 == "TAB ALTA" }.count == 1 && b.aperte.isEmpty); ck("pulita colpo", b.pulita()); b.casa()
      b.corsa(1, CGPoint(x: 2, y: 500), CGPoint(x: 2 + lungo, y: 503), passi: passi); ck("colpo svelto da sinistra, \(Int(lungo)) punti in \(passi)" + s, DIARIO.filter { $0 == "TAB BASSA" }.count == 1 && b.aperte.isEmpty); ck("pulita colpo 2", b.pulita()); b.casa() }
    for (da, a, chi) in [(CGPoint(x: 5, y: 500), CGPoint(x: 90, y: 505), "TAB BASSA"), (CGPoint(x: 50, y: 415), CGPoint(x: 130, y: 420), "TAB BASSA"), (CGPoint(x: 388, y: 160), CGPoint(x: 300, y: 165), "TAB ALTA")] {
      for passi in [2, 5, 12] { b.corsa(1, da, a, passi: passi); ck("bordo \(da) in \(passi)" + s, DIARIO.filter { $0 == chi }.count == 1 && b.aperte.isEmpty && !DIARIO.contains("scatto")); ck("pulita bordo", b.pulita()); b.casa() } }
    // un dito fermo sul bordo (la mano che regge il telefono): il tocco lontano su un cerchio vale lo stesso
    do { _ = b.palco.comando(.cerchi); b.passa(2.2); let g = b.palco.fisica.cerchi[2]; b.giu(7, CGPoint(x: 5, y: 320)); b.passa(1.5); b.tocca(CGPoint(x: 196.5 + g.x, y: 328 + g.y)); b.passa(0.3)
      ck("un dito fermo sul bordo e un tocco lontano: il cerchio si apre" + s, g.meta == 1 && b.aperte.isEmpty); b.su(7); ck("pulita dito fermo", b.pulita()); b.casa() }
    // il pollice storto (26 dic): dalle due fasce, fino a 53 gradi in su o in giù, la tab esce; oltre i 60 il gesto è della pagina
    for gradi in [-65.0, -53, -48, -40, 0, 40, 48, 53, 65] { for passi in [3, 8] { let u = gradi * .pi / 180, si = abs(gradi) < 60
      b.corsa(1, CGPoint(x: 388, y: 175), CGPoint(x: 388 - 90 * cos(u), y: 175 + 90 * sin(u)), passi: passi); ck("dal bordo destro a \(Int(gradi)) gradi in \(passi)" + s, DIARIO.contains("TAB ALTA") == si && b.aperte.isEmpty); ck("pulita gradi", b.pulita()); b.casa()
      b.corsa(1, CGPoint(x: 5, y: 500), CGPoint(x: 5 + 90 * cos(u), y: 500 + 90 * sin(u)), passi: passi); ck("dal bordo sinistro a \(Int(gradi)) gradi in \(passi)" + s, DIARIO.contains("TAB BASSA") == si && b.aperte.isEmpty); ck("pulita gradi 2", b.pulita()); b.casa() } }
    // con una sezione davanti (26 dic): PAGINE è spenta anche se la vista della sua fascia se ne va dopo; la 3V resta
    b.palco.libera(false); Regia.condivisa.pila?.davanti = 1
    b.corsa(1, CGPoint(x: 5, y: 500), CGPoint(x: 90, y: 505), passi: 5); ck("una sezione davanti, dal bordo sinistro: niente tab bassa" + s, DIARIO.isEmpty)
    b.corsa(1, CGPoint(x: 388, y: 160), CGPoint(x: 300, y: 165), passi: 5); ck("una sezione davanti, dal bordo destro in alto: la tab alta" + s, DIARIO == ["TAB ALTA"]); DIARIO = []
    // dai due bordi alla sezione accanto
    let giro = GiroFinto()
    func dalBordo(_ lato: Int, _ lungo: Double, _ passi: Int, gradi: Double = 0) { let x = lato > 0 ? 388.0 : 5, u = gradi * .pi / 180; b.corsa(1, CGPoint(x: x, y: 430), CGPoint(x: x - Double(lato) * lungo * cos(u), y: 430 + lungo * sin(u)), passi: passi) }
    for lato in [-1, 1] { let v = lato > 0 ? " da destra" : " da sinistra", vicina = lato > 0 ? 1 : 2
      for (lungo, passi) in [(60.0, 1), (120, 2), (150, 5), (200, 24)] { giro.daCapo(); dalBordo(lato, lungo, passi); b.passa(0.4); ck("la sezione accanto\(v), \(Int(lungo)) punti in \(passi)" + s, giro.davanti == vicina && giro.inizi == 1 && giro.modo == .normale) }
      giro.daCapo(); dalBordo(lato, 150, 6, gradi: 70); b.passa(0.4); ck("scorrere dal bordo non cambia sezione\(v)" + s, giro.davanti == 0 && giro.inizi == 0)
      giro.daCapo(); dalBordo(lato, 60, 90); b.passa(0.5); ck("poco e piano: la sezione resta\(v)" + s, giro.davanti == 0 && giro.modo == .normale); ck("parte da ferma\(v): \(giro.salto)" + s, giro.salto < 0.02)
      // in fretta: il secondo swipe si appoggia mentre la prima sezione si sta ancora posando
      for pausa in [0.1, 0.15, 0.2, 0.3, 0.6] { giro.daCapo(); dalBordo(lato, 170, 18); b.passa(pausa - 0.02); dalBordo(lato, 170, 18); b.passa(0.6); ck("due swipe svelti\(v), pausa \(pausa): due sezioni" + s, giro.davanti == (vicina * 2) % 3 && giro.inizi == 2 && giro.modo == .normale, "\(giro.davanti) \(giro.inizi)") }
      // un secondo dito sull'altro bordo mentre il primo trascina: non conta
      giro.daCapo(); let x = lato > 0 ? 388.0 : 5; b.giu(1, CGPoint(x: x, y: 430)); for i in 1...10 { b.muove(1, CGPoint(x: x - Double(lato * i) * 9, y: 430)); b.passa(1.0/120) }; b.giu(2, CGPoint(x: 393 - x, y: 500))
      for i in 1...10 { b.muove(1, CGPoint(x: x - Double(lato) * (90 + Double(i) * 9), y: 430)); b.muove(2, CGPoint(x: 393 - x + Double(lato * i) * 6, y: 500)); b.passa(1.0/120) }; b.su(2); b.su(1); b.passa(0.5); ck("il secondo dito sull'altro bordo non conta\(v)" + s, giro.davanti == vicina && giro.inizi == 1) }
    giro.orologio?.invalidate(); b.w.gesti.removeAll { $0.delegate === giro.lati }; Regia.condivisa.pila?.davanti = nil; b.palco.libera(true); b.casa()
    }; IOS27 = false; CALMO = false
    // BIOMETRICS aperto: dal bordo la sua ruota, veloce o piano
    for passi in [2, 4, 12] { _ = b.palco.comando(.apri("BIOMETRICS")); b.passa(2.5); DIARIO = []; let g = b.palco.fisica.cerchi[0]; let c = CGPoint(x: 196.5 + g.x, y: 328 + g.y)
      b.corsa(1, CGPoint(x: max(4, c.x - g.r * 0.75), y: c.y - 8), CGPoint(x: c.x + 20, y: c.y - g.r * 0.7), passi: passi); ck("ruota di BIOMETRICS in \(passi)" + s, !DIARIO.contains("TAB BASSA") && b.aperte.isEmpty, "r \(g.r) c \(c)"); ck("pulita bio", b.pulita()); b.casa() }
    // le pagine olografiche davanti
    PalcoIcone.pagineSopra = true; b.tocca(b.icona(8)); b.corsa(1, b.icona(8), CGPoint(x: 250, y: 200), passi: 10); ck("sotto la PILA niente" + s, b.aperte.isEmpty && DIARIO.isEmpty); PalcoIcone.pagineSopra = false; b.tocca(b.icona(8)); ck("tolta la PILA torna", b.aperte == [8]); b.casa()
    // la foto della chat davanti
    FotoOcchi.condivise.dallaChat = 1; b.tocca(b.icona(3)); b.corsa(1, CGPoint(x: 388, y: 160), CGPoint(x: 300, y: 165), passi: 6); b.corsa(1, CGPoint(x: 5, y: 500), CGPoint(x: 90, y: 505), passi: 6); ck("sotto la foto niente" + s, b.aperte.isEmpty && DIARIO.isEmpty); FotoOcchi.condivise.dallaChat = nil; b.casa()
    // dito perso e dito nuovo
    b.giu(1, b.icona(4)); b.passa(0.05); b.palco.libera(false); b.palco.libera(true); b.giu(2, b.icona(20)); b.passa(0.03); b.su(1); b.passa(0.03); b.su(2); b.passa(0.05); ck("il dito nuovo vale anche se il vecchio si alza dopo" + s, b.aperte == [20]); ck("pulita perso", b.pulita()); b.casa()
    // a voce con le pagine davanti, poi si libera
    PalcoIcone.pagineSopra = true; ck("a voce sotto la PILA: preso", b.palco.comando(.cerchi)); b.passa(0.3); PalcoIcone.pagineSopra = false; b.passa(1); ck("a voce dopo la PILA: i cerchi", b.palco.fisica.vista == 1); b.casa()
    // icona toccata mentre JARVIS lavora (rifiutata): il cerchio resta aperto
    let apri = b.palco.apri; b.palco.apri = { _ in }; _ = b.palco.comando(.apri("OPERATIONS")); b.passa(2.5); let g = b.palco.fisica.cerchi[1], q = b.palco.fisica.nelCerchio(g, 2); b.tocca(CGPoint(x: 196.5 + q.x, y: 328 + q.y)); b.passa(1); ck("rifiutata: il cerchio resta" + s, g.e == 1); b.palco.apri = apri; b.casa()
    // pizzico
    b.giu(1, CGPoint(x: 150, y: 300)); b.giu(2, CGPoint(x: 240, y: 360)); for i in 1...20 { b.muove(1, CGPoint(x: 150 - Double(i) * 4, y: 300 - Double(i) * 2)); b.muove(2, CGPoint(x: 240 + Double(i) * 4, y: 360 + Double(i) * 2)); b.passa(1.0/120) }; b.su(1); b.su(2); b.passa(1.5); ck("pizzico: i cerchi" + s, b.palco.fisica.vista == 1 && b.aperte.isEmpty && !DIARIO.contains("TAB BASSA")); ck("pulita pizzico", b.pulita()); b.casa()
    // pizzico che comincia col dito nella fascia di sinistra
    b.giu(1, CGPoint(x: 30, y: 470)); b.giu(2, CGPoint(x: 90, y: 430)); for i in 1...20 { b.muove(1, CGPoint(x: 30 + Double(i) * 1.2, y: 470 - Double(i) * 0.8)); b.muove(2, CGPoint(x: 90 - Double(i) * 1.2, y: 430 + Double(i) * 0.8)); b.passa(1.0/120) }; b.su(1); b.su(2); b.passa(1); ck("pizzico dalla fascia: niente tab" + s, !DIARIO.contains("TAB BASSA")); b.casa()
  }
  // la scimmia: 6.000 gesti a caso, con pagine che vanno e vengono
  var r = SystemRandomNumberGenerator(); var seme: UInt64 = 88172645463325252; func caso() -> Double { seme ^= seme << 13; seme ^= seme >> 7; seme ^= seme << 17; return Double(seme % 1_000_000) / 1_000_000 }; _ = r.next()
  var vivi: [Int: CGPoint] = [:], prossimo = 10, male = 0
  for n in 0..<60_000 { let c = caso()
    if c < 0.08, vivi.count < 4 { prossimo += 1; let p = CGPoint(x: caso() * 393, y: 100 + caso() * 520); vivi[prossimo] = p; b.giu(prossimo, p) }
    else if c < 0.8 { for (id, p) in vivi { let q = CGPoint(x: p.x + (caso() - 0.5) * 24, y: p.y + (caso() - 0.5) * 24); vivi[id] = q; b.muove(id, q) } }
    else if c < 0.86, let id = vivi.keys.sorted().first { vivi[id] = nil; b.su(id, cancella: caso() < 0.1) }
    else if c < 0.862 { PalcoIcone.pagineSopra.toggle() } else if c < 0.866 { b.palco.libera(caso() < 0.7) } else if c < 0.868 { b.palco.coperto = caso() < 0.3 } else if c < 0.87 { b.palco.chat = caso() < 0.2 } else if c < 0.874 { _ = b.palco.comando([.icone, .cerchi, .reattore, .apri("PERCEPTION"), .chiudi(nil), .vista][Int(caso() * 6)]) }
    b.passa(1.0/120)
    if n % 500 == 499 { for id in vivi.keys { b.su(id) }; vivi = [:]; if !b.pulita() { male += 1; if male < 4 { print("scimmia sporca", b.palco.dita, b.palco.tiene) } }; b.palco.coperto = false; b.palco.chat = false; PalcoIcone.pagineSopra = false; b.palco.libera(true); b.passa(4); if !b.palco.fisica.cerchi.allSatisfy({ $0.e == 0 || $0.e == 1 }) { male += 1; print("cerchi a metà") } } }
  ck("scimmia (\(male))", male == 0)
  // la scimmia zoppa: i fotogrammi arrivano a caso (due uguali, in ritardo, dopo una pausa lunga). Mai un numero non valido, mai un dito appeso
  var storti = 0, massimo = 0.0
  func storto() { let q = caso(); let d = q < 0.12 ? 0 : q < 0.6 ? 1.0/120 : q < 0.8 ? 1.0/60 : q < 0.9 ? 1.0/24 : q < 0.97 ? 0.25 : q < 0.995 ? 1.4 : 40
    OROLOGIO += d; massimo = max(massimo, d)
    for l in CADisplayLink.vivi { l.timestamp = OROLOGIO; l.targetTimestamp = OROLOGIO + (caso() < 0.1 ? 0 : 1.0/120); (l.chi as? Battibile)?.batte(l.sel, l) } }
  func finiti() -> Bool { let f = b.palco.fisica; return f.cerchi.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.r.isFinite && $0.e.isFinite && $0.giro.isFinite } && b.palco.ruota.giro.isFinite && b.palco.ruota.lente.isFinite && f.presenza.allSatisfy { $0.isFinite && $0 >= -0.001 && $0 <= 1.001 } && f.premeAlta.isFinite && f.premeBassa.isFinite && f.viaBassa.isFinite && abs(b.palco.ruota.giro) < 10_000 }
  for n in 0..<60_000 { let c = caso()
    if c < 0.08, vivi.count < 4 { prossimo += 1; let p = CGPoint(x: caso() * 393, y: 100 + caso() * 520); vivi[prossimo] = p; b.giu(prossimo, p) }
    else if c < 0.8 { for (id, p) in vivi { let q = CGPoint(x: p.x + (caso() - 0.5) * 60, y: p.y + (caso() - 0.5) * 60); vivi[id] = q; b.muove(id, q) } }
    else if c < 0.86, let id = vivi.keys.sorted().first { vivi[id] = nil; b.su(id, cancella: caso() < 0.1) }
    else if c < 0.862 { PalcoIcone.pagineSopra.toggle() } else if c < 0.866 { b.palco.libera(caso() < 0.7) } else if c < 0.874 { _ = b.palco.comando([.icone, .cerchi, .reattore, .apri("INTELLIGENCE"), .chiudi(nil), .vista][Int(caso() * 6)]) }
    storto(); if !finiti() { storti += 1 }
    if n % 500 == 499 { for id in vivi.keys { b.su(id) }; vivi = [:]; if !b.pulita() { storti += 1 }; PalcoIcone.pagineSopra = false; b.palco.libera(true); b.passa(4); if !b.palco.fisica.cerchi.allSatisfy({ $0.e == 0 || $0.e == 1 }) { storti += 1; print("cerchi a metà, zoppa") } } }
  ck("scimmia zoppa (\(storti) numeri o dita fuori posto, pausa più lunga \(massimo) s)", storti == 0)
  // 26 dic: una tab che cambia misura a tempo fermo (zoom, una riga in più, «apri» e «riduci»): il dito sulla parte nuova è suo, non delle icone o della
  // ruota lì sotto; e un'icona che torna scoperta risponde (visto col robot: la tab ingrandita, e il dito girava la ruota)
  for inverso in [false, true] { b.ordineInverso = inverso; let f = Filo.condiviso, g = Pagine.condivisa
    let coppie: [(nome: String, piccola: CGRect, grande: CGRect, alta: Bool)] = [
      (nome: "alta", piccola: CGRect(x: 176, y: 123, width: 212, height: 104), grande: CGRect(x: 92, y: 123, width: 296, height: 204), alta: true),
      (nome: "bassa", piccola: CGRect(x: 10, y: 425, width: 125, height: 40), grande: CGRect(x: 10, y: 350, width: 187, height: 225), alta: false)]
    for q in coppie { let scoperte = (0..<27).filter { q.grande.contains(b.icona($0)) && !q.piccola.contains(b.icona($0)) }
      ck("tab \(q.nome): icone da provare", scoperte.count >= 2, "\(scoperte.count)")
      for k in scoperte { for cresce in [true, false] { b.casa()
        func metti(_ r: CGRect, _ su: Bool) { if q.alta { f.visti = su ? [1] : []; f.rettScheda = r } else { g.su = su; g.rett = r } }
        metti(cresce ? q.piccola : q.grande, true); b.palco.sveglia(per: 0.8); b.passa(5); ck("tempo fermo", CADisplayLink.vivi.isEmpty)
        metti(cresce ? q.grande : q.piccola, true); b.aperte = []; DIARIO = []; b.tocca(b.icona(k)); b.passa(0.3)
        ck("tab \(q.nome) \(cresce ? "cresciuta" : "rimpicciolita"), icona \(k)", b.aperte == (cresce ? [] : [k])); ck("pulita tab", b.pulita())
        metti(.zero, false); b.palco.sveglia(per: 0.8); b.passa(1) } } } }
  // 28 dic: con la ruota in mano spariscono tutte e due le tab e tornano insieme; la bassa non diventa piccola. Dove stava, il dito è del palco; tornata, è suo
  for inverso in [false, true] { b.ordineInverso = inverso; let s = inverso ? " (ordine inverso)" : "", f = Filo.condiviso, g = Pagine.condivisa, T = TabDaParte.condivise
    let dove = CGRect(x: 10, y: 384, width: 125, height: 134)
    func aperte(_ si: Bool) { f.visti = si ? [1] : []; f.rettScheda = si ? CGRect(x: 176, y: 123, width: 212, height: 104) : .zero; g.su = si; g.rett = si ? dove : .zero; b.palco.sveglia(per: 0.8); b.passa(1) }
    func gira(_ da: Double, _ passi: Int) { func p(_ t: Double) -> CGPoint { CGPoint(x: 196.5 + 160 * cos(t), y: 328 + 160 * sin(t)) }; b.giu(1, p(da)); for i in 1...passi { b.muove(1, p(da - Double(i) * 0.03)); b.passa(1.0/120) } }
    b.casa(); aperte(true); f.ripartiti = 0; g.ripartiti = 0; ck("tab aperte, al loro posto" + s, T.alta == 0 && T.bassa == 0 && T.viaBassa == 0)
    gira(0.9, 20); b.passa(0.4); ck("ruota in mano: via tutte e due, mai piccola" + s, T.alta == 1 && T.viaBassa == 1 && T.bassa == 0, "\(T.alta) \(T.bassa) \(T.viaBassa)")
    b.su(1); b.passa(1.2); ck("lasciata, ancora accesa: ancora via" + s, T.alta == 1 && T.viaBassa == 1 && b.palco.ruota.vivo)
    let sotto = (0..<27).first { k in let t = b.palco.angoli[k] + b.palco.ruota.giro; return dove.contains(CGPoint(x: 196.5 + 160 * cos(t), y: 328 + 160 * sin(t))) }
    if let k = sotto { let t = b.palco.angoli[k] + b.palco.ruota.giro; b.aperte = []; b.tocca(CGPoint(x: 196.5 + 160 * cos(t), y: 328 + 160 * sin(t))); b.passa(0.1); ck("l'icona dove stava la bassa si apre" + s, b.aperte == [k], "\(k)") } else { ck("un'icona dove stava la bassa" + s, false) }
    b.palco.libera(true); b.passa(4); b.aperte = []; ck("tornate, i 10 secondi ripartono una volta sola" + s, f.ripartiti == 1 && g.ripartiti == 1, "\(f.ripartiti) \(g.ripartiti)"); ck("spenta: tornate tutte e due" + s, T.alta == 0 && T.viaBassa == 0 && T.bassa == 0 && !b.palco.ruota.vivo)
    if let k = (0..<27).first(where: { dove.contains(b.icona($0)) }) { b.tocca(b.icona(k)); b.passa(0.2); ck("tornata, il dito lì è suo" + s, b.aperte.isEmpty, "\(k)") }
    // sempre insieme, fotogramma per fotogramma
    var storte = 0; gira(0.9, 12); for _ in 0..<40 { b.passa(1.0/120); if T.alta != T.viaBassa || T.bassa != 0 { storte += 1 } }; b.su(1); for _ in 0..<600 { b.passa(1.0/120); if T.alta != T.viaBassa || T.bassa != 0 { storte += 1 } }; ck("le due tab vanno e tornano nello stesso istante" + s, storte == 0, "\(storte)")
    // i cerchi restano come prima: BIOMETRICS e INTELLIGENCE la fanno piccola, PERCEPTION toglie la alta
    for n in ["BIOMETRICS", "INTELLIGENCE", "PERCEPTION"] { _ = b.palco.comando(.apri(n)); b.passa(2.5); ck("\(n): come prima" + s, T.viaBassa == 0 && T.bassa == (n == "PERCEPTION" ? 0 : 1) && T.alta == (n == "PERCEPTION" ? 1 : 0), "\(T.alta) \(T.bassa) \(T.viaBassa)"); _ = b.palco.comando(.icone); b.passa(2) }
    ck("anche dopo i cerchi: la bassa due volte, la alta una (e le due della ruota)" + s, f.ripartiti == 3 && g.ripartiti == 4, "\(f.ripartiti) \(g.ripartiti)")
    // richiamata dal bordo con la ruota ancora accesa: chi arriva dopo vince, la ruota torna a posto (come il mockup)
    aperte(false); gira(0.9, 20); b.su(1); b.passa(0.5); ck("accesa" + s, b.palco.ruota.vivo); b.palco.ruotaAPosto(); aperte(true); ck("richiamata: la ruota torna a posto e le tab si vedono" + s, !b.palco.ruota.vivo && abs(b.palco.ruota.giro) < 0.001 && T.viaBassa == 0 && T.alta == 0)
    gira(0.9, 10); b.palco.ruotaAPosto(); ck("col dito sulla ruota non si spegne" + s, b.palco.ruota.vivo); b.su(1); b.passa(4); aperte(false); b.casa() }
  // 1 gen: lo swipe verso sinistra delle righe (Workshop) e dei messaggi (chat): comincia solo di lato. In su, in giù, in diagonale e a destra mai, se no iOS 27
  // ferma la pagina; conta il primo dito; sopra le foto che scorrono di lato no; dopo `reset` si riparte da dove il dito si appoggia. Come contano iOS 18 e iOS 27
  let pagina = UIScrollView(), riga = UIView(), fila = UIScrollView(), foto = UIView()
  pagina.contentSize = CGSize(width: 393, height: 2000); riga.superview = pagina; fila.contentSize = CGSize(width: 1080, height: 112); fila.superview = riga; foto.superview = fila
  for da27 in [false, true] { let s = da27 ? " (iOS 27)" : " (iOS 18)", g = DitoDiLato()
    func parte(_ da: CGPoint, _ di: CGPoint, passi: Int = 4, su: UIView? = nil, secondo: CGFloat? = nil) -> Bool {
      let d = UITouch(da); d.view = su ?? riga; g.reset(); g.tocchi = [d]; g.touchesBegan([d], with: UIEvent())
      if let k = secondo { let u = UITouch(CGPoint(x: da.x + k, y: da.y)); u.view = riga; g.touchesBegan([u], with: UIEvent()) }
      for i in 1...passi { let prima = d.p; d.p = CGPoint(x: da.x + di.x * CGFloat(i) / CGFloat(passi), y: da.y + di.y * CGFloat(i) / CGFloat(passi)); g.tr = da27 ? .zero : d.p - da; g.vel = CGPoint(x: (d.p.x - prima.x) * 120, y: (d.p.y - prima.y) * 120) }
      return g.gestureRecognizerShouldBegin(g) }
    for x in [40.0, 200, 330] { for y in [150.0, 400, 700] { let p = CGPoint(x: x, y: y)
      for l in [10.0, 18, 40, 110] { ck("di lato \(l)" + s, parte(p, CGPoint(x: -l, y: 0))); ck("di lato, un colpo solo \(l)" + s, parte(p, CGPoint(x: -l, y: 0), passi: 1)); ck("un po' storto \(l)" + s, parte(p, CGPoint(x: -l, y: l * 0.45)))
        for v in [-1.0, 1] { ck("in su o in giù \(l)" + s, !parte(p, CGPoint(x: 0, y: l * v))); ck("in su o in giù, un colpo solo \(l)" + s, !parte(p, CGPoint(x: 0, y: l * v), passi: 1)); ck("in giù, un po' a sinistra \(l)" + s, !parte(p, CGPoint(x: -l * 0.4, y: l * v))); ck("in diagonale \(l)" + s, !parte(p, CGPoint(x: -l, y: l * 0.6 * v))) }
        ck("a destra \(l)" + s, !parte(p, CGPoint(x: l, y: 0))) }
      ck("fermo" + s, !parte(p, .zero)); ck("secondo dito, la pagina scorre" + s, !parte(p, CGPoint(x: 0, y: 20), secondo: 120)); ck("secondo dito, di lato" + s, parte(p, CGPoint(x: -40, y: 0), secondo: -90))
      ck("sulle foto di una risposta" + s, !parte(p, CGPoint(x: -60, y: 0), su: foto)); ck("sulla riga, dentro la pagina" + s, parte(p, CGPoint(x: -60, y: 0), su: riga)) } } }
  // 1 gen: lo stesso gesto verso destra (la tab FILO mandata via: 2,5 volte più di lato) e da tutt'e due le parti (la mappa del Satellite, LiDAR)
  for (verso, rapporto) in [(-1.0, 2.0), (1, 2.5), (0, 1)] as [(CGFloat, CGFloat)] { for da27 in [false, true] { let g = DitoDiLato(verso: verso, rapporto: rapporto), s = " (verso \(Int(verso)), iOS \(da27 ? 27 : 18))"
    for l in [11.0, 20, 60, 150] { for gradi in stride(from: 1.0, to: 360, by: 7.5) { let a = gradi * .pi / 180, di = CGPoint(x: l * cos(a), y: l * sin(a)), p = CGPoint(x: 200, y: 400)
      let d = UITouch(p); d.view = riga; g.reset(); g.tocchi = [d]; g.touchesBegan([d], with: UIEvent()); d.p = CGPoint(x: p.x + di.x, y: p.y + di.y); g.tr = da27 ? .zero : di; g.vel = CGPoint(x: di.x * 120, y: di.y * 120)
      let deve = (verso == 0 || di.x * verso > 0) && abs(di.x) > abs(di.y) * rapporto
      ck("di lato dalla parte giusta, \(Int(gradi))° \(l)" + s, g.gestureRecognizerShouldBegin(g) == deve) } } } }

  // 1 gen: il dito su un ologramma dentro una pagina che scorre (DitoOlo con la ManoOlo vera): in su e in giù si tira fuori al primo movimento, così la pagina
  // scorre; di lato gira e alzato fermo sceglie, esattamente come il trascinamento di SwiftUI di prima (`vecchia`: gli stessi punti, a mano)
  do { let g = DitoOlo(), M = ManoOlo(), vecchia = ManoOlo(); var scelti = 0
    g.segue = { M.muove(inizio: $0, punto: $1) }; g.perso = { M.perde() }
    for m in [M, vecchia] { m.zona(200, 300, 30, 7); m.zona(90, 330, 20, 8) }
    func consegna() { if g.state == .ended, let p = M.lascia(inizio: g.partenza, punto: g.punto) { ck("il tocco è dov'è il dito", g.location(in: nil) == p); if M.tocca(p) != .niente { scelti += 1 } } }
    func finisce() { g.reset(); g.state = .possible }
    /// un dito: gli stati uno per uno; `come` 0 alzato, 1 annullato da iOS, 2 preso da un altro gesto (reset senza altro)
    func dito(_ da: CGPoint, _ di: CGPoint, passi: Int, come: Int = 0) -> [UIGestureRecognizer.State] {
      let d = UITouch(da); var stati: [UIGestureRecognizer.State] = []; g.touchesBegan([d], with: UIEvent())
      for i in 1...passi { d.p = CGPoint(x: da.x + di.x * CGFloat(i) / CGFloat(passi), y: da.y + di.y * CGFloat(i) / CGFloat(passi)); g.touchesMoved([d], with: UIEvent()); stati.append(g.state); if g.state == .failed { finisce(); return stati } }
      if come == 2 { finisce(); return stati }
      if come == 1 { g.touchesCancelled([d], with: UIEvent()) } else { g.touchesEnded([d], with: UIEvent()) }
      stati.append(g.state); consegna(); finisce(); return stati }
    func prima(_ da: CGPoint, _ di: CGPoint, passi: Int) { vecchia.muove(inizio: da, punto: da)
      for i in 1...passi { vecchia.muove(inizio: da, punto: CGPoint(x: da.x + di.x * CGFloat(i) / CGFloat(passi), y: da.y + di.y * CGFloat(i) / CGFloat(passi))) }
      if let p = vecchia.lascia(inizio: da, punto: CGPoint(x: da.x + di.x, y: da.y + di.y)) { _ = vecchia.tocca(p) } }
    for p in [CGPoint(x: 200, y: 300), CGPoint(x: 90, y: 330), CGPoint(x: 330, y: 420)] { for passi in [1, 2, 4, 20] { for l in [12.0, 40, 170, 300] { for gradi in stride(from: 2.5, to: 360, by: 7) {
      let u = gradi * .pi / 180, di = CGPoint(x: l * cos(u), y: l * sin(u)), lato = abs(di.x) > abs(di.y); let s0 = M.scelta; let st = dito(p, di, passi: passi); prima(p, di, passi: passi)
      ck("ologramma, \(Int(gradi))° \(Int(l)) punti in \(passi)", lato ? st.last == .ended && st.contains(.began) : (!st.contains(.began) && !st.contains(.changed) && st.last == .failed), "\(st)")
      ck("ologramma: gira come prima", abs(M.giro - vecchia.giro) < 1e-9 && abs(M.dx - vecchia.dx) < 1e-6, "\(M.giro) \(vecchia.giro)"); ck("ologramma: trascinare non sceglie", M.scelta == s0 && vecchia.scelta == s0); ck("ologramma: il dito è libero", !M.dito) } } } }
    // un tocco, anche subito dopo lo scorrere: sceglie, e di nuovo chiude
    M.scelta = nil; vecchia.scelta = nil
    for (k, di) in [CGPoint.zero, CGPoint(x: 3, y: 2), CGPoint(x: -5, y: 4), CGPoint(x: 1, y: 6)].enumerated() { _ = dito(CGPoint(x: 200, y: 300), CGPoint(x: 4, y: -200), passi: 5); let n = scelti; let st = dito(CGPoint(x: 200, y: 300), di, passi: 2)
      ck("ologramma: un tocco dopo lo scorrere \(k)", st.last == .ended && scelti == n + 1 && M.scelta == (k % 2 == 0 ? 7 : nil), "\(st) \(String(describing: M.scelta))") }
    // interrotto da iOS o preso da un altro gesto: il dito resta libero e quello dopo vale
    for come in [1, 2] { for di in [CGPoint(x: 60, y: 3), CGPoint(x: 2, y: 3)] { _ = dito(CGPoint(x: 200, y: 300), di, passi: 3, come: come); ck("ologramma: interrotto, libero", !M.dito); M.scelta = nil; _ = dito(CGPoint(x: 200, y: 300), .zero, passi: 1); ck("ologramma: il tocco dopo vale", M.scelta == 7) } }
    // il secondo dito non conta, e appoggiare il dito ferma lo slancio
    M.scelta = nil; do { let d = UITouch(CGPoint(x: 200, y: 300)), e = UITouch(CGPoint(x: 90, y: 330)); g.touchesBegan([d], with: UIEvent()); g.touchesBegan([e], with: UIEvent()); e.p = CGPoint(x: 90, y: 500); g.touchesMoved([e], with: UIEvent()); ck("ologramma: il secondo dito non conta", g.state == .possible); g.touchesEnded([d], with: UIEvent()); consegna(); finisce(); ck("ologramma: vale il primo", M.scelta == 7) }
    M.vel = 3; do { let d = UITouch(CGPoint(x: 200, y: 300)); g.touchesBegan([d], with: UIEvent()); ck("ologramma: appoggiato, lo slancio si ferma", M.vel == 0 && M.dito); g.touchesCancelled([d], with: UIEvent()); finisce(); ck("ologramma: libero", !M.dito) } }

  // 2 gen 2027: il rullo dei nomi è un menu
  let esito = rullo(b); tot += esito.tot; ko += esito.ko
  b.ordineInverso = false
  b.casa(); b.passa(4); ck("a riposo il tempo si ferma", CADisplayLink.vivi.isEmpty, "\(CADisplayLink.vivi.count)")
  print(ko == 0 ? "TUTTE VERDI" : "KO \(ko)", tot)
}
