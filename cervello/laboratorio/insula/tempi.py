# quanto pesa ogni organo sulla preparazione: tutto acceso, e poi uno spento alla volta. Stesse 50 frasi, a giri alternati. Solo laboratorio, zero dollari
import sys,json,time,statistics as st,random; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from sq import sq
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
M=json.load(open('/home/claude/lab/corte/momenti.json')); INIZIO={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
random.seed(5); S=random.sample([i for i in range(len(M))],50); NEUTRA="Ci sono, Sir, e la seguo con calma fino in fondo, una cosa alla volta."
def corpo(i,org):
    x=M[i]; q=INIZIO[x["ep"]]+x["k"]*45000; st=[]
    j=i-1
    if j>=0 and M[j]["ep"]==x["ep"]: st=[{"role":"user","content":M[j]["f"],"quando":INIZIO[x["ep"]]+M[j]["k"]*45000},{"role":"assistant","content":NEUTRA,"quando":INIZIO[x["ep"]]+M[j]["k"]*45000+4000}]
    return {"adesso":q,"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":st+[{"role":"user","content":x["f"],"quando":q}],"banco_prova":{"copione":[NEUTRA]},"a_secco":True}
C={"spento":{"banco":False},"tutto":O}
for k in (sys.argv[1:] or [k for k in O if k!="banco"]): C["senza "+k]={**O,k:False}
T={n:[] for n in C}
for giro in range(3):
    for i in S:
        for n in random.sample(list(C),len(C)):
            a=time.perf_counter(); chiedi(corpo(i,C[n]),9001); T[n].append((time.perf_counter()-a)*1000)
b=st.median(T["tutto"]); print(f"spento {st.median(T['spento']):.0f} ms · tutto {b:.0f} ms (95° {sorted(T['tutto'])[int(.95*len(T['tutto']))]:.0f})")
for n in C:
    if n.startswith("senza"): print(f"{n:18s} {st.median(T[n]):6.0f} ms   risparmio {b-st.median(T[n]):+5.0f}")
