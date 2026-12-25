# quante volte il microfono sbaglia un nome che la memoria conosce? Frasi grezze vere contro i nomi dei ricordi, a orecchio (somiglianza dei suoni). Solo misura.
import sys,re,json,unicodedata,collections; sys.path.insert(0,'/home/claude/lab/run'); from sq import sq
def suono(t):
    t="".join(c for c in unicodedata.normalize("NFD",t.lower()) if unicodedata.category(c)!="Mn"); t=re.sub(r"[^a-z]","",t)
    for a,b in (("sch","sk"),("ch","k"),("gh","g"),("ph","f"),("th","t"),("sh","s"),("qu","ku"),("ck","k"),("x","ks"),("y","i"),("w","u"),("j","g"),("h",""),("z","s")): t=t.replace(a,b)
    t=re.sub(r"c(?=[aou]|$|[^eiaou])","k",t); return re.sub(r"(.)\1+",r"\1",t)
def dist(a,b):
    p=list(range(len(b)+1))
    for i,x in enumerate(a,1):
        q=[i]
        for j,y in enumerate(b,1): q.append(min(p[j]+1,q[-1]+1,p[j-1]+(x!=y)))
        p=q
    return p[-1]
testi=[r[0] for r in sq("select fatto from clone_memoria union all select testo from clone_notte where stato='valido'")]
riass=[r[0] for r in sq("select riassunto from clone_episodi where riassunto not like '% · % · % · %'")]
nomi=collections.Counter()
for t in testi+riass:
    for m in re.finditer(r"(?<![.!?«\"(]\s)(?<!^)\b([A-Z][\w'’]{2,}(?:\s+[A-Z][\w'’]{2,}){0,2})",t): nomi[m.group(1)]+=1
nomi={n:c for n,c in nomi.items() if c>=2 and len(suono(n))>=5}
grezze=[(i,x.strip()) for i,t in sq("select id, riassunto from clone_episodi where riassunto like '% · % · % · %' order by id") for x in t.split(" · ")]
grezze+=[(1000+k,f["corpo"]["messaggi"][-1]["content"]) for k,f in enumerate(json.load(open('/home/claude/lab/dati/frasi45.json')))]
S={n:suono(n) for n in nomi}; noti={w for n in nomi for w in n.lower().split()}; trovati=[]
ital=collections.Counter(w for t in testi+riass for w in re.findall(r"[a-zà-ù]+",t.lower()))
for i,t in grezze:
    w=re.findall(r"[\w'’]+",t); best={}
    for k in range(len(w)):
        for l in (1,2,3):
            g=w[k:k+l]
            if len(g)<l or all(x.lower() in noti for x in g): continue
            s=suono("".join(g))
            if len(s)<5: continue
            for n,sn in S.items():
                if abs(len(sn)-len(s))>3 or " ".join(g).lower()==n.lower(): continue
                v=1-dist(s,sn)/max(len(s),len(sn))
                if v>=.7 and v>best.get(n,(0,))[0]: best[n]=(v," ".join(g))
    for n,(v,g) in best.items(): trovati.append((round(v,2),i,g,n,t[:90]))
print("frasi",len(grezze),"nomi",len(nomi),"candidati",len(trovati)); 
for x in sorted(trovati,reverse=True)[:90]: print(*x,sep=" | ")
