# la versione nuova deve dare a Claude esattamente le stesse cose di quella di prima. Richieste vere del telefono, a vuoto
import sys,json,difflib,time; from concurrent.futures import ThreadPoolExecutor
A,B=int(sys.argv[1]),int(sys.argv[2]); FILE=sys.argv[3:]; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import telefono,chiedi,TUTTO
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
V={"base":{"banco":False},"memoria":MEM,"tutto":TUTTO}; P=ThreadPoolExecutor(2)
for f in FILE:
    X=json.load(open(f))
    for v,o in V.items():
        for passato in (True,False):
            ug=0; div=[]; err=0
            for x in X:
                b=telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x.get("nome",False),mente=x.get("mente") if o.get("mente") else None,secco=True,posto=False,passato=passato)
                ra,rb=P.map(lambda p: chiedi(b,p),(A,B)); qa,qb=[next((z for z in (r.get("richieste") or []) if z.get("stream")),None) for r in (ra,rb)]
                if qa is None or qb is None: err+=1; div.append((x["n"],str(rb.get("errore") or rb.get("eventi"))[:200])); continue
                if qa==qb and ra.get("mancanti")==rb.get("mancanti"): ug+=1
                else:
                    t=lambda q:"\n".join([s["text"] for s in q["system"]]+[json.dumps(m,ensure_ascii=False) for m in q["messages"]]); d=[l[:200] for l in difflib.unified_diff(t(qa).replace("\\n","\n").split("\n"),t(qb).replace("\\n","\n").split("\n"),lineterm="",n=0) if not l.startswith(("---","+++","@@"))]; div.append((x["n"],d[:4]))
            print(f.split("/")[-1],v,"allora" if passato else "adesso",f"{ug} su {len(X)}","errori" if err else "",div[:3],flush=True)
