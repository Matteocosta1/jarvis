# tutte le frasi dei riassunti che l'insula considera «che cosa gli hanno cambiato», su 43 giorni: serve per vedere che cosa cambia toccando le parole
import sys,json,re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi; from sq import sq
O={"banco":False,"mente":True,"insula":True}; T=[int(r[0].timestamp()*1000) for r in sq("select date_trunc('day',g)+interval '20 hours' from generate_series('2026-11-08'::timestamptz,'2026-12-20'::timestamptz,'1 day') g")]; o=[]
for q in T:
    r=chiedi({"adesso":q,"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":"come ti senti col cervello nuovo","quando":q}],"banco_prova":{"mente":[],"copione":["Bene, Sir."]},"a_secco":True},9001)
    R=[z for z in r["richieste"] if z.get("stream")][0]; u=R["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); a=re.search(r"\n(\[Tu adesso: (?!…)[^\n]*)",u)
    r=chiedi({"adesso":q,"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":"come stai","quando":q}],"banco_prova":{"mente":[],"copione":["Bene, Sir."]},"a_secco":True},9001)
    R=[z for z in r["richieste"] if z.get("stream")][0]; u=R["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); b=re.search(r"\n(\[Tu adesso: (?!…)[^\n]*)",u); o.append([q,a and a.group(1),b and b.group(1)])
json.dump(o,open(f'/home/claude/lab/run/suoi_{sys.argv[1]}.json','w'),ensure_ascii=False); print(len(o),"giorni; con almeno una novità",sum("Di vero" in (x[1] or "") and "non lo sai" not in x[1] for x in o),"| come stai con qualcosa",sum("Di vero" in (x[2] or "") for x in o))
