# pesca a caso una frase per conversazione: su quella (e non sugli appunti) si scrive la domanda di prova
import json, re, random
C=json.load(open('/home/claude/lab/sonno/conversazioni.json')); rng=random.Random(20261225); out=[]
for c in C:
    t=c["testo"]
    if t.count(" · ")>=3: continue          # frasi grezze del microfono: non sono un riassunto
    f=[x.strip() for x in re.split(r'(?<=[.!?])\s+(?=[A-ZÈÀÉ«"(])',t) if len(x.strip())>=45]
    if f: out.append({"id":c["id"],"quando":c["quando"],"frase":rng.choice(f),"quante":len(f)})
json.dump(out,open('/home/claude/lab/sonno/frasi_pescate.json','w'),ensure_ascii=False,indent=0)
print(len(out))
for x in out: print(f"{x['id']}|{x['quando'][5:10]}|{x['frase']}")
