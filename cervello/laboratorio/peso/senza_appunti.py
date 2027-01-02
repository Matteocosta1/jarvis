# se gli appunti della notte non ci fossero (li ho scritti a mano io): quanto resta della memoria nuova? Gratis. Solo totali
import sys,os,json; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']; os.environ['PORTA']='9005'; os.environ['GIORNI_DOPO']='0'
import batteria as B, voto as V
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True,"svelto":True}
NO={k:v for k,v in MEM.items() if k not in("sonno","seguito")}
vera=V.richiesta
def r(e,modo):
    if modo=="senza appunti": b=vera(e,"banco"); b["organi"]={**NO}; return b
    if modo=="memoria": b=vera(e,"tutto"); b["organi"]={**MEM}; return b
    return vera(e,modo)
V.richiesta=r; B.F=[]
for m in ("senza appunti","memoria","JARVIS"):
    o,c,_=B.fa(m,{}); print(m,sum(B.fa.ultimo),"su",len(B.fa.ultimo),{k:v[0] for k,v in o.items()},flush=True)
