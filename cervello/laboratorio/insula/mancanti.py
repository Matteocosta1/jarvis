# i vettori che mancano per rivivere le 295 frasi come nella realtà (senza, il banco lavora come quando Google non risponde)
import sys,json,re,hashlib,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from sq import sq
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
M=json.load(open('/home/claude/lab/corte/momenti.json')); INIZIO={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
NEUTRA="Ci sono, Sir, e la seguo con calma fino in fondo, una cosa alla volta."; ep=None; storia=[]; T=collections.OrderedDict()
for i,x in enumerate(M):
    if x["ep"]!=ep: ep=x["ep"]; storia=[]
    q=INIZIO[ep]+x["k"]*45000; storia.append({"role":"user","content":x["f"],"quando":q})
    r=chiedi({"adesso":q,"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":storia[-9:],"banco_prova":{"copione":[NEUTRA],"mente":[]},"a_secco":True},9001)
    for m in r.get("mancanti",[]): T.setdefault((m["tipo"],m["testo"]),i)
    storia.append({"role":"assistant","content":NEUTRA,"quando":q+4000})
L=[dict(tipo=t,testo=s,i=i) for (t,s),i in T.items()]; json.dump(L,open('/home/claude/lab/run/mancanti295.json','w'),ensure_ascii=False)
print("testi mancanti",len(L),collections.Counter(x["tipo"] for x in L),"caratteri",sum(len(x["testo"]) for x in L)); prima=sum("\n(prima: " in x["testo"] for x in L); print("con «prima»",prima,"da soli",len(L)-prima)
