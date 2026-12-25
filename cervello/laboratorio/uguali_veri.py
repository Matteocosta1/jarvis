# come uguali.py, ma coi vettori veri già salvati: il clone nuovo e quello vecchio (v17) devono scegliere gli stessi ricordi
import json
from chiedi import chiedi
frasi=json.load(open('dati/frasi45.json')); ug=0; div=[]; ricordi=ep=ris=0
for f in frasi:
    c={k:v for k,v in f["corpo"].items() if k!="fonte_memoria"}; n=chiedi({**c,"banco_regole":"9.4"},9001); v=chiedi(c,9002)
    assert n.get("valida"),(f["n"],n.get("mancanti"),n.get("errore"))
    ricordi+=len(n["righe"]); ep+=n["conti"]["banco_episodi"]; ris+=n["conti"]["banco_riserva"]+v["conti"]["banco_riserva"]
    if n["righe"]==v["righe"] and n["episodi"]==v["episodi"]: ug+=1
    else: div.append((f["n"],[x for x in n["righe"] if x not in v["righe"]][:3],[x for x in v["righe"] if x not in n["righe"]][:3]))
print(f"stessi ricordi: {ug} su {len(frasi)} | righe {ricordi}, conversazioni {ep}, riserva {ris}"); print(div[:5])
