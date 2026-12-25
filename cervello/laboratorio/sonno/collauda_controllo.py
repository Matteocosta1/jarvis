# passa gli appunti di un giro dal controllo del codice. Uso: collauda_controllo.py <appunti.txt> (righe: episodio|a,j,i|testo|parole)
import json, subprocess, sys, os
L='/home/claude/lab'; sys.path.insert(0,L+'/run')
from sq import sq
CHI={"a":"alessandro","j":"jarvis","i":"insieme"}
E={a:(b.isoformat(),c.isoformat(),d) for a,b,c,d in sq("select id,inizio,fine,riassunto from clone_episodi where id>0 and id<1000000")}
R=[l.rstrip("\n").split("|",3) for l in open(sys.argv[1]) if l.strip() and not l.startswith("#")]
dati=[{"a":{"testo":t,"chi":CHI[c],"parole":p},"c":{"id":int(e),"inizio":E[int(e)][0],"fine":E[int(e)][1],"testo":E[int(e)][2]}} for e,c,t,p in R]
json.dump(dati,open(L+'/run/controllo_in.json','w'),ensure_ascii=False)
prog=open('/home/claude/jarvis/cervello/sonno.ts',encoding='utf-8').read()+"""
const _d = JSON.parse(await Deno.readTextFile("/home/claude/lab/run/controllo_in.json"));
await Deno.writeTextFile("/home/claude/lab/run/controllo_out.json", JSON.stringify(_d.map((x: any) => sonnoControlla(x.a, { ...x.c, inizio: new Date(x.c.inizio), fine: new Date(x.c.fine) }))));
"""
open(L+'/run/controllo_prova.ts','w',encoding='utf-8').write(prog)
r=subprocess.run([L+'/deno/node_modules/.bin/deno','run','--no-check','--no-lock','-A',L+'/run/controllo_prova.ts'],capture_output=True,text=True,env={**os.environ,"NO_COLOR":"1"}); 
if r.returncode: sys.exit(r.stderr[-1500:])
O=json.load(open(L+'/run/controllo_out.json')); ko=[(d,o) for d,o in zip(dati,O) if o]
print(f"appunti {len(O)}, passano {len(O)-len(ko)}, fermati {len(ko)}")
if "--zitto" not in sys.argv:
    for d,o in ko: print(f"  #{d['c']['id']} «{d['a']['testo']}» → {'; '.join(o)}")
