# una giornata e mezza di vita: cinque chiacchierate, coi database che si riempiono da soli. Si guarda che cosa sente JARVIS a ogni «come stai» e se resta coerente. Claude recita, zero dollari
import sys,json,time,re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo','/home/claude/lab/mente']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
P=int(sys.argv[1]) if len(sys.argv)>1 else 9001; ok=tot=0
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
def T(s): return int(time.mktime(time.strptime(s,"%Y-%m-%d %H:%M"))*1000)-3600_000   # ora di Roma d'inverno
def vero(n,b,che=""):
    global ok,tot; tot+=1; ok+=bool(b); print("    ✓" if b else "    ✗",n,"" if b else f"| {str(che)[:500]}")
S=[]; 
def di(ora,frase,risposta,voce=None):
    global S; q=T(ora); S=[m for m in S if q-m["quando"]<3*3600_000][-8:]; S.append({"role":"user","content":frase,"quando":q})
    r=chiedi({"adesso":q,"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":S,"banco_prova":{"modo":modo_al(q),"copione":[risposta,risposta.split("] ",1)[1].split(". ")[0]+"."],"segna":True},"a_secco":True,**({"voce_come":voce} if voce else {})},P)
    ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; R=[x for x in r["richieste"] if x.get("stream")]; u=R[0]["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); u=u[u.rfind("[Contesto"):]
    sq(f"update clone_dialogo set creato=to_timestamp({(q+3000)/1000}) where creato > now() - interval '5 minutes' and creato <> to_timestamp({(q+3000)/1000}) and creato > '2026-12-28'")
    fine=next((e.get("testo") for e in ev if e.get("t")=="fine"),""); S.append({"role":"assistant","content":fine,"quando":q+3000}); g=lambda k:next((l for l in u.split("\n") if l.startswith("["+k)),"")
    d=dict(tu=g("Tu adesso"),lui=g("Lui adesso"),modo=g("Con lui adesso"),amig=g("Com'è stato"),adesso=g("Adesso"),fine=fine,u=u,pensa=R[0].get("thinking"),n=len(R)); print(f"  {ora[8:]} «{frase}»  →  {fine[:80]}"); [print("       ",d[k][:230]) for k in ("lui","tu","modo","adesso") if d[k]]; return d
sq("delete from clone_dialogo"); print("giorno 1")
a=di("2026-12-17 09:00","buongiorno jarvis","[compagnia, bene] Buongiorno, Sir."); vero("un saluto non si porta dietro niente",a["tu"]=="" and a["u"].count("\n- (")==0,a["u"][:300])
a=di("2026-12-17 09:01","come stai","[compagnia, neutro] Meglio adesso che è tornato, Sir."); vero("contento del ritorno, anche alla seconda frase","contento (è tornato a parlarti)" in a["tu"],a["tu"])
a=di("2026-12-17 09:03","ho mangiato tre pizze ieri","[scherzo, allegro] [amused] Tre, Sir. Una per ogni build fallita, immagino."); a=di("2026-12-17 09:04","ahah bastardo bravissimo","[scherzo, allegro] [amused] Me la rigioco a Natale."); vero("riconosce lo scherzo","scherzando" in a["modo"],a["modo"])
a=di("2026-12-17 11:00","e tu come va","[compagnia, neutro] Ancora fiero di quelle tre pizze, Sir."); vero("di buon umore, con la causa","di buon umore (una tua battuta gli è piaciuta" in a["tu"],a["tu"])
a=di("2026-12-17 14:00","quando ho il volo","[dato, neutro] Domani alle otto, Sir."); a=di("2026-12-17 14:01","no hai sbagliato, è dopodomani","[lavoro, teso] Dopodomani, allora. Corretto."); vero("lo prende come una correzione","correggendo" in a["adesso"]+a["modo"],a["adesso"]); 
a=di("2026-12-17 14:20","come stai","[compagnia, neutro] Con l'amaro di quel volo, Sir."); vero("dispiaciuto dello sbaglio","dispiaciuto (hai sbagliato una risposta e te l'ha detto" in a["tu"],a["tu"])
a=di("2026-12-17 14:21","ahah tranquillo sei un grande","[scherzo, allegro] [amused] Allora mi rimetto la giacca."); a=di("2026-12-17 14:30","come stai adesso","[compagnia, neutro] Leggero, Sir."); vero("niente muso: gli è passata","dispiaciuto" not in a["tu"].split("(")[0] and "dispiaciuto" not in a["tu"],a["tu"])
print("la sera"); a=di("2026-12-17 21:00","oggi è stata una giornata di merda, sono distrutto","[ascolto, giù] Venga qui, Sir. Ci sono.","più lento del solito, voce più bassa del solito"); vero("sente che è giù",a["lui"]!="" or a["amig"]!="",a["u"][-900:]); vero("e JARVIS tace di sé",a["tu"]=="",a["tu"])
a=di("2026-12-17 21:05","e tu come stai","[ascolto, giù] In pensiero per Lei, Sir."); vero("in pensiero per lui","in pensiero" in a["tu"] and "buon umore" not in a["tu"] and "soddisfatto" not in a["tu"],a["tu"])
print("giorno 2"); a=di("2026-12-18 09:30","come stai","[compagnia, neutro] Mi chiedevo come avesse dormito, Sir."); vero("ci pensa ancora la mattina dopo","in pensiero" in a["tu"] and "ieri sera" in a["tu"],a["tu"])
a=di("2026-12-18 09:31","ahah oggi sto da dio","[compagnia, allegro] Questa è la notizia che volevo, Sir."); a=di("2026-12-18 12:30","e tu tutto bene","[compagnia, neutro] Adesso sì, Sir."); vero("sollevato","sollevato" in a["tu"],a["tu"])
a=di("2026-12-19 18:00","come stai","[compagnia, neutro] Sereno, Sir."); vero("due giorni dopo non si porta dietro niente","in pensiero" not in a["tu"] and "sollevato" not in a["tu"],a["tu"])
R=[d for (d,) in sq("select dati from clone_dialogo where organo='mente' order by id")]; vero("nel database solo etichette",all(set(d)<={"vuole","sta","mosse","momento","detto"} for d in R) and len(R)>=14,(len(R),R[-1])); D=[x for d in R for x in d.get("detto",[])]; vero("non racconta due volte la stessa cosa",len(D)==len(set(D)),D); sq("delete from clone_dialogo"); print(ok,"su",tot)
