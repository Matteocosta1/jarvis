# Il talamo tocca il ragionamento? Su tutte le frasi vere: modello, sforzo, ragionamento, tetto di parole, strumenti e scelta degli strumenti della prima richiesta, organi accesi con e senza talamo, e JARVIS. Zero dollari
import sys,json,hashlib,collections; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo']
from conto import *
CH=("model","thinking","output_config","max_tokens","tool_choice","temperature")
def scheda(z): return {**{k:json.dumps(z.get(k),sort_keys=True) for k in CH},"strumenti":hashlib.md5(json.dumps(z.get("tools"),sort_keys=True,ensure_ascii=False).encode()).hexdigest()[:8]}
V={"jarvis":SPENTO,"organi":{**TUTTO,"talamo":False},"talamo":TUTTO}; R=collections.defaultdict(dict)
for v,o in V.items():
    if v!="jarvis": sq("delete from clone_dialogo")
    for c in C:
        ep=c["ep"]; F=c["frasi"]
        for k,x in enumerate(F):
            nn=f"{ep}-{x['k']}"
            if nn in FUORI: continue
            g=giro(telefono(storia(ep,F,k)[-40:],x["t"],o,nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),copione=[K[nn]["r"]],modo=v!="jarvis"),P)
            z=next(z for z in g["richieste"] if z.get("stream")); R[nn][v]=scheda(z)
print("frasi",len(R))
for a,b in (("organi","talamo"),("jarvis","talamo")):
    d=collections.Counter(k for x in R.values() for k in x[a] if x[a][k]!=x[b][k]); print(f"{a} → {b}: uguali in tutto {sum(x[a]==x[b] for x in R.values())} su {len(R)}; diverse per voce {dict(d)}")
for v in V: print(v,collections.Counter((x[v]["model"],x[v]["output_config"],x[v]["thinking"]) for x in R.values()).most_common(6))
