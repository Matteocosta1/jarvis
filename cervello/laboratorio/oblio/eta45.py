# organo 12: fra i ricordi che escono sulle 45 frasi vere, quelli vecchi c'entrano meno di quelli freschi, a parità di somiglianza?
import json,sys,re,numpy as np; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/sonno','/home/claude/lab/esame','/home/claude/lab/dialogo']; from sq import sq; from etichette import etichette
n=lambda t: re.sub(r"\s+"," ",str(t)).strip(); E=etichette(); R=json.load(open('run/righe45_base.json')); G=json.load(open('dati/frasi45.json'))
P={n(t)[:50]:(d,"fatto",i,u) for i,t,d,u in sq("select m.id,fatto,creata,coalesce(usi_lui,0)*2+coalesce(usi_jarvis,0) from clone_memoria m left join clone_memoria_uso u on u.id_fatto=m.id where id>0 and id<1000000")}; P.update({n(t)[:50]:(d,"appunto",i,p) for i,t,d,p in sq("select id,testo,quando,peso from clone_notte where stato='valido'")})
D=[]
for x in R:
    q=G[x["i"]]["corpo"]["prova_quando"]/1000; C={n(c["testo"]).rstrip("…")[:50]:c for c in x["candidati"]}
    for r in x["righe"]:
        if ") " not in r or r.startswith("(nessun"): continue
        t=n(r.split(") ",1)[1]); p=P.get(t[:50]); v=E.get((x["i"],r[:90])); c=C.get(t[:50])
        if p and v is not None: D.append(((q-p[0].timestamp())/86400,v>0,p[1],c["sem"] if c else None,p[3],t[:60]))
D=[d for d in D if d[0]>0]; print("righe con data",len(D),"utili",sum(d[1] for d in D))
for a,b in ((0,1),(1,3),(3,7),(7,14),(14,30),(30,90)):
    L=[d for d in D if a<=d[0]<b]; print(f"  {a}-{b} giorni: {sum(d[1] for d in L)} utili su {len(L)}"+(f" ({100*sum(d[1] for d in L)/len(L):.0f} %)" if L else ""))
F=[d for d in D if d[3]]; X=np.array([[1,(d[3]-.68)/.05,np.log(max(d[0],.05))-1.5] for d in F]); y=np.array([d[1] for d in F],float); w=np.zeros(3)
for _ in range(60):
    p=1/(1+np.exp(-X@w)); W=p*(1-p); H=X.T@(X*W[:,None])+np.eye(3)*1e-6; w+=np.linalg.solve(H,X.T@(y-p))
se=np.sqrt(np.diag(np.linalg.inv(H))); print("quanto pesa: somiglianza (ogni 0,05)",w[1].round(2),"±",se[1].round(2),"| età (ogni volta che si moltiplica per 2,7)",w[2].round(2),"±",se[2].round(2)); print("in punti di somiglianza, da 1 settimana a 2 anni:",round(w[2]/w[1]*.05*np.log(104),3))
