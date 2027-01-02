# nella prova vera: le domande che JARVIS ha sbagliato avendo cercato, la ricerca nuova le avrebbe trovate? (con le parole della domanda, nella memoria di allora). Gratis, non stampa le domande
import sys,json,re,os; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo','/home/claude/lab/esame']; sys.argv=['x']
from telefono import telefono,chiedi; from misura import norm; from collections import Counter
X={x["n"]:x for x in json.load(open('gen/memoria40.json'))}; S={s["n"]:s for s in json.load(open('chiavi/memoria40.json'))}
J=json.load(open('run/m40/giudizi.json')); B=json.load(open('run/m40/busta.json')); R={e:J[r] for r,e in B.items()}; D=json.load(open('run/m40/esiti.json')); az={}
for g in D['giri']:
    for e in g['eventi']:
        if e.get('t')=='fine': az.setdefault(g['e'],[]); az[g['e']]+=e.get('azioni') or []
fuori=[n for n in S if R["base|"+n]["chiusa"] or R["memoria|"+n]["chiusa"]]; V=[n for n in S if n not in fuori]
def ok(n,t): s=S[n]; t=t.lower() if s["vecchie"] else t; return sum(1 for k in s["chiavi"] if re.search(k,t))>=s["minimo"]
manca=0; T={}
for n in V:
    x=X[n]; u=x["messaggi"][-1]["content"]
    for nome,o in (("vecchia",{"banco":False}),("nuova",{"banco":False,"ricerca":True})):
        r=chiedi({"strumento":"conversazioni_cerca","dati":{"cerca":u[:200]},"adesso":x["adesso"],"al_passato":True,"a_secco":True,"organi":o},9007); manca+=len(r.get("mancanti") or []); T[nome,n]=ok(n,norm(json.dumps(r.get("esito"),ensure_ascii=False)))
g=lambda n:R["base|"+n]["giusta"]; c=lambda n:"conversazioni_cerca" in az["base|"+n]; q=lambda n:bool(az["base|"+n])
print("valide",len(V),"| JARVIS giuste",sum(map(g,V)),"| ha cercato",sum(map(q,V)),"| fra le conversazioni",sum(map(c,V)),"| vettori che mancano",manca)
W=[n for n in V if not g(n)]; print("sbagliate",len(W),"· di queste ha cercato in",sum(map(q,W)),"· fra le conversazioni in",sum(map(c,W)),"· la ricerca nuova (parole della domanda) trova la risposta in",sum(T["nuova",n] for n in W),"· fra quelle dove ha cercato fra le conversazioni",sum(T["nuova",n] for n in W if c(n)),"· la vecchia",sum(T["vecchia",n] for n in W))
print("sulle",len(V),"lo strumento trova: vecchio",sum(T["vecchia",n] for n in V),"nuovo",sum(T["nuova",n] for n in V))
