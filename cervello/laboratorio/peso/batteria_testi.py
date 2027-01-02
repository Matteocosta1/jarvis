# la batteria di 487 domande: il testo che arriva a Claude, impronta per impronta (non stampa le domande). Uso: PORTA=9006 batteria_testi.py uscita.json
import sys,os,json,hashlib; OUT=sys.argv[1]; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']; os.environ['GIORNI_DOPO']='0'
import batteria as B, voto as V
MEM={"banco":True,"sonno":os.environ.get("GIRO","a mano"),"tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
vera=V.richiesta
def r(e,modo):
    if modo!="memoria": return vera(e,modo)
    b=vera(e,"tutto"); b["organi"]={**MEM}; return b
V.richiesta=r; B.F=[]; vero=B.testo; H={}; import threading; L=threading.Lock()
def testo(modo,b,u):
    t=vero(modo,b,u)
    with L: H.setdefault(modo,[]).append(hashlib.md5((json.dumps(b,sort_keys=True,ensure_ascii=False)+"|"+json.dumps(t,ensure_ascii=False)).encode()).hexdigest())
    return t
B.testo=testo; R={}
for m in os.environ.get("MODI","memoria,tutto+cmzdt").split(","): B.fa(m,{}); R[m]=[bool(x) for x in B.fa.ultimo]; print(os.environ["PORTA"],m,sum(R[m]),"su",len(R[m]),flush=True)
json.dump({"impronte":{m:sorted(v) for m,v in H.items()},"giuste":R,"sezioni":B.fa.sezioni},open(OUT,"w"))
