# prova combinazioni di manopole del banco sulla memoria com'è adesso nel laboratorio. Uso: manopole.py aperta|chiusa '{"nome": {...}, ...}'
import sys, json
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from concurrent.futures import ThreadPoolExecutor
from chiedi import chiedi
from domande import E
from misura import corpo, pezzi, trovate
meta=sys.argv[1]; prove=json.loads(sys.argv[2]); es=[e for e in E if meta=="tutte" or e["meta"]==meta]
def una(a):
    e,p=a; r=chiedi({**corpo(e,True),"banco_prova":p}); assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
    n,t,m,_=pezzi(r,e["domanda"]); return e["n"],(trovate(e,n+"\n"+t)>=e["minimo"] if e["chiavi"] else None,len(m))
for nome,p in prove.items():
    with ThreadPoolExecutor(2) as px: d=dict(px.map(una,[(e,p) for e in es]))
    v=lambda t=None:sum(1 for e in es if e["chiavi"] and (not t or e["tipo"]==t) and d[e["n"]][0]); c=lambda f:sum(d[e["n"]][1] for e in es if f(e))/max(1,sum(1 for e in es if f(e)))
    print(f"{nome:26} pronte {v():2}/{sum(1 for e in es if e['chiavi'])} | "+" ".join(f"{t[:6]} {v(t):2}" for t in ("fatti","aggiornamenti","tempo","sparse"))+f" | caratteri: con risposta {c(lambda e:e['chiavi']):.0f}, mai dette {c(lambda e:e['tipo']=='mai dette'):.0f}, non serve {c(lambda e:e['tipo']=='non serve'):.0f}",flush=True)
