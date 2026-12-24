import json, difflib, sys
from chiedi import chiedi
frasi=json.load(open('dati/frasi45.json')); ug=0; diff={}
def corpo(f):
    c=f["corpo"]; return {"messaggi":c["messaggi"],"dispositivo":"iphone","strumenti_client":[],"adesso":c["prova_quando"]}
for f in frasi:
    a=chiedi({**corpo(f),"a_secco":True,"organi":{"banco":False}},9001); b=chiedi(corpo(f),9003)
    if not a.get("richieste") or not b.get("richieste"): diff.setdefault("senza richiesta",[]).append((f["n"],len(a.get("richieste",[])),len(b.get("richieste",[])),a.get("eventi"),b.get("eventi"))); continue
    ra=max(a["richieste"],key=lambda q:len(json.dumps(q))); rb=max(b["richieste"],key=lambda q:len(json.dumps(q)))
    if ra==rb: ug+=1; continue
    for k in set(ra)|set(rb):
        if ra.get(k)!=rb.get(k):
            x,y=json.dumps(ra.get(k),ensure_ascii=False),json.dumps(rb.get(k),ensure_ascii=False); i=next((j for j,(p,q) in enumerate(zip(x,y)) if p!=q),min(len(x),len(y)))
            diff.setdefault(k,[]).append((f["n"],x[max(0,i-60):i+100],y[max(0,i-60):i+100]))
print(f"richieste identiche a JARVIS 345 puro: {ug} su {len(frasi)}")
for k,v in diff.items(): print(k,len(v)); [print("   ",z) for z in v[:3]]
