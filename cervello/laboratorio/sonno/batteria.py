# tutte le prove gratuite in una riga, per un modo del clone e per manopole diverse. Uso: batteria.py modo[,modo] ['{"manopola":valore}'] …
import sys, json, re; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/run')
import random
from concurrent.futures import ThreadPoolExecutor
from chiedi import chiedi
import voto as V
from voto import E, M, pezzi, norm
from soglie import RIL
ora=V.ora; MUS=lambda t,min: [{"role":"user","content":"Metti un po' di musica.","quando":t-min*60000},{"role":"assistant","content":"Subito, Sir.","quando":t-min*60000+8000}]
S=[l.rstrip("\n").split("|") for l in open('sonno/storpiate.txt') if l.strip()]; G=[l.rstrip("\n").split("|") for l in open('sonno/seguiti.txt') if l.strip()]; P=[l.rstrip("\n").split("|") for l in open('sonno/domande_private.txt') if l.strip()]
C=[l.rstrip("\n").split("\t") for f in ("domande_cambi.txt","domande_cambi2.txt") for l in open('sonno/'+f) if l.strip()]
ALTRI=[("Che tempo fa domani?","Sereno, Sir, massima undici gradi."),("Metti un po' di musica.","Subito, Sir."),("Ho finito di sistemare l'icona.","Ottimo lavoro, Sir."),("Oggi sono stanco morto.","Si riposi, Sir."),("Accendi le luci.","Fatto, Sir.")]
import cambi_frasi as CF
F=json.load(open('dati/frasi45.json'))
def base(modo,prova,msgs,quando=ora,passato=False):
    b=V.richiesta({"mio":True,"domanda":"x"},modo); b["messaggi"]=msgs; b["adesso"]=quando
    if passato: b["al_passato"]=True
    if prova and modo!="JARVIS": b["banco_prova"]=prova
    return b
import os
PIU=int(os.environ.get('GIORNI_DOPO','0'))*86400000   # le stesse domande, ma dette tanti giorni dopo (prova dell'oblio)
SP=os.environ.get('SENZA_PUNTO')=='1'   # come arrivano dalla voce: quasi sempre senza punto interrogativo (nel laboratorio il vettore è quello della frase col punto)
def testo(modo,b,ultima):
    if SP: ultima=ultima.replace('?','').strip(); b=json.loads(json.dumps(b)); b['messaggi'][-1]['content']=b['messaggi'][-1]['content'].replace('?','').strip()
    if PIU: b=json.loads(json.dumps(b)); b['adesso']+=PIU; [m.__setitem__('quando',m['quando']+PIU) for m in b['messaggi'] if 'quando' in m]
    r=chiedi(b,9005 if modo=="JARVIS" else int(os.environ.get('PORTA') or 9001)); assert r.get("richieste") and r["valida"],(ultima,r.get("mancanti"),r.get("errore")); nu,tu,mem,_=pezzi(r,ultima); return norm(nu+"\n"+tu),mem
class Lungo(int): pass     # la lunghezza del blocco di memoria, col blocco e le chiavi attaccati (talamo/righe_utili.py)
def fa(modo,prova):
    lav=[]
    def dom(sez,b,ultima,chiavi,minimo=1,vecchie=None): lav.append((sez,b,ultima,chiavi,minimo,vecchie))
    for e in [x for x in E if x["chiavi"]]:
        b=V.richiesta(e,modo); 
        if prova and modo!="JARVIS": b["banco_prova"]=prova
        dom("esame",b,e["domanda"],e["chiavi"],e["minimo"]); b2=json.loads(json.dumps(b)); m=b2["messaggi"][-1]; b2["messaggi"]=MUS(m["quando"],15)+[m]; dom("esame dopo",b2,e["domanda"],e["chiavi"],e["minimo"])
    for d in M:
        m={"role":"user","content":d["domanda"],"quando":ora}; dom("conv",base(modo,prova,[m]),d["domanda"],d["chiavi"]); dom("conv dopo",base(modo,prova,MUS(ora,15)+[m]),d["domanda"],d["chiavi"])
    for g in G: dom("seguiti",base(modo,prova,[{"role":"user","content":g[1],"quando":ora-90000},{"role":"assistant","content":g[2],"quando":ora-80000},{"role":"user","content":g[3],"quando":ora}]),g[3],g[4:])
    for s in S: dom("giusti",base(modo,prova,[{"role":"user","content":s[1],"quando":ora}]),s[1],s[3:]); dom("storpiati",base(modo,prova,[{"role":"user","content":s[2],"quando":ora}]),s[2],s[3:])
    for i,d in enumerate(CF.D): dom("cambio",base(modo,prova,[{"role":"user","content":CF.PRIMA[i%5][0],"quando":ora-90000},{"role":"assistant","content":CF.PRIMA[i%5][1],"quando":ora-80000},{"role":"user","content":d["domanda"],"quando":ora}]),d["domanda"],d["chiavi"])
    for p in P: m={"role":"user","content":p[1],"quando":ora}; dom("private",base(modo,prova,[m]),p[1],p[2:]); dom("private dopo",base(modo,prova,MUS(ora,15)+[m]),p[1],p[2:])
    for c in C: dom("cambiate",base(modo,prova,[{"role":"user","content":c[1],"quando":ora}]),c[1],[k for k in c[2].split(";;")],1,c[3].split(";;"))
    def una(x):
        sez,b,u,ch,mi,ve=x; t,mem=testo(modo,b,u); tt=t.lower() if ve else t; n=Lungo(len(mem)); n.mem,n.chiavi=mem,ch; return sez,sum(1 for k in ch if re.search(k,tt))>=mi,n
    with ThreadPoolExecutor(2) as px: R=list(px.map(una,lav))
    out={}; 
    fa.ultimo=[ok for _,ok,_ in R]; fa.lunghi=[z for _,_,z in R]; fa.sezioni=[z for z,_,_ in R]; fa.domande=[x[2] for x in lav]
    for sez,ok,_ in R: a=out.setdefault(sez,[0,0]); a[0]+=ok; a[1]+=1
    # le frasi vere: quante righe di appunti, quante c'entrano (etichette mie), quanti caratteri di memoria
    car=0;righe=0;buone=0;ru=0;ign=0;pi=0
    if modo!="JARVIS" and not PIU:
        for i,f in enumerate(F):
            c=f["corpo"]; o=V.richiesta({"mio":True,"domanda":"x"},modo)["organi"]; r=chiedi({"solo_banco":True,"adesso":c["prova_quando"],"al_passato":True,"messaggi":c["messaggi"],"organi":o,**({"banco_prova":prova} if prova else {})},int(os.environ.get('PORTA') or 9001))
            for a in r.get("appunti",[]): righe+=1; e=RIL.get((i,a["testo"])); buone+=e==1; ru+=e==0; ign+=e is None
            pi+=len(r.get("seguiti",[]))
    return out,sum(x[2] for x in R)/len(R),(righe,buone,ru,ign,pi)
if __name__=="__main__":
    ch=None; primo=None
    for modo in ARG[0].split(","):
        for pr in ([json.loads(x) for x in ARG[1:]] or [{}]):
            o,car,v=fa(modo,pr); ch=list(o) if ch is None else ch
            if modo==ARG[0].split(",")[0] and pr==([json.loads(x) for x in ARG[1:]] or [{}])[0]: print(" "*34+" ".join(f"{c[:9]:>9}" for c in ch)+f"{'caratteri':>10} | frasi vere: righe, c'entrano, rumore, non viste, poi")
            print(f"{(modo+' '+(json.dumps(pr) if pr else ''))[:34]:34}"+" ".join(f"{o[c][0]:>5}/{o[c][1]:<3}" for c in ch)+f"{car:10.0f} | {v}",flush=True)
            if primo is None: primo=(modo,fa.ultimo)
            else: su=sum(a and not b for a,b in zip(fa.ultimo,primo[1])); giu=sum(b and not a for a,b in zip(fa.ultimo,primo[1])); print(" "*34+f"in tutto {sum(fa.ultimo)} su {len(fa.ultimo)}; contro {primo[0]} ({sum(primo[1])}): +{su} −{giu}",flush=True)
