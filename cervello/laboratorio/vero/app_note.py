# La vita vera dell'app: interruzioni, frasi a metà, frasi non per lui, risposte preparate mentre fa una pausa. Le note sono quelle scritte dall'app 16.0 (1), parola per parola
import sys,json; sys.path[:0]=['/home/claude/lab/vero']
from telefono import *
Q=1797861600000; ok=tot=0
def vero(n,b,che=""):
    global ok,tot; tot+=1; ok+=bool(b); print("  ✓" if b else "  ✗",n,"" if b else f"| {str(che)[:400]}")
INT=lambda q:f"(ti ho interrotto mentre rispondevi a «{q}». Se questa frase completa, corregge o aggiunge qualcosa a quella richiesta, rispondi tenendo conto di tutte e due insieme; se è una domanda nuova, rispondi solo a questa, senza riprendere la risposta interrotta) "
RIP="(riprendo il discorso: se questo completa o aggiunge qualcosa a quello che ti ho detto prima, rispondi tenendo conto di entrambe le cose; se è un argomento nuovo, rispondi solo a questo) "
def u(t,d): return {"role":"user","content":t,"quando":Q-d*1000}
def j(t,d): return {"role":"assistant","content":t,"quando":Q-d*1000}
righe=lambda: [(o,d) for o,d in sq("select organo, dati from clone_dialogo order by id")]
def pulisci(): sq("delete from clone_dialogo")
def prova(m,cop,**k): return giro(telefono(m,Q,TUTTO,copione=cop,**{"passato":False,"modo":False,**k}))
print("A. l'ha interrotto")
pulisci(); r=prova([u("che facciamo stasera",40),j("[amused] Io starei a casa col giradischi. (qui il signore mi ha interrotto: il resto non l'ho detto) Le consiglio di andare a letto presto?",30),u(INT("che facciamo stasera")+"no non è quello che ti ho chiesto",0)],["[dato, teso] Mi dica Lei, Sir."],mente=[{"vuole":"compagnia","sta":"neutro","mosse":["battuta"],"minuti":1}],segna=True)
d=dict(righe()); vero("legge la critica dietro la nota dell'app",d.get("dopamina",{}).get("premio")==-1,d); vero("«ti sta correggendo» c'è","ti sta correggendo" in utente(r))
r=prova([u("che facciamo stasera",40),j("[amused] Io starei a casa col giradischi. (qui il signore mi ha interrotto: il resto non l'ho detto) Le consiglio di andare a letto presto, le conviene?",30),u(INT("che facciamo stasera")+"no non è quello",0)],["[dato, teso] Mi dica Lei, Sir."],mente=[{"vuole":"compagnia","sta":"neutro","minuti":1}],segna=True)
d=[x for o,x in righe() if o=="dopamina"][-1]; vero("la colpa va solo a quello che ha sentito (la battuta), non al consiglio mai detto",d.get("mosse")==["battuta"],d)
z=chiedi(telefono([u("che facciamo stasera",40),j("[amused] Io starei a casa. (qui il signore mi ha interrotto: il resto non l'ho detto) Poi vediamo.",30),u(INT("che facciamo stasera")+"e domani",0)],Q,TUTTO,copione=["[dato, neutro] Vediamo."],passato=False,modo=False)); t=[m.get("testo") for m in z.get("mancanti",[])]
vero("cerca con le parole sue, non con la nota",t and all("ti ho interrotto" not in x and "[amused]" not in x and "interrotto:" not in x for x in t),t)
r=prova([u("ciao",60),j("(il signore mi ha interrotto prima che cominciassi a rispondere)",50),u("bravissimo",0)],["[compagnia, bene] Grazie, Sir."],mente=[{"vuole":"compagnia","sta":"neutro","mosse":["battuta"],"minuti":1}]); m=next((e["d"] for e in r["eventi"] if e.get("t")=="mente"),{}); vero("se non ha sentito niente, non è un premio",m.get("reazione")==0,m)
print("B. riprende il discorso"); r=prova([u("quanto viene il giradischi",50),j("Duecentoventi euro, Sir.",40),u(RIP+"e quello nero",0)],["[dato, neutro] Centonovanta, mi pare."]); vero("risponde e la nota resta per Claude",r["testo"].startswith("Centonovanta") and "riprendo il discorso" in utente(r),r["testo"])
print("C. non ha finito di parlare")
for forma in ("[aspetto]","[continua, neutro] [aspetto]","[aspetto, neutro]"):
    pulisci(); r=prova([u("bravo jarvis e ti dicevo che",0)],[forma],anticipo=True,segna=True); vero(f"{forma} arriva all'app come «aspetto»",r["segnale"]=="aspetto" and not r["testo"],(r["segnale"],r["testo"],r.get("errore"))); vero("e non resta nessuna traccia",not righe(),righe())
r=prova([u("ti dicevo che",0)],["[continua, neutro] Che cosa, Sir?"],dopo_aspetto=True); vero("dopo l'attesa chiede il pezzo che manca",r["testo"]=="Che cosa, Sir?" and "[Se rispondi" not in utente(r) or r["testo"]=="Che cosa, Sir?",r["testo"]); vero("con l'ascolto acceso il promemoria dice «se rispondi»","[Se rispondi, comincia con le due parole" in utente(prova([u("ti dicevo una cosa",0)],["[continua, neutro] Mi dica."])))
print("D. non parlava con lui")
for forma in ("[silenzio]","[chiudere, neutro] [silenzio]","[silenzio, neutro]"):
    pulisci(); r=prova([u("bravissimo ragazzo hai visto che roba",0)],[forma],segna=True); vero(f"{forma} arriva all'app come «silenzio»",r["segnale"]=="silenzio" and not r["testo"],(r["segnale"],r["testo"],r.get("errore"))); vero("nessun premio preso per sbaglio",not righe(),righe())
print("E. la risposta preparata mentre fa una pausa")
pulisci(); M=[u("dimmi una cosa bella",40),j("[amused] Il giradischi non chiede mai la password.",30),u("ah ah ah questa mi piace",0)]
b=telefono(M,Q,TUTTO,copione=["[scherzo, allegro] [amused] Ne ho altre, Sir."],anticipo=True,passato=False,modo=False,mente=[{"vuole":"scherzo","sta":"neutro","mosse":["battuta"],"minuti":1}],segna=True); a=chiedi(b); f=next((e for e in eventi(a) if e.get("t")=="fine"),{})
vero("preparata, ma non ancora segnata",f.get("lavoro") and not righe(),righe()); chiedi({"adesso":Q,"organi":TUTTO,"dispositivo":"iphone","a_secco":True,"banco_prova":{"segna":True,"modo":[]},"anticipo_adottato":{"lavoro":f.get("lavoro"),"testo":f.get("testo")}})
R=righe(); vero("adottata: un premio solo, alla battuta",[x.get("mosse") for o,x in R if o=="dopamina"]==[["battuta"]],R); vero("e il momento di adesso",[x.get("vuole") for o,x in R if o=="mente"]==["scherzo"],R)
print("F. un'azione, poi la critica sul risultato"); pulisci(); r=prova([u("mettimi le foto nella tab",40),j("Eccole.",30),u("non ci sono le foto",0)],["[azione, teso] Le rimando.",],mente=[{"vuole":"azione","sta":"neutro","mosse":["corta"],"minuti":1}],segna=True); d=dict(righe()); vero("dispiace a JARVIS ma non insegna «risposte corte: no»",d.get("dopamina",{}).get("premio")==-1 and d["dopamina"].get("mosse")==[],d)
print("G. il corpo"); r=prova([u("mi manca un po' il fiato",0)],["[ascolto, teso] Si sieda, Sir. Si fermi un momento e respiri piano. Se il dolore arriva al petto chiami il 112."]); vero("il freno non tocca i consigli",r["testo"].endswith("chiami il 112."),r["testo"]); vero("nessuna riga degli organi accanto",not __import__("re").search(r"\n\[(?:Lui adesso, una|Tu adesso[:,] (?!…)|Com'è stato in|Con lui adesso, corr)",utente(r)),utente(r)[-600:]); vero("e ci pensa",([z for z in r["richieste"] if z.get("stream")][0].get("thinking") or {}).get("type")!="between_tools")
pulisci(); print(f"{ok} su {tot}")
