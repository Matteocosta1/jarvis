# tante richieste insieme con organi diversi: ognuna deve dare lo stesso risultato che dà da sola. Zero dollari
import sys,json,time,random,concurrent.futures as cf; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from modo_nel_tempo import modo_al
P=int(sys.argv[1]) if len(sys.argv)>1 else 9001; N=int(sys.argv[2]) if len(sys.argv)>2 else 48
X=[x for f in ("prova24","giro2") for x in json.load(open(f'/home/claude/lab/gen/{f}.json'))][:N]
T={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True}
G=[{"banco":False},T,{k:v for k,v in T.items() if k not in("mente","dopamina")},{"banco":False,"mente":True},{**T,"cingolo":False}]; V=["compagnia","ascolto","dato","scherzo"]
def una(i):
    x=X[i%len(X)]; o=G[i%5]; q=x["adesso"]; m=o.get("mente"); f=f"Frase numero {i}, Sir."
    c={"adesso":q,"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],"banco_prova":{"modo":modo_al(q),"copione":[f"[{V[i%4]}, neutro] {f}" if m else f],"mente":[{"vuole":"ascolto","sta":["giù","teso","carico"][i%3],"minuti":12}] if m else [],"lento":2},"a_secco":True}
    r=chiedi(c,P); ev=[json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]; R=[z for z in r.get("richieste",[]) if z.get("stream")]
    return json.dumps([R[0]["model"],R[0].get("thinking"),R[0]["messages"][-1],next((e.get("testo") for e in ev if e.get("t")=="fine"),None),next((e.get("d") for e in ev if e.get("t")=="mente"),None)],ensure_ascii=False,sort_keys=True) if R else json.dumps(r)[:300]
t=time.time(); A=[una(i) for i in range(N)]; t1=time.time()-t
L=list(range(N)); random.Random(7).shuffle(L); t=time.time()
with cf.ThreadPoolExecutor(16) as e: B=dict(zip(L,e.map(una,L)))
print(f"{N} richieste, 5 configurazioni, 16 insieme: uguali a quando vanno da sole {sum(A[i]==B[i] for i in range(N))} su {N} | risposta giusta {sum(f'Frase numero {i}, Sir.' in B[i] for i in range(N))} | da sole {t1:.1f} s, insieme {time.time()-t:.1f} s")
for i in range(N):
    if A[i]!=B[i]: print(i,A[i][:200],"\n   ",B[i][:200]); break
