# quale frase conviene ripassare a vuoto: dopo un'accensione, il tempo della prima frase vera con ripassi diversi. Laboratorio, gratis
import sys; sys.path[:0]=['/home/claude/lab/run']; from risveglio import *
s=open('clone_new.ts',encoding='utf-8').read(); a=', casa("https://api.anthropic.com/"), casa("https://generativelanguage.googleapis.com/")'; b='content: "Cosa ho fatto due settimane fa?"'; assert s.count(a)==1 and s.count(b)==1
def corpo(x,o):
    c=telefono(x["messaggi"],x["adesso"],o,nome=x.get("nome",False),mente=x.get("mente") if o.get("mente") else None,secco=True,posto=False,passato=False); c.setdefault("banco_prova",{})["tempi"]=True; return c
for fr in ["Buongiorno, come stai","Cosa ho fatto due settimane fa?"]:
    open('risveglio_copia.ts','w',encoding='utf-8').write(s.replace(a,'').replace(b,'content: '+json.dumps(fr,ensure_ascii=False))); T=[];N=[]
    for g in range(6):
        accendi('risveglio_copia.ts'); r=chiedi({"allerta":True,"aspetta":True,"organi":TUTTO},porta); N.append(r["ms"]); time.sleep(.3); x=X[(4,5,9,12,17,22)[g]]; T.append(chiedi(corpo(x,TUTTO),porta)["ms"]["claude"][0])
    print(f"{fr:38s} ripasso {N} | prima frase dopo {T} media {sum(T)/len(T):.0f}",flush=True)
T=[]; [chiedi(corpo(X[k],TUTTO),porta) for k in (4,5,9,12,17,22)]; T=[chiedi(corpo(X[k],TUTTO),porta)["ms"]["claude"][0] for k in (4,5,9,12,17,22)]; print("a caldo",T,f"media {sum(T)/len(T):.0f}")
subprocess.run("pkill -f 'deno run.*risveglio_prova.ts'",shell=True)
