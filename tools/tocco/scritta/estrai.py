"""Tira fuori dal codice vero dell'app la scritta dell'avvio (iPhone e orologio) e ne fa un'app minuscola da filmare sul simulatore.
  python3 estrai.py <cartella del repository> <cartella dove scrivere>"""
import re, shutil, sys
R, D = sys.argv[1].rstrip("/") + "/", sys.argv[2].rstrip("/") + "/"
a=open(R+"Untitled Project/AvvioOlografico.swift",encoding="utf8").read(); c=open(R+"Untitled Project/ContentView 2.swift",encoding="utf8").read(); h=open(R+"Untitled Project/ChatAnimata.swift",encoding="utf8").read(); o=open(R+"JarvisOrologio Watch App/VistaOrologio 2.swift",encoding="utf8").read()
def blocco(s,inizio):
    i=s.index(inizio); k=s.index("{",i); n=0
    for j in range(k,len(s)):
        if s[j]=="{": n+=1
        elif s[j]=="}":
            n-=1
            if n==0: return s[i:j+1]
colpi=re.search(r"static let colpi: \[Double\] = \[(.*?)\]",h,re.S).group(1)
nomi=re.findall(r'\("[A-Z]+", "[^"]+", "([^"]+)", \{',blocco(c,"private var scorciatoie:"))+re.findall(r'\("[^"]+", "([^"]+)", \{',blocco(c,"private var intelligence:"))
print(len(nomi),nomi)
marca=re.search(r'static let marca\b[^=]*= "([^"]+)"',c); print("marca",marca and marca.group(1))
open(D+"iphone.swift","w",encoding="utf8").write('''import Foundation
import SwiftUI
extension Color { static let ciano = Color(red: 0.282, green: 0.886, blue: 0.91); static let tenue = Color(red: 0.30, green: 0.40, blue: 0.44) }
'''+blocco(a,"struct ScrittaAvvio: View")+f'''
enum Partitura {{ static let colpi: [Double] = [{re.sub(r"//.*","",colpi)}]; static let nomi: [String] = {str(nomi).replace("'",'"')}; static let marca = "{marca.group(1) if marca else 'MARK XVI'}" }}
''')
# orologio
sc=blocco(o,"private var scorciatoie: [(gruppo: String, icona: String, frase: String?)]")
open(D+"polso.swift","w",encoding="utf8").write('''import Foundation
import SwiftUI
enum TintaOrologio { static let ciano = Color(red: 0.282, green: 0.886, blue: 0.91) }
'''+blocco(o,"enum VoceAvvioPolso")+"\n"+blocco(o,"private struct TestaPolso: View").replace("private struct","struct")+"\n"+blocco(o,"enum AvvioOrologio {")+'''
@MainActor struct IconePolso {
'''+sc.replace("private var","var")+"\n"+blocco(o,"private func nomeScorciatoia").replace("private func","func")+"\n"+blocco(o,"private func nomeAvvio").replace("private func","func")+'''
    /// la riga di `accendi()`, com'è nel file
    func icone() -> [(nome: String, quando: Double)] {
        let v = AvvioOrologio.velocita
        let elenco = AvvioOrologio.ordine(scorciatoie.count).map { scorciatoie[$0] }
        let colpi = AvvioOrologio.colpi.map { $0 / v }
        precondition(colpi.count == elenco.count)
        var iconeAvvio: [(nome: String, quando: Double)] = []
        '''+re.search(r"iconeAvvio = zip.*",o).group(0)+'''
        return iconeAvvio
    }
}
''')
shutil.copy(R+"Untitled Project/PassiScritta.swift", D+"PassiScritta.swift")
