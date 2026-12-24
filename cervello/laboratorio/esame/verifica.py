# ogni domanda contro la memoria COM'ERA A QUELL'ORA (macchina del tempo): le prove ci sono? contengono le chiavi? chi altro le contiene?
import re, sys, psycopg
from datetime import datetime, timezone, timedelta
sys.path.insert(0,'.')
from domande import E
Z=timezone(timedelta(hours=1)); norm=lambda t: re.sub(r'\s+',' ',t)
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor(); k.execute("set search_path to public, extensions")
NUCLEO={"profilo","persone","casa","lessico"}; guai=0; memo={}
def righe(ora):
    if ora in memo: return memo[ora]
    t=datetime.fromisoformat(ora).replace(tzinfo=Z); r={}
    k.execute("select id,fatto,categoria from clone_memoria_al(%s) where scade is null or scade>=%s::date",(t,ora[:10])); r.update({f"f{i}":(norm(f),c) for i,f,c in k.fetchall()})
    k.execute("select id,riassunto from clone_episodi_al(%s) where riservato is null and not banale",(t,)); r.update({f"e{i}":(norm(f),"episodio") for i,f in k.fetchall()})
    k.execute("select id,testo from clone_ricordi_al(%s)",(t,)); r.update({f"r{i}":(norm(f),"ricordo") for i,f in k.fetchall()})
    memo[ora]=r; return r
solo=0
for e in E:
    if not e["chiavi"]: continue
    R=righe(e["ora"]); note=[]; trovate=[[i for i,(t,c) in R.items() if re.search(c0,t)] for c0 in e["chiavi"]]
    for c0,m in zip(e["chiavi"],trovate):
        if not m: note.append("!! CHIAVE SENZA RIGA: "+c0)
    for p in e["prove"]:
        if p not in R: note.append(f"!! prova {p} non c'è a quell'ora")
        elif not any(p in m for m in trovate): note.append(f"!! prova {p} senza chiave")
    fuori=sorted({x for m in trovate for x in m}-set(e["prove"]))
    if fuori: note.append("anche: "+" ".join(fuori))
    if sum(any(R[x][1] in NUCLEO for x in m) for m in trovate)>=e["minimo"]: note.append("(basta il nucleo)"); solo+=1
    if any(n.startswith("!!") for n in note): guai+=1
    if note: print(e["n"],e["tipo"][:5],"|",e["domanda"],"|"," ; ".join(note))
print("domande con guai:",guai,"| risolte già dal nucleo:",solo,"su",sum(1 for e in E if e["chiavi"]))
