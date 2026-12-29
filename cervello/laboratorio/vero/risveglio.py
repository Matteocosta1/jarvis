# Quanto pesa la prima frase dopo un'accensione, nel laboratorio (database locale: si vede il lavoro del processore, non la rete). Zero dollari
import sys,json,subprocess,time,os; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/talamo','/home/claude/lab/dialogo']
from telefono import *; import urllib.request
X=json.load(open('/home/claude/lab/gen/tutto30.json')); porta=9007
def accendi(f):
    subprocess.run("pkill -f 'deno run.*risveglio_prova.ts'",shell=True); time.sleep(1); subprocess.run(["cp",f,"risveglio_prova.ts"]); subprocess.Popen("nohup ./cervello.sh risveglio_prova.ts %d > run/risveglio.log 2>&1 &"%porta,shell=True)
    for _ in range(60):
        time.sleep(.5)
        if "Listening" in open("run/risveglio.log").read(): return
def turno(x,o):
    c=telefono(x["messaggi"],x["adesso"],o,nome=x.get("nome",False),mente=x.get("mente") if o.get("mente") else None,secco=True,posto=False,passato=False); c.setdefault("banco_prova",{})["tempi"]=True
    r=chiedi(c,porta); return r["ms"]
if __name__=="__main__":
    f=sys.argv[1] if len(sys.argv)>1 else "clone_new.ts"
    for nome,o in (("tutto",TUTTO),("base",SPENTO)):
        for giro_ in range(3):
            accendi(f); L=[turno(X[k],o)["claude"][0] for k in (4,4,5,6,7,4)]; print(nome,"prima",L[0],"| seconda, stessa frase",L[1],"| poi",L[2:],flush=True)
    subprocess.run("pkill -f 'deno run.*risveglio_prova.ts'",shell=True)
