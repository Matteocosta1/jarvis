# la stessa misura («togliere quello che è comune a tutto») sugli appunti della notte: 114 etichettati stamattina sulle 45 frasi vere. E quanto dipende dalle frasi usate per la media
from centro import *; from soglie import RIL, V0
no=sq("select n.id, n.testo, v.vettore::text from clone_notte n join clone_vettori v on v.impronta=n.impronta_riga where n.giro='a mano' and n.stato='valido' order by n.id"); NT={r[1]:k for k,r in enumerate(no)}; NV=n(V([r[2] for r in no])); nm=NV.mean(0)
F45={x["i"]:x["frase"] for x in R}; L=[]
for x in V0:
    j=pos[PER[imp(F45[x["n"]])]]
    for a in x["appunti"]:
        k=next((k for t,k in NT.items() if t[:60]==a["testo"].rstrip("…")[:60]),None)
        if k is None: continue
        L.append((x["n"],j,k,RIL[(x["n"],a["testo"])],a["voto"]))
yy=np.array([l[3] for l in L]); print("appunti etichettati e ritrovati",len(L),"buoni",yy.sum())
def au(f): z=np.array([f(l) for l in L]); return z,roc_auc_score(yy,z)
for nome,f in (("voto di adesso",lambda l:l[4]),("somiglianza con la frase",lambda l:float(NV[l[2]]@WQ[l[1]])),("tolta la media",lambda l:float((NV[l[2]]-nm)@(WQ[l[1]]-qm)))): z,a=au(f); print(f"   {nome:26} separa {a:.3f}")
for t in (0.04,0.05,0.06,0.07,0.08,0.09,0.10,0.12): print(f"   centrato ≥ {t:.2f}: buoni {int(((z>=t)&(yy==1)).sum())} · rumori {int(((z>=t)&(yy==0)).sum())}")
v=np.array([l[4] for l in L]); print(f"   voto ≥ 0.70: buoni {int(((v>=.7)&(yy==1)).sum())} · rumori {int(((v>=.7)&(yy==0)).sum())}")
# quanto cambia la media delle frasi se cambio le frasi
rng=np.random.default_rng(0); es=[pos[PER[imp(e['domanda'])]] for e in E if imp(e['domanda']) in PER]; ver=[pos[PER[imp(f)]] for f in F45.values() if imp(f) in PER]
base=G,y
for nome,idx in (("tutte le 884",list(range(len(WQ)))),("solo l'esame",es),("solo le 45 vere",ver),("100 a caso",rng.choice(len(WQ),100,replace=False)),("30 a caso",rng.choice(len(WQ),30,replace=False))):
    m=WQ[idx].mean(0); zz=np.array([(FV[FP[a["c"]["id"]]]-fm)@(WQ[JQ[a["i"]]]-m) for a in G]); print(f"   media presa da {nome:16} fatti: separa {roc_auc_score(y,zz):.3f} | somiglianza con la media di tutte {float(m@qm/np.linalg.norm(m)/np.linalg.norm(qm)):.3f}")
