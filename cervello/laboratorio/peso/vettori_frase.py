# quanti testi manda a Google ogni frase con la memoria nuova senza appunti, sulle 327 frasi vere (JARVIS oggi ne manda uno). Gratis
import sys,json,re; from collections import Counter
sys.argv=['x','spento']; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import *; from copione import K
MS={"banco":True,"tempo":True,"sapere":True,"continuita":True,"indice":True,"cancello":True,"ricerca":True}
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); N=[]; es=None; corte=0
for c in C:
    ep=c["ep"]; st=[]
    for k,x in enumerate(c["frasi"]):
        m=(st+[{"role":"user","content":x["f"],"quando":x["t"]}])[-40:]
        r=chiedi({"solo_banco":True,"al_passato":x["t"],"adesso":x["t"],"organi":MS,"messaggi":m},9007); es=es or r
        q=r.get("conti") or {}; N.append(0 if q.get("banco_saluto") else q.get("banco_indizi",0)+len(r.get("mancanti") or [])); corte+=len(x["f"].strip())<=8
        r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
print({k:v for k,v in es.items() if k!='righe'} if isinstance(es,dict) else es); print("memoria nuova",len(N),Counter(N),"media",round(sum(n or 0 for n in N)/len(N),2),"| JARVIS: uno a frase sopra gli 8 caratteri, media",round((len(N)-corte)/len(N),2))
