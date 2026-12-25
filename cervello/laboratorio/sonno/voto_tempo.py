# le domande sul tempo: quante conversazioni del periodo chiesto sono davanti a Claude (e quante di altri periodi), e se la risposta precisa c'è. Gratis.
import sys, json, re; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/run')
from datetime import datetime, timezone, timedelta
from chiedi import chiedi
from misura import pezzi, norm
from sq import sq
import os
Z=timezone(timedelta(hours=1)); ora=int(datetime(2026,12,20,20,0,tzinfo=Z).timestamp()*1000); giro=os.environ.get("GIRO") or "a mano"
C=[(a,b,c,norm(d)) for a,b,c,d in sq("select id,inizio,fine,riassunto from clone_episodi where id>0 and id<1000000 and not banale and riservato is null order by id") if d.count(" · ")<3]
A={}; [A.setdefault(e,[]).append(norm(t)) for e,t in sq(f"select episodio,testo from clone_notte where giro='{giro}' and stato='valido'")]
F={i:[x for x in re.split(r'(?<=[.!?;])\s+(?=[A-ZÈÀÉ«"(])',t) if len(x)>=40] or [t[:60]] for i,_,_,t in C}
def d(s): return datetime.fromisoformat(s if ' ' in s else s+' 00:00').replace(tzinfo=Z)
Q=[l.rstrip("\n").split("|") for l in open('/home/claude/lab/sonno/domande_tempo.txt') if l.strip()]
MODI={"JARVIS":(9005,{"banco":False}),"banco":(9001,{"banco":True}),"notte":(9001,{"banco":True,"sonno":giro}),"tempo":(9001,{"banco":True,"sonno":giro,"tempo":True}),"tempo senza notte":(9001,{"banco":True,"tempo":True}),"clone":(9001,{"banco":True,"sonno":giro,"tempo":True,"sapere":True,"continuita":True}),"tutto":(9001,{"banco":True,"sonno":giro,"tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True}),"col cancello":(9001,{"banco":True,"sonno":giro,"tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True})}
if __name__=="__main__":
    tot={m:[0,0,0,0,0,0] for m in MODI}; gg={i:a.astimezone(Z).date() for i,a,b,_ in C}; dett="--dettagli" in sys.argv
    for q in Q:
        riga=[]
        for m,(porta,org) in MODI.items():
            r=chiedi({"a_secco":True,"adesso":ora,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":q[3],"quando":ora}]},porta); assert r.get("richieste") and r["valida"],(q[3],r.get("mancanti"),r.get("errore"))
            nu,tu,mem,_=pezzi(r,q[3]); t=norm(mem); T=tot[m]; T[4]+=len(mem)
            if q[0]=="G":
                dentro={i for i,a,b,_ in C if a<d(q[2]) and b>=d(q[1])}; davanti={i for i,_,_,_ in C if any(f in t for f in F[i]) or any(x in t for x in A.get(i,[]))}
                T[0]+=len(davanti&dentro)/len(dentro); T[1]+=len(davanti-dentro); T[2]+=1; T[5]+=len({gg[i] for i in davanti&dentro})/len({gg[i] for i in dentro}); riga.append(f"{m} {len(davanti&dentro)}/{len(dentro)} (+{len(davanti-dentro)} fuori)")
            else: ok=any(re.search(k,t) for k in q[1:3]) or any(re.search(k,norm(nu)) for k in q[1:3]); T[3]+=ok; riga.append(f"{m} {'sì' if ok else 'NO'}")
        if dett: print(f"{q[3][:62]:62} | "+" | ".join(riga))
    n=sum(q[0]=="G" for q in Q); k=len(Q)-n
    print(f"{'':18}{'giorni coperti':>15}{'conversazioni':>16}{'fuori periodo':>15}{'risposta precisa':>18}{'caratteri':>11}")
    for m,T in tot.items(): print(f"{m:18}{T[5]/n*100:14.0f}%{T[0]/n*100:15.0f}%{T[1]/n:15.1f}{T[3]:13} su {k}{T[4]/len(Q):11.0f}")
