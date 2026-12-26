# scrive le coppie di un giro pronte per la scheda dei voti: A e B a caso, metà e metà, col caso del computer e non con un seme (chiave chiusa anche per me; si lancia UNA volta sola), senza le parentesi dei toni di voce, con fra parentesi quello che farebbe subito dopo. Uso: pagina_voti.py GIRO
import sys,json,glob,random,re,os
assert not os.path.exists(f'/home/claude/lab/chiavi/{sys.argv[1]}_ab.json'),'le coppie ci sono già: non si rimescolano'
g=sys.argv[1]; ch=json.load(open(f'/home/claude/lab/chiavi/{g}.json')); R={}; [R.update(json.load(open(f))) for f in glob.glob(f'/home/claude/lab/gen/{g}/risposte_*.json')]; assert set(R)==set(ch),("mancano risposte",sorted(set(ch)-set(R)))
X=json.load(open(f'/home/claude/lab/gen/{g}.json')); r=random.SystemRandom(); LATI=[True]*(len(X)//2)+[False]*(len(X)-len(X)//2); r.shuffle(LATI); D={}; [D.setdefault(v["n"],{}).__setitem__(v["modo"],R[c]) for c,v in ch.items()]
toni=lambda t: re.sub(r"\s+"," ",re.sub(r"\[[a-z ,'-]{3,40}\]\s*","",t)).strip(); AB=[]; out=[]
for i,x in enumerate(X,1):
    a,b=("clone","JARVIS") if LATI[i-1] else ("JARVIS","clone"); AB.append({"n":x["n"],"A":a,"B":b}); m=[y["content"].strip() for y in x["messaggi"] if y["role"]=="user"]
    s=lambda k: "".join(f" *({z['nome']}: {json.dumps(z.get('argomenti',{}),ensure_ascii=False)})*" for z in D[x["n"]][k]["strumenti"])
    out.append(f"**{i}.** "+(f"Prima: «{m[-2]}». Poi Lei: " if len(m)>1 else "Lei: ")+f"«{m[-1]}»\n\n**A** · {toni(D[x['n']][a]['risposta'])}{s(a)}\n\n**B** · {toni(D[x['n']][b]['risposta'])}{s(b)}\n\nVoto: <?claude block v{i}?>")
json.dump(AB,open(f'/home/claude/lab/chiavi/{g}_ab.json','w')); print("\n\n".join(out))
