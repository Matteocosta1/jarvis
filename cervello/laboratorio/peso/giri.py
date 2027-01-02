# la stessa batteria (487 domande) con giri di appunti diversi. Gratis, solo totali. Uso: PORTA=9006 giri.py uscita.json JARVIS senza "a mano" haiku …
import sys,os,json; OUT=sys.argv[1]; MODI=sys.argv[2:]; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']; os.environ['GIORNI_DOPO']='0'
import batteria as B, voto as V
MEM={"banco":True,"tempo":True,"sapere":True,"continuita":True,"indice":True,"cancello":True,"ricerca":True}
vera=V.richiesta
def r(e,modo):
    if modo.startswith("JARVIS"): return vera(e,modo)
    b=vera(e,"tutto"); b["organi"]={**MEM,**({} if modo=="senza" else {"sonno":modo,"seguito":True})}; return b
V.richiesta=r; B.F=[]; R=json.load(open(OUT)) if os.path.exists(OUT) else {}
for m in MODI: B.fa(m,{}); R[m]=[bool(x) for x in B.fa.ultimo]; R['sezioni']=B.fa.sezioni; print(m,sum(R[m]),"su",len(R[m]),flush=True)
json.dump(R,open(OUT,"w"))
