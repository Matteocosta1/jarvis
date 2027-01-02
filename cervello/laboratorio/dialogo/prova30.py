# Le prove del 30 dicembre, con la richiesta vera del telefono (vero/telefono.py): 94 strumenti, voce, ascolto libero, riga dello schermo, tutta la conversazione di prima. COSTA: parte solo col sì del signore e a portafoglio aperto.
#   --tutto       JARVIS com'è contro il clone con tutto acceso, 30 frasi vere mai votate (approvata il 28 dic)
#   --intero      il cervello nuovo intero, cioè tutto acceso più le istruzioni corte, sulle stesse 30 frasi: al posto delle novità, solo se lui dice sì (29 dic)
#   --memoria     domande con la risposta nota, a discorso iniziato: JARVIS com'è contro JARVIS con la sola memoria nuova (approvata il 2 gen 2027, stop a 2,60 $). Le domande dell'esame partono dal database col loro numero (§E12§), mai dal testo
#   --novita      dopo la prima, sulle stesse frasi (una su tre): JARVIS con una novità sola, cioè senza ragionare prima (svelto), istruzioni corte, Sonnet 5.6. Il confronto è con le risposte di JARVIS già pagate
# Nel laboratorio, gratis:   secco | impronte
# SQL per il connettore:     dati 0|1|…   (i dati delle prove, una volta sola, in clone_consumi)   ·   sql K [--vuoto] (blocco K; a vuoto non costa)   ·   sql continua [--vuoto]   ·   sql apri|spesa|leggi|chiudi
# Il telefono è finto ma il giro è quello vero: se il cervello chiede uno strumento dell'iPhone si risponde come risponderebbe l'app e il turno continua; dopo «[aspetto]» si rifà la domanda come fa l'app quando lui non aggiunge altro
import sys,json,hashlib,os,random
sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']; from telefono import telefono,giro,chiedi,TUTTO,SCHERMO,PAROLE,ESITI,modo_al
BASE={"banco":False}; NOVITA="--novita" in sys.argv; MEMORIA="--memoria" in sys.argv; INTERO="--intero" in sys.argv; VUOTO="--vuoto" in sys.argv
TUTTE=[("base",BASE),("tutto",TUTTO),("svelto",{**BASE,"svelto":True}),("corte",{**BASE,"corte":True}),("cinque-sei",{**BASE,"sonnet56":True}),("intero",{**TUTTO,"corte":True}),("memoria",{k:TUTTO[k] for k in ("banco","sonno","tempo","sapere","continuita","seguito","indice","cancello","ricerca","svelto")})]; VERSIONI=[TUTTE[0],TUTTE[6]] if MEMORIA else TUTTE[2:5] if NOVITA else TUTTE[5:] if INTERO else TUTTE[:2]
if os.environ.get('SOLO'): VERSIONI=[v for v in VERSIONI if v[0] in os.environ['SOLO'].split(',')]      # SOLO=cinque-sei: una novità soltanto
FRASI=os.environ.get("FRASI","/home/claude/lab/gen/memoria40.json" if MEMORIA else "/home/claude/lab/gen/tutto30.json"); NOME="memoria" if MEMORIA else "tutto"
# Quanti caratteri fa un token: misurato sul riscaldo vero di JARVIS (strumenti e istruzioni: 158.212 caratteri, 72.251 token, 16–21 dic); per i messaggi: le frasi di metà dicembre rifatte qui hanno 26–32 mila caratteri e nella vita vera erano 12–16 mila token
FISSO,PARLATO=2.19,2.15; PREZZI=dict(ingresso=2,letta=.1,ora=4,cinque=2.5,uscita=10)     # dollari per milione: uguali per 5.5 e 5.6
TETTO=2.6 if MEMORIA else 3.5; PER=int(os.environ.get("PER","3"))
def corpo(x,org,secco=False,v=""):
    o={**org,"cinque":True}
    return telefono(x["messaggi"],x["adesso"],o,nome=x.get("nome",False),mente=x.get("mente") if o.get("mente") else None,secco=secco,posto=False,etichetta=f"{v}|{x['n']}")
def richiesta(x,org):
    r=chiedi(corpo(x,org,True),int(os.environ.get('PORTA') or 9001)); assert not r.get("mancanti"),(x["n"],"vettori mancanti"); return next(q for q in r["richieste"] if q.get("stream"))
def pezzi(q):
    # la richiesta come sequenza di pezzi (strumenti, istruzioni, messaggi) coi punti di cache
    P=[("tools",json.dumps(q["tools"],ensure_ascii=False),any(t.get("cache_control") for t in q["tools"]))]
    for b in q["system"]: P.append(("system",b["text"],bool(b.get("cache_control"))))
    for m in q["messages"]:
        for b in ([{"text":m["content"]}] if isinstance(m["content"],str) else m["content"]): P.append((m["role"],b.get("text") or json.dumps(b,ensure_ascii=False),bool(b.get("cache_control"))))
    return P
def conto(R,ttl="cinque",uscita=130,giri=.3):
    # R: richieste in ordine di partenza. Ogni punto di cache scrive il prefisso fino a lì; si rilegge il più lungo già scritto (stesso modello; cambiare il ragionamento fa riscrivere solo i messaggi)
    visti=set(); tot=0; det=dict(ingresso=0,letta=0,scritta=0,uscita=0)
    for q in R:
        h=hashlib.md5(q["model"].encode()); tok=0; letto=0; punti=[]; dentro=False
        for tipo,t,segno in pezzi(q):
            fisso=tipo in("tools","system")
            if not fisso and not dentro: h.update(b"msg"+str(q.get("thinking")).encode()); dentro=True
            h.update((tipo+t).encode()); tok+=len(t)/(FISSO if fisso else PARLATO)
            if segno: punti.append((h.hexdigest(),tok))
        for k,c in punti:
            if k in visti: letto=c
        fine=punti[-1][1] if punti else 0; visti|={k for k,_ in punti}; scritta,ing=max(0,fine-letto),tok-max(fine,letto)
        c=letto*PREZZI["letta"]+scritta*PREZZI[ttl]+ing*PREZZI["ingresso"]+uscita*PREZZI["uscita"]+giri*(tok*PREZZI["letta"]+1500*PREZZI["cinque"]+uscita*PREZZI["uscita"])   # tre turni su dieci usano uno strumento e fanno una seconda chiamata
        tot+=c*(2 if "opus" in q["model"] else 1)/1e6; det["letta"]+=letto; det["scritta"]+=scritta; det["ingresso"]+=ing; det["uscita"]+=uscita*(1+giri)
    return tot,{k:round(v) for k,v in det.items()}
def frasi(): return json.load(open(FRASI))[::3 if NOVITA else 1]
def blocchi():
    X=frasi(); C=[]; r=random.Random(20261230)
    for i,x in enumerate(X):
        V=list(VERSIONI); r.shuffle(V)              # la stessa frase in tutte le versioni una dopo l'altra, in ordine a caso: stesso momento per tutte
        if i==0: V.sort(key=lambda a:[v for v,_ in VERSIONI].index(a[0]))
        C+=[(f"{v}|{x['n']}",x,v,o) for v,o in V]
    n=len(VERSIONI); return [C[:n]]+[C[k:k+PER*n] for k in range(n,len(C),PER*n)]      # il blocco 0 è il collaudo
def secco():
    B=blocchi(); Q=[(e,v,richiesta(x,o)) for b in B for e,x,v,o in b]; tot,d=conto([q for _,_,q in Q]); print("frasi",len(frasi()),"| risposte",len(Q),"| blocchi",len(B),f"| spesa {tot:.2f} $",d)
    for v,_ in VERSIONI: L=[q for _,w,q in Q if w==v]; print(f"   {v:10s} da sola {conto(L)[0]:.2f} $ | token a frase, mediana {sorted(sum(len(t)/(FISSO if k in('tools','system') else PARLATO) for k,t,_ in pezzi(q)) for q in L)[len(L)//2]:.0f} | sforzo {set(str(q.get('output_config')) for q in L)} | ragionamento {[(str(z),sum(str(q.get('thinking'))==str(z) for q in L)) for z in {str(q.get('thinking')) for q in L}]}")
    print("spesa a pezzi:",[round(conto([q for _,_,q in Q[:sum(len(b) for b in B[:k+1])]])[0],2) for k in range(len(B))])
# ── i dati sul server: privati, nel registro del clone. Una riga per chiave, così l'SQL dei blocchi resta corto
def dati():
    X=json.load(open(FRASI)); conv={}; mente={}; M=[]; F=[]
    for x in sorted(X,key=lambda z:len(z["messaggi"])): conv[x["n"].split("-")[0]]=[[m["quando"],"u" if m["role"]=="user" else "a",m["content"]] for m in x["messaggi"]]
    for x in X:
        ep=x["n"].split("-")[0]; assert [[m["quando"],"u" if m["role"]=="user" else "a",m["content"]] for m in x["messaggi"]]==conv[ep][:len(x["messaggi"])],x["n"]
        I=[]
        for r in modo_al(x["adesso"])+PAROLE:
            if r not in M: M.append(r)
            I.append(M.index(r))
        F.append([x["n"],ep,len(x["messaggi"]),x["adesso"],bool(x.get("nome")),I])
    out=[("frasi",F),("conv",conv),("organi",{v:{**o,"cinque":True} for v,o in TUTTE}),("esiti",ESITI)]
    from per_il_30 import R; V=[]; G=[]     # quello che la mente ricordava: le righe che servono almeno a una frase, con le voci scritte una volta sola
    for t,o,d in R:
        if (o=="dopamina" and any(t<x["adesso"] for x in X)) or (o=="mente" and any(0<x["adesso"]-t<259200000 for x in X)):
            if [o[0],d] not in V: V.append([o[0],d])
            G.append([t,V.index([o[0],d])])
    out+=[("modo",M),("mente",{"voci":V,"righe":G}),("schermo",SCHERMO),("sql",{"domanda":DOMANDE.replace("§NOME§",NOME),"continua":CONTINUA.replace("§NOME§",NOME)})]
    if MEMORIA:
        es={s["n"].split("-")[0]:s["esame"] for s in json.load(open("/home/claude/lab/chiavi/memoria40.json")) if s.get("esame")}
        for ep,n in es.items(): conv[ep][-1][2]=f"§E{n}§"
        out=[(c,[f[:5]+[[]] for f in v] if c=="frasi" else {k:v[k] for k in("base","memoria")} if c=="organi" else v) for c,v in out if c not in("modo","mente")]
    return out
def sql_dati(k):
    D=dati(); c,v=D[int(k)]; s=json.dumps(v,ensure_ascii=False,separators=(",",":")); assert "$d$" not in s
    print(f"insert into clone_consumi(riga) values (jsonb_build_object('tipo','prova30','prova','{NOME}','chiave','{c}','v',$d${s}$d$::jsonb)) returning id, length(riga::text) n, md5((riga->'v')::text) impronta;")
DATI="""k as (select distinct on (riga->>'chiave') riga->>'chiave' c, riga->'v' v from clone_consumi where riga->>'tipo'='prova30' and riga->>'prova'='§NOME§' order by riga->>'chiave', id desc),
 i as (select valore->'nomi' nomi, valore->'descritti' def from (select case jsonb_typeof(valore) when 'string' then (valore#>>'{}')::jsonb else valore end valore from jarvis_cache where chiave='strumenti_iphone') z),
 f as (select x->>0 n, x->>1 ep, (x->>2)::int nb, (x->>3)::bigint q, (x->>4)::boolean nome, x->5 im from k, jsonb_array_elements(v) x where c='frasi')"""
POSTA="net.http_post(url := 'https://axalouhijcsizqgnneco.supabase.co/functions/v1/jarvis-cervello', headers := public.intestazioni_interne(), body := corpo, timeout_milliseconds := 240000)"
# quello che il telefono manda sempre, uguale nella domanda e nella continuazione
COMUNE="""jsonb_build_object('dispositivo','iphone','strumenti_client',i.nomi,'strumenti_client_def',i.def,'adesso',f.q,'al_passato',true,'etichetta',e.e,'organi',(select v from k where c='organi')->split_part(e.e,'|',1))
  || case when ((select v from k where c='organi')->split_part(e.e,'|',1)->>'modo')::boolean then jsonb_build_object('banco_prova', jsonb_build_object('modo',(select jsonb_agg(m.v->(j.x#>>'{}')::int order by j.n) from k m, jsonb_array_elements(f.im) with ordinality j(x,n) where m.c='modo'),
   'mente',(select coalesce(jsonb_agg((m.v->'voci'->(r.x->>1)::int->1)||jsonb_build_object('minuti',round(((f.q-(r.x->>0)::bigint)/60000.0)::numeric,1)) order by r.n),'[]') from k m, jsonb_array_elements(m.v->'righe') with ordinality r(x,n) where m.c='mente' and (r.x->>0)::bigint<f.q and (m.v->'voci'->(r.x->>1)::int->>0='d' or f.q-(r.x->>0)::bigint<259200000)))) else '{}' end"""+" §SECCO§"
DOMANDA="""jsonb_build_object('messaggi',(select jsonb_agg(jsonb_build_object('role',case b.x->>1 when 'u' then 'user' else 'assistant' end,'content',b.x->>2,'quando',(b.x->>0)::bigint) order by b.n) from k m, jsonb_array_elements(m.v->f.ep) with ordinality b(x,n) where m.c='conv' and b.n<=f.nb),
  'a_voce',true,'capisce_silenzio',true,'schermo',(select v from k where c='schermo')) || case when f.nome then '{}'::jsonb else '{"ascolto_libero":true,"dopo_risposta_s":3.2}'::jsonb end"""
TIPO="prova30_vuoto" if VUOTO else "prova30_giro"
RIGHE="(select z.l from regexp_split_to_table(h.content,E'\\n') z(l) where h.content not like '{\"stato\"%' union all select z.l from jsonb_array_elements_text(case when h.content like '{\"stato\"%' then h.content::jsonb->'eventi' else '[]'::jsonb end) z(l)) righe(l)"      # a pagamento una riga per evento, a vuoto dentro «eventi»
CHIEDE={"testo":"[azione, neutro] ","strumento":"regia","argomenti":{"sezione":"Meteo","azione":"apri"}}
SEGNA=", s as (insert into clone_consumi(riga) select jsonb_build_object('tipo','§TIPO§','prova30','§NOME§','e',e,'id',id,'passo',passo) from p returning 1) select e, id, passo from p"
MANDA=f",\n p as (select e, passo, {POSTA.replace('corpo','corpo §FINTO§')} id from r){SEGNA}"
DOMANDE=f"with {DATI},\n e(e) as (values §E§),\n r as (select e.e, 0 passo, {COMUNE} || {DOMANDA} || '{{\"capisce_aspetto\":true}}' corpo from e join f on f.n=split_part(e.e,'|',2), i){MANDA}"
# chi si è fermato su uno strumento del telefono, su una risposta sospesa o su «[aspetto]», e non ha ancora continuato
CONTINUA=f"with {DATI},\n u as (select distinct on (riga->>'e') riga->>'e' e, (riga->>'id')::bigint id, (riga->>'passo')::int passo from clone_consumi where riga->>'tipo'='§TIPO§' and riga->>'prova30'='§NOME§' order by riga->>'e', id desc),\n e as (select u.e, u.passo, l::jsonb ev from u join net._http_response h on h.id=u.id, lateral {RIGHE} where l like '{{\"t\":\"client\"%' or l like '{{\"t\":\"sospeso\"%' or l like '{{\"t\":\"aspetto\"%'),\n r as (select e.e, e.passo+1 passo, {COMUNE} || case e.ev->>'t' when 'aspetto' then {DOMANDA} || '{{\"dopo_aspetto\":true}}' else jsonb_build_object('messaggi','[]'::jsonb,'continua',jsonb_build_object('lavoro',e.ev->'lavoro','modello',coalesce(e.ev->'modello','\"\"'),'azioni',coalesce(e.ev->'azioni','[]'),'detto',coalesce(e.ev->'detto','\"\"')) || case e.ev->>'t' when 'sospeso' then '{{\"esegui\":true}}' else jsonb_build_object('risultati',coalesce(nullif(e.ev->'risultati_server','null'),'[]')||(select coalesce(jsonb_agg(jsonb_build_object('tool_use_id',rq.x->>'id','content',coalesce((select k.v->>(rq.x->>'name') from k where k.c='esiti'),'Fatto.'))),'[]') from jsonb_array_elements(e.ev->'richieste') rq(x))) end) end corpo from e join f on f.n=split_part(e.e,'|',2), i where e.passo<6){MANDA}"
def finto(parte): return " || jsonb_build_object('banco_prova',coalesce(corpo->'banco_prova','{}')||'"+json.dumps({'copione':parte},ensure_ascii=False)+"')" if VUOTO and "--telefono" in sys.argv else ""      # a vuoto: Claude finto che chiede uno strumento del telefono, per provare la continuazione
def riempi(modello,E="",copione=()): return modello.replace("§E§",E).replace("§SECCO§","|| '{\"a_secco\":true}'" if VUOTO else "").replace("§TIPO§",TIPO).replace("§FINTO§",finto(copione))
def chiama(quale,E,copione): q=lambda x:"$q$"+x+"$q$"; print("do $x$ begin execute "+"replace("*4+f"(select riga->'v'->>'{quale}' from clone_consumi where riga->>'tipo'='prova30' and riga->>'chiave'='sql' order by id desc limit 1),'§E§',{q(E)}),'§SECCO§',{q(riempi('§SECCO§'))}),'§TIPO§','{TIPO}'),'§FINTO§',{q(finto(copione))}); end $x$;")
def sql(cosa):
    B=blocchi(); n=sum(map(len,B))
    if cosa=="apri": return print(f"update clone_portafoglio set massime={round(n*1.7)}, fatte=0, aperto_fino=now()+interval '50 minutes', perche='prove del 30, {NOME}: {n} risposte', aggiornato=now() where id=1 returning massime, aperto_fino;")
    if cosa=="chiudi": return print("update clone_portafoglio set massime=0, aperto_fino=null, aggiornato=now() where id=1 returning fatte;")
    if cosa=="spesa": return print("select count(*) chiamate, round(sum(coalesce((riga->>'token_in')::numeric,0)*2+coalesce((riga->>'token_cache')::numeric,0)*.1+coalesce((riga->'app'->>'scritti_1h')::numeric,0)*4+(coalesce((riga->>'token_cache_scrittura')::numeric,0)-coalesce((riga->'app'->>'scritti_1h')::numeric,0))*2.5+coalesce((riga->>'token_out')::numeric,0)*10)/1e6,3) dollari, string_agg(distinct riga->>'esito',', ') esiti from clone_consumi where riga->>'prova' like '%|%';")
    if cosa=="leggi": return print(f"select json_build_object('consumi',(select coalesce(json_agg(riga order by id),'[]') from clone_consumi where riga->>'prova' like '%|%'),'giri',(select coalesce(json_agg(json_build_object('e',g.riga->>'e','passo',(g.riga->>'passo')::int,'eventi',(select json_agg(l::jsonb - 'lavoro') from {RIGHE} where l like '{{%')) order by g.id),'[]') from clone_consumi g join net._http_response h on h.id=(g.riga->>'id')::bigint where g.riga->>'tipo'='{TIPO}')) tutto;")
    if cosa=="continua": return chiama("continua","",["Eccolo, Sir."])
    if cosa=="esito": return print(f"select riga->>'e' e, (riga->>'passo')::int passo, h.status_code stato, (select string_agg(coalesce(l::jsonb->>'t','?'),' ') from {RIGHE} where l not like '{{\"t\":\"testo\"%') eventi from clone_consumi g left join net._http_response h on h.id=(g.riga->>'id')::bigint where g.riga->>'tipo'='{TIPO}' order by g.id desc limit {os.environ.get('ULTIME','12')};")
    if cosa.startswith(("tempi","pari")):      # tempi: quanto passa prima di chiedere a Claude, sul server vero: JARVIS e il clone sulle stesse frasi, uno dopo l'altro, con la memoria di adesso (le tabelle vere, non quelle di allora). pari: con la memoria di allora, per confrontare l'impronta della richiesta col laboratorio («pari» senza sql). Zero dollari
        P_=cosa.startswith("pari"); scelte=cosa.split(":")[1].split(",") if ":" in cosa else [f"{v}|{x['n']}" for x in frasi()[int(cosa.strip("temparipi") or 0)*4:][:4] for v,_ in VERSIONI]; E=",".join(f"('{e}')" for e in scelte)
        dopo="" if P_ else "||''{\"al_passato\":false}''"; tipo="pari" if P_ else "tempi"
        return print("do $x$ begin execute "+"replace("*6+"(select riga->'v'->>'domanda' from clone_consumi where riga->>'tipo'='prova30' and riga->>'chiave'='sql' order by id desc limit 1),'§E§',$q$"+E+"$q$),'§SECCO§',''),'§TIPO§','prova30_"+tipo+"'),'§FINTO§',''),'p as (select e, passo, net.http_post','p as (select ''giri'' e, 0 passo, net.http_post'),'body := corpo ','body := jsonb_build_object(''giri'',jsonb_agg(corpo"+dopo+" order by md5(e)))'); end $x$;")
    chiama("domanda",",".join(f"('{e}')" for e,_,_,_ in B[int(cosa)]) if cosa.isdigit() else ",".join(f"('{e}')" for e in cosa.split(",")),[CHIEDE,"Eccolo, Sir."])
def impronte():
    # l'impronta di ogni domanda, fatta dal database del laboratorio con la stessa formula del server: a vuoto, prima di spendere, le due devono coincidere
    import psycopg; k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor()
    for b in blocchi():
        for e,x,v,o in b:
            q=json.dumps(richiesta(x,o),ensure_ascii=False); k.execute("select md5((%s::jsonb->'messages')::text), md5((%s::jsonb->'system')::text), md5((%s::jsonb->'tools')::text)",(q,q,q)); print(e,*k.fetchone())
def pari():
    # l'impronta di ogni domanda nel laboratorio, con lo stesso conto che fa il clone sul server (comando «giri»)
    X=frasi(); G=[corpo(x,o,True,v) for x in X for v,o in VERSIONI]
    for k in range(0,len(G),8):
        for g in chiedi({"giri":G[k:k+8]},int(os.environ.get("PORTA") or 9001))["giri"]: print(g["e"],g["impronta"])
def dollari(r):
    a=r.get("app") or {}; h=a.get("scritti_1h") or 0; m=(r.get("token_cache_scrittura") or 0)-h
    return ((r.get("token_in") or 0)*2+(r.get("token_cache") or 0)*.1+h*4+m*2.5+(r.get("token_out") or 0)*10)/1e6
def tabella(f):
    D=json.load(open(f)); R=D["consumi"] if isinstance(D,dict) else D; T=sum(map(dollari,R)); med=lambda L:sorted(L)[len(L)//2] if L else None
    prime={}
    for r in R: prime.setdefault(r["prova"],r)                # la prima chiamata del turno: è lì che lui aspetta
    print(f"chiamate {len(R)}, spesa {T:.2f} $ su un massimo di {TETTO} $","→ FERMARSI" if T>TETTO else "")
    for v,_ in TUTTE:
        L=[r for e,r in prime.items() if e.split("|")[0]==v]
        if not L: continue
        a=lambda k:[(r.get("app") or {}).get(k) or 0 for r in L]; P=[r["ms_prima_parola"] for r in L if r.get("ms_prima_parola")]; pensa=a("pensa_ms")
        base=[(prime[f"base|{r['prova'].split('|')[1]}"].get("ms_prima_parola"),r.get("ms_prima_parola")) for r in L if f"base|{r['prova'].split('|')[1]}" in prime]; dif=[y-x for x,y in base if x and y]
        print(f"{v:10s} frasi {len(L):2d} | prima parola: mediana {med(P)} ms, media {round(sum(P)/max(1,len(P)))} | ha ragionato prima in {sum(x>0 for x in pensa)}, in media {round(sum(pensa)/len(L))} ms a frase | contro la base, stessa frase: mediana {med(dif)} ms, più svelto {sum(d<0 for d in dif)} volte su {len(dif)} | spesa {sum(dollari(r) for r in R if r['prova'].split('|')[0]==v):.2f} $ | modello {set(a('modello_vero'))}")
if __name__=="__main__":
    a=[x for x in sys.argv[1:] if not x.startswith("--")] or ["secco"]; {"secco":secco,"impronte":impronte,"pari":pari,"dati":lambda: sql_dati(a[1]) if len(a)>1 else print([(i,c,len(json.dumps(v,ensure_ascii=False,separators=(',',':')))) for i,(c,v) in enumerate(dati())]),"sql":lambda: sql(a[1]),"tabella":lambda: tabella(a[1])}[a[0]]()
