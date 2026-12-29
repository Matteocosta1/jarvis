# L'allerta col ripasso, nel laboratorio: quanto accorcia la prima frase dopo un'accensione, che non scriva niente e che non lasci tracce nella frase dopo (richiesta identica). Le due porte di fuori (Claude, Google) sono tolte dalla copia di prova
import sys,json,hashlib; sys.path[:0]=['/home/claude/lab/run']; from risveglio import *
s=open('clone_new.ts',encoding='utf-8').read(); a=', casa("https://api.anthropic.com/"), casa("https://generativelanguage.googleapis.com/")'; assert s.count(a)==1; open('risveglio_copia.ts','w',encoding='utf-8').write(s.replace(a,''))
conta=lambda: {t:sq(f"select count(*) from {t}")[0][0] for t in ("clone_dialogo","clone_consumi","clone_vettori","clone_modo","clone_notte","jarvis_consumi","jarvis_richieste","clone_memoria_uso","clone_giornata","clone_ricordi")}
def corpo(x,o):
    c=telefono(x["messaggi"],x["adesso"],o,nome=x.get("nome",False),mente=x.get("mente") if o.get("mente") else None,secco=True,posto=False,passato=False); c.setdefault("banco_prova",{})["tempi"]=True; return c
imp=lambda r: hashlib.md5(json.dumps([q for q in r["richieste"] if q.get("stream")],sort_keys=True).encode()).hexdigest()[:10]
senza={}
for nudge in (False,True):
    T=[]
    for g in range(4):
        accendi('risveglio_copia.ts'); prima=conta()
        if nudge: a=chiedi({"allerta":True,"aspetta":True,"organi":TUTTO},porta); assert conta()==prima,(prima,conta()); time.sleep(.3)
        x=X[(4,5,9,12)[g]]; r=chiedi(corpo(x,TUTTO),porta); T.append(r["ms"]["claude"][0]); k=x["n"]
        if nudge: assert imp(r)==senza[k],("richiesta diversa",k)
        else: senza[k]=imp(r)
    print("col ripasso" if nudge else "da solo",T,a if nudge else "",flush=True)
a=chiedi({"allerta":True,"aspetta":True,"organi":TUTTO},porta); print("subito dopo una frase, niente ripasso:",a)
T=[]
for g in range(4):      # la frase arriva mentre il ripasso è ancora in corso: aspetta il suo turno, e la richiesta è identica
    accendi('risveglio_copia.ts'); a=chiedi({"allerta":True,"organi":TUTTO},porta); assert a["freddo"] and "ms" not in a; time.sleep(.05); x=X[(4,5,9,12)[g]]; r=chiedi({"giri":[corpo(x,TUTTO)]},porta); r2=chiedi(corpo(x,TUTTO),porta); assert imp(r2)==senza[x["n"]]; T.append((r["attesa"],r["giri"][0]["ms"]["claude"][0],r["isola"]==a["isola"]))
print("mentre ripassa (attesa, preparazione, stessa copia)",T)
subprocess.run("pkill -f 'deno run.*risveglio_prova.ts'",shell=True)
