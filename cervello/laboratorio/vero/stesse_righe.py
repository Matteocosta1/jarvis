# due versioni del clone (9004 prima, 9001 adesso) sulle stesse frasi, tutto acceso: la richiesta a Claude deve essere la stessa, lettera per lettera. python3 run/stesse_righe.py [quante] [presente]
import sys,json; N=int(sys.argv[1]) if len(sys.argv)>1 else 10**9; PRES="presente" in sys.argv; sys.path[:0]=['/home/claude/lab/vero']
from telefono import *; from copione import K,FUORI
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); B=[]
for c in C:
    st=[]
    for k,x in enumerate(c["frasi"]):
        n=f"{c['ep']}-{x['k']}"; st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if n not in FUORI: B.append((n,telefono(st[-40:],x["t"],TUTTO,nome=k==0,passato=not PRES)))
        r=K.get(n); 
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
N7=json.load(open('/home/claude/lab/vero/nuove.json')); B+=[(f"n{i}",telefono([{"role":"user","content":x["f"],"quando":x["t"]*1000 if x["t"]<1e12 else x["t"]}],x["t"]*1000 if x["t"]<1e12 else x["t"],TUTTO,passato=not PRES)) for i,x in enumerate(N7) if x.get("t")]
import random; random.Random(int(sys.argv[sys.argv.index('seme')+1]) if 'seme' in sys.argv else 5).shuffle(B); B=B[:N]; ug=0; D=[]
imp=lambda r:[json.dumps(q,ensure_ascii=False,sort_keys=True) for q in r["richieste"] if q.get("stream")]
for n,b in B:
    x,y=imp(chiedi(b,9004)),imp(chiedi(b,9001))
    if x==y: ug+=1
    else: i=next((k for k,(p,q) in enumerate(zip(x[0],y[0])) if p!=q),0); D.append((n,x[0][max(0,i-80):i+60],y[0][max(0,i-80):i+60]))
print("uguali",ug,"su",len(B)); [print(*d,sep="\n   ") for d in D[:6]]
