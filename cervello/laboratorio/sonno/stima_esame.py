# la stessa stima sulle domande dell'esame (scritte prima degli appunti e controllate da lui): solo totali, mai le singole domande
from stima import *
sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab')
from domande import E
EE=[e for e in E if e["chiavi"]]; G=lambda e,t: any(re.search(k,norm(t)) for k in e["chiavi"])
TCe=[np.array([G(e,c[1]) for c in C]) for e in EE]; TAe=[np.array([G(e,a[2]) for a in A]) for e in EE]; TFe=[np.array([G(e,f[1]) for f in F]) for e in EE]
con=[i for i in range(len(EE)) if TCe[i].any()]; solo=[i for i in con if not TFe[i].any()]
VE=np.array([QT[norm(e["domanda"])] for e in EE])
print("domande dell'esame con la risposta in una conversazione:",len(con),"| solo lì (nessun fatto):",len(solo),"| di queste, con un appunto che la contiene:",sum(TAe[i].any() for i in con),"e",sum(TAe[i].any() for i in solo))
for nome,ii in (("tutte e "+str(len(con)),con),("le "+str(len(solo))+" senza un fatto",solo)):
    sc=VE[ii]@VC.T; tc=np.array([TCe[i] for i in ii]); sa=VE[ii]@VA.T; ta=np.array([TAe[i] for i in ii]); zc,za=code(sc,tc),code(sa,ta)
    print(nome); print(f"{'':52}"+"".join(f"{'x'+str(K):>8}" for K in (1,3,10)))
    def riga(n,f): print(f"{n:52}"+"".join(f"{f(K):8.1f}" for K in (1,3,10)))
    riga("conversazione giusta nelle prime 2",lambda K:prob(sc,tc,K,2,zc).sum()); riga("conversazione giusta nelle prime 3",lambda K:prob(sc,tc,K,3,zc).sum())
    for k in (8,12): riga(f"appunto con la risposta nei primi {k}",lambda K:prob(sa,ta,K,k,za).sum())
    for k in (8,12): riga(f"conversazione prime 2 oppure appunto primi {k}",lambda K:(1-(1-prob(sc,tc,K,2,zc))*(1-prob(sa,ta,K,k,za))).sum())
