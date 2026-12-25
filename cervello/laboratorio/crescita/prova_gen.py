from dati import *
rng=np.random.default_rng(2)
QV=np.array([Q[norm(e["domanda"])] for e in E]); TG=np.array([[giusto(e,f[1]) if e["chiavi"] else False for f in F] for e in E])
altre=[t for t in Q if t not in {norm(e["domanda"]) for e in E}]; QT=np.vstack([QV,np.array([Q[t] for t in altre])]); T=np.vstack([TG,np.zeros((len(altre),len(F)),bool)]); S=QT@VF.T
tau=[.60,.65,.68,.70,.72,.75,.80]
def argomento(X,k):   # la parte comune ai ricordi vicini (l'argomento) e quella solo sua
    G=X@X.T; np.fill_diagonal(G,-1); nn=np.argsort(-G,1)[:,:k]; m=np.array([(X[i]+X[nn[i]].sum(0))/(k+1) for i in range(len(X))]); return m, X-m
def genera(X,n,k,s,rng):
    m,d=argomento(X,k); i=rng.integers(0,len(X),n); j=rng.integers(0,len(X),n); y=m[i]+s*d[j]; return y/np.linalg.norm(y,axis=1,keepdims=True), i
def riga(sy,ok,nn): return [((sy>=t)&ok).sum()/ok.sum()*1000 for t in tau]+[np.median(nn),np.quantile(nn,.1),np.quantile(nn,.9),np.quantile(nn,.98)]
if __name__!="__main__": raise SystemExit
ris={}
for rep in range(12):
    perm=rng.permutation(len(F)); A,B=perm[:216],perm[216:]; ris.setdefault("vera",[]).append(riga(S[:,B],~T[:,B],(VF[B]@VF[A].T).max(1)))
    for k in (1,2,3,5):
        for s in (.8,.9,1.0,1.1):
            y,i=genera(VF[A],864,k,s,rng); ris.setdefault((k,s),[]).append(riga(QT@y.T,~T[:,A[i]],(y@VF[A].T).max(1)))
print("          "+" ".join(f"{t:7.2f}" for t in tau)+" |  med    10%    90%    98%")
for k,v in ris.items(): m=np.mean(v,0); print(f"{str(k):9} "+" ".join(f"{x:7.2f}" for x in m[:7])+" | "+" ".join(f"{x:.3f}" for x in m[7:]))
