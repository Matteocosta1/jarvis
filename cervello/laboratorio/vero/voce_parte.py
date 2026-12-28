# Quando attacca la voce? Il Claude finto scrive al passo di quello vero (dal registro di JARVIS: 4,5–9 ms a token), e qui si applica la regola dell'app (Jarvis 2.swift, «accodaVoce»): si parla alla prima frase finita e seguita da uno
# spazio, o alla prima virgola se la frase è lunga. JARVIS com'è contro il clone con tutto acceso, stesse risposte: 96 vere dei due giri e quelle del copione. Zero dollari
import sys,json,re; sys.path[:0]=['/home/claude/lab/vero']
from telefono import *
LENTO=17; TAG=re.compile(r"\[[^\]]*\]")
def parte(ev,arr):
    buf=""; 
    for e,t in zip(ev,arr):
        if e.get("t")=="testo":
            buf+=e["d"]; C=buf; taglio=None
            for k in range(len(C)-1):
                if C[k] in ".!?…;:\n" and C[k+1].isspace(): taglio=k+1
            if taglio is None and len(C)>=28:
                v=[k for k in range(len(C)-1) if C[k]=="," and C[k+1].isspace()]
                if v and v[-1]>=12: taglio=v[-1]+1
            if taglio and re.search(r"[^\W\d_]|\d",TAG.sub("",C[:taglio])): return t,C[:taglio]
        if e.get("t")=="fine": return t,buf or e.get("testo","")
    return None,buf
R=json.load(open('/home/claude/lab/cingolo/risposte.json')); from copione import K
X=[(x["r"],"ascolto, neutro") for x in R]+[(v["r"],v["tag"]) for v in K.values() if v["chi"]=="io" and not v.get("strumento")]
N=int(sys.argv[1]) if len(sys.argv)>1 else len(X); X=X[:N]
Q=1797861600000; out=[]
for r,tag in X:
    riga=[]
    for o,c in ((SPENTO,r),(TUTTO,f"[{tag}] {r}")):
        z=chiedi(telefono([{"role":"user","content":"e poi ti volevo dire una cosa","quando":Q}],Q,o,copione=[c],passato=False,modo=False,altro={"banco_prova":{"copione":[c],"lento":LENTO,"modo":[],"mente":[]}})); ev=eventi(z); t,d=parte(ev,z["ms"]["arrivi"]); riga+=[t-z["ms"]["claude"][0] if t else None,d]
    out.append((*riga,r))
ok=[x for x in out if x[0] is not None and x[2] is not None]; med=lambda L:sorted(L)[len(L)//2]; D=[x[2]-x[0] for x in ok]
print("risposte",len(ok),"| dalla domanda a Claude alla voce: JARVIS",med([x[0] for x in ok]),"ms, clone",med([x[2] for x in ok]),"ms | in più: mediana",med(D),"p90",sorted(D)[int(len(D)*.9)],"massimo",max(D),"| attacca alla virgola: JARVIS",sum(x[1].rstrip().endswith(",") for x in ok),"clone",sum(x[3].rstrip().endswith(",") for x in ok))
json.dump(out,open('/home/claude/lab/vero/voce_parte.json','w'),ensure_ascii=False)
for x in sorted(ok,key=lambda x:x[0]-x[2])[:8]: print(x[2]-x[0],"|",x[1][:70],"|",x[3][:120])
