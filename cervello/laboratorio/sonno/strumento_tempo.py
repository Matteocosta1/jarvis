# e se JARVIS usasse il suo strumento «conversazioni_cerca»? Il meglio che può chiedere: tanti giorni indietro quanti ne servono, oppure la data come parole da cercare
import json, math; from voto_tempo import *
DATE=["3 dicembre","28 novembre","10 dicembre","4 dicembre mattina","5 dicembre notte","12 novembre","30 novembre sera","domenica 6 dicembre","sabato 21 novembre","7 8 9 dicembre","settimana scorsa","questa settimana","due settimane fa","inizio dicembre","fine novembre","metà novembre","novembre","dieci giorni fa","ultimi giorni"]
q0=datetime(2026,12,20,20,0,tzinfo=Z); G=[q for q in Q if q[0]=="G"]; T={"giorni indietro":[0,0],"data come parole":[0,0],"il meglio dei due":[0,0]}
for q,parole in zip(G,DATE):
    dentro={i for i,a,b,_ in C if a<d(q[2]) and b>=d(q[1])}; esiti=[]
    for dati in ({"giorni":math.ceil((q0-d(q[1])).total_seconds()/86400)},{"cerca":parole,"giorni":60}):
        t=norm(json.dumps(chiedi({"strumento":"conversazioni_cerca","dati":dati,"adesso":ora},9001).get("esito"),ensure_ascii=False).replace('\\"','"')); dav={i for i,_,_,_ in C if any(f[:80] in t for f in F[i])}; esiti.append((len(dav&dentro)/len(dentro),len(dav-dentro)))
    for k,e in zip(T,esiti+[max(esiti)]): T[k][0]+=e[0]/len(G); T[k][1]+=e[1]/len(G)
for k,v in T.items(): print(f"strumento di JARVIS, {k:20} conversazioni del periodo {v[0]*100:3.0f}% | di altri periodi {v[1]:.1f}")
