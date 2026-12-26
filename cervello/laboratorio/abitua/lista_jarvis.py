# rifà, momento per momento, la lista [Già detto] di JARVIS (stesso codice: ultime 40 righe di 14 giorni, 12 battute, 8 gruppi di consigli di oggi) e guarda se il consiglio ripetuto c'era
import re,json,datetime,sys
from temi import R,Z,tema,T
VUOTE=set("che chi cui non per con del della dello dei delle degli dal dalla dai dalle nel nella nei nelle sul sulla sui sulle una uno gli alle allo alla come più ma anche dopo prima quando mentre senza".split())
def chiavi(t): # paroleChiave(…, radici): parole di almeno 4 lettere, alla radice
    return {w[:max(4,len(w)-2)] if len(w)>5 else w[:4] for w in re.sub(r"[^\w ]+"," ",t.lower()).split() if len(w)>3 and w not in VUOTE}
def sovr(a,b):
    x,y=chiavi(a),chiavi(b); p=min(len(x),len(y)); return len(x&y)/p if p else 0
def mezzanotte(s): d=datetime.datetime.fromtimestamp(s,Z); return d.replace(hour=0,minute=0,second=0).timestamp()
def lista(s):
    pr=[r for r in R if r[3]<s-1 and r[3]>=s-14*86400][-40:][::-1]; batt=[r for r in pr if r[1]=="battuta"][:12]; g=[]
    for r in pr:
        if r[1]!="consiglio" or r[3]<mezzanotte(s): continue
        h=next((x for x in g if sovr(x[0],r[2])>=.3),None)
        if h: h[1]+=1; h[2].append(r)
        else: g.append([r[2],1,[r]])
    return batt,g[:8]
if __name__=="__main__":
    da=datetime.datetime(2026,11,27,tzinfo=Z).timestamp(); oggi=cop=0; altri=0; L=[r for r in R if r[1]=="consiglio" and r[3]>=da]; esempi=[]
    for i,tp,x,s in L:
        t=tema(x)
        if not t: continue
        pr=[r for r in R if r[1]=="consiglio" and r[3]<s and s-r[3]<14*86400 and tema(r[2])==t]
        if not pr: continue
        if any(r[3]>=mezzanotte(s) for r in pr):
            oggi+=1; _,g=lista(s); c=any(tema(q[2])==t for h in g for q in h[2]); cop+=c
            if c and len(esempi)<14: esempi.append((datetime.datetime.fromtimestamp(s,Z).strftime("%d/%m %H:%M"),t,x[:70],"← "+next(q[2] for h in g for q in h[2] if tema(q[2])==t)[:60], round((s-max(r[3] for r in pr))/60)))
        else: altri+=1
    print("consigli dal 27 nov",len(L),"| ripetuti in giornata",oggi,"di cui il precedente era nella lista di JARVIS",cop,"| ripetuti da un altro giorno",altri,"(mai in lista: guarda solo oggi)")
    for e in esempi: print(*e,sep=" | ")
