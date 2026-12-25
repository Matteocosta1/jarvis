# le stesse domande a discorso già iniziato (uno scambio qualsiasi un quarto d'ora prima): 42 delle 45 frasi vere arrivano così
import sys, json; sys.path.insert(0,'/home/claude/lab/sonno'); import voto as V
from voto import *
def rich(e,modo,minuti):
    b=richiesta(e,modo); m=b["messaggi"][-1]; t=m["quando"]-minuti*60000
    if minuti: b["messaggi"]=[{"role":"user","content":"Metti un po' di musica.","quando":t},{"role":"assistant","content":"Subito, Sir.","quando":t+8000},m]
    if modo=="tutti": b["organi"]["sapere"]=True
    return b
def una(a):
    e,modo,minuti=a; r=chiedi(rich(e,modo,minuti),9005 if modo=="JARVIS" else 9001); assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
    nu,tu,mem,_=pezzi(r,e["domanda"]); k=sum(1 for c in e["chiavi"] if re.search(c,norm(nu+"\n"+tu))); return (k>=e["minimo"] if e["chiavi"] else None,len(mem))
def giro(modo,minuti,L):
    with ThreadPoolExecutor(2) as px: return list(px.map(una,[(e,modo,minuti) for e in L]))
ex=[e for e in E if e["chiavi"]]
print(f"{'':34}{'esame (80)':>12}{'conversazioni (85)':>20}{'caratteri':>11}")
ris={}
for modo,minuti in (("JARVIS",0),("JARVIS",1.5),("JARVIS",15),("banco",0),("banco",15),("tutti",0),("tutti",15)):
    a,b=giro(modo,minuti,ex),giro(modo,minuti,M); ris[(modo,minuti)]=[x[0] for x in a+b]; print(f"{modo+(', prima frase' if not minuti else f', discorso iniziato ({minuti} min)'):34}{sum(x[0] for x in a):8}{sum(x[0] for x in b):16}{sum(x[1] for x in a+b)/165:15.0f}",flush=True)
x,y=ris[("tutti",15)],ris[("JARVIS",15)]; v=sum(p and not q for p,q in zip(x,y)); s=sum(q and not p for p,q in zip(x,y)); print(f"tutti contro JARVIS a discorso iniziato: +{v} −{s} (caso {p1(v,s):.1e})")
