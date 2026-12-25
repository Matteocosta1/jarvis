# il senso di sapere: dal solo richiamo si capisce se la risposta in memoria c'è? Domande con risposta contro domande mai dette (solo totali)
import sys, json, numpy as np; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/sonno')
from chiedi import chiedi
from domande import E
from misura import corpo
import voto as V
def tratti(b):
    r=chiedi({"solo_banco":True,**{k:v for k,v in b.items() if k in("messaggi","adesso","al_passato")},"organi":{"sonno":"a mano","tempo":True}}); assert r.get("righe") is not None,r
    c=r.get("candidati",[]); a=r.get("appunti") or []; f=lambda t:max([x["sem"] for x in c if x["tipo"]==t] or [0]); P=[x.get("peso_parole") or 0 for x in c]
    return {"forte":r["conti"]["banco_forte"],"miglior fatto":f("fatto"),"miglior conversazione":f("episodio"),"miglior appunto":max([x["voto"] for x in a] or [0]),"voto massimo":max([x["att"] for x in c]+[x["voto"] for x in a] or [0]),"parola rara trovata":max(P or [0]),"righe":len(r["righe"])}
si=[tratti(corpo(e,True)) for e in E if e["chiavi"]]; mie=[tratti(V.richiesta(e,"tutti")) for e in V.M]; no=[tratti(corpo(e,True)) for e in E if e["tipo"]=="mai dette"]; fuori=[tratti(corpo(e,True)) for e in E if e["tipo"]=="non serve"]
print(f"con risposta {len(si)}+{len(mie)}, mai dette {len(no)}, non serve {len(fuori)}")
def auc(x,y): return np.mean([(a>b)+.5*(a==b) for a in x for b in y])
for k in si[0]: 
    s=[t[k] for t in si]; m=[t[k] for t in mie]; n=[t[k] for t in no]; u=[t[k] for t in fuori]
    print(f"{k:24} medie: esame {np.mean(s):.3f}, mie {np.mean(m):.3f}, mai dette {np.mean(n):.3f}, non serve {np.mean(u):.3f} | distingue (0,5 = a caso, 1 = sempre): {auc(s+m,n):.2f}")
