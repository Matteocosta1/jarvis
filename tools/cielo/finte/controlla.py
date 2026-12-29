import re,subprocess,sys,os
S="/home/claude/cielo/swift/" if len(sys.argv)<2 else sys.argv[1]
D="/tmp/controllo-cielo/"; os.makedirs(D,exist_ok=True)
for f in os.listdir(D): os.remove(D+f)
puri=["CieloConti","CieloParole","CieloVoce","CieloScena","CieloLuce","CieloOlogramma"]; ios=["CieloGrafica","CieloVista","CieloRegia","CieloPannello"]
out=[]
for f in puri+ios:
    s=open(S+f+".swift",encoding="utf-8").read()
    if f in ios:
        if "#if os(iOS)" in s: s=s.replace("#if os(iOS)","//",1); i=s.rindex("#endif"); s=s[:i]+"//"+s[i+6:]
        s=re.sub(r"#selector\(([^)]*\)?)\)",lambda m:'Selector("%s")'%m.group(1),s); s=s.replace("@objc ","")
    # isolamento di default dell'app: MainActor su quello che non dice altro
    if f in ios: s="import FoundationNetworking\n"+s
    righe=[]
    for r in s.split("\n"):
        if re.match(r"(private |fileprivate |public |open )?(final )?(class|struct|enum|protocol|extension|func|let|var) ",r) and "nonisolated" not in r:
            if not (r.startswith("extension ") ): r="@MainActor "+r
        righe.append(r)
    open(D+f+".swift","w",encoding="utf-8").write("\n".join(righe)); out.append(D+f+".swift")
cmd=["/opt/sw/usr/bin/swiftc","-swift-version","5","-parse-as-library","-typecheck","-import-objc-header",S+"Cielo-Ponte.h","-I","/home/claude/cielo/finte/moduli",
 "-enable-upcoming-feature","MemberImportVisibility","-enable-upcoming-feature","InferSendableFromCaptures","-enable-upcoming-feature","GlobalActorIsolatedTypesUsability","-enable-upcoming-feature","DisableOutwardActorInference",
 "-Xfrontend","-warn-long-expression-type-checking=150","-Xfrontend","-warn-long-function-bodies=400",
 "/home/claude/cielo/finte/App.swift"]+out
r=subprocess.run(cmd,capture_output=True,text=True)
t=(r.stdout+r.stderr).replace(D,"")
v=[x for x in t.split("\n") if re.search(r": (error|warning):",x)]
print("\n".join(dict.fromkeys(v)) or "nessun errore, nessun avviso"); print("righe",len(v))
open("/tmp/controllo-cielo.txt","w").write(t)
