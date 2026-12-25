# quanto rumore e quante risposte al variare della soglia degli appunti. Le etichette sulle 45 frasi vere sono mie: 1 = c'entra con quello che dice, 0 = no
import sys; sys.path.insert(0,'/home/claude/lab/sonno')
from precisione import *
from concurrent.futures import ThreadPoolExecutor
ET={0:"1",1:"11",2:"0000",3:"00",4:"000",5:"1",6:"10",7:"111111",8:"000",9:"11",10:"100000",11:"100",12:"11100",13:"0",14:"1",15:"011100",16:"1",17:"11",19:"0",20:"11",21:"0",22:"00",23:"0000",24:"000",25:"101",28:"00000000",32:"1111",33:"0",34:"000000",35:"000",36:"01",37:"00000",38:"000",39:"00000",40:"000",41:"111",42:"11",43:"00"}
V0=json.load(open('/home/claude/lab/sonno/precisione_vere.json')); RIL={}
for x in V0:
    for a,e in zip(x["appunti"],ET.get(x["n"],"")): RIL[(x["n"],a["testo"])]=int(e)
    assert len(x["appunti"])==len(ET.get(x["n"],"")),(x["n"],len(x["appunti"]))
if __name__=="__main__":
    si=[a["voto"] for x in V0 for a in x["appunti"] if RIL[(x["n"],a["testo"])]]; no=[a["voto"] for x in V0 for a in x["appunti"] if not RIL[(x["n"],a["testo"])]]
    print(f"appunti sulle 45 frasi vere: {len(si)+len(no)}, c'entrano {len(si)} ({len(si)/(len(si)+len(no)):.0%})")
    for t in (0.0,0.66,0.68,0.70,0.71,0.72,0.73,0.74,0.76): a,b=sum(v>=t for v in si),sum(v>=t for v in no); print(f"  voto ≥ {t:.2f}: tengono {a} buoni e {b} rumori | precisione {a/max(1,a+b):.0%}")
