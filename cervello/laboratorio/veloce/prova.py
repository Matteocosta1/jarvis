import sys,json,re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi; from sq import sq; from collections import Counter,defaultdict
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"schede":True}
F=json.load(open('/home/claude/lab/dati/frasi45.json'))
def req(c,p,o,**k): return chiedi({"messaggi":c["messaggi"],"dispositivo":"iphone","strumenti_client":[],"adesso":c["prova_quando"],"a_secco":True,"organi":o,**k},p).get("richieste",[])
u=v=w=0; altri=Counter(); modi=Counter()
for f in F:
    c=f["corpo"]
    if req(c,9006,{"banco":False})==req(c,9003,{"banco":False}) or json.dumps(req(c,9006,{"banco":False}))==json.dumps(req(c,9001,{"banco":False})): u+=1
    a=req(c,9001,O); b=req(c,9006,O); s=req(c,9006,{**O,"svelto":True})
    v+= a==b
    ok=len(a)==len(s)
    for x,y in zip(a,s):
        d={k for k in set(x)|set(y) if x.get(k)!=y.get(k)}; altri.update(d)
        if d-{"thinking"}: ok=False
        modi[(y.get("model"),json.dumps(y.get("thinking")),json.dumps(y.get("output_config")))]+=1
    w+=ok
print("svelto spento, organi spenti = JARVIS:",u,"/45 | svelto spento, organi accesi = clone v30:",v,"/45 | svelto acceso, cambia solo «thinking»:",w,"/45",dict(altri)); 
for k,n in modi.items(): print(n,k)
