# senza vettori: un consiglio ripetuto a distanza di giorni si riconosce dalle parole? (radici di 5 lettere pesate per rarità, contro i temi letti a mano)
import re,math,datetime,collections,unicodedata
from temi import R,Z,tema
from lista_jarvis import mezzanotte
C=[r for r in R if r[1]=="consiglio"]
def rad(t): 
    t="".join(c for c in unicodedata.normalize("NFD",t.lower()) if unicodedata.category(c)!="Mn"); return {w[:5] for w in re.split(r"[^a-z0-9]+",t) if len(w)>3}
D=collections.Counter(w for r in C for w in rad(r[2])); N=len(C); P={w:math.log(N/c) for w,c in D.items()}
def sim(a,b):
    x,y=rad(a),rad(b); i=sum(P[w]**2 for w in x&y); return i/math.sqrt(sum(P[w]**2 for w in x)*sum(P[w]**2 for w in y)) if x and y else 0
da=datetime.datetime(2026,11,27,tzinfo=Z).timestamp(); casi=[]
for r in C:
    t=tema(r[2])
    if not t or r[3]<da: continue
    pr=[q for q in C if q[3]<r[3] and r[3]-q[3]<14*86400]
    if any(tema(q[2])==t for q in pr) and not any(tema(q[2])==t and q[3]>=mezzanotte(r[3]) for q in pr): casi.append((r,pr,t))
print("ripetuti da un altro giorno",len(casi))
for s in (.15,.2,.25,.3,.4):
    ok=sum(any(sim(r[2],q[2])>=s and tema(q[2])==t for q in pr) for r,pr,t in casi); no=sum(any(sim(r[2],q[2])>=s and tema(q[2])!=t for q in pr) for r,pr,t in casi); print("soglia",s,"riconosciuti",ok,"con anche un falso parente",no)
for r,pr,t in casi[:70]:
    m=max(pr,key=lambda q:sim(r[2],q[2])); print(datetime.datetime.fromtimestamp(r[3],Z).strftime("%d/%m"),t,"|",r[2][:70],"| ←",m[2][:60],round(sim(r[2],m[2]),2))
