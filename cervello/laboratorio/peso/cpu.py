# quanto lavora DAVVERO il processore per il database (non il tempo d'attesa fra letture in parallelo): millesimi di processore a turno
import sys,json,glob,os,statistics as st; P=[int(x) for x in sys.argv[1].split(",")]; G=int(sys.argv[2]) if len(sys.argv)>2 else 3; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import telefono,chiedi
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
X=json.load(open('/home/claude/lab/gen/nuove30.json')); HZ=os.sysconf("SC_CLK_TCK")
def cpu():
    s=0
    for p in glob.glob("/proc/[0-9]*/stat"):
        try: t=open(p).read()
        except Exception: continue
        if "(postgres)" in t: a=t.rsplit(")",1)[1].split(); s+=int(a[11])+int(a[12])+int(a[13])+int(a[14])
    return s*1000/HZ
T={}
for g in range(G):
    for passato in (False,True):
        for p in P:
            for v,o in (("JARVIS",{"banco":False}),("memoria",MEM)):
                if v=="JARVIS" and p!=P[0]: continue
                B=[telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x["nome"],secco=True,posto=False,passato=passato) for x in X]
                if g==0: [chiedi(b,p) for b in B[:5]]
                a=cpu(); ms=[]
                for _ in range(2):
                    for b in B: ms.append(chiedi(b,p)["ms"]["claude"][0])
                T.setdefault((p,v,passato),[]).append((cpu()-a)/60); T.setdefault((p,v,passato,"prep"),[]).append(st.median(ms))
for passato in (False,True):
    for p in P:
        for v in ("JARVIS","memoria"):
            c=(p,v,passato)
            if c in T: print("allora" if passato else "adesso",p,v,"| processore del database a turno",round(st.median(T[c]),1),"ms",[round(x,1) for x in T[c]],"| preparazione, mediana",round(st.median(T[(*c,"prep")])),"ms")
