# una riga per ogni scelta di manopole: rumore sulle 45 frasi vere E risposte sulle 487 domande. Uso: prova2.py '{"manopola":valore}' …   (cancello e regole accesi)
import os, sys, json; A=sys.argv[1:]; os.chdir('/home/claude/lab'); sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/dialogo','/home/claude/lab/sonno']
import batteria as B; import voto45 as W
MODO=os.environ.get("MODO","tutto+cm"); rif=None
if os.environ.get("RIF","1")=="1": RM=os.environ.get("RIFMODO","tutto"); B.fa(RM,{}); rif=B.fa.ultimo; print("riferimento",RM,sum(rif))
for a in A or ["{}"]:
    p=json.loads(a); s=W.gira({"cancello":"c" in MODO.split("+")[1],"modo":"m" in MODO.split("+")[1],**({"sonno":None,"seguito":False} if MODO.startswith("gratis") else {})},p); B.fa(MODO,p); u=B.fa.ultimo
    print(f"{sum(u):3} su {len(u)} (+{sum(x and not y for x,y in zip(u,rif)) if rif else '?'} −{sum(y and not x for x,y in zip(u,rif)) if rif else '?'}) | servono {s['utili']+s['regole']:2} no {s['rumori']:3} nuove {s['nuove']} | conv {s['conv']} sì {s['conv_si']} | car {(s['car']+s['car_conv'])/45:4.0f} | {a}",flush=True)
