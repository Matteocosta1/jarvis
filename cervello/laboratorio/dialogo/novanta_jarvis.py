# sulle 90 frasi mai usate, coi vettori veri: quante righe di memoria arrivano vicino alla frase a JARVIS e al clone, e quante di quelle che servono (etichette alla cieca) ci sono in tutt'e due
import sys,json,re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/dialogo','/home/claude/lab/run']
from chiedi import chiedi; from novanta import V; from etichette90 import etichette; from modo_nel_tempo import modo_al
S=json.load(open('/home/claude/lab/dialogo/frasi_nuove.json')); E=etichette(); n=lambda t: re.sub(r"\s+"," ",t).strip()
corpo=lambda t: n(re.sub(r"^\((?:[^()]|\([^()]*\))*\) ","",t))[:70]
T={}
for nome,org in (("JARVIS",{"banco":False}),("clone",V["v29"])):
    righe=car=si=tot=0; perc=[]
    for i,x in enumerate(S):
        r=chiedi({"a_secco":True,"adesso":x["adesso"],"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],**({"banco_prova":{"modo":modo_al(x["adesso"])}} if org.get("modo") else {})},9001)
        assert not r.get("mancanti"); q=next(q for q in r["richieste"] if q.get("stream")); m=q["messages"][-1]; u="\n".join(b.get("text","") for b in m["content"]) if isinstance(m["content"],list) else m["content"]
        L=[l for l in u.split("\n") if l.startswith("- (")]; righe+=len(L); car+=len(u); perc.append(len(L)); un=n(u)
        for (j,t),v in E.items():
            if j==i and v==1: tot+=1; si+=corpo(t) in un
    perc.sort(); T[nome]=(righe,car); print(f"{nome:7} righe di memoria vicino alla frase: {righe} (metà delle frasi ne ha più di {perc[45]}, massimo {perc[-1]}) | caratteri accanto alla frase, in media {car//90} | di quelle che servono ({tot}): {si}")
