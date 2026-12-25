# col sonno spento il clone nuovo deve dare le stesse righe della versione 23 pubblicata: 45 frasi vere, 120 domande dell'esame, 85 mie
import sys, json; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from chiedi import chiedi
from domande import E
from misura import corpo
fr=[{**{k:v for k,v in f["corpo"].items() if k=="messaggi"},"adesso":f["corpo"]["prova_quando"]} for f in json.load(open('/home/claude/lab/dati/frasi45.json'))]
es=[{k:v for k,v in corpo(e,True).items() if k in("messaggi","adesso","al_passato")} for e in E]
mie=[{"messaggi":[{"role":"user","content":d["domanda"]}],"adesso":1797800400000} for d in json.load(open('/home/claude/lab/sonno/domande.json'))]
for nome,L in (("frasi vere",fr),("esame",es),("mie",mie)):
    ug=0
    for b in L:
        x=chiedi({"solo_banco":True,**b},9001); y=chiedi({"solo_banco":True,**b},9005); assert "errore" not in x and "errore" not in y,(x.get("errore"),y.get("errore")); ug+=(x["righe"],x["episodi"])==(y["righe"],y["episodi"])
    print(f"{nome}: uguali {ug} su {len(L)}")
