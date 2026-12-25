# quanto sono forti gli appunti che entrano: frasi vere (45) contro domande sulle conversazioni (85), cose cambiate (16), seguiti… Uso: precisione.py
import sys, json, re, statistics as st; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab/esame'); sys.argv=["x"]
from chiedi import chiedi
import voto as V
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True}
def prendi(b): r=chiedi({"solo_banco":True,"organi":O,**b}); return r
F=json.load(open('/home/claude/lab/dati/frasi45.json'))
insiemi={"frasi vere":[{"adesso":f["corpo"]["prova_quando"],"al_passato":True,"messaggi":f["corpo"]["messaggi"]} for f in F],
 "mie 85":[{"adesso":V.ora,"messaggi":[{"role":"user","content":d["domanda"]}]} for d in json.load(open('/home/claude/lab/sonno/domande.json'))],
 "cambiate 16":[{"adesso":V.ora,"messaggi":[{"role":"user","content":l.split("\t")[1]}]} for f in ("domande_cambi.txt","domande_cambi2.txt") for l in open('/home/claude/lab/sonno/'+f)]}
if __name__=="__main__":
    for nome,L in insiemi.items():
        R=[prendi(b) for b in L]; ap=[r.get("appunti",[]) for r in R]; top=sorted([a[0]["voto"] if a else 0 for a in ap]); n=sum(map(len,ap))
        print(f"{nome:12} domande {len(L)} | con appunti {sum(bool(a) for a in ap)} | appunti in media {n/len(L):.1f} | voto del primo: decili",[round(top[int(k*(len(top)-1)/10)],2) for k in range(11)],"| seguiti",sum(len(r.get('seguiti',[])) for r in R))
