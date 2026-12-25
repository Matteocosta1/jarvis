# organo 5: quante cose cambiate si risolvono e quante righe «poi» aggiunge alle frasi vere, per manopole diverse
import sys, json; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path.insert(0,'/home/claude/lab/sonno')
import batteria as B
for pr in [json.loads(x) for x in ARG]:
    ok=0; car=0
    for c in B.C: t,mem=B.testo("seguito",B.base("seguito",pr,[{"role":"user","content":c[1],"quando":B.ora}]),c[1]); ok+=any(B.re.search(k,t.lower()) for k in c[2].split(";;"))
    n=0; righe=[]
    for i,f in enumerate(B.F):
        c=f["corpo"]; r=B.chiedi({"solo_banco":True,"adesso":c["prova_quando"],"al_passato":True,"messaggi":c["messaggi"],"organi":B.V.richiesta({"mio":True,"domanda":"x"},"seguito")["organi"],"banco_prova":pr}); s=r.get("seguiti",[]); n+=bool(s); righe+=[(i,x["vale"],x["sem"],x["testo"]) for x in s]
    q=0
    for d in B.M: r=B.chiedi({"solo_banco":True,"adesso":B.ora,"messaggi":[{"role":"user","content":d["domanda"]}],"organi":B.V.richiesta({"mio":True,"domanda":"x"},"seguito")["organi"],"banco_prova":pr}); q+=len(r.get("seguiti",[]))
    print(json.dumps(pr),"| cambiate",ok,"su",len(B.C),"| frasi vere con «poi»",n,"righe",len(righe),"| righe sulle 85 domande",q,flush=True)
    if "--testo" in ARG[-1:]: pass
json.dump(righe,open('/home/claude/lab/sonno/seguito_righe.json','w'),ensure_ascii=False)
