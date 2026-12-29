import re,subprocess,os
# le prove del robot sul cielo, con la copia dell'app che sta nel banco
D="/tmp/controllo-banco/"; os.makedirs(D,exist_ok=True)
for f in os.listdir(D): os.remove(D+f)
B="/home/claude/tocco-dopo/Untitled Project/"; C=B+"Cielo/"
def main(s):
    out=[]
    for r in s.split("\n"):
        if re.match(r"(private |fileprivate )?(final )?(class|struct|enum) ",r) and "nonisolated" not in r: r="@MainActor "+r
        out.append(r)
    return "\n".join(out)
def ios(s):
    s=re.sub(r"^#if (DEBUG && )?os\(iOS\)","//",s,count=1); i=s.rindex("#endif"); s="import FoundationNetworking\n"+s[:i]+"//"+s[i+6:]
    return re.sub(r"#selector\(([^)]*\)?)\)",lambda m:'Selector("%s")'%m.group(1),s).replace("@objc ","")
for f in ["CieloConti","CieloParole","CieloVoce","CieloScena","CieloLuce","CieloOlogramma","CieloGrafica","CieloVista","CieloRegia","CieloPannello"]:
    s=open(C+f+".swift",encoding="utf-8").read()
    if "#if os(iOS)" in s: s=ios(s)
    open(D+f+".swift","w").write(main(s))
open(D+"ProveCielo.swift","w").write(main(ios(open(B+"ProveCielo.swift",encoding="utf-8").read())))
t=open("/home/claude/jarvis/Untitled Project/OcchiStark.swift",encoding="utf-8").read(); k=t.index("/// «Jarvis, mostra le etichette», «togli le etichette», «scansione olografica», «aggancia il bersaglio», «disattiva l'ologramma»,"); l=t.rindex("#endif")
open(D+"ComandoOcchi.swift","w").write("import SwiftUI\nimport UIKit\nimport Foundation\n"+main(t[k:l]))
for f in ["App.swift","Banco.swift"]: open(D+f,"w").write(open("/home/claude/cielo/finte/"+f).read())
c=["/opt/sw/usr/bin/swiftc","-swift-version","5","-D","DEBUG","-parse-as-library","-typecheck","-import-objc-header",C+"Cielo-Ponte.h","-I","/home/claude/cielo/finte/moduli","-enable-upcoming-feature","MemberImportVisibility",
   "-enable-upcoming-feature","InferSendableFromCaptures","-enable-upcoming-feature","GlobalActorIsolatedTypesUsability","-enable-upcoming-feature","DisableOutwardActorInference",
   "-Xfrontend","-warn-long-expression-type-checking=200"]+[D+f for f in sorted(os.listdir(D)) if f.endswith(".swift")]
r=subprocess.run(c,capture_output=True,text=True); t=(r.stdout+r.stderr).replace(D,"")
v=list(dict.fromkeys(x for x in t.split("\n") if re.search(r": (error|warning):",x)))
print("\n".join(v[:60]) or "nessun errore, nessun avviso"); print("righe",len(v)); open("/tmp/controllo-banco.txt","w").write(t)
