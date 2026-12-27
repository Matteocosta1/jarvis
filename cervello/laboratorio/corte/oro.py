# mie etichette: a quali frasi servirebbe davvero ciascuna scheda (scritte prima di guardare gli scatti, 27 dic)
import json
ORO={"S14":[26,49,63,76,93,94,95,98,99,103,104,105,107,108,146,147,148,149,151,160,284,286,292,293],"S22":[217,231,233,242,243],"S7":[39,42,43,44,133,211,212,213],
"S19":[46,50,111,135,154,159,171,172,181,182,183,184,188],"S25":[7,92,294],"S11":[6],"S16":[281],"S18":[145],"S23":[59,69,195,237,247],"S15":[136],"S4":[86,96,148,149,168,169,187,189,217,231,233,287,289,290],
"S9":[170,189,201,202,205,206,288],"S5":[262],"S20":[216],"S2":[13,14,55,85,182,183,219,220,222,224,230,232,248,249,253],"S26":[78,199,283],"S27":[199],"S10":[102]}
# schede che nella vita vera scattano da una nota o da un allegato, non dalla frase: foto allegate (93-95, 284), chat allegata (173)
for _k in ("S2","S4","S5"): ORO.pop(_k,None)   # ora sempre nella base
X=json.load(open('/home/claude/lab/corte/scatti.json')); N={l.split(" ",1)[0]:l.split(" ",1)[1].split(" |")[0].lower() for l in open('/home/claude/lab/corte/schede.md') if l.startswith("S") and " | " in l}
FOTO={93,94,95,284}
tg=tm=tp=0
for s in N:
    g=set(ORO.get(s,[])); f={i for i,x in enumerate(X) if s in x["s"]}
    if s=="S14": f|=FOTO
    if not g and not f: continue
    tg+=len(g); tm+=len(g-f); tp+=len(f-g)
    print(f"{N[s]:26s} servono {len(g):3d} scattate {len(g&f):3d} | in più {len(f-g):3d} | mancate:",[(i,X[i]["f"][:60]) for i in sorted(g-f)])
print("servono",tg,"mancate",tm,"in più",tp)
