# le correzioni che ha già dato su come parlargli: quante arrivano davanti a Claude quando servono? Come se le 45 frasi le dicesse oggi (tutte le correzioni ci sono già). Gratis
import sys, json, re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']; from chiedi import chiedi; from sq import sq
from datetime import datetime, timezone, timedelta
norm=lambda t: re.sub(r'\s+',' ',t); ora=int(datetime(2026,12,20,20,0,tzinfo=timezone(timedelta(hours=1))).timestamp()*1000)
F=json.load(open('/home/claude/lab/dati/frasi45.json')); FA={i:norm(t) for i,t in sq("select id,fatto from clone_memoria")}
R=[l.rstrip("\n").split("|") for l in open('/home/claude/lab/dialogo/modo_testi.txt')]; SEMPRE=[(t,[int(x) for x in f.split(",")]) for s,p,t,f in R if s=="sempre"]; SIT={s:(t,[int(x) for x in f.split(",")]) for s,p,t,f in R if s!="sempre"}
ATT={3:["stanco"],6:["parere","opere"],7:["parere"],25:["parere"],39:["parere"],35:["parere"],10:["carica"],21:["scherzo"],28:["opere"],32:["opere","parere"],31:["complimento"],33:["racconta"],24:["lavoro"]}
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True}
for nome,porta,org in (("JARVIS",9005,{"banco":False}),("clone di stamattina",9001,O),("clone col modo",9001,{**O,"cancello":True,"modo":True})):
    s=[0,0]; k=[0,0]; par=[0,0]
    for i,f in enumerate(F):
        dt=ora-f["corpo"]["prova_quando"]; ms=[{**m,**({"quando":m["quando"]+dt} if "quando" in m else {})} for m in f["corpo"]["messaggi"]]
        r=chiedi({"a_secco":True,"adesso":ora,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":ms},porta); assert r["valida"],r.get("mancanti")
        q=r["richieste"][0]; t=norm("\n".join(x if isinstance(x,str) else "\n".join(y.get("text","") for y in x) for x in [m["content"] for m in q["messages"]]))
        for testo,ids in SEMPRE:
            for id_ in ids: s[1]+=1; s[0]+=norm(testo) in t or FA[id_][:70] in t
        for sit in ATT.get(i,[]):
            testo,ids=SIT[sit]; par[1]+=1; par[0]+=norm(testo) in t or any(FA[x][:70] in t for x in ids)
            for id_ in ids: k[1]+=1; k[0]+=norm(testo) in t or FA[id_][:70] in t
    print(f"{nome:22} correzioni che valgono sempre: {s[0]/s[1]:4.0%} | correzioni della situazione: {k[0]} su {k[1]} ({k[0]/k[1]:.0%}); almeno una: {par[0]} su {par[1]}")
