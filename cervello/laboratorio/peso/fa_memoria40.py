# Le 40 domande della prova della memoria con risposte vere (2 gen 2027): risposta nota, a discorso iniziato. NON stampa le domande.
# Esame: solo la metà aperta (la chiusa resta chiusa). Il resto è lo stesso sorteggio della proposta (seme 20270102).
import sys,os,json,random; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']
os.environ['GIORNI_DOPO']='0'; os.environ['PORTA']='9005'
import batteria as B, voto as V, cambi_frasi as CF
B.F=[]; L=[]
B.ThreadPoolExecutor=lambda n: __import__('concurrent.futures',fromlist=['x']).ThreadPoolExecutor(1)
B.testo=lambda modo,b,u: (L.append((b,u)) or ("","")); B.fa("JARVIS",{}); SEZ=B.fa.sezioni; CH=[z.chiavi for z in B.fa.lunghi]; assert len(SEZ)==len(L)==487
EK=[e for e in B.E if e["chiavi"]]; C=B.C; iC=[i for i,z in enumerate(SEZ) if z=="cambiate"]; iS=[i for i,z in enumerate(SEZ) if z=="seguiti"]; iT=[i for i,z in enumerate(SEZ) if z=="storpiati"]; iK=[i for i,z in enumerate(SEZ) if z=="cambio"]; iD=[i for i,z in enumerate(SEZ) if z=="conv dopo"]
R=random.Random(20270102); QUANTE={"esame dopo":20,"conv dopo":8,"seguiti":4,"storpiati":4,"cambio":2,"cambiate":2}; I=[]
for s,n in QUANTE.items():
    x=sorted(R.sample([i for i,z in enumerate(SEZ) if z==s],n)); I+=[] if s=="esame dopo" else x
AP=[i for i,z in enumerate(SEZ) if z=="esame dopo" and EK[i//2]["meta"]=="aperta"]; assert len(AP)==40
I+=sorted(random.Random(20270102).sample(AP,20)); random.Random(20270103).shuffle(I); assert len(set(I))==40
out=[]; sche=[]
for k,i in enumerate(I):
    b,u=L[i]; s=SEZ[i]; x={"n":f"m{k+1}-0","adesso":b["adesso"],"messaggi":b["messaggi"],"mente":[],"nome":True}; c={"n":x["n"],"sezione":s,"chiavi":list(CH[i]),"minimo":1,"vecchie":None}
    assert x["messaggi"][-1]["content"]==u and x["messaggi"][-1]["role"]=="user"
    if s=="esame dopo": e=EK[i//2]; assert e["domanda"]==u and e["meta"]=="aperta"; c.update(esame=e["n"],minimo=e["minimo"],risposta=e["risposta"],tipo=e["tipo"])
    if s=="cambiate": c["vecchie"]=C[iC.index(i)][3].split(";;")
    if len(x["messaggi"])==1: x["messaggi"]=B.MUS(x["adesso"],15)+x["messaggi"]      # tutte a discorso iniziato: le sei che erano la prima frase prendono lo stesso scambio di prima delle altre
    out.append(x); sche.append(c)
json.dump(out,open('/home/claude/lab/gen/memoria40.json','w'),ensure_ascii=False); json.dump(sche,open('/home/claude/lab/chiavi/memoria40.json','w'),ensure_ascii=False)
from collections import Counter; print(Counter(c["sezione"] for c in sche)); print("tipi dell'esame (aperta)",Counter(c.get("tipo") for c in sche if c.get("tipo"))); print("ordine",[c["sezione"][:6] for c in sche])
print("quando",Counter(__import__('datetime').datetime.fromtimestamp(x["adesso"]/1000,__import__('zoneinfo').ZoneInfo("Europe/Rome")).strftime("%d/%m %H:%M") for x in out),"| battute prima della domanda",Counter(len(x["messaggi"])-1 for x in out))
