import sys,json; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True}
F=json.load(open('dati/frasi45.json')); u=v=0; cars=[]
def req(c,p,o,**k): return chiedi({"messaggi":c["messaggi"],"dispositivo":"iphone","strumenti_client":[],"adesso":c["prova_quando"],"a_secco":True,"organi":o,**k},p).get("richieste",[])
S=lambda r:json.dumps(r,ensure_ascii=False)
for f in F:
    c=f["corpo"]; u+= S(req(c,9001,{"banco":False}))==S(req(c,9003,{"banco":False})) ; v+= S(req(c,9001,O))==S(req(c,9005,O))
    r=[q for q in req(c,9001,{**O,"corte":True}) if q.get("stream")][0]; o=[q for q in req(c,9001,O) if q.get("stream")][0]
    t=r["messages"][-1]["content"]; t=t if isinstance(t,str) else "\n".join(b.get("text","") for b in t)
    cars.append((len(r["system"][0]["text"]),len(o["system"][0]["text"]),t.count("[Regole · ")))
print("spento = JARVIS",u,"/45 · spento = clone v30",v,"/45 · istruzioni corte",cars[0][0],"contro",cars[0][1],"· schede per frase",sum(x[2] for x in cars)/45)
