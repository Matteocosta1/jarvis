# le tre novità accese da sole su JARVIS com'è oggi (nessun organo del clone): cambia solo quello che deve cambiare?
import sys,json; sys.path[:0]=['/home/claude/lab','/home/claude/lab/dialogo']
from chiedi import chiedi; import prova30 as P
X=json.load(open('gen/giro2.json')); J={"banco":False}
def r(x,o,p=9001):
    c=P.corpo(x,None); c["organi"]=o; return next(q for q in chiedi({**c,"a_secco":True},p)["richieste"] if q.get("stream"))
S=lambda x:json.dumps(x,sort_keys=True,ensure_ascii=False)
def senza(q,*k): return {a:b for a,b in q.items() if a not in k}
def ttl(q): return json.loads(S(q).replace(', "ttl": "1h"','').replace('"ttl": "1h", ',''))
u=lambda q:"\n".join(b.get("text","") for b in q["messages"][-1]["content"]) if isinstance(q["messages"][-1]["content"],list) else q["messages"][-1]["content"]
c=dict(puro=0,cinque=0,svelto=0,mod56=0,corte_sist=0,corte_solo_schede=0,schede=0)
for x in X:
    b=r(x,J); c["puro"]+=S(b)==S(r(x,J,9003)); c["cinque"]+=S(ttl(b))==S(r(x,{**J,"cinque":True}))
    s=r(x,{**J,"svelto":True}); c["svelto"]+=S(senza(s,"thinking"))==S(senza(b,"thinking")); 
    m=r(x,{**J,"sonnet56":True}); c["mod56"]+=S(senza(m,"model"))==S(senza(b,"model")) and m["model"]=="claude-sonnet-5-6"
    k=r(x,{**J,"corte":True}); c["corte_sist"]+=len(k["system"][0]["text"])<30000; import re
    c["corte_solo_schede"]+=re.sub(r"\n?\[Regole · .*?\](?=\n|$)","",u(k),flags=re.S)==u(b); c["schede"]+="[Regole · " in u(k)
print("su",len(X),c)
