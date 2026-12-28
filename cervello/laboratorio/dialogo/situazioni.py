# quali situazioni riconosce l'organo 7 su tutte le frasi vere (257 grezze + 45): solo le parole, senza far partire il cervello. Uso: situazioni.py [file di modo.ts da confrontare]
import sys,re,json,subprocess,tempfile; sys.path[:0]=['/home/claude/lab/run']; from sq import sq
def codice(f): t=open(f).read(); a=t.index("const MODO_L"); b=t.index("async function modoAdesso"); d=open("/home/claude/jarvis/cervello/dopamina.ts").read(); return d[:d.index("/// Che cosa ha fatto JARVIS con quella risposta")].replace("function dopaCorregge","function _dopaCorregge")+t[a:b]   # dal 28 dic complimenti e correzioni li legge insieme alla dopamina
def gira(f,X):
    s="const X:[string,string,boolean][] = "+json.dumps(X,ensure_ascii=False)+";\n"+codice(f)+"\nconsole.log(JSON.stringify(X.map(([a,b,c])=>modoDi(a,b,c))));"
    p=tempfile.mktemp(suffix=".ts"); open(p,"w").write(s); r=subprocess.run(["./deno/node_modules/.bin/deno","run","--no-check",p],capture_output=True,text=True); assert r.returncode==0,r.stderr[-800:]; return json.loads(r.stdout)
F=[]
for i,t in sq("select id, riassunto from clone_episodi where riassunto like '%% · %% · %% · %%' and id>0 and id<1000000 order by id"):
    p=""
    for k,x in enumerate(t.split(" · ")): F.append((f"{i}-{k}",x.strip(),p)); p=x.strip()
for k,f in enumerate(json.load(open('/home/claude/lab/dati/frasi45.json'))): m=[x["content"] for x in f["corpo"]["messaggi"] if x["role"]=="user"]; F.append((f"45-{k}",m[-1],m[-2] if len(m)>1 else ""))
X=[[a,b,True] for _,a,b in F]; N=gira("/home/claude/jarvis/cervello/modo.ts",X)
if __name__=="__main__":
    V=gira(sys.argv[1],X) if len(sys.argv)>1 else [None]*len(X); print("frasi",len(X),"| scatta ora",sum(bool(n) for n in N),"| prima",sum(bool(v) for v in V))
    for (n,a,_),v,w in zip(F,V,N):
        if w and w!=v: print(n,v,"→",w,"|",a[:190])
