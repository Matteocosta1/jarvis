# senza ricordi finti: quanto spesso una conversazione vera qualsiasi batterebbe quella giusta, e quindi cosa succede con dieci volte tante
from pezzi import *
import cresci as G
from math import exp, factorial
from collections import Counter
QV=np.array([Q[norm(e["domanda"])] for e,_,_ in casi]); MM=np.array([ep==i for i in ids]); SI=QV@Y.T; SP=QV@VP.T; MX=np.array([[SP[r][m].max() for m in MM] for r in range(len(casi))]); T=np.array([[i in g for i in ids] for _,g,_ in casi])
def radici(t): G.w.execute("select i, tsvector_to_array(to_tsvector('italian',t)) from unnest(%s::text[]) with ordinality u(t,i) order by i",(list(t),)); return [set(r[1]) for r in G.w.fetchall()]
D=radici([tx[i] for i in ids]); RQ=radici([e["domanda"] for e,_,_ in casi]); N=len(ids)
LX=np.array([[sum(np.log(1+(N-df+.5)/(df+.5)) for w in rq & d if (df:=sum(w in x for x in D))) for d in D] for rq in RQ])
def stima(S,K,k):
    z=[];zt=[];sopra=[]
    for r in range(len(S)):
        ok=~T[r]; m,sd=S[r][ok].mean(),S[r][ok].std(); z.append((S[r][ok]-m)/sd); x=S[r][T[r]].max(); zt.append((x-m)/sd); sopra.append((S[r][ok]>x).sum())
    z=np.sort(np.concatenate(z)); tot=0
    for a,b in zip(zt,sopra):
        p=(len(z)-np.searchsorted(z,a,side="right")+.5)/(len(z)+1); l=(K-1)*N*p; tot+=sum(exp(-l)*l**j/factorial(j) for j in range(0,k-b)) if b<k else 0
    return tot
ap=[r for r,(e,_,_) in enumerate(casi) if e["meta"]=="aperta"]
print(f"domande con la risposta in una conversazione: {len(casi)}; attese nelle prime 2 e nelle prime 3")
print(f"{'':34}"+" ".join(f"   x{K}: prime2 prime3" for K in (1,3,10)))
for nome,S in (("intera (come oggi)",SI),("pezzo migliore",MX),("intera + pezzo",.5*SI+.5*MX),("intera + parole 0,01",SI+.01*LX),("intera + pezzo + parole 0,01",.5*SI+.5*MX+.01*LX),("intera + pezzo + parole 0,006",.5*SI+.5*MX+.006*LX)):
    print(f"{nome:34}"+" ".join(f"       {stima(S,K,2):5.1f}  {stima(S,K,3):5.1f}" for K in (1,3,10)))
