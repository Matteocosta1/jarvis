# quante volte esce l'avviso «se non c'è, dillo invece di inventare»: sulle domande mai dette (deve), su quelle con risposta (non deve), su quelle qualsiasi
import sys, json; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/sonno')
from concurrent.futures import ThreadPoolExecutor
from chiedi import chiedi
from domande import E
from misura import corpo
import voto as V
fr=[{"messaggi":f["corpo"]["messaggi"],"adesso":f["corpo"]["prova_quando"]} for f in json.load(open('/home/claude/lab/dati/frasi45.json'))]
def una(a):
    b,org=a; r=chiedi({"solo_banco":True,**{k:v for k,v in b.items() if k in("messaggi","adesso","al_passato")},"organi":org}); assert "righe" in r,r; return r["conti"]["banco_forte"]==0
def quota(L,org):
    with ThreadPoolExecutor(2) as p: x=list(p.map(una,[(b,org) for b in L]))
    return f"{sum(x):3}/{len(x)}"
S={"mai dette, metà aperta":[corpo(e,True) for e in E if e["tipo"]=="mai dette" and e["meta"]=="aperta"],"mai dette, metà chiusa":[corpo(e,True) for e in E if e["tipo"]=="mai dette" and e["meta"]=="chiusa"],"con risposta, esame":[corpo(e,True) for e in E if e["chiavi"]],"con risposta, mie":[V.richiesta(e,"tutti") for e in V.M],"non serve":[corpo(e,True) for e in E if e["tipo"]=="non serve"],"45 frasi vere":fr}
B={"sonno":"a mano","tempo":True}
print(f"{'avvisi':26}{'regola di prima':>17}{'senso di sapere':>17}{'… col cancello':>17}")
for n,L in S.items(): print(f"{n:26}{quota(L,B):>17}{quota(L,{**B,'sapere':True}):>17}{quota(L,{**B,'sapere':True,'cancello':True}):>17}",flush=True)
