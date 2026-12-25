# domande sulle conversazioni che hanno anche una parte privata (la risposta sta nel riassunto che si può dire)
import sys, json, re; sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/run')
import voto as V
from chiedi import chiedi
from sq import sq
T=dict(sq("select id, regexp_replace(riassunto,'\\s+',' ','g') from clone_episodi where riservato is not null"))
D=[l.rstrip("\n").split("|") for l in open('/home/claude/lab/sonno/domande_private.txt') if l.strip()]
for d in D: assert any(re.search(k,T[int(d[0])]) for k in d[2:]),d
def ok(d,modo,minuti):
    b=V.richiesta({"mio":True,"domanda":d[1]},modo); m=b["messaggi"][-1]
    if minuti: b["messaggi"]=[{"role":"user","content":"Metti un po' di musica.","quando":m["quando"]-minuti*60000},{"role":"assistant","content":"Subito, Sir.","quando":m["quando"]-minuti*60000+8000},m]
    r=chiedi(b,9005 if modo=="JARVIS" else 9001); assert r.get("richieste") and r["valida"],(d,r.get("mancanti"),r.get("errore")); nu,tu,_,_=V.pezzi(r,d[1]); return any(re.search(k,V.norm(nu+"\n"+tu)) for k in d[2:])
for m in ("JARVIS","banco","tutti","clone"): print(f"{m:8} prima frase {sum(ok(d,m,0) for d in D):2} su {len(D)} | discorso iniziato {sum(ok(d,m,15) for d in D):2} su {len(D)}")
