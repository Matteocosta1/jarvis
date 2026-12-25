# e se JARVIS, quando la risposta non ce l'ha davanti, la cercasse coi suoi strumenti? Tre misure:
#   davanti (come sempre) · con UNA ricerca (la frase com'è detta) · con la ricerca migliore possibile (parole scelte sapendo già la risposta: è un tetto, non la realtà)
# Uso: strumento_jarvis.py            gratis, solo in laboratorio
import sys, json, re, itertools; sys.argv=["x"]; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab/run')
from concurrent.futures import ThreadPoolExecutor
from batteria import E,M,S,G,P,C,CF,MUS,base,testo,ora,norm,V
from chiedi import chiedi
from sq import sq
VUOTE=set("cosa come quando dove chi che quale quali quanto quanti quanta quante era erano sono stato stata avevo aveva avevi abbiamo hai mio mia mie miei tuo tua del della dello dei delle degli dal dalla con per una uno gli nel nella nei sul sulla più meno poi anche ancora adesso già non alla alle fatto detto detta fare dire quella quello quelle quelli questa questo ieri oggi sera notte mattina giorno volta".split())
def parole(t): return [p for p in dict.fromkeys(re.split(r"[^\w]+",t.lower())) if len(p)>2 and p not in VUOTE][:8]
RIS={str(r[0]):r[1] for r in sq("select riassunto, riservato from clone_episodi where riservato is not null")}   # la parte privata, che JARVIS con lui può leggere
from functools import lru_cache
@lru_cache(maxsize=None)
def strum(nome,q,giorni):
    dati={"conversazioni_cerca":{"cerca":q,"giorni":giorni},"memoria_cerca":{"argomento":q},"ricordi_cerca":{"query":q,"anche_fatti":True}}[nome]
    es=chiedi({"strumento":nome,"dati":dati,"adesso":ora},9005).get("esito") or {}
    t=json.dumps({k:v for k,v in es.items() if not k.startswith("__")} if isinstance(es,dict) else es,ensure_ascii=False).replace('\\"','"')
    if nome=="conversazioni_cerca":
        t+=" ".join(RIS.get(str(e.get("riassunto")),"") for e in es.get("conversazioni",[]))
    return norm(t)
def privata(q):   # la ricerca per parole di JARVIS anche dentro la parte privata (i sei più recenti)
    p=[x.replace("'","") for x in parole(q)]
    if not p: return ""
    cond=" or ".join(f"riassunto ilike '%{x}%' or riservato ilike '%{x}%'" for x in p)
    return norm(" ".join(str(a)+" "+str(b or "") for a,b in sq(f"select riassunto, riservato from clone_episodi where {cond} order by inizio desc limit 6")))
def trova(ch,mi,ve,qs,giorni):
    for q in qs:
        for nome in ("conversazioni_cerca","memoria_cerca","ricordi_cerca"):
            t=strum(nome,q[:200],giorni); t=t.lower() if ve else t
            if sum(1 for k in ch if re.search(k,t))>=mi: return True
        t=privata(q); t=t.lower() if ve else t
        if sum(1 for k in ch if re.search(k,t))>=mi: return True
    return False
def lavori(modo):
    L=[]
    def dom(sez,b,u,ch,mi=1,ve=None,altre=()): L.append((sez,b,u,ch,mi,ve,altre))
    for e in [x for x in E if x["chiavi"]]:
        b=V.richiesta(e,modo); dom("esame",b,e["domanda"],e["chiavi"],e["minimo"]); b2=json.loads(json.dumps(b)); m=b2["messaggi"][-1]; b2["messaggi"]=MUS(m["quando"],15)+[m]; dom("esame dopo",b2,e["domanda"],e["chiavi"],e["minimo"])
    for d in M:
        m={"role":"user","content":d["domanda"],"quando":ora}; dom("conv",base(modo,{},[m]),d["domanda"],d["chiavi"]); dom("conv dopo",base(modo,{},MUS(ora,15)+[m]),d["domanda"],d["chiavi"])
    for g in G: dom("seguiti",base(modo,{},[{"role":"user","content":g[1],"quando":ora-90000},{"role":"assistant","content":g[2],"quando":ora-80000},{"role":"user","content":g[3],"quando":ora}]),g[3],g[4:],1,None,(g[1],g[1]+" "+g[3]))
    for s in S: dom("giusti",base(modo,{},[{"role":"user","content":s[1],"quando":ora}]),s[1],s[3:]); dom("storpiati",base(modo,{},[{"role":"user","content":s[2],"quando":ora}]),s[2],s[3:],1,None,(s[1],))
    for i,d in enumerate(CF.D): dom("cambio",base(modo,{},[{"role":"user","content":CF.PRIMA[i%5][0],"quando":ora-90000},{"role":"assistant","content":CF.PRIMA[i%5][1],"quando":ora-80000},{"role":"user","content":d["domanda"],"quando":ora}]),d["domanda"],d["chiavi"])
    for p in P: m={"role":"user","content":p[1],"quando":ora}; dom("private",base(modo,{},[m]),p[1],p[2:]); dom("private dopo",base(modo,{},MUS(ora,15)+[m]),p[1],p[2:])
    for c in C: dom("cambiate",base(modo,{},[{"role":"user","content":c[1],"quando":ora}]),c[1],c[2].split(";;"),1,c[3].split(";;"))
    return L
def una(a):
    modo,(sez,b,u,ch,mi,ve,altre)=a; t,_=testo(modo,b,u); tt=t.lower() if ve else t
    if sum(1 for k in ch if re.search(k,tt))>=mi: return sez,0
    q=[u] if sez!="seguiti" else [altre[1]]      # nei seguiti Claude cerca col discorso intero
    if trova(ch,mi,ve,q,30): return sez,1        # una ricerca, coi 30 giorni di partenza
    tutte=[u,*altre]; ps=list(dict.fromkeys(p for x in tutte for p in parole(x)))
    if trova(ch,mi,ve,[*tutte,*ps,*[" ".join(c) for c in itertools.combinations(ps[:7],2)]],60): return sez,2   # la migliore possibile
    return sez,3
for modo in ("JARVIS","clone","gratis","tutto"):
    with ThreadPoolExecutor(2) as px: R=list(px.map(una,[(modo,x) for x in lavori(modo)]))
    sez=list(dict.fromkeys(z for z,_ in R)); n=len(R); c=[sum(1 for _,k in R if k<=j) for j in range(3)]
    print(f"{modo:8} davanti {c[0]} · con una ricerca {c[1]} · con la migliore possibile {c[2]} · su {n}")
    for z in sez: k=[x for y,x in R if y==z]; print(f"     {z:13}{sum(x==0 for x in k):4} → {sum(x<=1 for x in k):3} → {sum(x<=2 for x in k):3} su {len(k)}")
    sys.stdout.flush()
