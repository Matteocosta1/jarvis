import json,re,collections,sys
for f in sys.argv[1:]:
    D=json.load(open(f))["frasi"]
    for nome,cond in (("vere",lambda q:q[0] not in "pv"),("prove",lambda q:q[0]=="p"),("vivo",lambda q:q[0]=="v")):
        n=collections.Counter()
        for q,x in D.items():
            if not cond(q): continue
            m=re.search(r"\[Memoria:\n([\s\S]*?)\]\n",x["davanti"]+"\n"); L=[l for l in (m.group(1).split("\n") if m else []) if l.startswith("- ")]
            conv=re.findall(r"\[Conversazioni precedenti: ([\s\S]*?)\]\n",x["davanti"]+"\n"); V=[v for c in conv for v in re.split(r" · (?=\((?:oggi|ieri|\d|[a-z]{3} \d))",c)]
            n["frasi"]+=1; n["righe"]+=len(L); n["vecchie"]+=sum(not re.match(r"\((?:oggi|ieri)",v) for v in V); n["recenti"]+=sum(bool(re.match(r"\((?:oggi|ieri)",v)) for v in V); n["riservate"]+=x["davanti"].count("[Riservato"); n["car"]+=len(x["davanti"])
        n["car a frase"]=round(n.pop("car")/max(1,n["frasi"])); print(f.split("/")[-1],nome,dict(n))
