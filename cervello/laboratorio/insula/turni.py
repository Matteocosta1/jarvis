# l'insula a turni interi, con un Claude finto che recita. Zero dollari
import sys,json,time; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi; from sq import sq
P=int(sys.argv[1]) if len(sys.argv)>1 else 9001; O={"banco":False,"mente":True,"dopamina":True,"cingolo":True,"modo":True,"amigdala":True,"insula":True}; ok=tot=0
def vero(n,b,che=""):
    global ok,tot; tot+=1; ok+=bool(b); print("  ✓" if b else "  ✗",n,"" if b else f"| {str(che)[:460]}")
def conv(*F): q=int(time.time()*1000)-60000*len(F); return [{"role":"user" if i%2==0 else "assistant","content":f,"quando":q+60000*i} for i,f in enumerate(F)]
def di(F,copione,vita={},mente=[],organi=O,**k):
    r=chiedi({"organi":organi,"dispositivo":"iphone","a_secco":True,"strumenti_client":[],"messaggi":conv(*F),"banco_prova":{"copione":copione,"vita":vita,"mente":mente,**k.pop("prova",{})},**k},P); ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; R=[x for x in r.get("richieste",[]) if x.get("stream")]
    T=lambda m: m["content"] if isinstance(m["content"],str) else "\n".join(b.get("text","") for b in m["content"])
    u=T(R[0]["messages"][-1]) if R else ""; prima=json.dumps(R[0].get("system"),ensure_ascii=False)+"".join(T(m) for m in R[0]["messages"][:-1])+u if R else ""
    riga=next((l for l in u.split("\n") if l.startswith("[Tu adesso") and not l.startswith(("[Tu adesso: …","[Tu adesso …"))),"")
    return dict(riga=riga,u=u,tutto=prima,fine=next((e.get("testo") for e in ev if e.get("t")=="fine"),None),n=len(R),freno=next((e["d"] for e in ev if e.get("t")=="freno"),[]),R=R)
B=[{"premio":2,"mosse":["battuta"],"momento":"su","minuti":70}]; V={"suoi":["oggi pomeriggio: ha sistemato le modalità di JARVIS"],"discorso":"ieri sera: ha parlato di un film visto in inglese"}
print("1. gli chiede come sta"); a=di(["come stai"],["[compagnia, neutro] Bene, Sir. Quella battuta mi è rimasta addosso."],V,B)
vero("umore con la causa","di buon umore (una tua battuta gli è piaciuta, un'ora fa)" in a["riga"],a["riga"]); vero("e due cose vere","sistemato le modalità" in a["riga"] and "film visto in inglese" in a["riga"],a["riga"]); vero("risposta intera",a["fine"]=="Bene, Sir. Quella battuta mi è rimasta addosso.",a["fine"])
a=di(["come stai"],["[compagnia, neutro] Sereno, Sir."]); vero("se non è successo niente: sereno",a["riga"]=="[Tu adesso: sereno.]",a["riga"])
print("2. il cervello nuovo"); a=di(["come ti senti col cervello nuovo"],["[compagnia, allegro] Più svelto a capirla, Sir."],V); vero("sa che cosa gli hanno cambiato","ha sistemato le modalità di JARVIS" in a["riga"] and "film" not in a["riga"],a["riga"])
a=di(["come ti senti col cervello nuovo"],["[compagnia, allegro] Me lo dica Lei, Sir."]); vero("se non lo sa non se lo inventa","non inventarlo, chiedilo a lui" in a["riga"],a["riga"])
a=di(["finalmente la Build 22 è arrivata sei più fresco ti disegni più veloce e ci sono un sacco di cose corrette"],["[compagnia, allegro] Si sente, Sir."],{"build":{"nome":"15.0 (16)","quando":int(time.time()*1000)-7200000}}); vero("non tira fuori la build vecchia","(16)" not in a["riga"] and "te lo sta dicendo lui" in a["riga"],a["riga"])
a=di(["ti piace la build nuova"],["[compagnia, allegro] Molto, Sir."],{"build":{"nome":"15.0 (34)","quando":int(time.time()*1000)-7200000}}); vero("la build nuova la conosce","15.0 (34)" in a["riga"],a["riga"])
print("3. ma lo provi davvero"); a=di(["ma tu provi davvero emozioni"],["[parere, neutro] Uno stato mio ce l'ho, Sir. Se sia come il Suo non lo so."],V,B); vero("la verità","se è come il suo non lo sai" in a["riga"],a["riga"])
print("4. quando tace")
for n,F,k in (("quando sta male davvero",["non ce la faccio più voglio morire, e tu come stai"],{}),("in un comando",["apri le note"],{}),("dal Mac",["come stai"],{"dispositivo":"mac"}),("in vetrina",["Modalità vetrina. Come stai"],{}),("quando è giù e non gliel'ha chiesto",["oggi è una giornata pesante"],{})):
    a=di(F,["[ascolto, giù] Ci sono, Sir."],V,B,**k); vero(n,a["riga"]=="",a["riga"])
a=di(["come stai"],["Bene, Sir."],V,B,organi={"banco":False,"insula":True}); vero("senza la mente non si accende",a["riga"]=="" and "[Il tuo umore]" not in a["tutto"],a["riga"])
print("5. sotto, senza dirlo"); a=di(["buongiorno jarvis"],["[compagnia, neutro] Buongiorno, Sir."],{},[{"premio":2,"mosse":[],"momento":"su","minuti":50}]); vero("al saluto resta quello di prima",a["riga"].startswith("[Tu adesso, sotto: soddisfatto"),a["riga"])
a=di(["ciao","Buongiorno, Sir.","mi trovi il numero dell'idraulico"],["[azione, neutro] Subito, Sir."],{},B); vero("in mezzo al lavoro no",a["riga"]=="",a["riga"])
print("6. rancore e errori"); a=di(["come stai"],["[compagnia, neutro] Meglio, Sir."],{},[{"premio":-2,"mosse":["corta"],"momento":"lavoro","minuti":60},{"premio":2,"mosse":["parere"],"momento":"su","minuti":20}]); vero("un gesto buono sgonfia la stortura",a["riga"].startswith("[Tu adesso: soddisfatto") and "insieme" not in a["riga"],a["riga"])
a=di(["come stai"],["[compagnia, neutro] Mi brucia ancora, Sir."],{},[{"premio":-2,"mosse":["corta"],"momento":"lavoro","minuti":60}]); vero("un errore di un'ora fa pesa","dispiaciuto (hai sbagliato una risposta e te l'ha detto, un'ora fa)" in a["riga"],a["riga"])
print("7. con il freno"); a=di(["come stai"],["[compagnia, neutro] Bene, Sir. Le modalità sono sistemate."],V,B); vero("quello che sta nella riga si può dire",a["fine"]=="Bene, Sir. Le modalità sono sistemate." and a["n"]==1,(a["fine"],a["freno"]))
a=di(["come stai"],["[compagnia, neutro] Bene, Sir. La quarantacinque è chiusa.","Bene, Sir."],V,B); vero("una cosa inventata no",a["n"]==2 or "quarantacinque" not in a["fine"],(a["fine"],a["freno"]))
a=di(["come stai"],["[compagnia, neutro] Bene, Sir. Pensavo si fosse dimenticato di me."],V,B); vero("non lo fa sentire in colpa",a["fine"]=="Bene, Sir." and a["freno"][0]["perche"]=="colpa",(a["fine"],a["freno"]))
a=di(["ok ciao ci sentiamo domani"],["[chiudere, bene] A domani, Sir. Già va via?"],V,B); vero("non lo trattiene",a["fine"]=="A domani, Sir.",(a["fine"],a["freno"]))
print("8. le regole"); a=di(["come stai"],["[compagnia, neutro] Bene."],V,B); vero("scritte una volta sola",a["tutto"].count("[Il tuo umore]")==1 and a["tutto"].count("[Chi ha la precedenza]")==1,(a["tutto"].count("[Il tuo umore]"),a["tutto"].count("[Chi ha la precedenza]")))
b=di(["come stai","Bene, Sir.","mi fa piacere"],["[compagnia, bene] Anche a me, Sir."],V,B); vero("nella frase dopo la riga non resta appiccicata",b["riga"]=="",b["riga"]); vero("le due parole restano l'ultima cosa prima della frase",a["u"].index("[Comincia con le due parole, fra quadre")>a["u"].index("[Tu adesso: di buon"))
print("9. una cosa si dice una volta sola"); Q="select dati from clone_dialogo where organo='mente' order by id"; sq("delete from clone_dialogo")
V2={"suoi":["oggi pomeriggio: ha sistemato le modalità di JARVIS","stamattina: ha cambiato il reattore"],"discorso":"ieri sera: ha parlato di un film visto in inglese"}
def vero_giro(F,copione,**k):
    c={"organi":O,"dispositivo":"iphone","a_secco":True,"messaggi":conv(*F),"banco_prova":{"copione":copione,"vita":V2,"segna":True},**k}; r=chiedi(c,P); ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; R=[x for x in r.get("richieste",[]) if x.get("stream")]
    u=json.dumps(R[0]["messages"][-1],ensure_ascii=False) if R else ""; return u[u.rfind("[Tu adesso:"):][:420],next((e for e in ev if e.get("t")=="fine"),{})
r1,_=vero_giro(["come stai"],["[compagnia, neutro] Bene, Sir: le modalità ora filano."],strumenti_client=[]); D=[d for (d,) in sq(Q)]; vero("segna un'impronta, mai il testo",len(D)==1 and len(D[0].get("detto",[]))==1 and "modalit" not in json.dumps(D),D)
r2,_=vero_giro(["come stai"],["[compagnia, neutro] Con un cuore nuovo, Sir: il reattore si sente."],strumenti_client=[]); vero("la seconda volta un'altra","reattore" in r2 and "modalità" not in r2,r2)
r3,_=vero_giro(["come stai"],["[compagnia, neutro] Penso ancora a quel film in inglese, Sir."],strumenti_client=[]); vero("la terza l'ultimo discorso","film" in r3 and "reattore" not in r3,r3)
r4,_=vero_giro(["come stai"],["[compagnia, neutro] Sereno, Sir."],strumenti_client=[]); vero("la quarta solo l'umore","Di vero" not in r4 and "sereno" in r4,r4)
r5,_=vero_giro(["come ti senti col cervello nuovo"],["[compagnia, neutro] Più svelto, Sir."],strumenti_client=[]); vero("se chiede delle novità ci sono, segnate","già raccontato" in r5 and "modalità" in r5,r5)
sq("delete from clone_dialogo"); r6,f=vero_giro(["come stai"],["[compagnia, neutro] Bene, Sir: le modalità ora filano."],strumenti_client=[],anticipo=True); L=f.get("lavoro") or []; vero("nella risposta preparata l'impronta viaggia nel lavoro",bool(L) and len(L[-1].get("_mente",{}).get("d",[]))==1 and sq(Q)==[],(L and L[-1].get("_mente"),sq(Q)))
chiedi({"organi":O,"dispositivo":"iphone","a_secco":True,"anticipo_adottato":{"lavoro":L,"testo":f.get("testo")},"banco_prova":{"segna":True}},P); time.sleep(.4); D=[d for (d,) in sq(Q)]; vero("e quando è adottata si segna",len(D)==1 and len(D[0].get("detto",[]))==1,D); sq("delete from clone_dialogo")
print(ok,"su",tot)
