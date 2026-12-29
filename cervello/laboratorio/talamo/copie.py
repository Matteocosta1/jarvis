# Il server tiene viva ogni copia del programma 200 secondi, poi la frase dopo ne trova una nuova e fredda. Vale per i turni veri di JARVIS? Si rifà la vita delle copie dagli orari di arrivo e si guarda la preparazione. Solo numeri, gratis
import json,re,sys,statistics as st,bisect
s=json.load(open(sys.argv[1]))["result"]; m=re.search(r"\[\{\"righe\":(.*)\}\]\n",s,re.S); R=json.loads(m.group(1)); print("righe",len(R))
VITA=200_000
T=sorted([dict(id=r[0],a=r[1],turno=r[2],prep=r[3],primo=r[4],ant=r[5],blocco=r[6],filo=r[7]) for r in R],key=lambda x:x["a"])
def nasce(T,cron):
    ev=[(t["a"],t) for t in T]
    if cron:
        a,b=T[0]["a"],T[-1]["a"]; k=(a//300000)*300000
        while k<b: ev.append((k+400,None)); k+=300000
    ev.sort(key=lambda z:z[0]); nata=None
    for a,t in ev:
        nuova=nata is None or a-nata>=VITA
        if nuova: nata=a
        if t is not None: t["eta"]=a-nata; t["nuova"]=nuova
q=lambda L,p: sorted(L)[min(len(L)-1,int(p*len(L)))] if L else None
def riga(n,L):
    P=[t["prep"] for t in L if t["prep"] is not None]; F=[t["primo"] for t in L if t["primo"] is not None]
    if P: print(f"{n:52s} turni {len(P):5d} | preparazione mediana {st.median(P):6.0f} p90 {q(P,.9):6.0f} | sopra 1 s {100*sum(p>1000 for p in P)/len(P):4.0f} % | primo passo mediana {st.median(F) if F else 0:.0f} ms")
for cron in (False,True):
    nasce(T,cron); X=[t for t in T if t["turno"] and t["prep"] is not None]; print("\n— con la chiamata ogni 5 minuti" if cron else "\n— solo i turni")
    riga("copia nuova",[t for t in X if t["nuova"]]); riga("copia già viva",[t for t in X if not t["nuova"]])
    prec={}; u=None
    for t in T: t["ferma"]=(t["a"]-u) if u else None; u=t["a"]
    riga("copia nuova, ma lui aveva parlato da meno di 60 s",[t for t in X if t["nuova"] and t["ferma"] and 2000<t["ferma"]<60000]); riga("copia viva, lui aveva parlato da meno di 60 s",[t for t in X if not t["nuova"] and t["ferma"] and 2000<t["ferma"]<60000])
    for lo,hi in ((0,5),(5,30),(30,100),(100,190),(190,200)): riga(f"   età della copia {lo}–{hi} s",[t for t in X if not t["nuova"] and lo*1000<=t["eta"]<hi*1000])
    print("copie nuove a conversazione aperta (pausa sotto 60 s):",sum(1 for t in X if t["nuova"] and t["ferma"] and t["ferma"]<60000),"su",sum(1 for t in X if t["ferma"] and t["ferma"]<60000))
# quanto farebbe guadagnare il colpetto a ogni prima parola: la preparazione di chi arriva dopo una pausa contro quella di chi arriva subito (2–15 s, copia viva)
print("\n— quanto vale il colpetto"); nasce(T,False); X=[t for t in T if t["turno"] and t["prep"] is not None and t["ferma"] is not None]; med=lambda L:sum(min(x,15000) for x in L)/len(L)
base=[t["prep"] for t in X if 2000<=t["ferma"]<15000 and not t["nuova"]]; print("riferimento: turni",len(base),"media",round(med(base)),"mediana",st.median(base)); tot=0
for n,lo,hi in (("2–15 s",2,15),("15–60 s",15,60),("1–7 min",60,420),("oltre 7 min",420,9e9)):
    L=[t["prep"] for t in X if lo*1000<=t["ferma"]<hi*1000]; g=(med(L)-med(base))*len(L); tot+=max(0,g); print(f"   pausa {n:12s} turni {len(L):4d} media {med(L):5.0f} mediana {st.median(L):5.0f} | guadagno medio {med(L)-med(base):5.0f} ms")
P=[t for t in X if t["ferma"]>=15000]; print("turni dopo almeno 15 s di pausa:",len(P),f"({100*len(P)/len(X):.0f} %)","| guadagno medio su questi",round(tot/len(P)),"ms | su tutti",round(tot/len(X)),"ms")
# il colpetto parte quando lui comincia a parlare, circa 2 secondi prima che arrivi la frase: più di quelli non può togliere
print("\n— prudente: il colpetto toglie al massimo 2 secondi"); b=st.median(base); tot=0
for n,lo,hi in (("15–60 s",15,60),("1–7 min",60,420),("oltre 7 min",420,9e9)):
    L=[t["prep"] for t in X if lo*1000<=t["ferma"]<hi*1000]; G=[min(2000,max(0,x-b)) for x in L]; R0=[min(2000,max(0,x-b)) for x in base]; g=sum(G)/len(G)-sum(R0)/len(R0); tot+=g*len(L); print(f"   pausa {n:12s} turni {len(L):4d} | guadagno medio {g:5.0f} ms")
print("   su tutti i turni:",round(tot/len(X)),"ms; sui",len(P),"dopo almeno 15 s:",round(tot/len(P)),"ms; solo dopo 60 s:",round(sum((sum(min(2000,max(0,t['prep']-b)) for t in X if lo*1000<=t['ferma']<hi*1000)) for lo,hi in ((60,420),(420,9e9)))/len(X)),"ms")
# da quanti secondi di silenzio comincia a essere lento, a copia già viva
print("\n— a copia viva, secondi di silenzio prima della frase"); nasce(T,False)
for lo,hi in ((1,3),(3,6),(6,10),(10,15),(15,20),(20,30),(30,45),(45,60),(60,120),(120,200)): riga(f"   {lo}–{hi} s",[t for t in T if t["turno"] and not t["nuova"] and t["ferma"] is not None and lo*1000<=t["ferma"]<hi*1000])
