# i fatti «vicini a tutto» (hubness): togliendo a ognuno la sua vicinanza media, il ricordo giusto sale? Domande con una risposta dentro un fatto (chiavi), e le etichette delle 45 frasi vere
import sys, re, json, numpy as np
import vettori as v; from vettori import *
sys.path[:0]=['/home/claude/lab','/home/claude/lab/sonno','/home/claude/lab/esame']
from domande import E; from misura import norm
import analisi as an
Q=[k for k,t in enumerate(TIPO) if "QUERY" in t]; X=W[Q]@FV.T; mu=X.mean(0); n_q=len(Q); pos={k:j for j,k in enumerate(Q)}
FN=[norm(t) for t in FT]
dom=[]
for e in E:
    if not e["chiavi"]: continue
    k=PER.get(imp(e["domanda"])); 
    if k is None: continue
    g=[j for j,t in enumerate(FN) if any(re.search(c,t) for c in e["chiavi"])]
    if g: dom.append((k,g,e["meta"]))
print("domande dell'esame con la risposta in un fatto:",len(dom))
D=FV@FV.T; np.fill_diagonal(D,np.nan); md=np.nanmean(D,0)
def prova(nome,corr):
    r=[]
    for k,g,_ in dom:
        s=X[pos[k]]; m=(mu*n_q-s)/(n_q-1) if corr=="frasi" else md if corr=="fatti" else None
        r.append((s,m,g))
    out=[]
    for lam in (0,0.25,0.5,0.75,1.0,1.25,1.5):
        rk=[]
        for s,m,g in r:
            z=s if m is None else s-lam*(m-m.mean()); o=np.argsort(-z); p=np.empty(len(o),int); p[o]=np.arange(len(o)); rk.append(min(p[g])+1)
        rk=np.array(rk); out.append((lam,[(rk<=c).sum() for c in (1,3,5,10,20)],round(np.mean(1/rk),3)))
        if m is None: break
    print(nome); [print("   λ",l,"entro 1/3/5/10/20:",h,"mrr",m) for l,h,m in out]
prova("com'è adesso",None); prova("meno la vicinanza media alle frasi","frasi"); prova("meno la vicinanza media agli altri fatti","fatti")
# le 45 frasi vere: quanto si separano i ricordi che c'entrano dai rumori
from sklearn.metrics import roc_auc_score
R=json.load(open('/home/claude/lab/run/righe45.json')); G=[a for a in an.righe if not a["nota"] and a["c"] and a["c"]["tipo"]=="fatto" and a["v"] in (0,1) and a["c"]["id"] in FP]
y=[a["v"] for a in G]; s0=np.array([X[pos[PER[imp(R[a["i"]]["frase"])]],FP[a["c"]["id"]]] for a in G]); m=np.array([mu[FP[a["c"]["id"]]] for a in G]); mq={i:X[pos[PER[imp(R[i]["frase"])]]].mean() for i in {a["i"] for a in G}}; q0=np.array([mq[a["i"]] for a in G]); sd=np.array([X[pos[PER[imp(R[a["i"]]["frase"])]]].std() for a in G]); mx=np.array([X[pos[PER[imp(R[a["i"]]["frase"])]]].max() for a in G])
print("righe etichettate",len(G),"buone",sum(y))
for nome,z in (("somiglianza",s0),("meno la media del fatto",s0-m),("meno la media della frase",s0-q0),("meno tutte e due",s0-m-q0),("tutte e due, in deviazioni",(s0-m-q0)/sd),("distanza dal migliore",s0-mx),("attivazione",np.array([a["c"]["att"] for a in G]))): print(f"   {nome:28} separa {roc_auc_score(y,z):.3f}")
