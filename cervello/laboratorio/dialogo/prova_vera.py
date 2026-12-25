# La prova del dialogo con le risposte vere: lo stesso scambio rifatto da JARVIS (organi spenti) e dal clone (organi accesi), stesso momento, stessa memoria di allora, alla cieca.
# COSTA: parte solo col sì del signore. Freni: portafoglio con un numero massimo di chiamate e una scadenza (clone_spendi), blocchi da 4 frasi, conto dopo ogni blocco, fermo a TETTO dollari.
# Uso (tutto in vera/, che resta nel laboratorio):
#   pesca scambi.json [quante]   sceglie a caso (seme dalle righe stesse) fra gli scambi veri di clone_frasi e congela
#   secco                        prova gratis in laboratorio: richieste valide, vettori mancanti, conto della spesa
#   sql K | apri | chiudi        l'SQL del blocco K / del portafoglio, da mandare dal connettore
#   raccogli risposte.json…      legge le risposte (n, contenuto) e scrive le coppie A/B con la chiave a parte
#   voti "ABP…"                  A, B o P (pari) per ogni coppia: apre la chiave e fa il conto
import sys,re,json,random,hashlib,datetime,os; from math import comb
sys.path[:0]=['/home/claude/lab']; V='/home/claude/lab/vera/'; TETTO=2.0; PER_BLOCCO=4
CLONE={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"cancello":True,"modo":True,"ricerca":True}; JARVIS={"banco":False}
SISTEMA_TOK=29000+14000; CAR_TOK=3.2          # misure vere di JARVIS: 101.309+36.482 caratteri di istruzioni e strumenti = 43 mila token
COMANDO=re.compile(r"\b(tab|musica|canzone|spotify|volume|timer|sveglia|promemoria|luc[ei]|accendi|spegni|chiudi|apri|mostra\w*|fissa\w*|scorri|riproduci|metti (su|una|la|un)|cosa vedi|che cos'è|foto|briefing)\b",re.I)
leggi=lambda f: json.load(open(V+f)); scrivi=lambda f,d: json.dump(d,open(V+f,"w"),ensure_ascii=False,indent=0)
ms=lambda t: int(datetime.datetime.fromisoformat(t.replace("Z","+00:00")).timestamp()*1000)
def corpi():
    P=leggi("frasi.json"); out=[]
    for modo,org in (("JARVIS",JARVIS),("clone",CLONE)):        # prima tutto JARVIS e poi tutto il clone, in ordine di tempo: il nucleo dei fatti resta in cache da una frase all'altra
        for p in P: out.append({"n":p["n"],"modo":modo,"corpo":{"adesso":p["adesso"],"al_passato":True,"organi":org,"dispositivo":p["dispositivo"],"strumenti_client":[],"messaggi":p["messaggi"]}})
    return out
def pesca(f,quante):
    R=sorted(json.load(open(f)),key=lambda r:r["creato"]); R=[r for r in R if (r["signore"] or "").strip()]; adatte=[]
    for k,r in enumerate(R):
        t=r["signore"].strip(); parole=re.findall(r"\w+",t)
        if len(parole)<3 or len(t)>600 or COMANDO.search(t) or not (r["jarvis"] or "").strip(): continue
        q=ms(r["creato"]); prima=[x for x in R[max(0,k-40):k] if 0<q-ms(x["creato"])<=30*60_000][-6:]; m=[]
        for x in prima:
            m.append({"role":"user","content":x["signore"].strip(),"quando":ms(x["creato"])})
            if (x["jarvis"] or "").strip(): m.append({"role":"assistant","content":x["jarvis"].strip(),"quando":ms(x["creato"])+4000})
        adatte.append({"adesso":q,"dispositivo":r["dispositivo"] or "iphone","messaggi":m+[{"role":"user","content":t,"quando":q}],"id":r["id"]})
    seme=int(hashlib.sha256(json.dumps([r["id"] for r in R]).encode()).hexdigest()[:8],16); s=sorted(random.Random(seme).sample(adatte,min(quante,len(adatte))),key=lambda x:x["adesso"])
    scrivi("frasi.json",[{**x,"n":n+1} for n,x in enumerate(s)]); print("scambi",len(R),"adatti",len(adatte),"pescati",len(s),"impronta",hashlib.sha256(open(V+"frasi.json","rb").read()).hexdigest()[:16])
def conto(car_messaggi,nuclei,giri_cercati=.3,uscita=130):
    # dollari per milione (tabella di JARVIS, Sonnet 5.5): ingresso 2, cache letta 0,1, cache scritta un'ora 4, cinque minuti 2,5, uscita 10
    n=len(car_messaggi); resto=[max(0,c/CAR_TOK-4800) for c in car_messaggi]
    una=SISTEMA_TOK*4/1e6+nuclei*4800*4/1e6+(n-nuclei)*4800*.1/1e6+sum(resto)*2.5/1e6+n*(SISTEMA_TOK*.1+uscita*10)/1e6
    return una+n*giri_cercati*((SISTEMA_TOK+4800+sum(resto)/max(n,1))*.1+1200*2.5+uscita*10)/1e6
def secco():
    from chiedi import chiedi; car=[]; nuclei=set(); manc={}; no=[]; uguali=0; visti={}
    for x in corpi():
        r=chiedi({**x["corpo"],"a_secco":True},9001); q=next((k for k in r.get("richieste",[]) if k.get("stream")),None)
        for m in r.get("mancanti") or []: manc[m["testo"]]=m["tipo"]
        if not q: no.append((x["n"],x["modo"],str(r)[:200])); continue
        t=json.dumps(q["messages"],ensure_ascii=False); car.append(len(t)); nuclei.add((x["modo"],hashlib.md5(json.dumps(q["messages"][0]["content"][0],ensure_ascii=False).encode()).hexdigest())); visti.setdefault(x["n"],[]).append(t)
    uguali=sum(len(v)==2 and v[0]==v[1] for v in visti.values())
    print("richieste",len(car),"non valide",no[:3],"| vettori da fare",len(manc),"| caratteri di messaggi, media",round(sum(car)/max(len(car),1)),"| nuclei diversi",len(nuclei),"| coppie identiche davanti a Claude",uguali)
    print("conto previsto: %.2f $ (senza ricerche %.2f, con una ricerca a frase %.2f)"%(conto(car,len(nuclei)),conto(car,len(nuclei),0),conto(car,len(nuclei),1)),"| chiamate",len(car),"+ ricerche; portafoglio",round(len(car)*2.2))
    scrivi("vettori.json",sorted(manc))
def sql(cosa):
    C=corpi(); blocchi=[C[i:i+PER_BLOCCO] for i in range(0,len(C),PER_BLOCCO)]
    if cosa=="apri": return print(f"update clone_portafoglio set massime={round(len(C)*2.2)}, fatte=0, aperto_fino=now()+interval '50 minutes', perche='prova del dialogo, {len(C)} risposte', aggiornato=now() where id=1 returning massime, aperto_fino;")
    if cosa=="chiudi": return print("update clone_portafoglio set massime=0, aperto_fino=null, aggiornato=now() where id=1 returning fatte;")
    b=blocchi[int(cosa)-1]; righe=",\n ".join(f"({(int(cosa)-1)*PER_BLOCCO+k}, $j${json.dumps(x['corpo'],ensure_ascii=False)}$j$::jsonb)" for k,x in enumerate(b))
    print(f"-- blocco {cosa} di {len(blocchi)}\nwith r(n, corpo) as (values {righe})\nselect n, net.http_post(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-cervello', headers := public.intestazioni_interne(), body := corpo, timeout_milliseconds := 120000) as id from r order by n;")
def raccogli(files):
    C=corpi(); P=leggi("frasi.json"); R={}
    for f in files:
        for x in json.load(open(f)):
            fine=[json.loads(l) for l in x["contenuto"].split("\n") if l.strip().startswith("{")]; t=next((e.get("testo") for e in reversed(fine) if e.get("t")=="fine"),None)
            if t: R[(C[x["n"]]["n"],C[x["n"]]["modo"])]=t.strip()
    ch=[]; righe=[]; r=random.Random(hashlib.sha256(open(V+"frasi.json","rb").read()).hexdigest())
    for p in P:
        a,b=R.get((p["n"],"JARVIS")),R.get((p["n"],"clone"))
        if not a or not b: print("manca",p["n"],bool(a),bool(b)); continue
        g=r.random()<.5; ch.append({"n":p["n"],"A":"clone" if g else "JARVIS","B":"JARVIS" if g else "clone"})
        q=datetime.datetime.fromtimestamp(p["adesso"]/1000,datetime.timezone(datetime.timedelta(hours=1))); prima=[m for m in p["messaggi"][:-1]][-2:]
        righe.append(f"### {len(ch)} · {q:%d/%m, %H:%M}\n"+"".join(f"- prima, {'Lei' if m['role']=='user' else 'JARVIS'}: «{m['content'][:240]}»\n" for m in prima)+f"- **Lei:** «{p['messaggi'][-1]['content']}»\n- **A:** {b if g else a}\n- **B:** {a if g else b}\n")
    scrivi("chiave.json",ch); open(V+"coppie.md","w").write("\n".join(righe)); print("coppie",len(ch),"→ vera/coppie.md (la chiave resta chiusa in vera/chiave.json)")
def voti(v):
    ch=leggi("chiave.json"); v=re.sub(r"[^ABP]","",v.upper()); assert len(v)==len(ch),(len(v),len(ch)); c=sum(x[k]=="clone" for x,k in zip(ch,v) if k!="P"); j=sum(x[k]=="JARVIS" for x,k in zip(ch,v) if k!="P"); n=c+j
    p=min(1,2*sum(comb(n,k) for k in range(max(c,j),n+1))/2**n) if n else 1; print(f"clone {c}, JARVIS {j}, pari {v.count('P')} | per caso uscirebbe {p:.3f} delle volte")
if __name__=="__main__":
    a=sys.argv[1:]; {"pesca":lambda: pesca(a[1],int(a[2]) if len(a)>2 else 24),"secco":secco,"sql":lambda: sql(a[1]),"raccogli":lambda: raccogli(a[1:]),"voti":lambda: voti(a[1])}[a[0]]()
