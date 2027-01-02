# nelle 40 domande, com'è la richiesta vera del telefono: il fatto giusto è già davanti? JARVIS com'è e la copia con la sola memoria nuova. Gratis. Non stampa le domande
import sys,json,re,os; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo','/home/claude/lab/esame']; sys.argv=['x']
from telefono import telefono,chiedi; from misura import norm
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True,"svelto":True}
X=json.load(open('gen/memoria40.json')); S=json.load(open('chiavi/memoria40.json')); T={}; manca=0
def davanti(q,u):
    t="\n".join(b["text"] for b in q["system"][1:]); m=q["messages"]
    for z in m: t+="\n"+(z["content"] if isinstance(z["content"],str) else "\n".join(b.get("text") or "" for b in z["content"]))
    return norm(t.replace(u,""))
if __name__=="__main__":
    for x,s in zip(X,S):
        for v,o in (("base",{"banco":False}),("memoria",MEM)):
            r=chiedi(telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=True,secco=True,posto=False,passato=True),9005); manca+=len(r.get("mancanti") or [])
            q=next(z for z in r["richieste"] if z.get("stream")); t=davanti(q,x["messaggi"][-1]["content"]); t=t.lower() if s["vecchie"] else t
            T[v,x["n"]]=(sum(1 for k in s["chiavi"] if re.search(k,t))>=s["minimo"],len(t),str(q.get("thinking")),q["model"])
    sez=sorted({s["sezione"] for s in S})
    for v in ("base","memoria"): print(v,sum(T[v,x["n"]][0] for x in X),"su 40 |",{z:f"{sum(T[v,s['n']][0] for s in S if s['sezione']==z)}/{sum(s['sezione']==z for s in S)}" for z in sez},"| caratteri, media",round(sum(T[v,x["n"]][1] for x in X)/40),{T[v,x["n"]][2:] for x in X})
    print("solo la memoria nuova",sum(T["memoria",x["n"]][0] and not T["base",x["n"]][0] for x in X),"solo JARVIS",sum(T["base",x["n"]][0] and not T["memoria",x["n"]][0] for x in X),"| vettori che mancano",manca)
    json.dump({f"{v}|{n}":r[0] for (v,n),r in T.items()},open('peso/pronte40.json','w'))
