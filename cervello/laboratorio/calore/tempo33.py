# le 33 domande sul tempo (sonno/domande_tempo.txt) su due versioni del clone, con tutti gli organi accesi: giorni coperti, conversazioni del periodo, fuori periodo, risposte precise, caratteri. Gratis
import sys,re,io,contextlib
porte=[int(x) for x in sys.argv[1:]] or [9007,9005]; sys.argv=["x"]
sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/run','/home/claude/lab/sonno','/home/claude/lab/esame']
import voto_tempo as V
from telefono import TUTTO
from chiedi import chiedi
from misura import pezzi, norm
org={**TUTTO}; C,F,A,d=V.C,V.F,V.A,V.d; gg={i:a.astimezone(V.Z).date() for i,a,b,_ in C}; tot={p:[0,0,0,0,0,0] for p in porte}
for q in V.Q:
    riga=[]
    for p in porte:
        r=chiedi({"a_secco":True,"adesso":V.ora,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":q[3],"quando":V.ora}]},p); assert r.get("richieste"),(q[3],r.get("errore"))
        if r.get("mancanti"): print("MANCANTI",q[3],len(r["mancanti"]))
        nu,tu,mem,_=pezzi(r,q[3]); t=norm(mem); T=tot[p]; T[4]+=len(mem)
        if q[0]=="G":
            dentro={i for i,a,b,_ in C if a<d(q[2]) and b>=d(q[1])}; dav={i for i,_,_,_ in C if any(f in t for f in F[i]) or any(x in t for x in A.get(i,[]))}
            T[0]+=len(dav&dentro)/len(dentro); T[1]+=len(dav-dentro); T[2]+=1; T[5]+=len({gg[i] for i in dav&dentro})/len({gg[i] for i in dentro}); riga.append(f"{p} {len(dav&dentro)}/{len(dentro)} (+{len(dav-dentro)}) {len(mem)}c")
        else: ok=any(re.search(k,t) for k in q[1:3]) or any(re.search(k,norm(nu)) for k in q[1:3]); T[3]+=ok; riga.append(f"{p} {'sì' if ok else 'NO'} {len(mem)}c")
    print(f"{q[3][:62]:62} | "+" | ".join(riga))
n=sum(q[0]=="G" for q in V.Q); k=len(V.Q)-n
for p,T in tot.items(): print(f"{p}: giorni {T[5]/n*100:.0f}%, conversazioni {T[0]/n*100:.0f}%, fuori {T[1]/n:.1f}, precise {T[3]}/{k}, caratteri {T[4]/len(V.Q):.0f}")
