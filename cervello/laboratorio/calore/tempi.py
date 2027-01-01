# quanto ci mette il banco prima di parlare, sulle frasi vere: versione pubblicata contro nuova, alternate. Gratis (i vettori ci sono già: il tempo di Google è uguale per tutti e due)
import sys,json,statistics as st; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo','/home/claude/lab/run']
import time
from conto import *
from chiedi import chiedi
T={9007:[],9005:[]}; W={9007:[],9005:[]}; n=0
for c in C:
    for k,x in enumerate(c["frasi"]):
        nn=f"{c['ep']}-{x['k']}"
        if nn in FUORI: continue
        t=telefono(storia(c["ep"],c["frasi"],k)[-40:],x["t"],TUTTO,nome=k==0,secco=True,modo=True); n+=1
        for p in ((9007,9005) if n%2 else (9005,9007)):
            a=time.time(); r=chiedi(t,p); W[p].append((time.time()-a)*1000); 
            m=next((e for e in (json.loads(z) if isinstance(z,str) else z for z in r.get("eventi",[])) if e.get("t")=="fine"),{}); q=(m.get("conti") or m.get("tempi") or {}); 
            if isinstance(q,dict) and "banco_ms" in q: T[p].append(q["banco_ms"])
for p in T:
    w=sorted(W[p]); print(p,"richiesta intera a vuoto: media",round(st.mean(w)),"ms, mediana",round(st.median(w)),", 95%",round(w[int(len(w)*.95)]),"|",len(w),"frasi", "| banco",(round(st.mean(T[p])) if T[p] else "-"))
