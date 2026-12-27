import sys; sys.argv=["x"]
exec(open("unisci.py").read().split("# frasi vere")[0])
q=lambda v,p: round(sorted(v)[min(len(v)-1,int(p*len(v)))]) if v else None
A=dict(); 
S=[x for x in T if x["esito"] in("fine","interrotto") and x["mod"]=="claude-sonnet-5-5" and x["p"] and x["ch"] and x["prep"] is not None]
uno=[x for x in S if len(x["ch"])==1 and x["ch"][0]["p"]]
print("un giro",len(uno),"due o piu",len([x for x in S if len(x["ch"])>1]))
def r(n,v): print(f"{n:42s} p10 {q(v,.1)} p50 {q(v,.5)} p90 {q(v,.9)} media {round(sum(v)/len(v))}")
r("preparazione",[x["prep"] for x in uno])
r("dal timbro alla partenza della chiamata",[x["ch"][0]["part"]-x["ini"]-x["prep"] for x in uno])
r("chiamata: prima parola del modello",[x["ch"][0]["p"] for x in uno])
r("parola del modello -> mandata all'app",[x["p"]-(x["ch"][0]["part"]-x["ini"])-x["ch"][0]["p"] for x in uno])
r("totale prima parola",[x["p"] for x in uno])
V=105
W=[]
for x in uno:
    c=x["ch"][0]
    if c["esito"] is None: W.append((x,max(0,c["out"]-(c["tot"]-c["p"])*V/1000)))
r("ms di ragionamento stimati (>=12 token)",[ (p/V*1000 if p>=12 else 0) for _,p in W])
r("prima parola senza ragionamento",[x["p"]-(p/V*1000 if p>=12 else 0) for x,p in W]); r("  oggi, stesse frasi",[x["p"] for x,p in W])
n=[p for _,p in W if p>=40]; print("con ragionamento vero (>=40 token):",len(n),"su",len(W), "risparmio mediano ms",q([p/V*1000 for p in n],.5),"p90",q([p/V*1000 for p in n],.9))
due=[x for x in S if len(x["ch"])>1]
r("due giri: prima parola",[x["p"] for x in due]); r("  prep",[x["prep"] for x in due])
# che cosa fa aspettare la preparazione: l'ultimo passo prima del via
from collections import Counter
u=Counter(); gap=[]
for x in S:
    d={k:v for k,v in x["dprep"].items() if k!="modello"}
    k=max(d,key=d.get); u[k]+=1; s=sorted(d.values()); gap.append(s[-1]-s[-2])
print(u.most_common(8)); r("quanto l'ultimo passo sta dietro al penultimo",gap)
lenti=[x for x in S if x["prep"]>900]; print("prep>900:",len(lenti),"su",len(S)); 
r(" nei lenti, il primo passo del database",[min(v for k,v in x["dprep"].items() if k in("memoria","filo","azioni","impegni","doppione")) for x in lenti])
r(" nei normali, il primo passo del database",[min(v for k,v in x["dprep"].items() if k in("memoria","filo","azioni","impegni","doppione")) for x in S if x["prep"]<=900])
r(" primo passo di tutti nei lenti",[min(x["dprep"].values()) for x in lenti])
# distanza dalla frase prima: freddo?
T2=sorted(T,key=lambda x:x["ini"]); prev={}
for a,b in zip(T2,T2[1:]): prev[b["id"]]=b["ini"]-a["ini"]
for nome,lo,hi in [("<20 s",0,2e4),("20-60 s",2e4,6e4),("1-5 min",6e4,3e5),(">5 min",3e5,9e12)]:
    v=[x["prep"] for x in S if lo<=prev.get(x["id"],9e11)<hi]
    if v: r(f" prep, turno prima a {nome} (n {len(v)})",v)
