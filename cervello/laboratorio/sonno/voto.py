# quante domande trovano la risposta già davanti a Claude: JARVIS, banco 11, banco 11 + appunti della notte. Gratis (a secco).
# Uso: voto.py [--giro "a mano"] [--etichetta x]   — dell'esame solo totali
import sys, json, re, time; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from math import comb
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone, timedelta
from chiedi import chiedi
from domande import E
from misura import corpo, pezzi, norm
import os
giro=sys.argv[sys.argv.index("--giro")+1] if "--giro" in sys.argv else (os.environ.get("GIRO") or "a mano")   # il giro di appunti da usare
ora=int(datetime(2026,12,20,20,0,tzinfo=timezone(timedelta(hours=1))).timestamp()*1000)
M=[{"n":f"m{d['ep']}","tipo":"conversazioni","meta":"mie","domanda":d["domanda"],"chiavi":d["chiavi"],"minimo":1,"mio":True} for d in json.load(open('/home/claude/lab/sonno/domande.json'))]
PROVA=json.loads(sys.argv[sys.argv.index('--prova')+1]) if '--prova' in sys.argv else {}   # manopole diverse, solo per confrontare
def richiesta(e,modo):
    if '+' in modo:   # tutto+c = col cancello, tutto+cm = cancello e regole di dialogo a parte
        b=richiesta(e,modo.split('+')[0]); b['organi'].update({**({'cancello':True} if 'c' in modo.split('+')[1] else {}),**({'modo':True} if 'm' in modo.split('+')[1] else {}),**({'ricerca':True,'abitua':True,'amigdala':True,'schede':True} if 'z' in modo.split('+')[1] else {}),**({'svelto':True,'cingolo':True,'mente':True,'dopamina':True,'insula':True} if 'd' in modo.split('+')[1] else {}),**({'talamo':True} if 't' in modo.split('+')[1] else {}),**({'corte':True} if 'k' in modo.split('+')[1] else {})}); return b
    b=corpo(e,not modo.startswith("JARVIS")) if not e.get("mio") else {"a_secco":True,"adesso":ora,"organi":{"banco":not modo.startswith("JARVIS")},"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":e["domanda"],"quando":ora}]}
    if modo in ("notte","tutti","clone"): b["organi"]["sonno"]=giro
    if modo in ("tempo","tutti","clone"): b["organi"]["tempo"]=True
    if modo in ("notte","tutti","clone","seguito","tutto"): b["organi"]["sonno"]=giro
    if modo=="tutto": b["organi"].update({"tempo":True,"seguito":True,"indice":True,"sapere":True,"continuita":True})   # tutti gli organi accesi
    if modo=="gratis": b["organi"].update({"tempo":True,"indice":True,"sapere":True,"continuita":True})   # solo quello che non ha bisogno di un modello
    if modo=="seguito": b["organi"].update({"tempo":True,"seguito":True})   # … e l'organo 5
    if modo in ("clone","seguito"): b["organi"].update({"sapere":True,"continuita":True})   # tutto quello che c'è, più i pezzi di JARVIS
    if PROVA and not modo.startswith('JARVIS'): b['banco_prova']=PROVA
    return b
def una(a):
    e,modo=a; t=time.time(); r=chiedi(richiesta(e,modo),9005 if modo=="JARVIS" else int(os.environ.get('PORTA') or 9001))   # 9005: la versione 23, col tetto di 400 come JARVIS
    assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
    nu,tu,mem,_=pezzi(r,e["domanda"]); k=sum(1 for c in e["chiavi"] if re.search(c,norm(nu+"\n"+tu))); return (k>=e["minimo"] if e["chiavi"] else None,len(mem),round((time.time()-t)*1000))
def giri(modo,L):
    with ThreadPoolExecutor(2) as px: return dict(zip([e["n"] for e in L],px.map(una,[(e,modo) for e in L])))
MODI=sys.argv[sys.argv.index("--modi")+1].split(",") if "--modi" in sys.argv else ["JARVIS","banco","notte","tutti"]
def p1(v,s): n=v+s; return sum(comb(n,k) for k in range(max(v,s),n+1))/2**n if n else 1.0
if __name__=="__main__":
    ris={m:{**giri(m,E),**giri(m,M)} for m in MODI}
    json.dump(ris,open('/home/claude/lab/sonno/voto'+(("_"+sys.argv[sys.argv.index("--etichetta")+1]) if "--etichetta" in sys.argv else "")+'.json','w'))
    for nome,L in (("esame aperta",[e for e in E if e["meta"]=="aperta"]),("esame chiusa",[e for e in E if e["meta"]=="chiusa"]),("mie 85",M)):
        con=[e for e in L if e["chiavi"]]; print(f"{nome} ({len(con)} con risposta)")
        for m in ris:
            ok={e["n"]:ris[m][e["n"]][0] for e in con}; riga=f"   {m:10} pronte {sum(ok.values()):3} | caratteri di memoria {sum(ris[m][e['n']][1] for e in L)/len(L):5.0f}"
            for altro in [x for x in ("JARVIS","banco","notte") if x in ris]:
                if m!="JARVIS" and altro!=m and not (m=="banco" and altro=="notte"): v=sum(ok[e["n"]] and not ris[altro][e["n"]][0] for e in con); s=sum(ris[altro][e["n"]][0] and not ok[e["n"]] for e in con); riga+=f" | contro {altro}: +{v} −{s} (caso {p1(v,s):.4f})"
            print(riga)
    q=[e for e in E if not e["chiavi"]]; print("domande dove la memoria non serve o non c'è la risposta (40), caratteri:",{m:round(sum(ris[m][e['n']][1] for e in q)/len(q)) for m in ris},"| ms mediani",{m:sorted(x[2] for x in ris[m].values())[len(ris[m])//2] for m in ris})
