// Le dodici scene del palco MARK XVI (icone, ruota, tuffo, cerchi, cerchio aperto, icone vive), disegnate dal codice VERO dell'app: vedi foto.sh
import Foundation
import SwiftUI
@main struct Banco { static func main() {
  func lista(_ n: String, _ q: Int) -> [String] { Array(repeating: n, count: q) }
  let gruppi: [String] = lista("BIOMETRICS", 6) + lista("OPERATIONS", 5) + lista("PERCEPTION", 5) + lista("ENGINEERING", 6) + lista("INTELLIGENCE", 5)
  let nomi = ["Diario","Confidente","Vitals","Sonno","Cuore","Trainer","Briefing","Meteo","Email","Messaggi","Spesa","Occhi","Cucina","Scanner","Shazam","Foto","Ricordi","Interprete","Browser","Serata","Telefono","LiDAR","Sentinella","Profiler","Wiretap","Satellite","Bea"]
  let inizio = 0.75 * Double.pi, fine = 2.25 * Double.pi, vuoto = 0.04 * 2 * Double.pi, utile = (fine - inizio) - vuoto * 3, passo = utile / 21
  var ang: [Double] = [], a = inizio
  for k in 0..<22 { if k > 0 && gruppi[k] != gruppi[k-1] { a += vuoto }; ang.append(a); a += passo }
  for j in 0..<5 { ang.append(2.5 * Double.pi + (Double(j) - 2) * passo) }
  var fig = FigurePalco()
  fig.disegni = nomi.map { n in Image(decorative: CGImage(30, 30) { g in _ = Vive.disegna(g, n, in: CGRect(x: 0, y: 0, width: 30, height: 30), t: 0, tinta: Tinta.c, righe: false) }, scale: 1) }
  fig.disco = Image(decorative: CGImage(34, 34) { g in DisegnoPalco.vetro(g, 17, 17, 15.2, 1) }, scale: 1)
  fig.cerchio = Image(decorative: CGImage(264, 264) { g in DisegnoPalco.vetroCerchio(g, 132, denso: false) }, scale: 1)
  fig.denso = Image(decorative: CGImage(264, 264) { g in DisegnoPalco.vetroCerchio(g, 132, denso: true) }, scale: 1)
  fig.numeri = Image(decorative: CGImage(240, 240) { g in DisegnoPalco.numeriGhiera(g, angoli: ang) }, scale: 1)
  let q: [GruppoAnello] = [GruppoAnello(nome: "BIOMETRICS", da: 0, a: 5), GruppoAnello(nome: "OPERATIONS", da: 6, a: 10), GruppoAnello(nome: "PERCEPTION", da: 11, a: 15), GruppoAnello(nome: "ENGINEERING", da: 16, a: 21), GruppoAnello(nome: "INTELLIGENCE", da: 22, a: 26)]
  var scene: [String] = [], ora = 100.0
  let f = FisicaCerchi(gruppi: gruppi, angoli: ang)
  func corri(_ s: Double) { for _ in 0..<Int((s * 120).rounded()) { ora += 1.0/120; _ = f.passo(1.0/120, ora) } }
  var s = StatoAnello()
  func scatta() { let r = Registro(), g = GraphicsContext(r); DisegnoPalco.disegnaAnello(g, f, s, gruppi: q, angoli: ang, passo: passo, figure: fig); DisegnoPalco.disegnaCerchi(g, f, giro: s.giro, angoli: ang, nomi: nomi, figure: fig, premuta: -1, ora: ora); scene.append(r.js) }
  corri(1); scatta()                                                    // 0 fermo
  s.giro = -Double.pi / 2 - ang[5]; s.scelta = 5; s.nata = true; s.ghiera = 1; s.gruppo = 0; scatta()     // 1 ruota ferma su Trainer
  s.nata = false; s.lente = 1; s.giro += 0.06; s.velocita = 5; s.onda = 0.8; scatta()                     // 2 mentre gira
  s = StatoAnello(); s.ghiera = 0.4; scatta()                                                            // 3 la ghiera cresce
  s = StatoAnello(); f.porta(fuori: false, ora); corri(0.2); scatta()                                     // 4 il tuffo
  f.porta(fuori: true, ora); corri(1); f.vai(1, ora); corri(0.12); scatta()                                // 5 verso i cerchi
  corri(1.2); scatta()                                                                                     // 6 i cerchi
  let p = f.cerchi[2]; f.tocca(cerchio: 2, ora); corri(0.14); scatta(); corri(1); scatta()                 // 7 si apre, 8 aperto
  let r = p.r * 0.66; _ = f.dito(giu: 5, p.x, p.y - r, ora); for i in 1...20 { let th = -Double.pi / 2 - Double(i) * 0.12; _ = f.dito(muove: 5, p.x + r * cos(th), p.y + r * sin(th), ora); corri(1.0/60) }; _ = f.dito(su: 5, ora); corri(1.3); scatta()   // 9 la scelta viva
  f.tocca(cerchio: 0, ora); corri(1); scatta()                                                             // 10 due aperti
  let foglio = Registro(); let G = GraphicsContext(foglio)
  for (i, n) in nomi.enumerated() { G.drawLayer { l in _ = Vive.disegna(l, n, in: CGRect(x: -190 + Double(i % 7) * 55, y: -110 + Double(i / 7) * 55, width: 50, height: 50), t: 0.62, tinta: Tinta.luce) } }
  scene.append(foglio.js)                                                                                  // 11 le vive
  try! "window.SCENE=[\(scene.joined(separator: ",\n"))]".write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
  print(scene.count, scene.map { $0.count / 1000 })
} }
