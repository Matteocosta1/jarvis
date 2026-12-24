# stesse frasi, clone vecchio (v17) e nuovo: i ricordi devono essere gli stessi. Vettori di prova (finti ma verosimili), tolti alla fine
import json, re, hashlib, numpy as np, psycopg, math
from collections import Counter
from chiedi import chiedi
D='/tmp/claude-tool-results/6543edaa-8060-5337-b952-655ec721f8bd/'
t=json.load(open(D+'mcp-Supabase-execute_sql-xxjldmnkuteg-c29af30f.txt'))["result"]; m=re.search(r'<untrusted-data-[0-9a-f-]+>\n', t); o,_=json.JSONDecoder().raw_decode(t[m.end():]); frasi=o[0]["r"]["frasi"]
json.dump(frasi, open('dati/frasi45.json','w'), ensure_ascii=False)
c=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True); k=c.cursor(); k.execute("set search_path to public, extensions")
k.execute("select fatto, vettore_g::text from clone_memoria union all select riassunto, vettore_g::text from clone_episodi where vettore_g is not null"); righe=k.fetchall()
V=np.array([json.loads(r[1]) for r in righe]); tok=lambda s:[w for w in re.findall(r'\w+', s.lower()) if len(w)>3]
docs=[Counter(tok(r[0])) for r in righe]; df=Counter(w for d in docs for w in d); N=len(docs)
MU=V.mean(0)
def finto(testo):   # verosimile: il fatto più vicino per parole intorno a 0,70-0,80, gli altri intorno a 0,55-0,60 (come le frasi vere)
    q=Counter(tok(testo)); p=np.array([sum(math.log(N/df[w]) for w in q if w in d) / (1+math.log(1+sum(d.values()))) for d in docs])
    rng=np.random.default_rng(int(hashlib.sha256(testo.encode()).hexdigest()[:8],16)); ids=np.argsort(-(p+rng.random(N)*1e-3))[:3]
    v=MU+0.75*(V[ids[0]]-MU)+0.3*(V[ids[1]]-MU)+0.2*(V[ids[2]]-MU); r=rng.normal(0,1,768); r/=np.linalg.norm(r); v=v/np.linalg.norm(v)+0.80*r; return v/np.linalg.norm(v)
def corpo(f): return {k2:v for k2,v in f["corpo"].items() if k2!="fonte_memoria"}
k.execute("delete from clone_vettori where tipo like '%FINTO'")
manc={}
for f in frasi:
    for x in chiedi(corpo(f),9001).get("mancanti",[]): manc[x["testo"]]=x["tipo"]
print("testi da vettorializzare:", len(manc))
for testo,tipo in manc.items():
    i=hashlib.sha256(f"gemini-embedding-001|{tipo}|768|{testo}".encode()).hexdigest()
    k.execute("insert into clone_vettori(impronta,tipo,testo,vettore) values (%s,%s,%s,%s::vector) on conflict do nothing", (i,tipo+"_FINTO",testo,'['+','.join('%.7g'%x for x in finto(testo))+']'))
x=np.array([finto(t) for t in manc]); sim=x@V.T; print("somiglianze: massima media %.3f, mediana %.3f"%(sim.max(1).mean(), np.median(sim)))
uguali=0; diversi=[]; ricordi=0; episodi=0; riserva=0
for f in frasi:
    n=chiedi(corpo(f),9001); v=chiedi(corpo(f),9002)
    assert n.get("valida"), (f["n"], n.get("mancanti"), n.get("errore"))
    ricordi+=len(n["righe"]); episodi+=n["conti"]["banco_episodi"]; riserva+=n["conti"]["banco_riserva"]+v["conti"]["banco_riserva"]
    if n["righe"]==v["righe"] and n["episodi"]==v["episodi"]: uguali+=1
    else: diversi.append((f["n"], [x for x in n["righe"] if x not in v["righe"]][:3], [x for x in v["righe"] if x not in n["righe"]][:3]))
from statistics import mean
print(f"stessi ricordi: {uguali} su {len(frasi)} | righe in tutto {ricordi}, conversazioni {episodi}, riserva {riserva}"); print(diversi[:4])
