# (q − media delle frasi) · (f − media dei fatti): si toglie quello che è comune a tutto e resta quello che lega QUELLA frase a QUEL ricordo. Serve alla classifica? E a separare i rumori?
import sys, re, json, numpy as np
from vettori import *
sys.path[:0]=['/home/claude/lab','/home/claude/lab/sonno','/home/claude/lab/esame']
from domande import E; from misura import norm; import analisi as an; from sklearn.metrics import roc_auc_score
Q=[k for k,t in enumerate(TIPO) if "QUERY" in t]; WQ=W[Q]; pos={k:j for j,k in enumerate(Q)}; qm=WQ.mean(0); fm=FV.mean(0); FN=[norm(t) for t in FT]
dom=[]
for e in E:
    k=PER.get(imp(e["domanda"])) if e["chiavi"] else None
    if k is None: continue
    g=[j for j,t in enumerate(FN) if any(re.search(c,t) for c in e["chiavi"])]
    if g: dom.append((pos[k],g))
def cos(a,B): return (B@a)/(np.linalg.norm(a)*np.linalg.norm(B,axis=1))
def punti(j,modo,a=1.0,b=1.0):
    q=WQ[j]
    if modo=="piena": return FV@q
    if modo=="centro": return (FV-b*fm)@(q-a*qm)
    if modo=="centro cos": return cos(q-a*qm,FV-b*fm)
def classifica(f):
    rk=[]
    for j,g in dom: s=f(j); o=np.argsort(-s); p=np.empty(len(o),int); p[o]=np.arange(len(o)); rk.append(min(p[g])+1)
    rk=np.array(rk); return [int((rk<=c).sum()) for c in (1,3,5,10,20)],round(float(np.mean(1/rk)),3)
R=json.load(open('/home/claude/lab/run/righe45.json')); G=[a for a in an.righe if not a["nota"] and a["c"] and a["c"]["tipo"]=="fatto" and a["v"] in (0,1) and a["c"]["id"] in FP]
y=np.array([a["v"] for a in G]); JQ={a["i"]:pos[PER[imp(R[a["i"]]["frase"])]] for a in G}
def separa(f):
    c={i:f(j) for i,j in JQ.items()}; z=np.array([c[a["i"]][FP[a["c"]["id"]]] for a in G]); return z,roc_auc_score(y,z)
for nome,f in (("com'è adesso",lambda j:punti(j,"piena")),("tolta la media",lambda j:punti(j,"centro")),("tolta la media, coseno",lambda j:punti(j,"centro cos")),("coseno, metà media",lambda j:punti(j,"centro cos",.5,.5)),("coseno, media fatti",lambda j:punti(j,"centro cos",0,1)),("coseno, media frasi",lambda j:punti(j,"centro cos",1,0)),
    ("somma piena + coseno",lambda j:punti(j,"piena")+0.15*punti(j,"centro cos"))):
    z,auc=separa(f); print(f"{nome:26} classifica {classifica(f)} | separa {auc:.3f}")
z,_=separa(lambda j:punti(j,"centro cos"))
for t in (0.05,0.10,0.15,0.18,0.20,0.22,0.25,0.28,0.30,0.35): print(f"   coseno centrato ≥ {t:.2f}: buoni {int(((z>=t)&(y==1)).sum())} su {int(y.sum())} · rumori {int(((z>=t)&(y==0)).sum())} su {int((y==0).sum())}")
