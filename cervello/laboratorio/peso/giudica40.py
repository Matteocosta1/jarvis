# foglio alla cieca: 80 risposte mescolate, senza dire di chi sono. Dell'esame si stampa la risposta nota, mai la domanda
import json,random,re,sys; sys.argv=['x']; sys.path[:0]=['/home/claude/lab/esame','/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo','/home/claude/lab/esame']
from misura import norm
D=json.load(open('/home/claude/lab/run/m40/esiti.json')); X={x["n"]:x for x in json.load(open('/home/claude/lab/gen/memoria40.json'))}; S={s["n"]:s for s in json.load(open('/home/claude/lab/chiavi/memoria40.json'))}
T={}
for g in sorted(D["giri"],key=lambda g:g["passo"]):
    f=next((e for e in g["eventi"] if e.get("t")=="fine"),None); t=f["testo"] if f else "".join(e.get("d") or "" for e in g["eventi"] if e.get("t")=="testo")
    s=next((e["t"] for e in g["eventi"] if e.get("t") in("silenzio","aspetto")),None); T[g["e"]]=(T.get(g["e"],"")+" "+(t or "")+(f" <{s}>" if s else "")).strip()
if __name__=="__main__":
    E=sorted(T); random.SystemRandom().shuffle(E); json.dump({f"r{i+1}":e for i,e in enumerate(E)},open('/home/claude/lab/run/m40/busta.json','w'))
    F=[]
    for i,e in enumerate(E):
        n=e.split("|")[1]; s=S[n]; t=norm(T[e]); k=sum(1 for c in s["chiavi"] if re.search(c,t) or re.search(c,t.lower()))
        F.append(dict(r=f"r{i+1}",sez=s["sezione"],nota=s.get("risposta"),chiavi=s["chiavi"],minimo=s["minimo"],vecchie=s["vecchie"],domanda=None if s.get("esame") else " / ".join(m["content"] for m in X[n]["messaggi"] if m["content"]!="Metti un po' di musica." and m["content"]!="Subito, Sir."),trovate=k,testo=T[e]))
    json.dump(F,open('/home/claude/lab/run/m40/foglio.json','w'),ensure_ascii=False); print(len(F),"con le chiavi",sum(f["trovate"]>=f["minimo"] for f in F))
