# accensione totale: le 295 frasi vere dal 8 novembre al 20 dicembre, in ordine, col cervello com'era quel giorno e TUTTI gli organi accesi. Claude recita (zero dollari); le due parole le mettono le mie etichette.
# Le risposte di JARVIS di allora non ci sono: al loro posto una frase neutra. Niente tono della voce (l'app non lo registra). Esce run/rivivi.json: per ogni frase, che cosa si vede accanto e che cosa succede
import sys,json,re,time,datetime,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo','/home/claude/lab/mente']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
NOME=sys.argv[1] if len(sys.argv)>1 else "acceso"
if NOME=="spento": O={"banco":False}
if NOME=="senza": O={**O,"insula":False}
if NOME=="prima": O={k:v for k,v in O.items() if k not in ("insula","abitua","amigdala","schede","svelto","cingolo","mente","dopamina")}
M=json.load(open('/home/claude/lab/corte/momenti.json')); U=json.load(open('/home/claude/lab/corte/etichette_reazione.json'))["umore"]; STA={i:k.replace("giu","giù") for k,L in U.items() for i in L}
INIZIO={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
PAROLE=[{"situazione":"parola","testo":t,"peso":p} for t,p in sq("select testo, peso from clone_modo where situazione='parola'")]
NEUTRA="Ci sono, Sir, e la seguo con calma fino in fondo, una cosa alla volta."
sq("delete from clone_dialogo"); out=[]; t0=time.time(); ep=None; storia=[]
for i,x in enumerate(M):
    if x["ep"]!=ep: ep=x["ep"]; storia=[]
    q=INIZIO[ep]+x["k"]*45000; storia.append({"role":"user","content":x["f"],"quando":q})
    vuole="dato" if re.search(r"^(?:che|come|quando|quanto|dove|chi|cosa|qual)\b",x["f"],re.I) else "compagnia"; sta=STA.get(i,"neutro")
    c={"adesso":q,"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":storia[-9:],"banco_prova":{"modo":modo_al(q)+PAROLE,"copione":[f"[{vuole}, {sta}] {NEUTRA}" if O.get("mente") else NEUTRA],"segna":True},"a_secco":True}
    a=time.perf_counter()
    try: r=chiedi(c,9001)
    except Exception as e: out.append(dict(i=i,errore=str(e)[:300])); continue
    ms=(time.perf_counter()-a)*1000; ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; R=[z for z in r.get("richieste",[]) if z.get("stream")]
    if not R: out.append(dict(i=i,f=x["f"],errore="nessuna richiesta",ev=ev[:3])); continue
    sq(f"update clone_dialogo set creato=to_timestamp({(q+4000)/1000}) where creato > now() - interval '5 minutes' and creato > to_timestamp({q/1000}) + interval '1 hour'")
    u=R[0]["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); riga=lambda k:(re.search(r"\n?\["+k+r"(?!:? …)[^\n]*",u) or [""])[0].strip()
    fine=next((e.get("testo") for e in ev if e.get("t")=="fine"),None)
    out.append(dict(i=i,ep=ep,f=x["f"],p=x["p"],ms=ms,car=len(u),u=u,sist=sum(len(z.get("text","")) for z in R[0]["system"]) if isinstance(R[0].get("system"),list) else len(R[0].get("system") or ""),tutto=len(json.dumps(R[0]["messages"],ensure_ascii=False)),quadro=riga("Lui adesso"),tu=riga("Tu adesso"),chiede="[Comincia con le due parole" in u,modo=riga("Con lui adesso"),amigdala=riga("Com'è stato") or riga("Cose andate bene"),note=riga("Come rispondere adesso"),adesso=riga("Adesso:"),
        pensa=(R[0].get("thinking") or {}).get("type"),modello=R[0]["model"],fine=fine,mente=next((e["d"] for e in ev if e.get("t")=="mente"),None),freno=next((e["d"] for e in ev if e.get("t")=="freno"),[]),n=len(R)))
    storia.append({"role":"assistant","content":NEUTRA,"quando":q+4000})
json.dump(out,open('/home/claude/lab/run/rivivi_'+NOME+'.json','w'),ensure_ascii=False,indent=0)
ok=[x for x in out if "errore" not in x]; print("frasi",len(out),"errori",len(out)-len(ok),[x for x in out if "errore" in x][:3]); print(f"tempo {time.time()-t0:.0f} s, a frase mediana {sorted(x['ms'] for x in ok)[len(ok)//2]:.0f} ms")
print("con la riga del quadro",sum(bool(x["quadro"]) for x in ok),"| due parole chieste",sum(x["chiede"] for x in ok),"| modo",sum(bool(x["modo"]) for x in ok),"| amigdala",sum(bool(x["amigdala"]) for x in ok),"| risposta giusta alla fine",sum(x["fine"]==NEUTRA for x in ok),"| chiamate oltre la prima",sum(x["n"]>1 for x in ok))
print("ragionamento",collections.Counter((x["modello"],x["pensa"]) for x in ok)); print("righe nel database",sq("select organo,count(*) from clone_dialogo group by 1"))
