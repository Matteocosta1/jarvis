# lo strumento per cercare apposta fra le conversazioni: quante volte la risposta è fra le sei che riporta? Quello di JARVIS e quello del clone, con la domanda com'è detta e con le sole parole. Gratis
import os,sys,json,re; os.chdir('/home/claude/lab'); sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab']
from batteria import E,M,S,G,P,C,CF,norm,V,ora; from chiedi import chiedi
from concurrent.futures import ThreadPoolExecutor
VUOTE=set("cosa come quando dove chi che quale quali quanto quanti quanta quante era erano sono stato stata avevo aveva avevi avevamo abbiamo hai mio mia mie miei tuo tua del della dello dei delle degli dal dalla con per una uno gli nel nella nei sul sulla più meno poi anche ancora adesso già non alla alle fatto detto detta fare dire quella quello quelle quelli questa questo ieri oggi sera notte mattina giorno volta".split())
par=lambda t:" ".join([p for p in dict.fromkeys(re.split(r"[^\w]+",t.lower())) if len(p)>3 and p not in VUOTE][:3])
SEZ={"conversazioni":[(d["domanda"],d["chiavi"],1) for d in M],"nomi giusti":[(s[1],s[3:],1) for s in S],"nomi storpiati":[(s[2],s[3:],1) for s in S],"cose cambiate":[(c[1],c[2].split(";;"),1) for c in C],"esame":[(e["domanda"],e["chiavi"],e["minimo"]) for e in E if e["chiavi"]]}
def una(a):
    q,ch,mi,org,porta,dati=a; r=chiedi({"strumento":"conversazioni_cerca","dati":{"cerca":q,**dati},"adesso":ora,"organi":org},porta); t=norm(json.dumps(r.get("esito"),ensure_ascii=False).replace('\\"','"')); tl=t.lower()
    return sum(1 for k in ch if re.search(k,t) or re.search(k,tl))>=mi, len(t)
O={"banco":True,"sonno":"a mano","tempo":True,"indice":os.environ.get("INDICE","1")=="1","ricerca":True}
print(f"{'':20}{'domande':>8}{'JARVIS, 30 giorni':>19}{'JARVIS, 60 giorni':>19}{'clone':>8}{'clone, senza notte':>20}   | con le sole parole: JARVIS 60, clone")
tot=[0]*7; car=[0]*3
for n,L in SEZ.items():
    ris=[]
    for org,porta,dati,f in (({"banco":False},9005,{},lambda x:x),({"banco":False},9005,{"giorni":60},lambda x:x),(O,9001,{},lambda x:x),({**O,"sonno":None},9001,{},lambda x:x),({"banco":False},9005,{"giorni":60},par),(O,9001,{},par)):
        with ThreadPoolExecutor(2) as px: x=list(px.map(una,[(f(q),ch,mi,org,porta,dati) for q,ch,mi in L]))
        ris.append(sum(a for a,_ in x)); 
        if len(ris) in (2,3): car[len(ris)-2]+=sum(b for _,b in x)
    tot=[a+b for a,b in zip(tot,[len(L)]+ris)]; print(f"{n:20}{len(L):8}{ris[0]:19}{ris[1]:19}{ris[2]:8}{ris[3]:20}   | {ris[4]:3} {ris[5]:3}",flush=True)
print(f"{'in tutto':20}{tot[0]:8}{tot[1]:19}{tot[2]:19}{tot[3]:8}{tot[4]:20}   | {tot[5]:3} {tot[6]:3}   caratteri a ricerca: JARVIS {car[0]/tot[0]:.0f}, clone {car[1]/tot[0]:.0f}")
