# le cose cambiate col tempo («con chi vado al cinema?»: prima uno, poi un altro): davanti a Claude c'è la versione nuova? E la vecchia, da sola o insieme alla nuova?
# Uso: voto_cambi.py [--dettagli] [--anche nome '{"organo":valore}']
import sys, json, re; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/sonno')
from chiedi import chiedi
from misura import pezzi, norm
import voto as V
ora=V.ora; F=sys.argv[sys.argv.index("--file")+1] if "--file" in sys.argv else '/home/claude/lab/sonno/domande_cambi.txt'
D=[(n,d,a.split(";;"),b.split(";;")) for n,d,a,b in (l.rstrip("\n").split("\t") for l in open(F) if l.strip())]
MODI={"JARVIS":(9005,{"banco":False}),"banco":(9001,{"banco":True}),"clone":(9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True})}
MODI["seguito"]=(9001,{**MODI["clone"][1],"seguito":True}); PROVA={}
if "--fatti" in sys.argv: MODI["seg+fatti"]=MODI["seguito"]; PROVA["seg+fatti"]={"seguitoFatti":1}
def guarda(m,d):
    p,org=MODI[m]; r=chiedi({"a_secco":True,"adesso":ora,"organi":org,"banco_prova":PROVA.get(m,{}),"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":d[1],"quando":ora}]},p)
    assert r.get("richieste") and r["valida"],(d[1],r.get("mancanti"),r.get("errore")); nu,tu,mem,_=pezzi(r,d[1]); t=norm(nu+"\n"+tu); tl=t.lower()
    f=lambda ks:[re.search(k,tl) for k in ks]; return [m.group(0) for m in f(d[2]) if m],[m.group(0) for m in f(d[3]) if m],mem
R={m:[guarda(m,d) for d in D] for m in MODI}
print(f"{'':9}{'nuova davanti':>15}{'nuova e basta':>15}{'nuova e vecchia':>17}{'solo la vecchia':>17}{'nessuna':>9}")
for m,x in R.items(): print(f"{m:9}{sum(bool(a) for a,b,_ in x):9} su {len(D)}{sum(bool(a) and not b for a,b,_ in x):15}{sum(bool(a and b) for a,b,_ in x):17}{sum(bool(b) and not a for a,b,_ in x):17}{sum(not a and not b for a,b,_ in x):9}")
if "--dettagli" in sys.argv:
    for i,d in enumerate(D): print(d[0],d[1],"|"," · ".join(f"{m}: {'N' if R[m][i][0] else '-'}{'V' if R[m][i][1] else '-'}" for m in MODI))
if "--testo" in sys.argv:
    i=int(sys.argv[sys.argv.index("--testo")+1])-1; m=sys.argv[sys.argv.index("--testo")+2]; print(R[m][i][2]); print(R[m][i][:2])
