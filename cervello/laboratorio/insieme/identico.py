# a organi spenti il clone fa esattamente quello che fa JARVIS, anche quando il turno finisce in un'altra richiesta (risposta preparata, strumento sospeso, strumento del telefono)
import sys,json; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi
F=json.load(open('dati/frasi45.json')); O={"banco":False}; S=lambda r:json.dumps(r,ensure_ascii=False,sort_keys=True)
def m(p,**k): return chiedi({"organi":O,"dispositivo":"iphone","a_secco":True,**k},p)
def ev(r): return [json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]
conta={}
def pari(n,a,b): x=conta.setdefault(n,[0,0]); x[1]+=1; x[0]+= a==b
for f in F:
    c=f["corpo"]; base=dict(messaggi=c["messaggi"],strumenti_client=[],adesso=c["prova_quando"])
    A,B=(m(p,**base) for p in (9001,9003)); pari("turno normale",S(A["richieste"]),S(B["richieste"]))
    A,B=(m(p,**base,anticipo=True) for p in (9001,9003)); a,b=(next((e for e in ev(r) if e.get("t")=="fine"),None) for r in (A,B)); pari("risposta preparata",S([A["richieste"],a]),S([B["richieste"],b]))
    if a and a.get("lavoro"):
        X,Y=(m(p,adesso=c["prova_quando"],anticipo_adottato={"lavoro":a["lavoro"],"testo":a["testo"]}) for p in (9001,9003)); pari("adottata",S([ev(X),X["richieste"]]),S([ev(Y),Y["richieste"]]))
        L=a["lavoro"][:-1]+[{"role":"assistant","content":[{"type":"text","text":"Controllo."},{"type":"tool_use","id":"toolu_prova1","name":"ora_esatta","input":{}}]}]
        X,Y=(m(p,adesso=c["prova_quando"],strumenti_client=[],continua={"lavoro":L,"modello":"claude-sonnet-5-5|voce","azioni":[],"detto":"Controllo.","esegui":True}) for p in (9001,9003)); pari("strumento sospeso e poi eseguito",S([X["richieste"],ev(X)]),S([Y["richieste"],ev(Y)]))
        X,Y=(m(p,adesso=c["prova_quando"],strumenti_client=[],continua={"lavoro":L,"modello":"claude-sonnet-5-5|voce","azioni":[],"detto":"Controllo.","risultati":[{"tool_use_id":"toolu_prova1","content":"fatto"}]}) for p in (9001,9003)); pari("strumento del telefono",S([X["richieste"],ev(X)]),S([Y["richieste"],ev(Y)]))
print({k:f"{a} su {b}" for k,(a,b) in conta.items()})
