# Le conversazioni vere, intere, con la richiesta vera del telefono: tutte le battute di prima (sue e di JARVIS), i 94 strumenti, la riga dello schermo, l'ascolto libero, la posizione, le due parole e lo strumento che JARVIS chiamerebbe.
# Lo stato passa da una frase all'altra e da un giorno all'altro (umore, premi, freno), come succederebbe davvero. Zero dollari.   python3 vero/rivivi.py acceso|spento|puro [nome]
import sys,json,time,re,os; sys.path[:0]=['/home/claude/lab/vero']
from telefono import *; from copione import K,FUORI
MODO=sys.argv[1]; NOME=sys.argv[2] if len(sys.argv)>2 else MODO; PORTA=int(os.environ.get("PORTA") or (9003 if MODO=="puro" else 9001)); O=SPENTO if MODO in("spento","puro") else {**TUTTO,**json.loads(os.environ.get("ORGANI") or "{}")}; PASSATO=MODO!="puro" and "--ora" not in sys.argv
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); out=[]; t0=time.time()
if MODO=="acceso": sq("delete from clone_dialogo")
def storia(F,k):
    st=[]
    for x in F[:k]:
        r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
    return st+[{"role":"user","content":F[k]["f"],"quando":F[k]["t"]}]
for c in C:
    ep=c["ep"]; F=c["frasi"]
    for k,x in enumerate(F):
        n=f"{ep}-{x['k']}"
        if n in FUORI: continue
        r=K[n]; q=x["t"]; tag=f"[{r['tag']}] " if MODO=="acceso" else ""; cop=[{"testo":tag,"strumento":r["strumento"],"argomenti":r["argomenti"]},r["r"]] if r.get("strumento") else [tag+r["r"]]
        b=telefono(storia(F,k)[-40:],q,O,**({"schermo":""} if "--senza-schermo" in sys.argv else {}),nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),copione=None if MODO=="puro" or "--ora" in sys.argv else cop,segna=MODO=="acceso",passato=PASSATO,modo=MODO=="acceso")
        a=time.perf_counter()
        try: g=giro(b,PORTA)
        except Exception as e: out.append(dict(n=n,errore=str(e)[:300])); continue
        if MODO=="acceso": sq(f"update clone_dialogo set creato=to_timestamp({(q+6000)/1000}) where creato > now() - interval '5 minutes' and creato > to_timestamp({q/1000}) + interval '1 hour'")
        ev=g["eventi"]; R=[z for z in g["richieste"] if z.get("stream")]
        out.append(dict(n=n,q=q,f=x["f"],atteso=r["r"],tag=r["tag"],testo=g["testo"],segnale=g["segnale"],errore=g.get("errore"),passi=g["passi"],giri=len(R),ms=round((time.perf_counter()-a)*1000),u=utente(g),mancanti=[m.get("testo") if isinstance(m,dict) else m for m in (g["ultimo"].get("mancanti") or [])],
            freno=[d for e in ev if e.get("t")=="freno" for d in e["d"]],mente=next((e["d"] for e in reversed(ev) if e.get("t")=="mente"),None),detto="".join(e.get("d","") for e in ev if e.get("t")=="testo"),richieste=[json.dumps(z,ensure_ascii=False,sort_keys=True) for z in g["richieste"]] if MODO in("puro","spento") else None,storia=len(b["messaggi"])))
json.dump(out,open(f'/home/claude/lab/vero/esito_{NOME}.json','w'),ensure_ascii=False)
if MODO=="acceso": json.dump([[int(c.timestamp()*1000),o,d] for c,o,d in sq("select creato, organo, dati from clone_dialogo order by creato, id")],open('/home/claude/lab/vero/mente_vera.json','w'),ensure_ascii=False)     # quello che la mente ha segnato, per la prova del 30
ok=[x for x in out if not x.get("errore")]; ms=sorted(x["ms"] for x in ok)
print("frasi",len(out),"errori",len(out)-len(ok),[(x["n"],x["errore"]) for x in out if x.get("errore")][:6],"| tempo",round(time.time()-t0),"s, a frase",ms[len(ms)//2],"ms")
print("testo uguale al copione",sum(x["testo"].strip()==x["atteso"].strip() for x in ok),"su",len(ok),"| segnali",[(x["n"],x["segnale"]) for x in ok if x["segnale"]],"| frenate",[(x["n"],[f.get("che") for f in x["freno"]]) for x in ok if x["freno"]][:20],"| vettori mancanti",len({m for x in ok for m in x["mancanti"]}))
