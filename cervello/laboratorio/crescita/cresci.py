# fa crescere la memoria del laboratorio con ricordi finti realistici. Uso: cresci.py K seme segno | cresci.py togli
# K: quante volte la memoria di oggi. I ricordi finti sono più vecchi (blocchi di 76 giorni all'indietro, con lo stesso ritmo dei veri).
# segno -1: numeri d'ordine più bassi dei veri (i veri sono i più nuovi); +1: più alti (i veri sono i più vecchi). Conta solo per il nucleo di JARVIS.
# Vettori: argomento di un ricordo vero + dettagli di un altro (tarato su metà dei ricordi veri tenuta nascosta).
# Parole: quelle rare tornano quanto tornano fra una metà e l'altra (56 % se stanno in un ricordo solo, 71 % in due, 85 % oltre), le altre sono nuove.
import sys, re, json, numpy as np, psycopg
from datetime import timedelta
sys.path.insert(0,'/home/claude/lab/crescita')
from dati import E, F, C, R, VF, VC, VR, norm, q
W=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres"); w=W.cursor(); w.execute("set search_path to public, extensions")
def togli():
    for t in ("clone_memoria","clone_episodi","clone_ricordi"): w.execute(f"delete from {t} where id<0 or id>=1000000")
    w.execute("delete from clone_memoria_uso where id_fatto<0 or id_fatto>=1000000"); W.commit()
CH=[re.compile(c) for e in E for c in e["chiavi"]]
def argomento(X,k=2):
    G=X@X.T; np.fill_diagonal(G,-1); nn=np.argsort(-G,1)[:,:k]; m=np.array([(X[i]+X[nn[i]].sum(0))/(k+1) for i in range(len(X))]); return m, X-m
SIL=[a+b for a in "b c d f g l m n p r s t v br cr dr fr gr pr tr st".split() for b in "aeiou"]
def nuova(rng): return "".join(rng.choice(SIL,3))+str(rng.choice(["ne","lo","ra","ti","so"]))
def tabella(testi):   # radice -> in quanti testi sta
    par=sorted({x.lower() for t in testi for x in re.findall(r"[^\W\d_]{3,}",t)}); w.execute("select x, (ts_lexize('italian_stem',x))[1] from unnest(%s::text[]) x",(par,)); rad=dict(w.fetchall())
    from collections import Counter
    df=Counter(r for t in testi for r in {rad.get(x.lower()) for x in re.findall(r"[^\W\d_]{3,}",t)} if r); return rad,df
def riscrivi(t,rad,df,rng):
    def cambia(m):
        x=m.group(0)
        if x.isdigit(): return str(int(rng.integers(2,10**min(len(x),4)+1))) if rng.random()<.6 else x
        r=rad.get(x.lower())
        if not r: return x
        p={1:.56,2:.71}.get(df.get(r,1),.85); return x if rng.random()<p else (nuova(rng).capitalize() if x[0].isupper() else nuova(rng))
    y=re.sub(r"\d+|[^\W\d_]{3,}",cambia,norm(t))
    for _ in range(30):   # mai la risposta di una domanda dell'esame
        m=next((m for c in CH if (m:=c.search(y))),None)
        if not m: return y
        pezzo=re.sub(r"\d+|[^\W\d_]{3,}",lambda z:nuova(rng),m.group(0)); y=y[:m.start()]+(pezzo if pezzo!=m.group(0) else nuova(rng))+y[m.end():]
    raise SystemExit("chiave che resta: "+y)
vt=lambda v:'['+','.join('%.6g'%x for x in v)+']'
def cresci(K,seme,segno):
    rng=np.random.default_rng(seme); giorni=76
    # fatti: niente opinioni di JARVIS (hanno un tetto di 30) né fatti con scadenza (spariscono); i giusti dell'esame pesano la metà
    io=[i for i,f in enumerate(F) if f[2]!="jarvis" and f[4] is None]; X=VF[io]; m,d=argomento(X); giusti=np.array([any(c.search(norm(F[i][1])) for c in CH) for i in io]); pw=np.where(giusti,.5,1.); pw/=pw.sum()
    rad,df=tabella([F[i][1] for i in io]); uso=dict((a,(b,c,p,u)) for a,b,c,p,u in q("select id_fatto,usi_lui,usi_jarvis,primo,ultimo from clone_memoria_uso where id_fatto>0 and id_fatto<1000000"))
    nF=round((K-1)*len(io)); righe=[]
    for n in range(nF):
        i=rng.choice(len(io),p=pw); j=rng.integers(len(io)); y=m[i]+1.03*d[j]; f=F[io[i]]; b=1+n*(K-1)//max(1,nF) if K>1 else 1
        righe.append((f[3]-timedelta(days=int(giorni*(1+int(n/len(io)))),seconds=int(rng.integers(0,40))),riscrivi(f[1],rad,df,rng),f[2],y/np.linalg.norm(y),uso.get(f[0])))
    righe.sort(key=lambda r:r[0]); base=-len(righe)-1 if segno<0 else 1000000
    with w.copy("copy clone_memoria(id,fatto,categoria,creata,vettore_g) from stdin") as cp:
        for n,r in enumerate(righe): cp.write_row((base+n+1,r[1],r[2],r[0],vt(r[3])))
    us=[(base+n+1,*r[4]) for n,r in enumerate(righe) if r[4]]; w.executemany("insert into clone_memoria_uso(id_fatto,usi_lui,usi_jarvis,primo,ultimo) values (%s,%s,%s,%s,%s)",us)
    # conversazioni
    mc,dc=argomento(VC); radc,dfc=tabella([c[1] for c in C]); nC=round((K-1)*len(C)); rc=[]
    for n in range(nC):
        i=rng.integers(len(C)); j=rng.integers(len(C)); y=mc[i]+1.13*dc[j]; c=C[i]; g=timedelta(days=int(giorni*(1+int(n/len(C)))),seconds=int(rng.integers(1,3000)),milliseconds=int(rng.integers(0,1000)))
        rc.append((c[4]-g,c[5]-g,c[6],riscrivi(c[1],radc,dfc,rng),c[7],c[8]-g,c[2],y/np.linalg.norm(y),riscrivi(c[3],radc,dfc,rng) if c[3] else None))
    rc.sort(key=lambda r:r[0]); base=-len(rc)-1 if segno<0 else 1000000
    with w.copy("copy clone_episodi(id,inizio,fine,dispositivi,riassunto,umore,creato,banale,vettore_g,riservato) from stdin") as cp:
        for n,r in enumerate(rc): cp.write_row((base+n+1,r[0],r[1],r[2],r[3],r[4],r[5],r[6],vt(r[7]),r[8]))
    # ricordi (seconda memoria)
    mr,dr=argomento(VR); radr,dfr=tabella([r[1] for r in R]); nR=round((K-1)*len(R)); rr=[]
    for n in range(nR):
        i=rng.integers(len(R)); j=rng.integers(len(io)); y=mr[i]+1.03*d[j]; r=R[i]; g=timedelta(days=int(giorni*(1+int(n/len(R)))),seconds=int(rng.integers(0,3000)))
        rr.append((r[2],riscrivi(r[1],radr,dfr,rng),r[3],r[4],r[5]-g if r[5] else None,(r[5] or r[8])-g,True,r[8]-g,y/np.linalg.norm(y)))
    rr.sort(key=lambda r:r[7]); base=-len(rr)-1 if segno<0 else 1000000
    with w.copy("copy clone_ricordi(id,tipo,testo,persona,luogo,quando,avvisato,fatto,creato,vettore_g) from stdin") as cp:
        for n,r in enumerate(rr): cp.write_row((base+n+1,*r[:8],vt(r[8])))
    W.commit(); W.autocommit=True
    for t in ("clone_memoria","clone_episodi","clone_ricordi","clone_memoria_uso"): w.execute("vacuum analyze "+t)
    W.autocommit=False
    w.execute("select (select count(*) from clone_memoria),(select count(*) from clone_episodi),(select count(*) from clone_ricordi),(select count(*) from clone_memoria where categoria in ('profilo','persone','casa','lessico') and scade is null),(select min(creata)::date from clone_memoria)"); return w.fetchone()
if __name__=="__main__":
    togli()
    if sys.argv[1]!="togli": print("fatti, conversazioni, ricordi, nucleo, dal:",cresci(float(sys.argv[1]) if '.' in sys.argv[1] else int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[3])))
