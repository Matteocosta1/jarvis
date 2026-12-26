# dal Mac e in vetrina l'organo 9 non deve allargare niente: resta la riga di JARVIS (solo oggi)
import sys; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/abitua','/home/claude/lab','/home/claude/lab/run']
import vero as V, re, json
from chiedi import chiedi
from sq import sq
k=[x[0] for x in V.rip if not x[2]][-1]; q=int(V.C[k][3]*1000)-1500
def blocco(disp,org): 
    r=chiedi({"a_secco":True,"adesso":q,"al_passato":True,"organi":org,"dispositivo":disp,"strumenti_client":[],"messaggi":[{"role":"user","content":V.FR,"quando":q}]},9001); x=next(x for x in r["richieste"] if x.get("stream")); t=" ".join(b.get("text","") for m in x["messages"] for b in (m["content"] if isinstance(m["content"],list) else [{"text":m["content"]}])); return (re.search(r"consigli già dati[^:]*:",t) or [None])[0], len(t)
A={**V.CLONE,"abitua":True}; print("iPhone",blocco("iphone",A)[0]); print("Mac   ",blocco("mac",A)[0],"| uguale senza organo:",blocco("mac",A)==blocco("mac",V.CLONE))
v=sq("select valore::text, aggiornato from jarvis_cache where chiave='modalita'"); sq("insert into jarvis_cache(chiave,valore,aggiornato) values ('modalita','{\"nome\":\"vetrina\"}', to_timestamp(%d)) on conflict (chiave) do update set valore=excluded.valore, aggiornato=excluded.aggiornato"%(q/1000-60))
print("vetrina",blocco("iphone",A)[0],"| uguale senza organo:",blocco("iphone",A)==blocco("iphone",V.CLONE))
if v: sq(f"update jarvis_cache set valore='{v[0][0]}'::jsonb, aggiornato='{v[0][1]}' where chiave='modalita'")
else: sq("delete from jarvis_cache where chiave='modalita'")
