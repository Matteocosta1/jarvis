import sys,json; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"schede":True}; ora=1798345000000
def ev(d):
    o=[]
    for e in d.get("eventi",[]):
        try: o.append(json.loads(e) if isinstance(e,str) else e)
        except ValueError: pass
    return o
def puli(x):
    if isinstance(x,dict): return {k:puli(v) for k,v in x.items() if k!="cache_control"}
    return [puli(v) for v in x] if isinstance(x,list) else x
norm=lambda c:[{"type":"text","text":c}] if isinstance(c,str) else puli(c)
def prefisso(a,b):
    if puli(a["system"])!=puli(b["system"]): return "istruzioni diverse"
    if puli(a.get("tools"))!=puli(b.get("tools")): return "strumenti diversi"
    for i,(x,y) in enumerate(zip(a["messages"],b["messages"])):
        if x["role"]!=y["role"] or norm(x["content"])!=norm(y["content"]): return f"messaggio {i} cambiato"
    return "uguale"
sc=["regia","immagini_cerca","musica_riproduci","calendario_leggi","foto_cerca","messaggio"]
tx=lambda r:json.dumps(r["messages"][-1]["content"],ensure_ascii=False)
for nome,org in(("clone",O),("clone + corte",{**O,"corte":True}),("clone + corte + 5.6",{**O,"corte":True,"sonnet56":True,"svelto":True}),("clone + svelto",{**O,"svelto":True})):
    for t in("mostrami le note di ieri","fammi vedere le foto dei treni"):
        base=dict(a_secco=True,adesso=ora,organi=org,dispositivo="iphone",strumenti_client=sc)
        d=chiedi({**base,"assalto":True,"messaggi":[{"role":"user","content":t,"quando":ora}]},9001); R=[r for r in d.get("richieste",[]) if r.get("stream")]
        cl=[e for e in ev(d) if e.get("t") in("client","sospeso")]
        if cl:
            e=cl[0]; ris=[{"tool_use_id":r["id"],"content":"fatto"} for r in e.get("richieste",[])]
            d2=chiedi({**base,"continua":{**{k:e[k] for k in("lavoro","risultati_server","modello","azioni","detto") if k in e},"risultati":ris}},9001); R+=[r for r in d2.get("richieste",[]) if r.get("stream")]
        print(nome,"|",t,"| giri",len(R),"| modello",{r["model"] for r in R},"pensiero",{(r.get("thinking") or {}).get("type") for r in R},"| prefisso",[prefisso(a,b) for a,b in zip(R,R[1:])],"| schede nella frase",tx(R[0]).count("[Regole · "),"e dopo gli strumenti",[tx(r).count("[Regole · ") for r in R[1:]],[x for x in ev(d) if x.get("t")=="errore"][:1])
