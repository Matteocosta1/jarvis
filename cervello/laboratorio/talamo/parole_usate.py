# Le parole che le 96 risposte vere (due giri votati, clone e JARVIS) hanno preso da quello che avevano accanto alla frase: col talamo acceso ci sono ancora? Zero dollari
import sys,json,re,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo','/home/claude/lab/workspace','/home/claude/lab/vero']
from uso_memoria import coppie,parole; from telefono import telefono,giro,utente,TUTTO
P=int(sys.argv[1]) if len(sys.argv)>1 else 9005; X={x["n"]:x for f in ("prova24","giro2") for x in json.load(open(f'/home/claude/lab/gen/{f}.json'))}
def vede(x,o):
    g=giro(telefono(x["messaggi"],x["adesso"],o,copione=["[ascolto, neutro] Ci sono, Sir."]),P); q=[z for z in g["richieste"] if z.get("stream")][0]; M=q["messages"]; t=lambda c:c if isinstance(c,str) else "\n".join(b.get("text","") for b in c if b.get("type")=="text")
    return t(M[-1]["content"])
persi=[]; tot=0; lung=[]
for r in coppie():
    x=X[r["n"]]; a=vede(x,TUTTO); b=vede(x,{**TUTTO,"talamo":True}); lung.append((len(a),len(b)))
    storia="\n".join(m["content"] for m in x["messaggi"]); S=parole(storia); A=parole(a); B=parole(b)
    for chi in ("clone","JARVIS"):
        w=parole(re.sub(r"\*?[\[(]\{?.*?(?:argomenti|: \{\}).*$","",r[chi])); usa=[v for k,v in w.items() if k in A and k not in S]; tot+=len(usa); man=[v for k,v in w.items() if k in A and k not in S and k not in B]
        if man: persi.append((r["giro"],r["n"],chi,"vince "+r["vince"],man,r[chi][:230],x["messaggi"][-1]["content"][:160]))
print("parole prese da accanto:",tot,"| non ci sono più:",sum(len(p[4]) for p in persi),"in",len(persi),"risposte | caratteri",sum(a for a,_ in lung)//len(lung),"->",sum(b for _,b in lung)//len(lung))
for p in persi: print("-",*p,sep=" | ")
