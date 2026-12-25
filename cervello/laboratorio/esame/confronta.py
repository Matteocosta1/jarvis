# confronta le regole del banco sull'esame, gratis. Uso: confronta.py 9.4,10 aperta|chiusa|tutte [--dettagli]  (i dettagli solo sulla metà aperta)
import json, sys
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from math import comb
from concurrent.futures import ThreadPoolExecutor
from chiedi import chiedi
from domande import E
from misura import corpo, pezzi, trovate
R={r["n"]:r for r in json.load(open('/home/claude/lab/esame/risultati_9.4.json'))}
regole=sys.argv[1].split(","); meta=sys.argv[2]; dettagli="--dettagli" in sys.argv and meta=="aperta"
es=[e for e in E if meta=="tutte" or e["meta"]==meta]
def p1(v,s): n=v+s; return sum(comb(n,k) for k in range(max(v,s),n+1))/2**n if n else 1.0
def una(e,reg):
    r=chiedi({**corpo(e,True),"banco_regole":reg}); assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
    nucleo,turno,mem,_=pezzi(r,e["domanda"]); return trovate(e,nucleo+"\n"+turno), len(mem), mem
ris={"JARVIS":{e["n"]:(R[e["n"]]["jarvis"]["chiavi"],R[e["n"]]["jarvis"]["car"],"") for e in es}}
for reg in regole:
    with ThreadPoolExecutor(2) as px: ris[reg]=dict(zip([e["n"] for e in es],px.map(lambda e:una(e,reg),es)))
tipi=list(dict.fromkeys(e["tipo"] for e in es)); ok=lambda nome,e: ris[nome][e["n"]][0]>=e["minimo"]
con=[e for e in es if e["chiavi"]]
print(f"metà: {meta} | domande con risposta {len(con)}"); print(f"{'':9}{'pronte':>7} "+" ".join(f"{t[:13]:>14}" for t in tipi if any(e['chiavi'] for e in es if e['tipo']==t))+f" | {'caratteri medi':>14} "+" ".join(f"{t[:9]:>10}" for t in tipi)+" | contro JARVIS: guadagna, perde, per caso")
for nome in ris:
    v=sum(ok(nome,e) and not ok("JARVIS",e) for e in con); s=sum(ok("JARVIS",e) and not ok(nome,e) for e in con)
    print(f"{nome:9}{sum(ok(nome,e) for e in con):7} "+" ".join(f"{sum(ok(nome,e) for e in con if e['tipo']==t):14}" for t in tipi if any(e['chiavi'] for e in es if e['tipo']==t))
      +f" | {sum(ris[nome][e['n']][1] for e in es)/len(es):14.0f} "+" ".join(f"{sum(ris[nome][e['n']][1] for e in es if e['tipo']==t)/max(1,sum(e['tipo']==t for e in es)):10.0f}" for t in tipi)+(f" | +{v} -{s} {p1(v,s):.3f}" if nome!="JARVIS" else ""))
if dettagli:
    for e in con:
        x={n:ok(n,e) for n in ris}
        if len(set(x.values()))>1 or not any(x.values()): print(f"  #{e['n']} [{e['tipo']}] «{e['domanda'][:75]}» "+" ".join(f"{n}:{'sì' if q else 'no'}" for n,q in x.items()))
json.dump({n:{str(k):v[:2] for k,v in d.items()} for n,d in ris.items()},open(f'/home/claude/lab/esame/confronto_{meta}.json','w'))
