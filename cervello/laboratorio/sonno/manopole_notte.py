# prova le manopole degli appunti. Per scegliere: metà aperta dell'esame + prima metà delle mie; per controllare (una volta, a scelta fatta): il resto
import sys, json, numpy as np; sys.argv=[sys.argv[0]]+sys.argv[1:]
sys.path.insert(0,'/home/claude/lab/sonno'); import voto as V
from concurrent.futures import ThreadPoolExecutor
rng=np.random.default_rng(1); o=rng.permutation(len(V.M)); A1=[V.M[i] for i in np.sort(o[:43])]; B1=[V.M[i] for i in np.sort(o[43:])]
parte=sys.argv[1]; prove=json.loads(sys.argv[2])
ex=[e for e in V.E if e["meta"]==("aperta" if parte=="scegli" else "chiusa")]; mie=A1 if parte=="scegli" else B1
def una(a):
    e,p=a; r=V.chiedi({**V.richiesta(e,"notte"),"banco_prova":p}); assert r.get("richieste") and r["valida"],(e["n"],r.get("errore"))
    nu,tu,mem,_=V.pezzi(r,e["domanda"]); return e["n"],((sum(1 for c in e["chiavi"] if V.re.search(c,V.norm(nu+"\n"+tu)))>=e["minimo"]) if e["chiavi"] else None,len(mem))
for nome,p in prove.items():
    with ThreadPoolExecutor(2) as px: d=dict(px.map(una,[(e,p) for e in ex+mie]))
    con=[e for e in ex if e["chiavi"]]; q=[e for e in ex if not e["chiavi"]]
    print(f"{nome:34} esame {sum(d[e['n']][0] for e in con):2}/{len(con)} | mie {sum(d[e['n']][0] for e in mie):2}/{len(mie)} | caratteri: con risposta {sum(d[e['n']][1] for e in con+mie)/len(con+mie):5.0f}, senza {sum(d[e['n']][1] for e in q)/len(q):5.0f}",flush=True)
