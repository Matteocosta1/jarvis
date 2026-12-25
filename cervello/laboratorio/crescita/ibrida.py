# conversazioni: significato, pezzi, parole (BM25) e i loro miscugli, oggi e con dieci volte i ricordi
import sys; sys.argv=[sys.argv[0]]+sys.argv[1:]
from pezzi import *
import cresci as G
from collections import Counter
K.execute("select 1")
def radici(testi):
    G.w.execute("select i, tsvector_to_array(to_tsvector('italian',t)) from unnest(%s::text[]) with ordinality u(t,i) order by i",(list(testi),)); return [Counter(r[1]) for r in G.w.fetchall()]
def lunghi(testi):
    G.w.execute("select i, (select coalesce(sum(array_length(positions,1)),0) from unnest(to_tsvector('italian',t))) from unnest(%s::text[]) with ordinality u(t,i) order by i",(list(testi),)); return np.array([float(r[1]) for r in G.w.fetchall()])
VUOTE=set("cosa come quando quello mio mia me mi ti tu fatto detto avevi avevo sono stato era".split())
rq=[set(x) for x in radici([e["domanda"] for e,_,_ in casi])]
def bm25(docs,L,rs):
    N=len(docs); av=L.mean(); s=np.zeros(N)
    for r in rs:
        d=np.array([1. if r in x else 0. for x in docs]); df=d.sum()
        if not df: continue
        s+=np.log(1+(N-df+.5)/(df+.5))*d*2.2/(d+1.2*(.25+.75*L/av))
    return s
def z(x): return (x-x.mean())/(x.std()+1e-9)
def prova(SI,MX,docs,L,gi_di,nome):
    M={"significato, intera":lambda a,m,b:a,"intera + pezzo":lambda a,m,b:.5*a+.5*m,"solo parole":lambda a,m,b:b}
    for w in (.01,.015,.02,.03): M[f"intera + parole {w}"]=lambda a,m,b,w=w:a+w*b
    for w in (.01,.015,.02,.03): M[f"intera + pezzo + parole {w}"]=lambda a,m,b,w=w:.5*a+.5*m+w*b
    print(nome)
    for n,f in M.items():
        pos=[]
        for r in range(len(casi)):
            s=f(SI[r],MX[r],B[r]); g=gi_di[r]; pos.append(1+int((s>s[g].max()).sum()))
        a=[p for p,(e,_,_) in zip(pos,casi) if e["meta"]=="aperta"]; print(f"   {n:32} aperta(20): prima {sum(p==1 for p in a):2} prime2 {sum(p<=2 for p in a):2} prime3 {sum(p<=3 for p in a):2} | tutte(39): prima {sum(p==1 for p in pos):2} prime2 {sum(p<=2 for p in pos):2} prime3 {sum(p<=3 for p in pos):2} prime5 {sum(p<=5 for p in pos):2}")
QV=np.array([Q[norm(e["domanda"])] for e,_,_ in casi]); veri=[tx[i] for i in ids]; MM=np.array([ep==i for i in ids])
D=radici(veri); L=lunghi(veri); SI=QV@Y.T; SP=QV@VP.T; MX=np.array([[SP[r][m].max() for m in MM] for r in range(len(casi))]); B=[bm25(D,L,rs) for rs in rq]; gg=[[ids.index(i) for i in g] for _,g,_ in casi]
prova(SI,MX,D,L,gg,"OGGI (100 conversazioni utili)")
for seme in (1,2):
    rng=np.random.default_rng(seme); rad,df=G.tabella(veri); mc,dc=argomento(Y); mp,dp=argomento(VP); nt=[];ny=[];nm=[]
    for n in range(900):
        i=rng.integers(len(ids)); y=mc[i]+1.13*dc[rng.integers(len(ids))]; ny.append(y/np.linalg.norm(y)); nt.append(G.riscrivi(veri[i],rad,df,rng))
        k=np.where(MM[i])[0]; yp=mp[k]+1.05*dp[rng.integers(0,len(VP),len(k))]; yp/=np.linalg.norm(yp,axis=1,keepdims=True); nm.append((QV@yp.T).max(1))
    D2=D+radici(nt); L2=np.concatenate([L,lunghi(nt)]); SI2=np.hstack([SI,QV@np.array(ny).T]); MX2=np.hstack([MX,np.array(nm).T]); B=[bm25(D2,L2,rs) for rs in rq]
    prova(SI2,MX2,D2,L2,gg,f"DIECI VOLTE (1.000 conversazioni utili), estrazione {seme}")
