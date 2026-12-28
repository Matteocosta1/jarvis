# quanto rallenta la preparazione accendere cingolo, mente e dopamina (laboratorio; Claude finto)
import sys,json,time,statistics as st; sys.path[:0]=['/home/claude/lab','/home/claude/lab/cingolo']
from chiedi import chiedi; from turni import X
def t(o):
    x=X["178-1"]; a=time.perf_counter(); r=chiedi({"adesso":x["adesso"],"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],"banco_prova":{"copione":["[compagnia, bene] In gran forma, Sir. E lei come sta oggi? Il caffè l'ha già preso."]},"a_secco":True},9001); return (time.perf_counter()-a)*1000
A={"banco":False}; B={"banco":False,"cingolo":True,"mente":True,"dopamina":True}; a=[];b=[]
for k in range(44): (a if k%2 else b).append(t(A if k%2 else B))
a,b=a[2:],b[2:]; print(f"spenti: mediana {st.median(a):.0f} ms · accesi: mediana {st.median(b):.0f} ms · differenza {st.median(b)-st.median(a):+.1f} ms")
