import json,re,sys; sys.path[:0]=['/home/claude/lab','/home/claude/lab/sonno','/home/claude/lab/esame','/home/claude/lab/dialogo']
from etichette import etichette
E=etichette(); R=json.load(open('/home/claude/lab/run/righe45.json'))
righe=[]
for x in R:
    C={c["testo"].rstrip("…")[:55]:c for c in x["candidati"] if c["tipo"]!="episodio"}
    for k,r in enumerate(x["righe"]):
        if r.startswith("(nessun") : continue
        t=r.split(") ",1)[1]; nota=r.startswith("(dalla conv") or r.startswith("(poi,")
        c=None if nota else next((c for p,c in C.items() if t.startswith(p)),None)
        righe.append(dict(i=x["i"],r=r,nota=nota,v=E.get((x["i"],r[:90])),c=c,pos=k))
if __name__=="__main__":
    F=[a for a in righe if not a["nota"]]; print("fatti mostrati",len(F),"senza candidato",sum(a["c"] is None for a in F),"| c'entrano",sum(a["v"]==1 for a in F),"| regole utili",sum(a["v"]==2 for a in F))
    N=[a for a in righe if a["nota"]]; print("appunti",len(N),"c'entrano",sum(a["v"]==1 for a in N))
    F=[a for a in F if a["c"]]
    reg=lambda a: a["c"]["cat"]=="preferenze" and "JARVIS" in a["r"]
    print("regole su JARVIS fra i fatti mostrati:",sum(map(reg,F)),"di cui utili",sum(reg(a) and a["v"]>0 for a in F))
    G=[a for a in F if not reg(a)]
    for t in (0.55,0.58,0.60,0.62,0.64,0.65,0.66,0.67,0.68,0.69,0.70,0.72):
        print(f"sem0 ≥ {t:.2f}: buoni {sum(a['v']==1 and a['c']['sem0']>=t for a in G)} su {sum(a['v']==1 for a in G)} · rumori {sum(a['v']==0 and a['c']['sem0']>=t for a in G)} su {sum(a['v']==0 for a in G)}")
