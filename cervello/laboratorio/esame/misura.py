# La misura gratuita dell'esame: per ogni domanda guarda la richiesta che JARVIS manderebbe a Claude (a secco) e controlla se le prove ci sono.
# Uso: misura.py [--finti] [--meta aperta|chiusa] [--solo-mancanti]
# --finti: riempie i vettori che mancano con vettori di prova (serve solo a collaudare lo strumento: i numeri non valgono)
import json, re, sys, hashlib, math
from collections import defaultdict
from datetime import datetime, timezone, timedelta
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from chiedi import chiedi
from domande import E
Z=timezone(timedelta(hours=1)); norm=lambda t: re.sub(r'\s+',' ',t)
ms=lambda o:int(datetime.fromisoformat(o).replace(tzinfo=Z).timestamp()*1000)
meta=sys.argv[sys.argv.index("--meta")+1] if "--meta" in sys.argv else None
def corpo(e,banco): return {"a_secco":True,"adesso":ms(e["ora"]),"al_passato":e["ora"]<"2026-12-20","organi":{"banco":banco},"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":e["domanda"],"quando":ms(e["ora"])}]}
def cerca(e): 
    c={"adesso":ms(e["ora"]),"al_passato":e["ora"]<"2026-12-20"}
    return [chiedi({**c,"strumento":s,"dati":{k:e["domanda"]}}) for s,k in (("memoria_cerca","argomento"),("ricordi_cerca","query"),("conversazioni_cerca","cerca"))]
def pezzi(r,domanda):   # il primo pezzo è il nucleo (chi è, le sue persone, la casa, il lessico); l'ultimo ha la memoria di questo turno e la domanda
    q=max(r["richieste"],key=lambda q:len(json.dumps(q))); fisso=q.get("system"); fisso=fisso if isinstance(fisso,str) else "\n".join(x.get("text","") for x in fisso)
    parti=[p for m in q["messages"] for p in ([m["content"]] if isinstance(m["content"],str) else [y.get("text","") for y in m["content"]])]
    nucleo,ultimo=parti[0],parti[-1]; assert nucleo.startswith("[Memoria:") and ultimo.startswith("[Contesto:") and ultimo.rstrip().endswith(domanda),(domanda,ultimo[-200:])
    ultimo=ultimo.rstrip()[:-len(domanda)].split("\n[Come rispondere adesso")[0]
    memoria="\n".join(x for x in re.split(r"\n(?=\[)",ultimo) if re.match(r"\[(Memoria|Conversazioni precedenti|Riservato|Prima della pausa)",x) and "(ancora niente)" not in x)
    return nucleo, ultimo, memoria, fisso
def trovate(e,testo): return sum(1 for c in e["chiavi"] if re.search(c,norm(testo)))
if __name__=="__main__":
    es=[e for e in E if not meta or e["meta"]==meta]
    manc={}
    for e in es:
        for b in (False,True):
            for x in chiedi(corpo(e,b)).get("mancanti",[]): manc[x["testo"]]=x["tipo"]
        for r in cerca(e):
            for x in r.get("mancanti",[]): manc[x["testo"]]=x["tipo"]
    print("testi senza vettore:",len(manc))
    json.dump(sorted(manc),open("/home/claude/lab/esame/testi_mancanti.json","w"),ensure_ascii=False,indent=0)
    if "--solo-mancanti" in sys.argv: sys.exit()
    if manc and "--finti" not in sys.argv: sys.exit("servono i vettori veri: prima «vettori» sul clone, poi copiarli qui")
    if manc:
        from finti import metti; metti(manc)
    ris=[]; conta=defaultdict(lambda:[0,0,0,0])
    for e in es:
        riga={"n":e["n"],"tipo":e["tipo"],"meta":e["meta"]}
        for b,nome in ((False,"jarvis"),(True,"banco")):
            r=chiedi(corpo(e,b)); assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
            nucleo,turno,memoria,fisso=pezzi(r,e["domanda"])
            riga[nome]={"chiavi":trovate(e,nucleo+"\n"+turno),"nel_nucleo":trovate(e,nucleo),"righe":memoria.count("\n- "),"conversazioni":len(re.findall(r"(?:\[Conversazioni precedenti: | · )\(",memoria)),"car":len(memoria),"fisso":trovate(e,fisso)}
        t=" ".join(json.dumps(r.get("esito"),ensure_ascii=False) for r in cerca(e)); riga["cercando"]=trovate(e,t.replace('\\"','"'))
        ris.append(riga)
    json.dump(ris,open("/home/claude/lab/esame/risultati.json","w"),ensure_ascii=False,indent=0)
    M={e["n"]:e for e in E}
    print(f"{'tipo':14} {'domande':>7} | {'JARVIS pronto':>13} {'banco pronto':>12} {'trovabile':>9} | caratteri di memoria del turno: JARVIS, banco")
    for tipo in dict.fromkeys(e["tipo"] for e in es):
        R=[r for r in ris if r["tipo"]==tipo]; n=len(R); ok=lambda r,k:r[k]["chiavi"]>=M[r["n"]]["minimo"]
        med=lambda k:sum(r[k]["car"] for r in R)/n
        if M[R[0]["n"]]["chiavi"]: print(f"{tipo:14} {n:7} | {sum(ok(r,'jarvis') for r in R):13} {sum(ok(r,'banco') for r in R):12} {sum(r['cercando']>=M[r['n']]['minimo'] for r in R):9} | {med('jarvis'):8.0f} {med('banco'):8.0f}")
        else: print(f"{tipo:14} {n:7} | {'-':>13} {'-':>12} {'-':>9} | {med('jarvis'):8.0f} {med('banco'):8.0f}")
    c=[r["n"] for r in ris if r["jarvis"]["fisso"] or r["banco"]["fisso"]]; print("chiavi presenti anche nelle istruzioni fisse di JARVIS (domande):",c)
