# le 320 frasi vere su due versioni del clone (due porte): dove cambia quello che Claude legge accanto alla frase, e che cosa. Gratis, solo in laboratorio
import sys,json,difflib; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo']
PA,PB=int(sys.argv[1]),int(sys.argv[2]); MOSTRA="--mostra" in sys.argv
from conto import *
def frasi():
    for c in C:
        for k,x in enumerate(c["frasi"]):
            nn=f"{c['ep']}-{x['k']}"
            if nn not in FUORI: yield nn,c["ep"],c["frasi"],k,x
R={}
for p in (PA,PB):
    sq("delete from clone_dialogo"); R[p]={}
    for nn,ep,F,k,x in frasi():
        g=giro(telefono(storia(ep,F,k)[-40:],x["t"],TUTTO,nome=k==0 or bool(re.search(r"\bJ(?:arvis)?\b",x["f"])),copione=[K[nn]["r"]],modo=True),p); z=next(z for z in g["richieste"] if z.get("stream"))
        R[p][nn]=(x["f"],utente(g),json.dumps(z["system"],ensure_ascii=False),json.dumps(z["messages"][:-1],ensure_ascii=False))
d=[n for n in R[PA] if R[PA][n]!=R[PB][n]]; print("frasi",len(R[PA]),"| cambiano",len(d),"| istruzioni diverse",sum(R[PA][n][2]!=R[PB][n][2] for n in d),"| messaggi di prima diversi",sum(R[PA][n][3]!=R[PB][n][3] for n in d),"| caratteri accanto alla frase:",*[round(sum(len(R[p][n][1]) for n in R[p])/len(R[p])) for p in (PA,PB)])
for n in d if MOSTRA else []:
    a,b=R[PA][n][1].split("\n"),R[PB][n][1].split("\n"); print("\n##",n,R[PA][n][0][:140].replace("\n"," "))
    for l in difflib.unified_diff(a,b,lineterm="",n=0):
        if l[:2] in("--","++","@@"): continue
        print("  ",l[:420])
