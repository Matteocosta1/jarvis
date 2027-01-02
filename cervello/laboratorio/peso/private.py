# che cosa di privato arriva accanto alla frase, e se la frase (o il discorso) lo tocca: JARVIS com'è e la sola memoria nuova, sulle 327 frasi vere di dicembre. Gratis
import sys,json,re; from concurrent.futures import ThreadPoolExecutor
PA,PB=int(sys.argv[1]),int(sys.argv[2]); OUT=sys.argv[3]; GIRO=sys.argv[4] if len(sys.argv)>4 else "a mano"; sys.argv=['x','spento']; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import *; from copione import K,FUORI
MEM={"banco":True,"sonno":GIRO,"tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
C=json.load(open('/home/claude/lab/vero/conversazioni.json')); P=ThreadPoolExecutor(2); out=[]
for c in C:
    ep=c["ep"]; F=c["frasi"]; st=[]
    for k,x in enumerate(F):
        m=(st+[{"role":"user","content":x["f"],"quando":x["t"]}])[-40:]; nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"]))
        def uno(z):
            o,p=z; r=chiedi(telefono(m,x["t"],{**o,"cinque":True},nome=nome,secco=True,posto=False,passato=True),p); return utente(r)
        a,b=P.map(uno,(({"banco":False},PA),(MEM,PB))); out.append(dict(n=f"{ep}-{x['k']}",f=x["f"],prima=[y["content"] for y in st if y["role"]=="user"][-2:],jarvis=a,memoria=b))
        r=K.get(f"{ep}-{x['k']}"); st.append({"role":"user","content":x["f"],"quando":x["t"]})
        if r: st.append({"role":"assistant","content":r["r"],"quando":x["t"]+6000})
json.dump(out,open(OUT,'w'),ensure_ascii=False); print("frasi",len(out))
