# la batteria di 487 domande con la SOLA memoria nuova, contro JARVIS: quante volte il fatto giusto è già davanti. Non stampa le domande
import sys,os,json; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']; os.environ['PORTA']='9005'; os.environ['GIORNI_DOPO']='0'
import batteria as B, voto as V
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True,"svelto":True}
vera=V.richiesta
def r(e,modo):
    if modo!="memoria": return vera(e,modo)
    b=vera(e,"tutto"); b["organi"]={**MEM}; return b
V.richiesta=r; B.F=[]; R={}
for m in ("JARVIS","memoria","tutto+cmzdt"):
    o,c,_=B.fa(m,{}); R[m]=B.fa.ultimo; print(m,sum(R[m]),"su",len(R[m]),{k:v[0] for k,v in o.items()},"caratteri",round(c),flush=True)
json.dump({"sezioni":B.fa.sezioni,**R},open('/home/claude/lab/peso/batteria_mem.json','w'))
for a,b in (("memoria","JARVIS"),("memoria","tutto+cmzdt")): print(a,"contro",b,"+",sum(x and not y for x,y in zip(R[a],R[b])),"−",sum(y and not x for x,y in zip(R[a],R[b])))
