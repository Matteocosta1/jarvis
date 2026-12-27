import json,re,sys,statistics as st,datetime as dt
d=json.load(open(sys.argv[1]))["result"]
m=re.search(r'\[\{.*\}\]',d,re.S); r=json.loads(m.group(0))[0]["r"]
q=lambda v,p: sorted(v)[min(len(v)-1,int(p*len(v)))] if v else None
K="id t p tot out tin letti scr sf imp esito part".split()
R=[dict(zip(K,x)) for x in r]
print(len(R))
# 1) sforzo medium: rilegge o riscrive?
for x in R:
    if x["sf"]=="medium": print(dt.datetime.fromtimestamp(x["t"],dt.UTC).strftime("%d %H:%M"),"letti",x["letti"],"scritti",x["scr"],"freschi",x["tin"],"parola",x["p"],"uscita",x["out"])
# dopo un medium, il low successivo
prev=None; n=0;fr=0
for a,b in zip(R,R[1:]):
    if a["sf"]=="medium" and b["sf"]=="low": n+=1; fr+= b["letti"]<5000
print("low subito dopo un medium:",n,"di cui da capo",fr)
# 2) pensiero stimato
C=[x for x in R if x["p"] and x["letti"]>50000 and x["sf"]=="low" and x["esito"] is None]
base=[x for x in C if x["p"]<650 and x["tot"]-x["p"]>400 and x["out"]>=40]
v=[x["out"]*1000/(x["tot"]-x["p"]) for x in base]
print("senza pensiero? n",len(base),"token/s p25/50/75",round(q(v,.25)),round(q(v,.5)),round(q(v,.75)))
print("--- stima del ragionamento prima della parola")
import random
V=105
for x in C: x["pens"]=x["out"]-(x["tot"]-x["p"])*V/1000
def riga(n,S):
    P=[x["p"] for x in S]
    if P: print(f"{n:34s} n {len(S):4d} parola p10 {q(P,.1)} p25 {q(P,.25)} p50 {q(P,.5)} p75 {q(P,.75)} p90 {q(P,.9)}")
riga("tutte",C)
riga("pensiero stimato <12 token",[x for x in C if x["pens"]<12])
riga("12-40",[x for x in C if 12<=x["pens"]<40])
riga("40-100",[x for x in C if 40<=x["pens"]<100])
riga(">=100",[x for x in C if x["pens"]>=100])
# quota di tempo spiegata: regressione p = a + b*pens (robusta con mediane per fascia)
for lo,hi in [(-99,5),(5,15),(15,30),(30,60),(60,120),(120,250),(250,2000)]:
    S=[x for x in C if lo<=x["pens"]<hi]
    if S: print(lo,hi,len(S),"pens med",round(q([x["pens"] for x in S],.5)),"parola med",q([x["p"] for x in S],.5))
# per giorno/ora: il servizio e' piu' lento in certi momenti?
from collections import defaultdict
G=defaultdict(list)
for x in C:
    if x["pens"]<12: G[dt.datetime.fromtimestamp(x["t"]+3600,dt.UTC).strftime("%d")].append(x["p"])
print({g:(len(v),q(v,.5)) for g,v in sorted(G.items())})
