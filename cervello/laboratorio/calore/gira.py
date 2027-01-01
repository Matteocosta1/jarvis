# le frasi vere (320 delle conversazioni, 30+24+24 delle prove, 15 dal vivo) su una porta: salva che cosa Claude legge accanto a ogni frase, e i vettori che mancano. Gratis
#   gira.py porta uscita.json [vere,prove,vivo]
import sys,json,re; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo','/home/claude/lab/run']
PQ=int(sys.argv[1]); USC=sys.argv[2]; COSA=(sys.argv[3] if len(sys.argv)>3 else "vere,prove,vivo").split(","); sys.argv=["x"]
import contextlib,io
from conto import *
O={}; MAN=[]
def metti(k,f,r):
    for m in r.get("mancanti") or []:
        if m["testo"] not in MAN: MAN.append(m["testo"])
    O[k]={"f":f,"davanti":vic(r)}
def vic(r):
    q=next(z for z in r["richieste"] if z.get("stream")); u=q["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); i=u.rfind("\n[Contesto:"); return u[i+1:] if i>=0 else u
if "vere" in COSA:
    sq("delete from clone_dialogo where id>=(select coalesce(max(id),0)+1 from clone_dialogo)")
    for c in C:
        for k,x in enumerate(c["frasi"]):
            nn=f"{c['ep']}-{x['k']}"
            if nn in FUORI: continue
            metti(nn,x["f"],giro(telefono(storia(c["ep"],c["frasi"],k)[-40:],x["t"],TUTTO,nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),copione=[K[nn]["r"]],modo=True),PQ))
if "prove" in COSA:
    sys.path[:0]=['/home/claude/lab/dialogo']
    for g in ("gen/tutto30.json","gen/giro2.json","gen/prova24.json"):
        for x in json.load(open('/home/claude/lab/'+g)):
            S=[{"role":m["role"],"content":m["content"],"quando":m["quando"]} for m in x["messaggi"]]
            metti("p:"+x["n"],S[-1]["content"],chiedi(telefono(S[-40:],S[-1]["quando"],TUTTO,nome=len(S)==1,secco=True,modo=True),PQ))
if "vivo" in COSA:
    sys.argv=["x",str(PQ),"tutto","/dev/null"]; sys.path[:0]=['/home/claude/lab/calore']
    import vivo15
    for k,i,m in vivo15.frasi(): metti(f"v:{k}",m["content"],vivo15.una(i))
json.dump({"frasi":O,"mancanti":MAN},open(USC,"w"),ensure_ascii=False,indent=1); print(PQ,len(O),"frasi, mancanti",len(MAN),"| caratteri medi",round(sum(len(x["davanti"]) for x in O.values())/len(O)))
