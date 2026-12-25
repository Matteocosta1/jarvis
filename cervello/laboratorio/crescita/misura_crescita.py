# l'esame gratuito con la memoria cresciuta. Uso: misura_crescita.py etichetta [regole] [--solo-banco]
import sys, json, time
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from concurrent.futures import ThreadPoolExecutor
from chiedi import chiedi
from domande import E
from misura import corpo, pezzi, trovate
def una(a):
    e,banco,reg=a; t=time.time(); r=chiedi({**corpo(e,banco),**({"banco_regole":reg} if banco and reg else {})}); assert r.get("richieste") and r["valida"],(e["n"],r.get("mancanti"),r.get("errore"))
    nucleo,turno,mem,_=pezzi(r,e["domanda"]); return e["n"],{"ok":trovate(e,nucleo+"\n"+turno)>=e["minimo"] if e["chiavi"] else None,"nucleo":trovate(e,nucleo),"car":len(mem),"car_nucleo":len(nucleo),"ms":round((time.time()-t)*1000)}
def giro(banco,reg=None):
    with ThreadPoolExecutor(2) as p: return dict(p.map(una,[(e,banco,reg) for e in E]))
def voto(d,tipo=None): return sum(1 for e in E if e["chiavi"] and (not tipo or e["tipo"]==tipo) and d[e["n"]]["ok"])
if __name__=="__main__":
    et=sys.argv[1]; reg=sys.argv[2] if len(sys.argv)>2 and not sys.argv[2].startswith("--") else None; P='/home/claude/lab/crescita/ris.json'
    try: T=json.load(open(P))
    except FileNotFoundError: T={}
    fatti=[]
    if "--solo-banco" not in sys.argv: d=giro(False); T[et+"|JARVIS"]=d; fatti.append(("JARVIS",d))
    d=giro(True,reg); T[et+"|banco"+(" "+reg if reg else "")]=d; fatti.append(("banco "+(reg or "in uso"),d))
    json.dump(T,open(P,"w"))
    for n,d in fatti: print(f"{et:16} {n:12} pronte {voto(d):2}/80 | "+" ".join(f"{t} {voto(d,t):2}" for t in ("fatti","aggiornamenti","tempo","sparse"))+f" | caratteri {sum(x['car'] for x in d.values())/120:.0f}, nucleo {sum(x['car_nucleo'] for x in d.values())/120:.0f} | ms {sorted(x['ms'] for x in d.values())[60]}",flush=True)
