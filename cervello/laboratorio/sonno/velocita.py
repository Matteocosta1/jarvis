# quanto ci mette a preparare una richiesta: JARVIS com'è, banco, clone completo (45 frasi vere, vettori già salvati: il viaggio fino a Google è uguale per tutti e qui non c'è)
import sys, json, time, statistics as st; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/sonno'); from chiedi import chiedi
F=json.load(open('/home/claude/lab/dati/frasi45.json')); O={"JARVIS":(9001,{"banco":False}),"banco":(9001,{"banco":True}),"completo":(9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True})}
R={m:[] for m in O}
for giro in range(3):
    for f in F:
        c=f["corpo"]
        for m,(p,o) in O.items():
            t=time.time(); r=chiedi({"a_secco":True,"adesso":c["prova_quando"],"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":c["messaggi"]},p); assert r.get("richieste"); R[m].append((time.time()-t)*1000)
for m,x in R.items(): x.sort(); print(f"{m:10} mediana {st.median(x):.0f} ms, 9 volte su 10 sotto {x[int(.9*len(x))]:.0f}, peggiore {x[-1]:.0f}")
