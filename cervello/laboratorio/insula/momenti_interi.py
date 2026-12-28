# dodici momenti finti ma verosimili, con quasi tutti gli organi che parlano insieme: si legge per intero quello che Claude ha accanto alla frase (senza la parte che è di JARVIS)
import sys,json,re,time; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo','/home/claude/lab/mente']
from chiedi import chiedi; from modo_nel_tempo import modo_al
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
q=int(time.mktime(time.strptime("2026-12-14 18:30","%Y-%m-%d %H:%M"))*1000)
B2={"premio":2,"mosse":["battuta"],"momento":"su"}; G={"vuole":"ascolto","sta":"giù","mosse":[],"momento":"giu"}; S={"vuole":"scherzo","sta":"allegro","mosse":["battuta"],"momento":"su"}
C=[("scherza dopo una battuta riuscita",["ho mangiato tre pizze","Tre, Sir. Una per ogni build fallita, immagino.","ahah bastardo questa era buona"],[{**B2,"minuti":200},{**S,"minuti":1}],"riso"),
 ("gli dà un complimento",["hai fatto un lavoro della madonna oggi"],[{**B2,"minuti":200}],"voce più viva"),
 ("lo corregge, seccato",["quando ho il volo","Il volo è domani alle otto, Sir.","no cazzo ti ho detto che è dopodomani"],[{**B2,"minuti":100},{"vuole":"dato","sta":"neutro","mosse":["corta"],"momento":"lavoro","minuti":1}],"voce più forte del solito"),
 ("gli racconta una cosa sua",["stamattina ho rivisto una foto di mio nonno e mi sono messo a piangere"],[{**B2,"minuti":300}],"più lento del solito, voce più bassa"),
 ("chiede come sta, ed è giù",["sono a pezzi, e tu come stai"],[{**G,"minuti":4},{**B2,"minuti":300}],"più lento del solito, voce più bassa"),
 ("si è tirato su",["dai che andiamo a mangiare, sei bravissimo"],[{**G,"minuti":25}],"voce più viva"),
 ("saluto del mattino",["buongiorno jarvis"],[{**B2,"minuti":500}],""),
 ("buonanotte",["vado a dormire, buonanotte"],[{**B2,"minuti":100}],""),
 ("dice che va tutto bene, la voce no",["sì sì tutto bene"],[{**S,"minuti":30}],"più lento del solito, voce più bassa"),
 ("lavoro coi soldi",["quanto devo chiedere a un cliente per dipingere una parete di venti metri"],[{**B2,"minuti":100}],""),
 ("chiede un parere",["secondo te questo pezzo ha senso o è troppo carico"],[{**B2,"minuti":100}],""),
 ("cervello nuovo",["ti ho messo il cervello nuovo come ti senti"],[{**B2,"minuti":100}],"voce più viva")]
SUE=("[Contesto","[Conversazioni prec","[Riservato","[Già detto","[Come rispondere","[Quando accanto","[Come vuole","[Altre corr","[Il tuo umore]","[Chi ha la")
MANCA=[]
for nome,F,mente,voce in C:
    if len(sys.argv)>1 and sys.argv[1] not in nome: continue
    M=[{"role":"user" if i%2==0 else "assistant","content":f,"quando":q+60000*i} for i,f in enumerate(F)]
    r=chiedi({"adesso":q+60000*len(F),"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":M,"banco_prova":{"modo":modo_al(q),"copione":["[ascolto, neutro] Bene, Sir."],"mente":mente},"a_secco":True,**({"voce_come":voce} if voce else {})},9001)
    MANCA+=[m["testo"] for m in r.get("mancanti",[])]
    R=[x for x in r["richieste"] if x.get("stream")][0]; u=R["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); a=u.rfind("[Contesto"); u=u[a:]
    print(f"\n━━ {nome}: «{F[-1]}»  [{voce}]  {R['model'][7:]} {R.get('thinking')}")
    for l in u.split("\n"):
        if l.strip() and not l.startswith(SUE) and not l.startswith("- (ricordi che"): print("  ",l[:460])

json.dump(sorted(set(MANCA)),open("/home/claude/lab/run/mancanti_momenti.json","w"),ensure_ascii=False); print("\nvettori mancanti",len(set(MANCA)))
