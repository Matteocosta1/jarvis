# tutti i testi senza vettore che servono alle prove (frasi vere, prove, vivo, batteria, tempo). Non stampa niente dell'esame
import sys,os,json,re; PQ=int(sys.argv[1]); sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo','/home/claude/lab/run']
from conto import *
from chiedi import chiedi
MAN=set()
def prendi(r): MAN.update(m["testo"] if isinstance(m,dict) else m for m in (r.get("mancanti") or []))
for c in C:
    for k,x in enumerate(c["frasi"]):
        nn=f"{c['ep']}-{x['k']}"
        if nn in FUORI: continue
        t=telefono(storia(c["ep"],c["frasi"],k)[-40:],x["t"],TUTTO,nome=k==0,secco=True,modo=True); prendi(chiedi({**{a:b for a,b in t.items() if a in("messaggi","adesso","organi","dispositivo","al_passato")},"solo_banco":True},PQ))
print("frasi vere",len(MAN)); json.dump(sorted(MAN),open('/home/claude/lab/calore/manca_vere.json','w'),ensure_ascii=False)
