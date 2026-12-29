# dove stanno i segni della cache in una richiesta, e quanto pesa ogni pezzo
import sys,json; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo']
import conto as X
from telefono import *; from copione import K,FUORI
import random
def una(ep,k,org,porta=9005):
    c=next(c for c in X.C if c["ep"]==ep); F=c["frasi"]; x=F[k]; r=K[f"{ep}-{x['k']}"]
    g=giro(telefono(X.storia(ep,F,k)[-40:],x["t"],org,copione=["[ascolto, neutro] "+r["r"]]),porta); return [z for z in g["richieste"] if z.get("stream")][0]
if __name__=="__main__":
    ep=int(sys.argv[1]); k=int(sys.argv[2]); o={**TUTTO,**json.loads(sys.argv[3])} if len(sys.argv)>3 else {**TUTTO,"talamo":True}
    if len(sys.argv)>4: o=SPENTO
    z=una(ep,k,o); print(z["model"],z.get("thinking"),z.get("max_tokens"))
    for t,c,d in X.blocchi(z): print(f"{len(t)/d:8.0f} token  {(c or {}).get('ttl','5m') if c else '-':4s} {t[:90]!r}")
