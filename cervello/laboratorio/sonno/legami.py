# i seguiti: per ogni appunto, quelli venuti dopo sulla stessa cosa. vale = vicinanza + spinta della parola rara in comune (la stessa formula del banco: 0,02 + 0,06·w²)
import sys, random; sys.path.insert(0,'/home/claude/lab/run')
from sq import sq
Q="""with n as (select n.id, n.episodio, n.testo, n.quando q, v.vettore v, tsvector_to_array(to_tsvector('italian', n.testo)) w from clone_notte n join clone_vettori v on v.impronta=n.impronta_riga where n.stato='valido'),
 tot as (select count(*)::float t from n), df as (select u w, ln(max(t)/count(*))/ln(max(t)) p from n, unnest(n.w) u, tot where length(u)>=3 and u !~ '^[0-9]' group by 1)
 select a.id, a.q, a.testo, b.id, b.q, b.testo, 1-(a.v <=> b.v) s, (select max(p) from df where df.w = any(a.w) and df.w = any(b.w)) p
 from n a join n b on b.q > a.q and a.episodio<>b.episodio where 1-(a.v <=> b.v) >= 0.76"""
def legami():
    out=[]
    for r in sq(Q):
        p=r[7] or 0; w=p if p>=0.5 else 0   # la parola dev'essere rara (in meno di 17 appunti su 278)
        if w: out.append((r[6]+0.02+0.06*w*w,)+tuple(r))
    return sorted(out,key=lambda x:-x[0])
if __name__=="__main__":
    L=legami(); print(len(L),"legami con una parola rara in comune")
    for lo,hi in ((0.96,2),(0.94,0.96),(0.92,0.94),(0.91,0.92),(0.90,0.91),(0.89,0.90),(0.88,0.89),(0.87,0.88),(0.86,0.87),(0.85,0.86),(0.84,0.85)):
        X=[x for x in L if lo<=x[0]<hi]; random.seed(7); print(f"\n== vale {lo}–{hi}: {len(X)}")
        for x in random.sample(X,min(14,len(X))): print(f"  {x[0]:.3f} ({x[7]:.3f}, {x[8]:.2f}) {x[2]:%d/%m} {x[3][:105]} → {x[5]:%d/%m} {x[6][:115]}")
