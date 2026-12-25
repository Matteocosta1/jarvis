# l'indice delle frasi: quante risposte e quante conversazioni inutili sulle frasi vere, per soglie diverse
import sys, json; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path.insert(0,'/home/claude/lab/sonno')
import batteria as B
def lista(o,pr):
    out=[]
    for f in B.F:
        c=f["corpo"]; b=B.chiedi({"solo_banco":True,"adesso":c["prova_quando"],"al_passato":True,"messaggi":c["messaggi"],"organi":o,"banco_prova":pr}); out.append({(x["riga"] if isinstance(x,dict) else str(x))[:60] for x in (b.get("lista") or [])})
    return out
base=lista(B.V.richiesta({"mio":True,"domanda":"x"},"seguito")["organi"],{})
for pr in [json.loads(x) for x in ARG]:
    for modo in ("tutto","gratis"):
        r,car,_=B.fa(modo,pr); L=lista(B.V.richiesta({"mio":True,"domanda":"x"},modo)["organi"],pr)
        print(json.dumps(pr),f"{modo:7}","in tutto",sum(B.fa.ultimo),"| conv",r["conv"][0],"dopo",r["conv dopo"][0],"seguiti",r["seguiti"][0],"storpiati",r["storpiati"][0],"cambio",r["cambio"][0],"esame",r["esame"][0],"| conversazioni in più sulle frasi vere",sum(len(a-b) for a,b in zip(L,base)),"| caratteri",round(car),flush=True)
