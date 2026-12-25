# prova su frasi vere MAI usate: vengono dalle conversazioni rimaste grezze (la voce com'è arrivata). Scelte a caso, seme fisso, congelate prima di guardare qualsiasi risultato.
# Uso: frasi_nuove.py scegli | mancanti        (le frasi restano in dialogo/frasi_nuove.json, solo laboratorio)
import sys,re,json,random,hashlib; sys.path[:0]=['/home/claude/lab/run','/home/claude/lab']; from sq import sq; from chiedi import chiedi
F='/home/claude/lab/dialogo/frasi_nuove.json'; O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True}
n=lambda t: re.sub(r"[^\w ]+"," ",t.lower()).split()
if sys.argv[1]=="scegli":
    usate={" ".join(n(f["corpo"]["messaggi"][-1]["content"])) for f in json.load(open('/home/claude/lab/dati/frasi45.json'))}; tutte=[]
    for i,a,t in sq("select id, inizio, riassunto from clone_episodi where riassunto like '% · % · % · %' order by id"):
        f=[x.strip() for x in t.split(" · ")]
        for k,x in enumerate(f):
            w=n(x)
            if len(w)<3 or " ".join(w) in usate or re.search(r"https?://|stima i valori|Mandi una foto|di cosa si parla",x): continue
            usate.add(" ".join(w)); q=int(a.timestamp()*1000)+k*20000; m=([{"role":"user","content":f[k-1],"quando":q-20000},{"role":"assistant","content":"","quando":q-12000}] if k else [])+[{"role":"user","content":x,"quando":q}]
            tutte.append({"ep":i,"k":k,"messaggi":m,"adesso":q})
    random.seed(20261226); s=sorted(random.sample(tutte,90),key=lambda x:(x["ep"],x["k"])); json.dump(s,open(F,"w"),ensure_ascii=False); print("frasi adatte",len(tutte),"scelte",len(s),"impronta",hashlib.sha256(open(F,"rb").read()).hexdigest()[:16])
else:
    s=json.load(open(F)); manc={}
    for x in s:
        for org in (O,{**O,"cancello":True,"modo":True}):
            r=chiedi({"solo_banco":True,"adesso":x["adesso"],"al_passato":True,"messaggi":x["messaggi"],"organi":org},9001)
            for m in (r.get("mancanti") or []): manc[m["testo"]]=m["tipo"]
    json.dump(sorted(manc),open('/home/claude/lab/dialogo/vettori_da_fare.json','w'),ensure_ascii=False); print("vettori da fare",len(manc),set(manc.values()))
