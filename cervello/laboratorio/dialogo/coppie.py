# mette in coppia le risposte della prova generale, A e B a caso, senza dire chi è chi. Uso: coppie.py GIRO [apri]
import sys,json,random,hashlib; sys.path.insert(0,'/home/claude/lab/dialogo'); from generale import leggi
giro=sys.argv[1]; ch,R=leggi(giro); X={x["n"]:x for x in json.load(open(f"/home/claude/lab/gen/{giro}.json"))}; r=random.Random("coppie "+giro); D={}
for k,v in ch.items(): D.setdefault(v["n"],{})[v["modo"]]=R[k]
out=[]
for n in sorted(D):
    g=r.random()<.5; u,v=sorted(D[n]); a,b=(v,u) if g else (u,v); out.append({"n":n,"A":a,"B":b}); m=X[n]["messaggi"]; prima=[f"{'Lui' if x['role']=='user' else 'JARVIS'}: {x['content'][:160]}" for x in m[-3:-1] if x["content"].strip()]
    if "apri" not in sys.argv: print(f"\n### {n}\n"+("  prima | "+" / ".join(prima)+"\n" if prima else "")+f"  LUI: {m[-1]['content'][:400]}\n  A: {D[n][a]['risposta']}  {D[n][a]['strumenti'] or ''}\n  B: {D[n][b]['risposta']}  {D[n][b]['strumenti'] or ''}")
json.dump(out,open(f"/home/claude/lab/chiavi/{giro}_ab.json","w"))
if "apri" in sys.argv: print(out)
