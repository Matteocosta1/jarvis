# le regole di JARVIS su chi può sentire cosa valgono anche per gli organi nuovi: dal Mac niente dalle conversazioni, in vetrina niente parte privata
import sys, re; sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/run')
import voto as V
from chiedi import chiedi
from sq import sq
import json; fr=json.load(open('/home/claude/lab/sonno/privati.json'))["frasi"]   # le frasi vere restano nel laboratorio
vecchio=sq("select valore::text, aggiornato from jarvis_cache where chiave='modalita'")
def conta(disp):
    x=[0,0,0]
    for f in fr:
        b=V.richiesta({"mio":True,"domanda":f},"seguito"); b["dispositivo"]=disp; r=chiedi(b); assert r.get("richieste"),r; t=" ".join(str(m["content"]) for q in r["richieste"] for m in q["messages"]); x[0]+=t.count("(dalla conversazione del")+t.count("(poi, il "); x[1]+=t.count("[Conversazioni precedenti:"); x[2]+=t.count("[Riservato, solo tra voi due")
    return x
A=conta("iphone"); B=conta("mac"); sq("insert into jarvis_cache(chiave,valore,aggiornato) values ('modalita','{\"nome\":\"vetrina\"}','2026-12-20 19:30+01') on conflict (chiave) do update set valore=excluded.valore, aggiornato=excluded.aggiornato"); C=conta("iphone")
if vecchio: sq(f"update jarvis_cache set valore='{vecchio[0][0]}'::jsonb, aggiornato='{vecchio[0][1]}' where chiave='modalita'")
else: sq("delete from jarvis_cache where chiave='modalita'")
print("appunti, conversazioni, parti private | iPhone",A,"| Mac",B,"| vetrina",C); ok=B==[0,0,0] and C[2]==0 and A[0]>0 and A[2]>0; print("ok" if ok else "SBAGLIATO"); sys.exit(0 if ok else 1)
