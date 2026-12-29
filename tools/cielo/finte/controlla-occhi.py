import re,subprocess,os
D="/tmp/controllo-occhi/"; os.makedirs(D,exist_ok=True)
for f in os.listdir(D): os.remove(D+f)
A="/home/claude/jarvis/Untitled Project/"; C=A+"Cielo/"
def main(s):
    out=[]
    for r in s.split("\n"):
        if re.match(r"(private |fileprivate )?(final )?(class|struct|enum) ",r) and "nonisolated" not in r: r="@MainActor "+r
        out.append(r)
    return "\n".join(out)
s=open(A+"Occhi.swift",encoding="utf-8").read()
i=s.index("enum OcchiAperti {"); j=s.index("// MARK: - Mirino da HUD")
testa="import SwiftUI\nimport UIKit\nimport Foundation\nimport Combine\n"
s=s[i:j]
a=s.index("    /// Lato massimo 1280 px (1024 nel giro)"); b=s.rindex("}\n")
s=s[:a]+"    nonisolated static func riduci(_ dati: Data, lato: Int = 1280) -> Data? { nil }\n}\n"
open(D+"Occhi.swift","w").write(testa+main(s))
t=open(A+"OcchiStark.swift",encoding="utf-8").read()
i=t.index("struct RigheOcchi: View {"); j=t.index("// MARK: - CERCA: il foglio che sale dal basso"); k=t.index("/// «Jarvis, mostra le etichette», «togli le etichette», «scansione olografica», «aggancia il bersaglio», «disattiva l'ologramma»,"); l=t.rindex("#endif")
open(D+"OcchiStark.swift","w").write(testa+main(t[i:j])+"\n"+main(t[k:l]))
for f in ["CieloConti","CieloParole","CieloVoce","CieloScena","CieloLuce","CieloOlogramma","CieloGrafica","CieloVista","CieloRegia","CieloPannello"]:
    s=open(C+f+".swift",encoding="utf-8").read()
    if "#if os(iOS)" in s:
        s=s.replace("#if os(iOS)","//",1); i=s.rindex("#endif"); s="import FoundationNetworking\n"+s[:i]+"//"+s[i+6:]
        s=re.sub(r"#selector\(([^)]*\)?)\)",lambda m:'Selector("%s")'%m.group(1),s).replace("@objc ","")
    open(D+f+".swift","w").write(main(s))
app=open("/home/claude/cielo/finte/App.swift").read()
app=re.sub(r"@MainActor struct RigheOcchi.*\n","",app)
open(D+"App.swift","w").write(app)
open(D+"AppOcchi.swift","w").write(open("/home/claude/cielo/finte/AppOcchi.swift").read())
c=["/opt/sw/usr/bin/swiftc","-swift-version","5","-parse-as-library","-typecheck","-import-objc-header",C+"Cielo-Ponte.h","-I","/home/claude/cielo/finte/moduli",
   "-enable-upcoming-feature","InferSendableFromCaptures","-enable-upcoming-feature","GlobalActorIsolatedTypesUsability","-enable-upcoming-feature","DisableOutwardActorInference",
   "-Xfrontend","-warn-long-expression-type-checking=300","-Xfrontend","-warn-long-function-bodies=1500"]+[D+f for f in sorted(os.listdir(D)) if f.endswith(".swift")]
r=subprocess.run(c,capture_output=True,text=True); t=(r.stdout+r.stderr).replace(D,"")
v=list(dict.fromkeys(x for x in t.split("\n") if re.search(r": (error|warning):",x)))
print("\n".join(v[:60]) or "nessun errore, nessun avviso"); print("righe",len(v)); open("/tmp/controllo-occhi.txt","w").write(t)
