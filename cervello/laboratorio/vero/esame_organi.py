# la misura gratuita dell'esame con tutti gli organi: v37 (9004) contro la versione di adesso (9001). Solo totali, mai le domande
import sys,json,re; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab/esame']
import importlib; mis=importlib.import_module("misura"); from telefono import TUTTO,SPENTO; from chiedi import chiedi; from domande import E
from collections import defaultdict
T=defaultdict(lambda:[0,0,0,0]); div=0
for e in E:
    ris=[]
    for porta,org in ((9004,TUTTO),(9001,TUTTO),(9001,SPENTO)):
        c={**mis.corpo(e,True),"organi":org,"banco_prova":{"modo":[]}}; r=chiedi(c,porta); 
        try: nucleo,ultimo,memoria,fisso=mis.pezzi(r,e["domanda"])
        except AssertionError: ris.append(None); continue
        ris.append(mis.trovate(e,nucleo+"\n"+ultimo)>=e["minimo"] if e["chiavi"] else None)
    for k in (e["meta"],"tutte"):
        if e["chiavi"]:
            T[k][3]+=1
            for i,x in enumerate(ris): T[k][i]+=bool(x)
print("domande con la prova davanti (v37 | adesso | JARVIS | su)",dict(T))
