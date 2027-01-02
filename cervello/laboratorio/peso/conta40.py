# il conto con la regola scritta prima: si apre la busta solo dopo che i giudizi sono salvati
import json; from math import comb
J=json.load(open('/home/claude/lab/run/m40/giudizi.json')); B=json.load(open('/home/claude/lab/run/m40/busta.json')); S={s["n"]:s for s in json.load(open('/home/claude/lab/chiavi/memoria40.json'))}; D=json.load(open('/home/claude/lab/run/m40/esiti.json'))
R={e:J[r] for r,e in B.items()}; N=sorted(S,key=lambda n:int(n[1:-2])); fuori=[n for n in N if R["base|"+n]["chiusa"] or R["memoria|"+n]["chiusa"]]
p=lambda v,n: sum(comb(n,k) for k in range(v,n+1))/2**n if n else 1
def conto(L,nome):
    a=sum(R["memoria|"+n]["giusta"] for n in L); b=sum(R["base|"+n]["giusta"] for n in L); v=[n for n in L if R["memoria|"+n]["giusta"] and not R["base|"+n]["giusta"]]; s=[n for n in L if R["base|"+n]["giusta"] and not R["memoria|"+n]["giusta"]]
    print(f"{nome}: domande {len(L)} | giuste memoria {a}, JARVIS {b} | una sola giusta: memoria {len(v)}, JARVIS {len(s)} | per caso {p(len(v),len(v)+len(s)):.5f}"); return v,s
V=[n for n in N if n not in fuori]; print("fuori (strumento chiuso)",[(n,S[n]["sezione"]) for n in fuori])
v,s=conto(V,"tutte"); print("   vince la memoria in",v,"| vince JARVIS in",s)
conto([n for n in V if not(R["base|"+n]["dubbio"] or R["memoria|"+n]["dubbio"])],"senza le dubbie")
for z in ("esame dopo","conv dopo","seguiti","storpiati","cambio","cambiate"): conto([n for n in V if S[n]["sezione"]==z],"  "+z)
fine={}
for g in D["giri"]:
    for e in g["eventi"]:
        if e.get("t")=="fine": fine.setdefault(g["e"],[]); fine[g["e"]]+=e.get("azioni") or []
for x in ("base","memoria"): L=[fine[f"{x}|{n}"] for n in N]; print(x,"domande in cui ha dovuto cercare",sum(bool(l) for l in L),"| ricerche in tutto",sum(map(len,L)))
