# 40 frasi vere mai usate per tarare: etichette scritte prima di vedere gli scatti
import json
ORO={"S4":[4,5,23,27],"S5":[6,20],"S20":[18,19],"S2":[9]}
for _k in ("S2","S4","S5"): ORO.pop(_k,None)   # ora sempre nella base
X=json.load(open('/home/claude/lab/corte/scatti2.json')); N={l.split(" ",1)[0]:l.split(" ",1)[1].split(" |")[0].lower() for l in open('/home/claude/lab/corte/schede.md') if l.startswith("S") and " | " in l}
tm=tg=tp=0
for s in N:
    g=set(ORO.get(s,[])); f={i for i,x in enumerate(X) if s in x["s"]}; tg+=len(g); tm+=len(g-f); tp+=len(f-g)
    if g or f: print(N[s],"servono",len(g),"mancate",[X[i]["f"][:60] for i in g-f],"in più",[X[i]["f"][:60] for i in f-g])
print("servono",tg,"mancate",tm,"in più",tp,"su",len(X),"frasi")
