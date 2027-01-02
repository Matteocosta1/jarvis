# la memoria cresciuta (crescita/cresci.py) più gli appunti della notte finti per le conversazioni finte. Uso: cresci_notte.py K seme | togli | taratura
import sys, os, re, json, numpy as np
sys.path.insert(0,'/home/claude/lab/crescita'); sys.path.insert(0,'/home/claude/lab/sonno')
import cresci as G
import dati_sonno as S
G.CH+=[re.compile(k) for d in S.D for k in d["chiavi"]]      # mai la risposta di una domanda, nemmeno delle mie
SCALA=1.08
def taratura():
    rng=np.random.default_rng(3); QV=np.array(list(S.QT.values())); SA=QV@S.VA.T; tau=[.6,.65,.7,.75]; n=len(S.A); vero=[]; finti={}
    # si tolgono i pochi appunti giusti delle domande (non sono «uno qualsiasi»)
    T=np.zeros(SA.shape,bool); K={t:i for i,t in enumerate(S.QT)}
    for d in S.D: T[K[S.norm(d["domanda"])],[S.EA[i]==d["ep"] for i in range(n)]]=True
    for rep in range(20):
        p=rng.permutation(n); A,B=p[:n//2],p[n//2:]; vero.append([((SA[:,B]>=t)&~T[:,B]).sum()/(~T[:,B]).sum()*1000 for t in tau])
        m,d=G.argomento(S.VA[A])
        for s in (1.0,1.04,1.08,1.12,1.16):
            i=rng.integers(0,len(A),800); j=rng.integers(0,len(A),800); y=m[i]+s*d[j]; y/=np.linalg.norm(y,axis=1,keepdims=True); sy=QV@y.T; finti.setdefault(s,[]).append([(sy>=t).mean()*1000 for t in tau])
    print("su mille, sopra 0,60 0,65 0,70 0,75 | veri nascosti",np.round(np.mean(vero,0),1)); [print("   finti scala",s,np.round(np.mean(x,0),1)) for s,x in finti.items()]
def togli(): G.w.execute("delete from clone_notte where episodio<0 or episodio>=1000000"); G.W.commit(); G.togli()
def cresci(K,seme):
    togli(); r=G.cresci(K,seme,-1); rng=np.random.default_rng(1000+seme); w=G.w
    m,d=G.argomento(S.VA); rad,df=G.tabella([a[2] for a in S.A]); per={}
    for k,a in enumerate(S.A): per.setdefault(a[1],[]).append(k)
    w.execute("select id,riassunto,fine from clone_episodi where (id<0 or id>=1000000) and not banale and riservato is null order by id"); ep=w.fetchall(); w.execute("select count(*) from clone_episodi where id>0 and id<1000000 and not banale and riservato is null"); veri=w.fetchone()[0]
    basi=list(per); righe=[]
    for e,t,fine in ep:
        if rng.random()>len(per)/veri: continue
        for k in per[basi[rng.integers(len(basi))]]:
            y=m[k]+SCALA*d[rng.integers(len(S.A))]; righe.append((e,t,fine,G.riscrivi(S.A[k][2],rad,df,rng)[:255],S.A[k][3],y/np.linalg.norm(y)))
    w.execute("create temp table if not exists tmp_n(e bigint, riassunto text, fine timestamptz, t text, chi text, v vector) on commit drop")
    with w.copy("copy tmp_n from stdin") as cp:
        for x in righe: cp.write_row((x[0],x[1],x[2],x[3],x[4],G.vt(x[5])))
    w.execute("insert into clone_notte(giro,episodio,impronta,quando,creata,testo,chi) select %s,e,clone_impronta_testo(riassunto),fine,clone_notte_dopo(fine),t,chi from tmp_n where length(t) between 15 and 260 on conflict do nothing",(os.environ.get('GIRO') or 'a mano',)); n=w.rowcount
    w.execute("insert into clone_vettori(impronta,tipo,testo,vettore) select distinct on (clone_impronta_riga(t)) clone_impronta_riga(t),'CRESCITA_FINTO',t,v from tmp_n on conflict (impronta) do nothing"); G.W.commit()
    G.W.autocommit=True; w.execute("vacuum analyze clone_notte"); w.execute("vacuum analyze clone_vettori"); G.W.autocommit=False; return r,n
if __name__=="__main__":
    if sys.argv[1]=="taratura": taratura()
    elif sys.argv[1]=="togli":
        togli(); G.w.execute("delete from clone_vettori where tipo='CRESCITA_FINTO'"); G.W.commit()
        import os; os.execvp("python3",["python3","/home/claude/lab/run/riordina.py"])   # in un processo nuovo: qui restano aperte letture che bloccherebbero gli indici
    else: r,n=cresci(int(sys.argv[1]),int(sys.argv[2])); print("fatti, conversazioni, ricordi, nucleo, dal:",r,"| appunti finti",n)
