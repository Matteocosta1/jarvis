# Quanto costa una frase: le 320 frasi vere, una dopo l'altra con i loro orari veri, e la cache di Claude simulata (chiave = prefisso esatto; 1 ora la testa, 5 minuti il resto). Solo l'ingresso: quello che dice costa uguale. Zero dollari
# python3 talamo/conto.py nome '{"organo":true}' …   (JARVIS = {"banco":false})
import sys,json,re,hashlib,time; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab']
from telefono import *; from copione import K,FUORI
PR=dict(nuovo=2,letto=.1,ora=4,cinque=2.5); FISSO,PARLATO=2.19,2.15; P=int(os.environ.get("PORTA") or 9005)
C=json.load(open('/home/claude/lab/vero/conversazioni.json'))
def blocchi(z):
    # (testo, segno di cache) nell'ordine in cui Claude li legge
    o=[]; T=z.get("tools") or []
    if T: o.append((json.dumps(T,ensure_ascii=False,sort_keys=True),next((x["cache_control"] for x in reversed(T) if x.get("cache_control")),None),FISSO))
    S=z["system"] if isinstance(z["system"],list) else [{"type":"text","text":z["system"]}]
    for b in S: o.append((b["text"],b.get("cache_control"),FISSO))
    for m in z["messages"]:
        c=m["content"] if isinstance(m["content"],list) else [{"type":"text","text":m["content"]}]
        for b in c: o.append((m["role"]+"|"+(b.get("text") if b.get("type")=="text" else json.dumps({k:v for k,v in b.items() if k!="cache_control"},ensure_ascii=False,sort_keys=True)),b.get("cache_control"),PARLATO))
    return o
class Cache:
    def __init__(s): s.v={}
    def chiedi(s,z,t):
        B=blocchi(z); h=hashlib.sha256(z["model"].encode()); pref=[]; tk=[]
        for x,c,d in B: h.update(x.encode()+b"\0"); pref.append(h.copy().hexdigest()); tk.append(len(x)/d)
        segni=[(i,"ora" if (c or {}).get("ttl")=="1h" else "cinque") for i,(x,c,d) in enumerate(B) if c]; letto=-1
        for i,_ in reversed(segni):
            for k in range(i,max(-1,i-21),-1):
                if s.v.get(pref[k],0)>t: letto=max(letto,k); break
            if letto>=0: break
        r=dict(letto=sum(tk[:letto+1]),ora=0,cinque=0,nuovo=0); da=letto+1
        for i,ty in segni:
            if i>=da: r[ty]+=sum(tk[da:i+1]); da=i+1
            s.v[pref[i]]=t+(3600 if ty=="ora" else 300)*1000
        if letto>=0: s.v[pref[letto]]=max(s.v.get(pref[letto],0),t+300000)
        r["nuovo"]=sum(tk[da:]); return r
def storia(ep,F,k):
    st=[]
    for x in F[:k]:
        r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
    return st+[{"role":"user","content":F[k]["f"],"quando":F[k]["t"]}]
def conto(org):
    ca=Cache(); tot=dict(letto=0,ora=0,cinque=0,nuovo=0); n=ch=0; car=0; mod={}
    if org.get("banco") is not False: sq("delete from clone_dialogo")
    for c in C:
        ep=c["ep"]; F=c["frasi"]
        for k,x in enumerate(F):
            nn=f"{ep}-{x['k']}"
            if nn in FUORI: continue
            r=K[nn]; q=x["t"]; ac=org.get("banco") is not False; tag=f"[{r['tag']}] " if ac and org.get("mente") else ""
            cop=[{"testo":tag,"strumento":r["strumento"],"argomenti":r["argomenti"]},r["r"]] if r.get("strumento") else [tag+r["r"]]
            g=giro(telefono(storia(ep,F,k)[-40:],q,org,nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),copione=cop,modo=ac),P); n+=1
            for j,z in enumerate([z for z in g["richieste"] if z.get("stream")]):
                u=ca.chiedi(z,q+j*3000); ch+=1; mod[z["model"]]=mod.get(z["model"],0)+1
                for a in tot: tot[a]+=u[a]
    d={a:tot[a]*PR[a]/1e6 for a in tot}; return n,ch,tot,d,mod
if __name__=="__main__":
    base=None
    for a in range(1,len(sys.argv),2):
        o=json.loads(sys.argv[a+1]); o=SPENTO if o.get("banco") is False else {**TUTTO,**o}; n,ch,t,d,m=conto(o); s=sum(d.values())/n*100; base=base or s
        print(f"{sys.argv[a]:34s} frasi {n} richieste {ch} | a frase, in millesimi di dollaro: "+" ".join(f"{k} {1000*v/n:.2f}" for k,v in d.items())+f" | totale {10*s:.2f} ({100*(s/base-1):+.0f} %) | token a frase: letti {t['letto']/n:.0f}, scritti 1h {t['ora']/n:.0f}, scritti 5m {t['cinque']/n:.0f}, nuovi {t['nuovo']/n:.0f} | {m}",flush=True)
