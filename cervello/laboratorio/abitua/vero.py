# la prova vera, a secco: nel momento in cui JARVIS sta per ridire un consiglio, quello che Claude legge in [Già detto] lo dice? JARVIS e il clone con l'organo 9, codice vero, memoria di allora
import sys,json,re,io,contextlib,collections; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/abitua','/home/claude/lab']
with contextlib.redirect_stdout(io.StringIO()):
    from simula2 import C,DI,rip,Z
from chiedi import chiedi
from concurrent.futures import ThreadPoolExecutor
F=json.load(open('/home/claude/lab/dati/frasi45.json')); FR=F[4]["corpo"]["messaggi"][-1]["content"]
CLONE={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True}
def detto(k,org):
    q=int(C[k][3]*1000)-1500; r=chiedi({"a_secco":True,"adesso":q,"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":FR,"quando":q}]},9001)
    x=next(x for x in r["richieste"] if x.get("stream")); t=" ".join(b.get("text","") for m in x["messages"] for b in (m["content"] if isinstance(m["content"],list) else [{"text":m["content"]}])); g=re.search(r"\[Già detto: (.*)",t,re.S)
    if not g: return [],0,0
    blocco=g.group(1).split("]\n")[0]; c=re.search(r"consigli già dati[^:]*?: (.*?)(?:; (?:adesso ti sta|«|registro|domande|cose su|le ultime|nelle ultime)|\]|$)",blocco,re.S); voci=c.group(1).split(" · ") if c else []; return voci,len(c.group(0)) if c else 0,len(blocco)
def fam(v,k):
    v=re.sub(r" \(già \d+ volte.*$","",v).strip(); c=[r for r in C[:k] if re.sub(r"\s+"," ",r[2]).startswith(v[:85])]; return {DI.get(r[0]) for r in c}-{None}
def una(a): k,f,o,org=a; voci,n,b=detto(k,org); return any(f in fam(v,k) for v in voci),len(voci),n,b
if __name__=="__main__":
    casi=rip if not ARG else rip[:int(ARG[0])]; tot={}
    for nome,org in (("JARVIS",{"banco":False}),("clone senza organo 9",CLONE),("clone con organo 9",{**CLONE,"abitua":True})):
        with ThreadPoolExecutor(2) as p: R=list(p.map(una,[(k,f,o,org) for k,f,o in casi]))
        tot[nome]=R; print(f"{nome:22} avvisato {sum(r[0] for r in R)}/{len(R)} · in giornata {sum(r[0] for r,x in zip(R,casi) if x[2])}/{sum(x[2] for x in casi)} · da un altro giorno {sum(r[0] for r,x in zip(R,casi) if not x[2])}/{sum(not x[2] for x in casi)} · righe {sum(r[1] for r in R)/len(R):.1f} · caratteri {sum(r[2] for r in R)/len(R):.0f}",flush=True)
    json.dump({n:[r[0] for r in R] for n,R in tot.items()},open('/home/claude/lab/abitua/vero.json','w'))
    k=casi[-1][0]; print(detto(k,{**CLONE,"abitua":True})[0])
