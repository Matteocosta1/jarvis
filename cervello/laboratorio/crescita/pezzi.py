# le conversazioni intere contro le conversazioni a pezzi: a che posto arriva quella giusta, oggi e con la memoria cresciuta
from dati import *
P=q("select z.id_episodio, z.n, z.testo, v.vettore::text from clone_pezzi z join clone_vettori v on v.impronta=clone_impronta_riga(z.testo) order by 1,2"); VP=V([r[3] for r in P]); ep=np.array([r[0] for r in P])
ut={c[0]:k for k,c in enumerate(C) if c[0] in set(ep)}; ids=list(ut); Y=VC[[ut[i] for i in ids]]; tx={i:norm(C[ut[i]][1]) for i in ids}
def argomento(X,k=2):
    G=X@X.T; np.fill_diagonal(G,-1); nn=np.argsort(-G,1)[:,:k]; m=np.array([(X[i]+X[nn[i]].sum(0))/(k+1) for i in range(len(X))]); return m, X-m
def genera(X,n,s,rng): m,d=argomento(X); i=rng.integers(0,len(X),n); j=rng.integers(0,len(X),n); y=m[i]+s*d[j]; return y/np.linalg.norm(y,axis=1,keepdims=True)
casi=[]
for e in E:
    if not e["chiavi"]: continue
    g=[i for i in ids if giusto(e,tx[i])]; 
    if g: casi.append((e,g,[k for k in range(len(P)) if giusto(e,P[k][2])]))
if __name__=="__main__":
    print("pezzi",len(P),"conversazioni",len(ids),"domande con la risposta in una conversazione",len(casi))
    def tab(nome,pos): print(f"{nome:46} prima {sum(p==1 for p in pos):2} | prime 2 {sum(p<=2 for p in pos):2} | prime 3 {sum(p<=3 for p in pos):2} | prime 5 {sum(p<=5 for p in pos):2} | prime 10 {sum(p<=10 for p in pos):2}")
    M=np.array([ep==i for i in ids])
    for meta in ("aperta","tutte"):
        cc=[c for c in casi if meta=="tutte" or c[0]["meta"]==meta]; a=[];b=[];c2=[]
        for e,g,pg in cc:
            v=Q[norm(e["domanda"])]; si=Y@v; sp=VP@v; mx=np.array([sp[m].max() for m in M]); gi=[ids.index(i) for i in g]
            a.append(1+(si>si[gi].max()).sum()); b.append(1+(mx>mx[gi].max()).sum()); u=np.maximum(si,mx-0.0); z=0.5*si+0.5*mx; c2.append(1+(z>z[gi].max()).sum())
        print("OGGI, metà",meta,len(cc),"domande"); tab("conversazione intera",a); tab("il pezzo migliore",b); tab("metà e metà",c2)
    # cresciuta dieci volte: taratura a metà nascosta sui pezzi, poi quante volte il pezzo giusto resta fra i primi
    rng=np.random.default_rng(7); QV=np.array([Q[norm(e["domanda"])] for e,_,_ in casi]); S=QV@VP.T; T=np.zeros(S.shape,bool)
    for r,(_,_,pg) in enumerate(casi): T[r,pg]=True
    tau=[.6,.65,.7,.75]
    v=[];w={}
    for rep in range(20):
        p=rng.permutation(len(P)); A,B=p[:150],p[150:]; v.append([((S[:,B]>=t)&~T[:,B]).sum()/(~T[:,B]).sum()*1000 for t in tau])
        for s in (1.0,1.05,1.1): sy=QV@genera(VP[A],600,s,rng).T; w.setdefault(s,[]).append([(sy>=t).mean()*1000 for t in tau])
    print("taratura pezzi: veri",np.round(np.mean(v,0),1),{k:np.round(np.mean(x,0),1).tolist() for k,x in w.items()})
    for K in (3,10):
        ra=[];rb=[]
        for seme in range(5):
            rng=np.random.default_rng(seme); fy=genera(Y,(K-1)*len(Y),1.13,rng); fp=genera(VP,(K-1)*len(VP),1.05,rng)
            for e,g,pg in casi:
                v=Q[norm(e["domanda"])]; si=Y@v; gi=[ids.index(i) for i in g]; ra.append(1+(si>si[gi].max()).sum()+(fy@v>si[gi].max()).sum())
                sp=VP@v; best=sp[pg].max() if pg else sp[np.isin(ep,g)].max(); rb.append(1+(sp>best).sum()+(fp@v>best).sum())
        n=5; print(f"MEMORIA x{K} (media di 5 estrazioni, {len(casi)} domande): intera nelle prime 2 {sum(p<=2 for p in ra)/n:.1f}, prime 5 {sum(p<=5 for p in ra)/n:.1f}, prime 10 {sum(p<=10 for p in ra)/n:.1f} | pezzo giusto nei primi 2 {sum(p<=2 for p in rb)/n:.1f}, primi 5 {sum(p<=5 for p in rb)/n:.1f}, primi 10 {sum(p<=10 for p in rb)/n:.1f}")
