# le 327 frasi vere, dentro la loro conversazione: la memoria nuova prima e dopo l'alleggerimento dà lo stesso testo? E adesso/allora
import sys,json,re; from concurrent.futures import ThreadPoolExecutor
PA,PB=int(sys.argv[1]),int(sys.argv[2]); sys.argv=['x','spento']; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import *; from copione import K
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); P=ThreadPoolExecutor(2)
for passato in (True,False):
    ug=n=0; div=[]
    for c in C:
        ep=c["ep"]; st=[]
        for k,x in enumerate(c["frasi"]):
            m=(st+[{"role":"user","content":x["f"],"quando":x["t"]}])[-40:]; b=telefono(m,x["t"],{**MEM,"cinque":True},nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),secco=True,posto=False,passato=passato)
            ra,rb=P.map(lambda p:chiedi(b,p),(PA,PB)); qa,qb=[next((z for z in (r.get("richieste") or []) if z.get("stream")),None) for r in (ra,rb)]; n+=1; ug+=qa==qb
            if qa!=qb: div.append(f"{ep}-{x['k']}")
            r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
            if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
    print("allora" if passato else "adesso",ug,"su",n,div[:8],flush=True)
