import sys, json; A=sys.argv[1:]; sys.argv=["x"]
from voto45 import *
p=json.loads(A[0]) if A else {}; org=json.loads(A[1]) if len(A)>1 else {"cancello":True}
for i,f in enumerate(F):
    c=f["corpo"]; r=chiedi({"solo_banco":True,"adesso":c["prova_quando"],"al_passato":True,"messaggi":c["messaggi"],"organi":{**O,**org},"banco_prova":p},9001)
    v=[E.get((i,x[:90])) for x in r["righe"]]; ep=[k["id"] for k in r["candidati"] if k["tipo"]=="episodio" and k["dentro"]]
    print(f"#{i:2} {'chiede' if r['chiede'] else 'dice  '} righe {len(v):2} sì {sum(x in(1,2) for x in v):2} no {sum(x==0 for x in v):2} ? {sum(x is None for x in v)} | conv {len(ep)} sì {sum((i,e) in EPS for e in ep)} | {c['messaggi'][-1]['content'][:80]}")
