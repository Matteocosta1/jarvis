# le etichette delle righe che escono sulle 45 frasi vere: quali c'entrano davvero con quello che dice (lette una per una il 25 dic, sera). Solo numeri: il testo resta in run/righe45.json
import json
from soglie import RIL   # le etichette degli appunti di stamattina (più larghe: restano quelle)
SI={0:[0],1:[0,4],3:[0,7],5:[1],6:[1,5,7],7:[1,4,8,13],8:[5],9:[1,10,14,27,28],11:[0,1],12:[1,2,4],14:[0,1,3,6],15:[2,3,5,6],16:[0,1,4],17:[2,3,5,6,7,8],20:[1,4,5],23:[1],24:[2,3],25:[0,1,2,7,12],26:[0,1,3],27:[0,1],32:[1,2,8,9,11,12],34:[1],35:[0],36:[0],41:[11,12,13]}
REGOLE={3:[1],10:[4],37:[2]}   # regole di dialogo che lì servono davvero
def etichette():
    R=json.load(open('/home/claude/lab/run/righe45_base.json')); E={}
    for x in R:
        for k,r in enumerate(x["righe"]):
            t=r
            if r.startswith("(nessun ricordo forte"): v="avviso"
            else:
                v=1 if k in SI.get(x["i"],[]) else (2 if k in REGOLE.get(x["i"],[]) else 0)
                if r.startswith("(dalla conversazione") or r.startswith("(poi,"):
                    corpo=r.split(") ",1)[1]; e=next((RIL[c] for c in RIL if c[0]==x["i"] and corpo[:60]==c[1][:60]),None)
                    if e==1: v=1
            E[(x["i"],r[:90])]=v
    return E
if __name__=="__main__":
    import collections; E=etichette(); print(collections.Counter(str(v) for v in E.values()), len(E))
