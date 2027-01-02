# se JARVIS cerca con i suoi strumenti, la cosa è trovabile? Le tre ricerche, con le parole della domanda, nella memoria di allora. Gratis. Non stampa le domande
import sys,json,re; sys.path[:0]=['/home/claude/lab/peso']; sys.argv=['x']
from pronte40 import *; P=json.load(open('peso/pronte40.json')); from collections import Counter
bloc=Counter(); trov={}; manca=0
CAMPO={"memoria_cerca":"testo","ricordi_cerca":"testo","conversazioni_cerca":"testo"}
import subprocess
src=open('/home/claude/vivo/jarvis347_vivo.ts').read()
for st in CAMPO:
    i=src.index('{ name: "'+st+'"'); j=src.index("input_schema",i); pr=re.findall(r'(\w+): \{ type: "(\w+)"',src[j:j+900]); CAMPO[st]=pr[1][0]; print(st,pr[:6])
for x,s in zip(X,S):
    u=x["messaggi"][-1]["content"]; ok=[]
    for st,c in CAMPO.items():
        r=chiedi({"strumento":st,"dati":{c:u},"adesso":x["adesso"],"al_passato":True,"a_secco":True,"organi":{"banco":False}},9005); manca+=len(r.get("mancanti") or [])
        for n in r.get("registro") or []:
            if n["esito"] in("BLOCCATO","RIFIUTATO"): bloc[st,n["porta"],n["dove"][:60]]+=1
        t=norm(json.dumps(r.get("esito"),ensure_ascii=False)); t=t.lower() if s["vecchie"] else t
        ok.append(sum(1 for k in s["chiavi"] if re.search(k,t))>=s["minimo"])
    trov[x["n"]]=ok
print("bloccati",dict(bloc),"| vettori che mancano",manca)
for v in ("base","memoria"):
    no=[n for n in trov if not P[f"{v}|{n}"]]; print(v,"non davanti",len(no),"| di queste trovabili con una ricerca (stesse parole):",sum(any(trov[n]) for n in no),"| per strumento",[sum(trov[n][i] for n in no) for i in range(3)])
json.dump(trov,open('peso/cerca40.json','w'))
