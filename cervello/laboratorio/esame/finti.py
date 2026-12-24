# vettori di prova per collaudare gli strumenti senza Google: verosimili (il fatto più vicino per parole sta intorno a 0,70-0,80), non veri
import json, re, hashlib, math, numpy as np, psycopg
from collections import Counter
def metti(manc):
    c=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True); k=c.cursor(); k.execute("set search_path to public, extensions")
    k.execute("select fatto, vettore_g::text from clone_memoria where vettore_g is not null union all select riassunto, vettore_g::text from clone_episodi where vettore_g is not null"); righe=k.fetchall()
    V=np.array([json.loads(r[1]) for r in righe]); tok=lambda s:[w for w in re.findall(r'\w+', s.lower()) if len(w)>3]
    docs=[Counter(tok(r[0])) for r in righe]; df=Counter(w for d in docs for w in d); N=len(docs); MU=V.mean(0)
    for testo,tipo in manc.items():
        q=Counter(tok(testo)); p=np.array([sum(math.log(N/df[w]) for w in q if w in d)/(1+math.log(1+sum(d.values()))) for d in docs])
        rng=np.random.default_rng(int(hashlib.sha256(testo.encode()).hexdigest()[:8],16)); ids=np.argsort(-(p+rng.random(N)*1e-3))[:3]
        v=MU+0.75*(V[ids[0]]-MU)+0.3*(V[ids[1]]-MU)+0.2*(V[ids[2]]-MU); r=rng.normal(0,1,768); r/=np.linalg.norm(r); v=v/np.linalg.norm(v)+0.80*r; v/=np.linalg.norm(v)
        i=hashlib.sha256(f"gemini-embedding-001|{tipo}|768|{testo}".encode()).hexdigest()
        k.execute("insert into clone_vettori(impronta,tipo,testo,vettore) values (%s,%s,%s,%s::vector) on conflict do nothing",(i,tipo+"_FINTO",testo,'['+','.join('%.7g'%x for x in v)+']'))
def togli():
    k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor(); k.execute("delete from public.clone_vettori where tipo like '%\\_FINTO'"); print("finti tolti:",k.rowcount)
if __name__=="__main__": togli()
