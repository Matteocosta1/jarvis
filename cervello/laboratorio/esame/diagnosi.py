# solo metà aperta: per ogni domanda, dove stanno i ricordi con la risposta fra i candidati del banco e perché restano fuori
import json, re, sys
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
import psycopg
from chiedi import chiedi
from domande import E
from misura import ms, norm
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres").cursor()
testi={}
for t,c in (("fatto","select id,fatto from clone_memoria union all select memoria_id, fatto from clone_memoria_storia"),("episodio","select id,riassunto from clone_episodi"),("ricordo","select id,testo from clone_ricordi")):
    k.execute(c)
    for i,x in k.fetchall(): testi.setdefault((t,int(i)),[]).append(norm(x or ""))
if __name__=="__main__":
    for e in E:
        if e["meta"]!="aperta" or not e["chiavi"]: continue
        r=chiedi({"solo_banco":True,"prova_quando":ms(e["ora"]),"al_passato":e["ora"]<"2026-12-20","adesso":ms(e["ora"]),"messaggi":[{"role":"user","content":e["domanda"],"quando":ms(e["ora"])}]})
        cand=r.get("candidati") or []
        giusti=[(n+1,c) for n,c in enumerate(cand) if any(re.search(x,t) for x in e["chiavi"] for t in testi.get((c["tipo"],c["id"]),[]))]
        print("#%d %-13s «%s» minimo %d | candidati %d, dentro %d"%(e["n"],e["tipo"],e["domanda"][:70],e["minimo"],len(cand),sum(c["dentro"] for c in cand)))
        for n,c in giusti[:5]: print("     %2d° %-8s sem %.3f att %.3f %-28s %s  %s"%(n,c["tipo"],c["sem"],c["att"],c["via"],"DENTRO" if c["dentro"] else "fuori ",c["testo"][:60]))
        if not giusti: print("     (nessun candidato con la risposta)", [ (c["tipo"],c["sem"],c["att"],c["testo"][:40]) for c in cand[:2]])
