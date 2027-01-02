"""Prende dal codice VERO dell'app il disegno del reattore com'era sul filo dello schermo (ReattoreHUD e AnelliHUD) e ne fa un file che si compila su Linux
con la SwiftUI finta. Se un pezzo cambia nome si ferma, così la prova non confronta mai una cosa vecchia."""
import re, sys
repo, fuori = sys.argv[1], sys.argv[2]
hud = open(repo + "/ReattoreHUD.swift", encoding="utf-8").read()
cv = open(repo + "/Untitled Project/ContentView 2.swift", encoding="utf-8").read()

def pezzo(s, da, a):
    i = s.index(da); j = s.index(a, i); return s[i:j]

angoli = pezzo(hud, "    private struct Angolo", "    var body: some View")
colore = pezzo(hud, "    private func colore(_ mix", "    // MARK: Disegno")
disegna = pezzo(hud, "    private func disegna(_ gc", "/// Lo sfondo di JARVIS").rstrip()
assert disegna.endswith("}"); disegna = disegna[:-1]                          # la graffa che chiude la struct
tinte = "\n".join(re.findall(r"    private static let (?:azzurro|arancio) = .*", hud))
anelli = pezzo(cv, "struct AnelliHUD: View", "struct EtichetteGhiera")
tela = anelli[anelli.index("Canvas { gc, size in") + len("Canvas { gc, size in"):anelli.index("            .animation(.easeInOut(duration: 0.8), value: caldo)")].rstrip()
assert tela.endswith("}"); tela = tela[:-1]
open(fuori, "w", encoding="utf-8").write(f"""import Foundation
import SwiftUI
enum Fase {{ case attesa, ascolto, elaboro, parlo }}
struct Volume: Sendable {{ nonisolated(unsafe) static var voce = Volume(); var v = 0.0, e = 0.0; func leggi() -> (voce: Double, energia: Double) {{ (voce: v, energia: e) }} }}
struct Giri: Sendable {{ nonisolated(unsafe) static var reattore = Giri(); var tv = 0.0; func avanza(_ o: Double) -> Double {{ tv }} }}
extension Color {{ static let ciano = Color(red: 0.282, green: 0.886, blue: 0.91); static let orange = Color(red: 1, green: 0.624, blue: 0.039) }}
struct Reattore {{
    let fase: Fase
{tinte}
{angoli}
{colore}
{disegna.replace('private func disegna', 'func disegna')}
}}
struct AnelliVeri {{
    let fase: Fase
    func disegna(_ gc: GraphicsContext, _ size: CGSize, t: Double) {{
        let caldo = fase == .elaboro || fase == .parlo
        let fretta: Double = fase == .elaboro ? 2.2 : (fase == .ascolto ? 1.4 : 1)
{tela}
    }}
}}
""")
print("preso", len(disegna), len(tela))
