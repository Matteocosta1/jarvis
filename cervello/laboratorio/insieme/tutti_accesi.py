# le 96 risposte vere (24+24 coppie dei due giri) recitate a turno intero: organi nuovi spenti contro tutti accesi. Il testo deve arrivare intero e uguale; dove cambia, si legge a mano. Zero dollari.
# Le due parole non le conosciamo (allora non le chiedevamo): si prova con quattro etichette, così si vede anche il caso peggiore (un'etichetta sbagliata).
import sys,json,time,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
P=int(sys.argv[1]) if len(sys.argv)>1 else 9001
B={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True}
T={**B,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True}
X={x["n"]:x for f in ("prova24","giro2") for x in json.load(open(f'/home/claude/lab/gen/{f}.json'))}; R=json.load(open('/home/claude/lab/cingolo/risposte.json'))
PAR=[{"situazione":"parola","testo":t,"peso":p} for t,p in sq("select testo, peso from clone_modo where situazione='parola'")]
def di(x,o,copione):
    q=x["adesso"]; r=chiedi({"adesso":q,"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],"banco_prova":{"modo":modo_al(q)+PAR,"copione":copione},"a_secco":True},P)
    ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; S=[z for z in r.get("richieste",[]) if z.get("stream")]
    pezzi="".join(e.get("d","") for e in ev if e.get("t")=="testo")
    return dict(fine=next((e.get("testo") for e in ev if e.get("t")=="fine"),None),n=len(S),freno=next((e["d"] for e in ev if e.get("t")=="freno"),[]),mente=next((e["d"] for e in ev if e.get("t")=="mente"),None),pezzi=pezzi,ev=[e.get("t") for e in ev],u=S[0]["messages"][-1]["content"] if S else "")
E=[("dato","neutro"),("ascolto","neutro"),("continua","giù"),("chiudere","neutro")]; out=[]; t0=time.time()
for j,y in enumerate(R):
    x=X[y["n"]]; s=di(x,B,[y["r"],y["r"]]); riga=dict(j=j,n=y["n"],sua=y["sua"],r=y["r"],spento=s["fine"],nsp=s["n"],prove=[])
    for v,st in E:
        a=di(x,T,[f"[{v}, {st}] {y['r']}","Va bene, Sir."]); riga["prove"].append(dict(v=v,fine=a["fine"],n=a["n"],freno=a["freno"],mente=a["mente"],perde="[" in (a["fine"] or "")[:3] and not y["r"].startswith("[")))
    out.append(riga)
json.dump(out,open('/home/claude/lab/run/tutti_accesi.json','w'),ensure_ascii=False,indent=0); print(f"{len(out)} risposte, {len(out)*(1+len(E))} turni, {time.time()-t0:.0f} s")
print("spento: testo uguale a quello recitato",sum(x["spento"]==x["r"].strip() for x in out),"| chiamate oltre la prima",sum(x["nsp"]>1 for x in out))
for i,(v,_) in enumerate(E):
    P_=[x["prove"][i] for x in out]; print(f"acceso [{v}]: uguale a spento",sum(p["fine"]==x["spento"] for p,x in zip(P_,out)),"| chiamate in più",sum(p["n"]>x["nsp"] for p,x in zip(P_,out)),"| parole nascoste scappate",sum(p["perde"] for p in P_),"| vuote",sum(not p["fine"] for p in P_),"| freno",collections.Counter(f.get("che") or f.get("k") or str(f)[:30] for p in P_ for f in p["freno"]))
