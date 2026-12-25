from pezzi import *
QV=np.array([Q[norm(e["domanda"])] for e,_,_ in casi]); MM=np.array([ep==i for i in ids]); SI=QV@Y.T; SP=QV@VP.T; MX=np.array([[SP[r][m].max() for m in MM] for r in range(len(casi))])
T=np.array([[i in g for i in ids] for _,g,_ in casi])
def corr(a,b,ok): return np.mean([np.corrcoef(a[r][ok[r]],b[r][ok[r]])[0,1] for r in range(len(a))])
print("legame fra voto dell'intera e del pezzo migliore, conversazioni vere non giuste: %.3f"%corr(SI,MX,~T))
rng=np.random.default_rng(1); mc,dc=argomento(Y); mp,dp=argomento(VP); un=lambda x:x/np.linalg.norm(x,axis=-1,keepdims=True)
media=np.array([VP[m].mean(0) for m in MM]); res=Y-un(media); print("somiglianza fra il vettore intero e la media dei suoi pezzi: %.3f"%np.mean((Y*un(media)).sum(1)))
def finti(modo,n,rng):
    a=[];b=[]
    for _ in range(n):
        i=rng.integers(len(ids)); k=np.where(MM[i])[0]; yp=un(mp[k]+1.05*dp[rng.integers(0,len(VP),len(k))])
        if modo=="indipendente": y=un(mc[i]+1.13*dc[rng.integers(len(ids))])
        else: y=un(un(yp.mean(0))+res[rng.integers(len(ids))])       # l'intera nasce dai suoi pezzi, più lo scarto di un'altra
        a.append(QV@y); b.append((QV@yp.T).max(1))
    return np.array(a).T,np.array(b).T
gg=[[ids.index(i) for i in g] for _,g,_ in casi]
for modo in ("indipendente","dai pezzi"):
    a,b=finti(modo,900,np.random.default_rng(3)); ok=np.ones(a.shape,bool)
    print(f"\ngeneratore «{modo}»: legame {corr(a,b,ok):.3f} | sopra 0,64 / 0,68 / 0,70 ogni 1000: finte",[round(float((a>=t).mean()*1000),1) for t in (.64,.68,.70)],"vere",[round(float(((SI>=t)&~T).sum()/(~T).sum()*1000),1) for t in (.64,.68,.70)])
    for nome,f in (("intera",lambda s,m:s),("intera + pezzo",lambda s,m:.5*s+.5*m),("pezzo",lambda s,m:m)):
        r2=[];r3=[]
        for seme in range(6):
            a,b=finti(modo,900,np.random.default_rng(10+seme)); pos=[]
            for r in range(len(casi)): s=f(SI[r],MX[r]); x=s[gg[r]].max(); pos.append(1+(s>x).sum()+(f(a[r],b[r])>x).sum())
            r2.append(sum(p<=2 for p in pos)); r3.append(sum(p<=3 for p in pos))
        print(f"   dieci volte, {nome:16} nelle prime 2: {np.mean(r2):.1f} (da {min(r2)} a {max(r2)}) | prime 3: {np.mean(r3):.1f}")
