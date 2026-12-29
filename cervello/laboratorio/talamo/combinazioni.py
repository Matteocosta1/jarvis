# Tutti gli interruttori del clone in combinazioni diverse, sulle frasi vere: ogni combinazione deve reggere (niente errori, righe rotte, doppioni, ordini contrari). Zero dollari
# python3 talamo/combinazioni.py [quante a caso] [frasi per combinazione]
import sys,json,re,random,collections,time; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab']
from telefono import *; from copione import K,FUORI
P=int(os.environ.get("PORTA") or 9005); N=int(sys.argv[1]) if len(sys.argv)>1 else 60; Q=int(sys.argv[2]) if len(sys.argv)>2 else 50
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); random.seed(29)
TUTTI=[k for k in TUTTO if k!="banco"]+["talamo","corte","cinque"]
F=[(c["ep"],c["frasi"],k) for c in C for k,x in enumerate(c["frasi"]) if f"{c['ep']}-{x['k']}" not in FUORI]
def storia(ep,F,k):
    st=[]
    for x in F[:k]:
        r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
    return st+[{"role":"user","content":F[k]["f"],"quando":F[k]["t"]}]
def org(acc): return {"banco":True,**{k:("a mano" if k=="sonno" else True) for k in acc}}
MONCHE=re.compile(r"undefined|\[object |NaN|(?<!\w)null(?!\w)")
def guarda(g,o,frase):
    d=[]; R=[z for z in g["richieste"] if z.get("stream")]
    if g.get("errore"): return ["errore: "+str(g["errore"])[:120]]
    if not R: return ["nessuna richiesta"]
    if not g["testo"] and not g["segnale"]: d.append("risposta vuota")
    M=R[0]["messages"]; t=lambda c:c if isinstance(c,str) else "\n".join(b.get("text","") for b in c if b.get("type")=="text"); testa=t(M[0]["content"]); u=t(M[-1]["content"]); i=u.rfind("\n[Contesto:"); u=u[i+1:] if i>=0 else u
    dentro=u[:u.rfind("\n\n")] if "\n\n" in u else u
    m=MONCHE.search(dentro); 
    if m: d.append("parola monca: "+dentro[max(0,m.start()-30):m.end()+20])
    for r in dentro.split("\n"):
        if re.match(r"\[(?:Già detto|Riservato|Conversazioni|Come rispondere|Ascolto|Schermo|Tu adesso|Lui adesso|Con lui)",r) and not r.rstrip().endswith("]"): d.append("riga non chiusa: "+r[:60])
    fr=[x.strip() for x in re.split(r"(?<=[.!?;])\s+|\n| · ",dentro) if len(x.strip())>=45]; dop=[x for x,n in collections.Counter(fr).items() if n>1]
    if dop: d.append("doppione accanto: "+dop[0][:110])
    nella=[x for x in set(fr) if x in testa and len(M)>1 and not x.startswith("[")]
    if nella: d.append("già in testa: "+nella[0][:110])
    if o.get("talamo") and "SI APRONO:" in u: d.append("catalogo ancora accanto")
    if u.count("ti sta correggendo")>1: d.append("correzione detta due volte")
    corr="ti sta correggendo" in u.lower().replace("ti sta correggendo: se","")
    if corr and re.search(r"È un complimento: ",u): d.append("complimento e correzione insieme")
    if re.search(r"niente battute",u) and re.search(r"Sta scherzando: ",u): d.append("niente battute e scherza")
    if o.get("talamo") and "[Riservato" in u and len(re.findall(r"\w+",frase))<3 and len(M)<3: d.append("riga privata su due parole")
    if len(R[0].get("tools") or [])<90: d.append("strumenti mancanti")
    return d
def prova(o,frasi):
    out=collections.Counter(); es={}; car=[]
    for ep,L,k in frasi:
        n=f"{ep}-{L[k]['k']}"; r=K[n]; tag=f"[{r['tag']}] " if o.get("mente") else ""; cop=[{"testo":tag,"strumento":r["strumento"],"argomenti":r["argomenti"]},r["r"]] if r.get("strumento") else [tag+r["r"]]
        try: g=giro(telefono(storia(ep,L,k)[-40:],L[k]["t"],o,nome=k==0,copione=cop),P)
        except Exception as e: out["eccezione"]+=1; es.setdefault("eccezione",(n,str(e)[:160])); continue
        for x in guarda(g,o,L[k]["f"]): q=x.split(":")[0]; out[q]+=1; es.setdefault(q,(n,x))
        u=utente(g); i=u.rfind("\n[Contesto:"); car.append(len(u[i+1:]))
    return out,es,sum(car)/max(1,len(car))
if __name__=="__main__":
    sq("delete from clone_dialogo"); L=[("tutti",TUTTI)]+[("tutti senza "+k,[x for x in TUTTI if x!=k]) for k in TUTTI]+[("solo "+k,[k]) for k in TUTTI]
    for j in range(N): L.append((f"a caso {j}",[k for k in TUTTI if random.random()<random.choice((.3,.5,.75))]))
    tot=collections.Counter(); TE={}; t0=time.time(); gua=0
    for nome,acc in L:
        o=org(acc); out,es,car=prova(o,random.sample(F,Q)); tot+=out
        for q in out: TE.setdefault(q,[]).append((nome,out[q],es[q],sorted(acc) if nome.startswith("a caso") else ""))
        gua+=bool(out)
        if nome[:2]!="a " or out: print(f"{nome:26s} accanto {car:6.0f} | {dict(out) or 'niente da segnalare'}",flush=True)
    print(f"\ncombinazioni {len(L)}, turni {len(L)*Q}, {time.time()-t0:.0f} s | con qualcosa da guardare {gua}")
    for q,v in sorted(TE.items(),key=lambda z:-sum(x[1] for x in z[1])): print("\n#",q,"in",len(v),"combinazioni,",sum(x[1] for x in v),"turni"); [print("   ",x[0],x[2]) for x in v[:5]]
