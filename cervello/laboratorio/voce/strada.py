# dove passa davvero il tempo, turno per turno: accorciare la pausa serve solo se la risposta era già pronta (o se non era partita in anticipo). Tempi veri, 7–19 dic
import json,re,statistics as st
t=open('/home/claude/lab/veloce/app.txt').read(); r=json.loads(t)["result"]; X=json.loads(re.search(r"\n(\[\{.*\}\])\n",r,re.S)[1])[0]["r"]
Z=[x for x in X if x[4].get("chiusura") in("richiamo","silenzio") and x[4].get("anticipo") in("adottato","nessuno") and x[4].get("ms_parola") is not None]
m=lambda v: sum(v)/len(v); A=[x for x in Z if x[4]["anticipo"]=="adottato"]; N=[x for x in Z if x[4]["anticipo"]=="nessuno"]
print("turni",len(Z),"in anticipo",len(A),"senza",len(N)); pronti=[x for x in A if x[4]["ms_parola"]<150]; print(f"risposta già pronta quando JARVIS capisce che ha finito: {len(pronti)} su {len(A)}")
attesa=lambda x:(x[2]-x[3])/1000; tot=lambda x:x[2]/1000
print(f"dalla fine della sua voce alla voce di JARVIS: media {m([tot(x) for x in Z]):.2f} s, mediana {st.median([tot(x) for x in Z]):.2f}")
def nuovo(x,ritmo=1.0,copre=False,svelto=0.0,L=.6):
    w=attesa(x); w2=max(.6,w*ritmo) if .75<w<2 else w; T=tot(x); parola=x[4]["ms_parola"]/1000; dopo=T-w-parola   # dopo: dalla prima parola al suono
    if x[4]["anticipo"]=="adottato": testo=w+parola if x[4]["ms_parola"]>=150 else w-.2; return max(w2,testo-svelto)+dopo+(parola if x[4]["ms_parola"]<150 else 0)
    if copre and x[4].get("buttati",0)>=3: return max(w2,min(w2,L)+parola-svelto)+dopo          # la richiesta parte dopo L secondi di silenzio, non alla fine della pausa
    return w2+parola-svelto+dopo
base=m([tot(x) for x in Z])
for nome,k in (("pausa che impara (ritmo 0,77)",dict(ritmo=.77)),("quattro prove a pause crescenti",dict(copre=True)),("Sonnet senza ragionare prima (−0,3 s, da provare il 30)",dict(svelto=.3)),("tutto insieme",dict(ritmo=.77,copre=True,svelto=.3))):
    v=[nuovo(x,**k) for x in Z]; g=[tot(x)-y for x,y in zip(Z,v)]; print(f"{nome:58s} media {m(v):.2f} s ({-m(g):+.2f}) · turni che guadagnano almeno 0,1 s: {100*sum(q>.1 for q in g)/len(g):.0f} %")
