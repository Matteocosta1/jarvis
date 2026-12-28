# il turno che finisce in un'altra richiesta: la risposta preparata in anticipo (adottata o buttata), lo strumento sospeso e poi eseguito, lo strumento del telefono, il freno. Claude recita, zero dollari
import sys,json,time; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from chiedi import chiedi; from sq import sq
P=int(sys.argv[1]) if len(sys.argv)>1 else 9001
O={"banco":False,"mente":True,"dopamina":True,"cingolo":True,"svelto":True,"modo":True}; ok=tot=0
def vero(n,b,che=""):
    global ok,tot; tot+=1; ok+=bool(b); print("  ✓" if b else "  ✗",n,"" if b else f"| {str(che)[:420]}")
def righe(): return [(o,d) for o,d in sq("select organo, dati from clone_dialogo order by id")]
def pulisci(): sq("delete from clone_dialogo")
def manda(copione,organi=O,**k):
    r=chiedi({"organi":organi,"dispositivo":"iphone","banco_prova":{"copione":copione,"segna":True},"a_secco":True,**k},P); ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]
    return dict(ev=ev,per=lambda t:next((e for e in ev if e.get("t")==t),None),R=[x for x in r.get("richieste",[]) if x.get("stream")],voce="".join(e.get("d","") for e in ev if e.get("t")=="testo"),grezza=r)
def ora(): return int(time.time()*1000)
def conv(*F): q=ora()-60000*len(F); return [{"role":"user" if i%2==0 else "assistant","content":f,"quando":q+60000*i} for i,f in enumerate(F)]
print("A. risposta preparata mentre fa una pausa, poi adottata"); pulisci()
sq("""insert into clone_dialogo(organo,dati,creato) values ('mente','{"vuole":"compagnia","sta":"bene","mosse":["battuta"],"momento":"chiacchiera"}'::jsonb, now()-interval '1 minute')""")
M=conv("ho finito la copertina","Il blu regge, Sir. Il rosso invece chiede i danni.","ahah bellissima questa, ora ti dico il resto")
a=manda(["[ascolto, allegro] Sono tutto orecchi, Sir."],messaggi=M,strumenti_client=[],anticipo=True); L=(a["per"]("fine") or {}).get("lavoro")
vero("le due parole non si sentono",a["voce"].strip()=="Sono tutto orecchi, Sir.",a["voce"]); vero("il lavoro torna all'app con le etichette",bool(L) and "_mente" in L[-1],L and list(L[-1])); vero("finché non è adottata non si segna niente",len(righe())==1,righe()); vero("e nel lavoro le due parole non restano",L and "[ascolto" not in json.dumps(L[-1]["content"],ensure_ascii=False) and "Sono tutto orecchi" in json.dumps(L[-1]["content"],ensure_ascii=False),L and L[-1])
b=manda([],anticipo_adottato={"lavoro":L,"testo":a["per"]("fine")["testo"]}); R=righe()
vero("adottata: segna com'è andata la battuta di prima",any(o=="dopamina" and d["premio"]==2 and d["mosse"]==["battuta"] for o,d in R),R); vero("e le due parole di questa",any(o=="mente" and d["vuole"]=="ascolto" and d["sta"]=="allegro" for o,d in R),R); vero("una volta sola",len(R)==3,R)
print("B. preparata, ma lui continua a parlare: si butta"); pulisci()
a=manda(["[ascolto, neutro] Dica."],messaggi=conv("allora ti dicevo che stamattina"),strumenti_client=[],anticipo=True); vero("niente nel database",righe()==[],righe())
print("C. si ferma davanti a uno strumento, poi parte"); pulisci()
sq("""insert into clone_dialogo(organo,dati,creato) values ('mente','{"vuole":"dato","sta":"neutro","mosse":["corta"],"momento":"lavoro"}'::jsonb, now()-interval '1 minute')""")
M=conv("che giorno è","Lunedì, Sir.","perfetto grazie, e che ore sono adesso secondo te")
a=manda([{"testo":"[dato, bene] Controllo.","strumento":"ora_esatta","argomenti":{}}],messaggi=M,strumenti_client=[],anticipo=True); S=a["per"]("sospeso"); vero("sospeso",bool(S),[e.get("t") for e in a["ev"]])
if S:
    vero("con le etichette dentro","_mente" in S["lavoro"][-1],list(S["lavoro"][-1])); b=manda(["Sono le tre, Sir."],continua={"lavoro":S["lavoro"],"modello":S["modello"],"azioni":S["azioni"],"detto":S["detto"],"esegui":True},strumenti_client=[]); R=righe()
    vero("a Claude il campo in più non arriva","_mente" not in json.dumps(b["R"][0]["messages"]) if b["R"] else False,[e for e in b["ev"]][:3]); vero("risponde",(b["per"]("fine") or {}).get("testo","").endswith("Sono le tre, Sir."),b["per"]("fine")); vero("le due parole di prima ci sono ancora",any(o=="mente" and d["vuole"]=="dato" and d["sta"]=="bene" for o,d in R),R); vero("e la reazione",any(o=="dopamina" and d["premio"]>0 for o,d in R),R)
print("D. strumento del telefono"); pulisci()
D=[{"name":"apri_app","description":"Apre un'app","input_schema":{"type":"object","properties":{"nome":{"type":"string"}}}}]
a=manda([{"testo":"[azione, concentrato] La apro.","strumento":"apri_app","argomenti":{"nome":"Note"}}],messaggi=conv("mi apri le note che devo scrivere una cosa"),strumenti_client=["apri_app"],strumenti_client_def=D); S=a["per"]("client"); vero("passa al telefono",bool(S),[e.get("t") for e in a["ev"]])
if S:
    vero("con le etichette dentro","_mente" in S["lavoro"][-1],list(S["lavoro"][-1])); q=S["richieste"][0]; b=manda(["Aperta, Sir."],continua={"lavoro":S["lavoro"],"modello":S["modello"],"azioni":S.get("azioni",[]),"detto":S.get("detto",""),"risultati":[{"tool_use_id":q["id"],"content":"fatto"}]+S.get("risultati_server",[])},strumenti_client=["apri_app"],strumenti_client_def=D); R=righe()
    vero("a Claude il campo in più non arriva",bool(b["R"]) and "_mente" not in json.dumps(b["R"][0]["messages"]),[e for e in b["ev"]][:3]); vero("le due parole di prima ci sono ancora",any(o=="mente" and d["vuole"]=="azione" and d["sta"]=="concentrato" for o,d in R),R); vero("una riga sola",len(R)==1,R)
print("E. il freno riscrive: la sua nota non resta attaccata alla frase di Sir"); pulisci()
M=conv("com'è andata la prova","Bene, Sir.","ok e te come la vedi")
a=manda(["[parere, neutro] La vedo bene. Tu però devi riposarti un po'.","Lei però se la prenda con calma."],messaggi=M,strumenti_client=[],anticipo=True); F=a["per"]("fine"); L=F.get("lavoro")
vero("ha riscritto",len(a["R"])==2 and "Tu però" not in F["testo"],F["testo"]); vero("la nota era nella seconda chiamata","Ti sei fermato prima di dire" in json.dumps(a["R"][1]["messages"],ensure_ascii=False) if len(a["R"])>1 else False); vero("ma non nel lavoro che resta","Ti sei fermato" not in json.dumps(L,ensure_ascii=False),json.dumps(L[-1],ensure_ascii=False)[-300:]); u=[m for m in L if m["role"]=="user"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); vero("la frase di Sir è pulita",u.strip().endswith("ok e te come la vedi"),u[-200:])
b=manda([],anticipo_adottato={"lavoro":L,"testo":F["testo"]}); vero("e il freno resta segnato",any(o=="freno" and d["perche"]=="tu" for o,d in righe()),righe())
print("F. un pacco rovinato dal telefono non fa danni"); pulisci()
for s in ({"l":{"vuole":"<b>x</b>","sta":7},"i":{"premio":99,"mosse":"x"},"f":"no","s":"boh"},"ciao",None,[1],{"i":{"premio":"-1","mosse":["corta",{"a":1}],"momento":"su"}}):
    b=manda([],anticipo_adottato={"lavoro":[{"role":"user","content":"prova","_mente":s}],"testo":"Va bene, Sir."})
R=righe(); vero("solo righe con la forma giusta",all(isinstance(v,(str,int,list)) for _,d in R for v in d.values()) and all(abs(d.get("premio",0))<=2 for _,d in R),R); print("   ",R)
print("H. la Confidente non lascia tracce"); pulisci()
a=manda(["[ascolto, giù] Sono qui, Sir."],messaggi=conv("Modalità confidente. Ti devo dire una cosa che mi pesa"),strumenti_client=[]); vero("subito",righe()==[],righe())
a=manda(["[ascolto, giù] Sono qui, Sir."],messaggi=conv("Modalità confidente. Mi ascolti?","Certo, Sir.","è una cosa che mi pesa da giorni"),strumenti_client=[]); vero("nella frase dopo",righe()==[],righe())
a=manda(["[ascolto, giù] Sono qui, Sir."],messaggi=conv("Modalità confidente. Ti devo dire una cosa che mi pesa"),strumenti_client=[],anticipo=True); b=manda([],anticipo_adottato={"lavoro":a["per"]("fine")["lavoro"],"testo":"Sono qui, Sir."}); vero("nemmeno se la risposta era preparata",righe()==[],righe())
print("I. una battuta senza tono scritto: la riconosce dalle due parole, e la risata la premia"); pulisci()
a=manda(["[scherzo, bene] Il blu regge, Sir. Il rosso invece chiede i danni."],messaggi=conv("ho finito la copertina, che te ne pare"),strumenti_client=[]); vero("mossa: battuta",[d["mosse"] for o,d in righe() if o=="mente"]==[["battuta"]],righe())
a=manda(["[compagnia, allegro] Me la rivendo, Sir."],messaggi=conv("ho finito la copertina, che te ne pare","Il blu regge, Sir. Il rosso invece chiede i danni.","ahah bellissima questa"),strumenti_client=[]); vero("premiata",any(o=="dopamina" and d=={"mosse":["battuta"],"momento":"su","premio":2} for o,d in righe()),righe())
print("G. a organi spenti non cambia niente"); pulisci()
a=manda(["Va bene, Sir."],organi={"banco":False},messaggi=conv("ok allora facciamo così"),strumenti_client=[],anticipo=True); L=a["per"]("fine")["lavoro"]; vero("nessuna etichetta nel lavoro","_mente" not in json.dumps(L)); b=manda([],organi={"banco":False},anticipo_adottato={"lavoro":L,"testo":"Va bene, Sir."}); vero("niente nel database",righe()==[],righe())
print(ok,"su",tot); pulisci()
