# «chiede» o «dice»? Sulle domande di prova (con e senza punto interrogativo) e sulle 45 frasi vere etichettate a mano
import re, subprocess, json, sys, os; os.chdir("/home/claude/lab"); sys.argv=["x"]; sys.path[:0]=['/home/claude/lab','/home/claude/lab/sonno','/home/claude/lab/esame']
src=open('/home/claude/jarvis/cervello/banco.ts').read(); a=src.index("const BANCO_RIEMPITIVI ="); b=src.index("/// Le regole su come parlargli (")
from batteria import E,M,S,G,P,C,CF
Q=[e["domanda"] for e in E if e["chiavi"]]+[d["domanda"] for d in M]+[g[3] for g in G]+[s[1] for s in S]+[s[2] for s in S]+[d["domanda"] for d in CF.D]+[p[1] for p in P]+[c[1] for c in C]
F=[f["corpo"]["messaggi"][-1]["content"] for f in json.load(open('/home/claude/lab/dati/frasi45.json'))]; SI={0,1,6,7,8,9,10,11,14,16,17,19,20,23,24,25,26,27,29,30,32,35,36,38,39}
js=src[a:b]+"\nconst I=JSON.parse(await new Response(Deno.stdin.readable).text()); console.log(JSON.stringify(I.map((x:string)=>bancoChiede(x))));"
open('/home/claude/lab/run/chiede.ts','w').write(js)
def prova(L): return json.loads(subprocess.run(["/home/claude/lab/deno/node_modules/.bin/deno","run","--no-check","/home/claude/lab/run/chiede.ts"],input=json.dumps(L),capture_output=True,text=True).stdout)
sp=[q.replace('?','').strip() for q in Q]; r=prova(sp); print(f"domande senza punto interrogativo riconosciute: {sum(r)} su {len(r)}")
ex=set(e["domanda"].replace('?','').strip() for e in E)
for q,x in zip(sp,r):
    if not x: print("   non riconosciuta:",q if q not in ex else "(esame)")
v=prova(F); print("frasi vere:",sum(x==(i in SI) for i,x in enumerate(v)),"su 45"); [print("   sbagliata",i,"chiede" if x else "dice",F[i][:90]) for i,x in enumerate(v) if x!=(i in SI)]
