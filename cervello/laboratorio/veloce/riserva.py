import sys,json; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi
O={"banco":True,"sonno":"a mano","tempo":True,"continuita":True,"modo":True,"svelto":True}; ora=1798345000000
def ev(d):
    o=[]
    for e in d.get("eventi",[]):
        try: o.append(json.loads(e) if isinstance(e,str) else e)
        except ValueError: pass
    return o
def m(t): return [{"role":"user","content":t,"quando":ora}]
b=lambda t,p,**k: chiedi({"a_secco":True,"adesso":ora,"organi":{**O,**k.pop("org",{})},"dispositivo":"iphone","strumenti_client":k.pop("sc",[]),"messaggi":m(t),**k},p)
v=lambda d:[(r.get("model"),(r.get("thinking") or {}).get("type"),(r.get("output_config") or {}).get("effort"),len(r["messages"])) for r in d.get("richieste",[]) if r.get("stream")]
print("rifiuto, 1a frase:",v(b("ciao Jarvis, come va stamattina",9007))); d=b("che si dice di bello",9007); print("rifiuto, 2a frase:",v(d),[e for e in ev(d) if e.get("t") in("testo","errore")][:3])
d=b("mostrami le note di ieri",9006,assalto=True); print("giri con strumenti:",v(d))
sc=["regia","immagini_cerca","musica_riproduci","calendario_leggi","foto_cerca","messaggio"]
d=b("fammi vedere le foto dei treni",9006,assalto=True,sc=sc); cl=[e for e in ev(d) if e.get("t") in("client","sospeso")]; print("va al telefono:",[ (e["t"],e.get("modello")) for e in cl], v(d))
if cl:
    e=cl[0]; ris=[{"tool_use_id":r["id"],"content":"fatto"} for r in e.get("richieste",[])]
    d2=chiedi({"a_secco":True,"adesso":ora,"organi":O,"dispositivo":"iphone","strumenti_client":sc,"continua":{**{k:e[k] for k in("lavoro","risultati_server","modello","azioni","detto") if k in e},"risultati":ris}},9006)
    print("torna dal telefono:",v(d2),d2.get("errore"),[x for x in ev(d2) if x.get("t") in("testo","errore")][:2])
for t in ["quanto fa il 22 per cento di 1300","meglio andare a piedi o prendere il tram?","quanti giorni mancano a Capodanno","pensaci bene e dimmi cosa fare","sveglia alle 14:30","grazie, sei un grande"]: print(t,"→",v(b(t,9006)))
