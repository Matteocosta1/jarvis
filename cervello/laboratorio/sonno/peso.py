# quanta memoria arriva davanti a Claude per ogni frase vera, con la memoria di quell'ora: JARVIS, banco, clone completo
import sys, json, re; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from chiedi import chiedi
from misura import pezzi
F=json.load(open('/home/claude/lab/dati/frasi45.json')); T={}
for nome,porta,org in (("JARVIS",9005,{"banco":False}),("banco",9001,{"banco":True}),("clone",9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True})):
    car=[];ms=[];sez={}
    for f in F:
        c=f["corpo"]; r=chiedi({"a_secco":True,"adesso":c["prova_quando"],"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":c["messaggi"]},porta)
        q=max(r["richieste"],key=lambda q:len(json.dumps(q))); parti=[p for m in q["messages"] for p in ([m["content"]] if isinstance(m["content"],str) else [y.get("text","") for y in m["content"]])]; u=parti[-1]
        s=[x for x in re.split(r"\n(?=\[)",u) if re.match(r"\[(Memoria|Conversazioni precedenti|Riservato|Prima della pausa)",x) and "(ancora niente)" not in x]; car.append(sum(map(len,s)))
        for x in s: k=x.split(":")[0].split(",")[0][:26]; sez[k]=sez.get(k,0)+len(x)/len(F)
    print(f"{nome:8} {sum(car)/len(car):6.0f} caratteri in media |",{k:round(v) for k,v in sez.items()})
