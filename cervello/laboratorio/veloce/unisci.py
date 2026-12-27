import json,re,sys; sys.path.insert(0,'/home/claude/lab/run')
from sq import sq
def leggi(f):
    d=json.load(open(f))["result"]; return json.loads(re.search(r'\[\{.*\}\]',d,re.S).group(0))[0]["r"]
C=[dict(zip("id t p tot out tin letti scr sf imp esito part".split(),x)) for x in leggi("claude.txt")]
T=[dict(zip("id t p tot esito mod prep len dprep".split(),x)) for x in leggi("turni.txt")]
for x in T: x["ini"]=x["t"]-x["tot"]
for x in T:
    x["ch"]=[c for c in C if x["ini"]-150<=c["part"]<=x["t"]]
# frasi vere, episodi grezzi
F=[]
for i,a,b,t in sq("select id, extract(epoch from inizio)*1000, extract(epoch from fine)*1000, riassunto from clone_episodi where (riassunto like '% · %' or banale) and inizio >= '2026-12-06 00:00+01' order by id"):
    for k,x in enumerate(s.strip() for s in t.split(" · ")): F.append(dict(ep=i,k=k,a=float(a),b=float(b),x=x,n=len(x)))
usati=set(); ok=0
for f in F:
    cand=[x for x in T if x["id"] not in usati and f["a"]-120000<=x["t"]<=f["b"]+180000 and x["len"] is not None and abs(x["len"]-f["n"])<=1 and x["esito"] in("fine","interrotto","anticipo","client")]
    if len(cand)>=1:
        # la prima in ordine di tempo dopo la precedente dello stesso episodio
        cand.sort(key=lambda x:(x["esito"] not in("fine","interrotto"),x["t"])); f["t"]=cand[0]; ok+=1; usati.add(cand[0]["id"])
print("frasi",len(F),"abbinate",ok)
V=105
out=[]
for f in F:
    t=f.get("t"); 
    if not t: continue
    ch=t["ch"]; c1=ch[0] if ch else None
    pens=None
    if c1 and c1["p"] and c1["esito"] is None: pens=round(c1["out"]-(c1["tot"]-c1["p"])*V/1000)
    out.append(dict(ep=f["ep"],k=f["k"],x=f["x"],mod=t["mod"],esito=t["esito"],prep=t["prep"],p=t["p"],nch=len(ch),c1p=c1 and c1["p"],c1tot=c1 and c1["tot"],c1out=c1 and c1["out"],sf=c1 and c1["sf"],pens=pens))
json.dump(out,open("frasi_tempi.json","w"),ensure_ascii=False)
for o in sorted([o for o in out if o["pens"] is not None],key=lambda o:-o["pens"])[:45]: print(o["pens"],o["c1p"],o["nch"],"|",o["x"][:150])
