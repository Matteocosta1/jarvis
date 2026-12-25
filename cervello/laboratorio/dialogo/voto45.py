# sulle 45 frasi vere: quante righe di ricordi arrivano a Claude, quante c'entrano (etichette mie, lette una per una) e quante no. Uso: voto45.py ['{"manopola":valore}'] …  (col cancello acceso; «spento» = com'era)
import sys, json; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab','/home/claude/lab/sonno','/home/claude/lab/esame','/home/claude/lab/dialogo']
from chiedi import chiedi; from etichette import etichette; from soglie import RIL
E=etichette(); F=json.load(open('/home/claude/lab/dati/frasi45.json'))
EPS={(0,64),(3,96),(7,98),(9,86),(11,108),(12,130),(16,111),(17,131),(17,111),(20,107),(23,83),(24,83),(25,98),(25,106),(25,116),(32,85),(34,133),(34,124),(38,142),(41,119)}
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True}
def gira(org,prova,dettagli=False):
    s=dict(utili=0,regole=0,rumori=0,nuove=0,avvisi=0,conv=0,conv_si=0,car=0,car_conv=0); fuori=[]; nuove=[]
    for i,f in enumerate(F):
        c=f["corpo"]; r=chiedi({"solo_banco":True,"adesso":c["prova_quando"],"al_passato":True,"messaggi":c["messaggi"],"organi":{**O,**org},**({"banco_prova":prova} if prova else {})},9001)
        assert r.get("valida"),r
        for x in r["righe"]:
            v=E.get((i,x[:90]))
            if x.startswith("(nessun ricordo forte"): s["avvisi"]+=1; continue
            if v is None and x.startswith("(dalla conv"): v=next((RIL[k] for k in RIL if k[0]==i and k[1][:60]==x.split(") ",1)[1][:60]),None)
            s["utili" if v==1 else "regole" if v==2 else "rumori" if v==0 else "nuove"]+=1; s["car"]+=len(x)
            if v is None: nuove.append((i,x[:120]))
        ep=[k["id"] for k in r["candidati"] if k["tipo"]=="episodio" and k["dentro"]]; s["conv"]+=len(ep); s["conv_si"]+=sum((i,e) in EPS for e in ep); s["car_conv"]+=len(r["episodi"])
        fuori.append((i,{x[:90] for x in r["righe"]}))
    if dettagli:
        for i,viste in fuori:
            for (j,x),v in E.items():
                if j==i and v in (1,2) and x not in viste: print("   perso",i,F[i]["corpo"]["messaggi"][-1]["content"][:44],"←",x[:86])
        for n in nuove: print("   nuova",*n)
    return s
def riga(nome,s): n=s["utili"]+s["regole"]+s["rumori"]+s["nuove"]; print(f"{nome:58} righe {n:3}: servono {s['utili']+s['regole']:3} · no {s['rumori']:3} · da leggere {s['nuove']:2} | avvisi {s['avvisi']} | conversazioni {s['conv']:3}, servono {s['conv_si']:2} | caratteri a frase {(s['car']+s['car_conv'])/45:5.0f}",flush=True)
if __name__=="__main__":
    riga("spento",gira({},{}))
    for a in ARG or ["{}"]:
        det=a.startswith("+"); p=json.loads(a.lstrip("+")); riga("cancello "+(a if a!="{}" else ""),gira({"cancello":True},p,det))
