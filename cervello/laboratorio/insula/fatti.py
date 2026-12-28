# quanti ricordi finiscono accanto a ogni frase, e quanti pesanti che lui non ha nominato
import json,re,collections,sys
PESA=re.compile(r"\b(?:mort[oaie]|lutto|funerale|orfan|cimitero|scompars[oa]|tradi)",re.I)
def fatti(u):
    k=[m.start() for m in re.finditer(r"\[Memoria",u)]
    if not k: return []
    s=u[k[-1]:]; b=s.find("]\n["); return re.findall(r"(?m)^- (\([^\n]*)",s[:b if b>0 else None])
for n in sys.argv[1:]:
    X=[x for x in json.load(open(f'/home/claude/lab/run/rivivi_{n}.json')) if "errore" not in x]; N=[]; P=0; cs=[]
    for x in X:
        F=[f for f in fatti(x["u"]) if not f.startswith(("(ricordi che","(nessun ricordo"))]; N.append(len(F)); P+=any(PESA.search(f) for f in F) and not PESA.search(x["f"])
    N.sort(); print(n,"| fatti a frase: media",round(sum(N)/len(N),1),"mediana",N[len(N)//2],"più di 12:",sum(k>12 for k in N),"| frasi con un fatto pesante non nominato",P,"| caratteri accanto, mediana",sorted(x["car"] for x in X)[len(X)//2])
