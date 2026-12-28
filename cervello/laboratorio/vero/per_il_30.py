# gen/tutto30.json com'è davvero: le stesse 30 frasi mai votate, ma con tutta la conversazione di prima (le sue battute e quelle di JARVIS) e con quello che la mente saprebbe in quel momento, preso dal giro realistico
import sys,json; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/run']
from sq import sq; from copione import K
P=json.load(open('/home/claude/lab/gen/tutto30_prima.json')); C={c["ep"]:c for c in json.load(open('/home/claude/lab/vero/conversazioni.json'))}
R=[(int(c.timestamp()*1000),o,d) for c,o,d in sq("select creato, organo, dati from clone_dialogo order by creato, id")]
def mente(q): return [{**d,"minuti":round((q-t)/60000,1)} for t,o,d in R if t<q and ((o=="mente" and q-t<72*3600_000) or o=="dopamina")]
def fai(P,con_mente=True):
    T=[]
    for x in P:
        ep,k=map(int,x["n"].split("-")); F=C[ep]["frasi"]; i=next(j for j,z in enumerate(F) if z["k"]==k); st=[]
        for z in F[:i]:
            st.append({"role":"user","content":z["f"],"quando":z["t"]}); r=K.get(f"{ep}-{z['k']}")
            if r: st.append({"role":"assistant","content":r["r"],"quando":z["t"]+6000})
        q=F[i]["t"]; st.append({"role":"user","content":F[i]["f"],"quando":q}); T.append({"n":x["n"],"adesso":q,"messaggi":st,**({"mente":mente(q)} if con_mente else {}),"nome":i==0})
    return T
if __name__=="__main__":
    T=fai(P); json.dump(T,open('/home/claude/lab/gen/tutto30.json','w'),ensure_ascii=False)
    json.dump(fai(json.load(open('/home/claude/lab/gen/giro2.json')),False),open('/home/claude/lab/gen/giro2_vero.json','w'),ensure_ascii=False)
    print("frasi",len(T),"| battute prima",[len(x["messaggi"])-1 for x in T],"| risposte di JARVIS piene",sum(m["role"]=="assistant" and bool(m["content"]) for x in T for m in x["messaggi"]),"| righe di mente",[len(x["mente"]) for x in T])
