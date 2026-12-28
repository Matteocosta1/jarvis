# Le prove del 30 dicembre, col clone come unica base di confronto: istruzioni corte, Sonnet 5.5 senza ragionamento, Sonnet 5.6. COSTA: parte solo col sì del signore e con il portafoglio aperto.
#   sql apri | sql K | sql chiudi | sql leggi   l'SQL per il connettore: portafoglio (numero massimo di chiamate e 50 minuti), blocco K (0 = collaudo: la prima frase nelle quattro versioni), chiusura, registro
#   tabella registro.json                       tempi, ragionamento e spesa per versione, dal registro del clone. Fermarsi se la spesa passa TETTO
#   secco   gratis: rifà tutte le richieste in laboratorio, toglie quelle identiche alla base e calcola la spesa simulando la cache pezzo per pezzo
import sys,json,hashlib,os,random
sys.path[:0]=['/home/claude/lab','/home/claude/lab/dialogo']; from chiedi import chiedi; from modo_nel_tempo import modo_al
BASE={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"schede":True}
VERSIONI=[("base",{}),("svelto",{"svelto":True}),("corte",{"corte":True}),("cinque-sei",{"sonnet56":True})]
if "--jarvis" in sys.argv: VERSIONI.append(("JARVIS",None))
# --su-jarvis (28 dic, dopo il secondo giro: nel dialogo il clone non ha battuto JARVIS): la base è JARVIS com'è oggi, ogni novità accesa da sola su di lui. --col-clone aggiunge il clone intero
if "--su-jarvis" in sys.argv:
    VERSIONI=[("base",{"solo":{"banco":False}}),("svelto",{"solo":{"banco":False,"svelto":True}}),("corte",{"solo":{"banco":False,"corte":True}}),("cinque-sei",{"solo":{"banco":False,"sonnet56":True}})]
    if "--col-clone" in sys.argv: VERSIONI.append(("clone",{}))
# --mente (28 dic): JARVIS com'è contro JARVIS con le due parole prima di parlare, su 22 frasi vere mai votate, tutte chiacchiere (nessun comando). Poi si vota alla cieca
if "--mente" in sys.argv: VERSIONI=[("base",{"solo":{"banco":False}}),("mente",{"solo":{"banco":False,"mente":True}})]
# --tutto (28 dic, dopo l'organo 17 e la regia): JARVIS com'è contro il clone con TUTTO acceso, sulle stesse 22 frasi più 8 «come stai» veri. È la prova che dice se il clone parla meglio di JARVIS
TUTTI={**BASE,"amigdala":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
if "--tutto" in sys.argv: VERSIONI=[("base",{"solo":{"banco":False}}),("tutto",{"solo":TUTTI})]
FRASI=os.environ.get("FRASI","gen/tutto30.json" if "--tutto" in sys.argv else "gen/mente22.json" if "--mente" in sys.argv else "gen/giro2.json"); CAR=3.2
PREZZI=dict(ingresso=2,letta=.1,ora=4,cinque=2.5,uscita=10)     # dollari per milione: uguali per 5.5 e 5.6
def corpo(x,org):
    o={"banco":False} if org is None else {**org["solo"],**{k:v for k,v in org.items() if k!="solo"}} if "solo" in org else {**BASE,**org}
    return {"adesso":x["adesso"],"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],**({"banco_prova":{"modo":modo_al(x["adesso"]),**({"mente":x["mente"]} if o.get("mente") and x.get("mente") is not None else {})}} if o.get("modo") else {})}
def richiesta(x,org):
    r=chiedi({**corpo(x,org),"a_secco":True},9001); assert not r.get("mancanti"),(x["n"],"vettori mancanti"); return next(q for q in r["richieste"] if q.get("stream"))
def pezzi(q):
    # la richiesta come sequenza di pezzi (strumenti, istruzioni, messaggi) coi punti di cache
    P=[("tools",json.dumps(q["tools"],ensure_ascii=False),any(t.get("cache_control") for t in q["tools"]))]
    for b in q["system"]: P.append(("system",b["text"],bool(b.get("cache_control"))))
    for m in q["messages"]:
        for b in ([{"text":m["content"]}] if isinstance(m["content"],str) else m["content"]): P.append((m["role"],b.get("text") or json.dumps(b,ensure_ascii=False),bool(b.get("cache_control"))))
    return P
def conto(R,ttl="ora",pensiero_rompe=False,uscita=150,giri=.3):
    # R: richieste in ordine di partenza. Ogni punto di cache scrive il prefisso fino a lì; si rilegge il prefisso più lungo già scritto (stesso modello)
    visti=set(); tot=0; det=dict(ingresso=0,letta=0,scritta=0,uscita=0)
    for q in R:
        h=hashlib.md5((q["model"]+(str(q.get("thinking")) if pensiero_rompe else "")).encode()); car=0; ultimo_letto=0; punti=[]
        for tipo,t,segno in pezzi(q):
            if tipo not in("tools","system") and not pensiero_rompe and q.get("thinking") and car and not getattr(q,"_m",None): h.update(b"msg"+str(q.get("thinking")).encode()); q["_m"]=1
            h.update((tipo+t).encode()); car+=len(t)
            if segno: punti.append((h.hexdigest(),car))
        q.pop("_m",None)
        for k,c in punti:
            if k in visti: ultimo_letto=c
        fine=punti[-1][1] if punti else 0; visti|={k for k,_ in punti}
        letta,scritta,ing=ultimo_letto/CAR,max(0,fine-ultimo_letto)/CAR,(car-max(fine,ultimo_letto))/CAR
        c=letta*PREZZI["letta"]+scritta*PREZZI[ttl]+ing*PREZZI["ingresso"]+uscita*PREZZI["uscita"]
        c+=giri*(car/CAR*PREZZI["letta"]+1200*PREZZI["cinque"]+uscita*PREZZI["uscita"])
        tot+=c/1e6; det["letta"]+=letta; det["scritta"]+=scritta; det["ingresso"]+=ing; det["uscita"]+=uscita*(1+giri)
    return tot,{k:round(v) for k,v in det.items()}
def secco():
    X=json.load(open(FRASI)); Q={}; via=[]
    for nome,org in VERSIONI:
        for x in X:
            q=richiesta(x,org); Q[nome,x["n"]]=q
            if nome!="base" and json.dumps(q,sort_keys=True)==json.dumps(Q["base",x["n"]],sort_keys=True): via.append((nome,x["n"]))
    for n in via: del Q[n]
    print("frasi",len(X),"| richieste",len(Q),"| tolte perché identiche alla base",[f"{a} {sum(1 for v,_ in via if v==a)}" for a,_ in VERSIONI if any(v==a for v,_ in via)])
    ordini={"una versione alla volta":[Q[v,x["n"]] for v,_ in VERSIONI for x in X if (v,x["n"]) in Q],"una frase alla volta":[Q[v,x["n"]] for x in X for v,_ in VERSIONI if (v,x["n"]) in Q]}
    for o,R in ordini.items():
        for ttl in("ora","cinque"):
            a,d=conto(R,ttl); b,_=conto(R,ttl,True); print(f"{o:26s} cache {ttl:6s} {a:.2f} $ (se cambiare il ragionamento riscrive tutto: {b:.2f} $)",d)
    for v,_ in VERSIONI: print("solo",v,"%.2f $"%conto([Q[k] for k in Q if k[0]==v],"cinque")[0],sum(k[0]==v for k in Q))
    return Q
TETTO=3.5; PER=2
def corpi():
    X=json.load(open(FRASI)); C=[]; r=random.Random(20261230)
    for x in X:
        V=[(v,o) for v,o in VERSIONI if (v,x["n"]) not in SALTA]; r.shuffle(V)      # la stessa frase in tutte le versioni una dopo l'altra, in ordine a caso: stesso momento per tutte
        if x is X[0]: V.sort(key=lambda a:[v for v,_ in VERSIONI].index(a[0]))         # collaudo: base e poi svelto, per vedere se cambiare il ragionamento riscrive la cache
        for v,o in V: C.append((f"{v}|{x['n']}",{**corpo(x,{**({} if o is None else o),"cinque":True} if o is not None else None),"etichetta":f"{v}|{x['n']}"}))
    return C
SALTA=set()
def blocchi():
    C=corpi(); primo=len(VERSIONI); B=[C[:primo]]; k=primo; passo=PER*len(VERSIONI)
    while k<len(C): B.append(C[k:k+passo]); k+=passo
    return B
def sql(cosa):
    B=blocchi(); n=sum(map(len,B))
    if cosa=="apri": return print(f"update clone_portafoglio set massime={round(n*1.6)}, fatte=0, aperto_fino=now()+interval '50 minutes', perche='prove del 30, {n} risposte', aggiornato=now() where id=1 returning massime, aperto_fino;")
    if cosa=="chiudi": return print("update clone_portafoglio set massime=0, aperto_fino=null, aggiornato=now() where id=1 returning fatte;")
    if cosa=="leggi": return print("select coalesce(json_agg(riga order by id),'[]') from clone_consumi where riga->>'prova' like '%|%';")
    print(f"-- blocco {cosa} di {len(B)-1}\nwith r(e, corpo) as (values "+",\n ".join(f"($e${e}$e$, $j${json.dumps(c,ensure_ascii=False)}$j$::jsonb)" for e,c in B[int(cosa)])+")\nselect e, net.http_post(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-cervello', headers := public.intestazioni_interne(), body := corpo, timeout_milliseconds := 180000) as id from r;")
def dollari(r): 
    a=r.get("app") or {}; h=a.get("scritti_1h") or 0; m=(r.get("token_cache_scrittura") or 0)-h
    return ((r.get("token_in") or 0)*2+(r.get("token_cache") or 0)*.1+h*4+m*2.5+(r.get("token_out") or 0)*10)/1e6
def tabella(f):
    R=json.load(open(f)); T=sum(map(dollari,R)); med=lambda L:sorted(L)[len(L)//2] if L else None
    prime={}
    for r in R: prime.setdefault(r["prova"],r)                # la prima chiamata del turno: è lì che lui aspetta
    print(f"chiamate {len(R)}, spesa {T:.2f} $ su un massimo di {TETTO} $","→ FERMARSI" if T>TETTO else "")
    for v,_ in VERSIONI:
        L=[r for e,r in prime.items() if e.split("|")[0]==v]
        if not L: continue
        a=lambda k:[(r.get("app") or {}).get(k) or 0 for r in L]; P=[r["ms_prima_parola"] for r in L if r.get("ms_prima_parola")]; pensa=a("pensa_ms")
        base=[(prime[f"base|{r['prova'].split('|')[1]}"].get("ms_prima_parola"),r.get("ms_prima_parola")) for r in L if f"base|{r['prova'].split('|')[1]}" in prime]; dif=[y-x for x,y in base if x and y]
        print(f"{v:10s} frasi {len(L):2d} | prima parola: mediana {med(P)} ms, media {round(sum(P)/max(1,len(P)))} | ha ragionato prima in {sum(x>0 for x in pensa)}, in media {round(sum(pensa)/len(L))} ms a frase | contro la base, stessa frase: mediana {med(dif)} ms, più svelto {sum(d<0 for d in dif)} volte su {len(dif)} | spesa {sum(dollari(r) for r in R if r['prova'].split('|')[0]==v):.2f} $ | modello {set(a('modello_vero'))}")
if __name__=="__main__":
    a=[x for x in sys.argv[1:] if not x.startswith("--")] or ["secco"]; {"secco":secco,"sql":lambda: sql(a[1]),"tabella":lambda: tabella(a[1])}[a[0]]()
