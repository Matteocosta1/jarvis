# prepara gen/tutto30.json: le 22 frasi già scelte più 8 «come stai» veri, ognuna con quello che la mente avrebbe saputo in quel momento (le mie etichette e le reazioni, dal giro delle 295 frasi). Solo laboratorio
import sys,json,re; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run']
from sq import sq
M=json.load(open('/home/claude/lab/corte/momenti.json')); I={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
R=[(int(c.timestamp()*1000),o,d) for c,o,d in sq("select creato, organo, dati from clone_dialogo order by creato, id")]; print("righe",len(R))
def mente(q): return [{**d,"minuti":round((q-t)/60000,1)} for t,o,d in R if t<q and ((o=="mente" and q-t<72*3600_000) or o=="dopamina")]
# le risposte vere di JARVIS prima di quelle frasi stanno già nelle 22; per gli otto «come stai» si prende la frase da sola o con quella di prima
X=json.load(open('/home/claude/lab/gen/mente22.json')); P=[]
for i in (62,84,90,106,115,117,118,128):
    x=M[i]; q=I[x["ep"]]+x["k"]*45000; P.append({"n":f"{x['ep']}-{x['k']}","adesso":q,"messaggi":[{"role":"user","content":x["f"],"quando":q}]})
T=[{**x,"mente":mente(x["adesso"])} for x in X+P if x["n"] not in {y["n"] for y in X} or x in X]
json.dump(T,open('/home/claude/lab/gen/tutto30.json','w'),ensure_ascii=False); print("frasi",len(T),"righe di mente a frase",[len(x["mente"]) for x in T])
