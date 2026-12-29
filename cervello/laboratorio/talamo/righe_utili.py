# fra i ricordi davanti a Claude, quanti hanno la risposta e quanti no, e in che posto sta quello giusto. Solo numeri, gratis:  righe_utili.py porta [modo]
import sys,os,re,collections; A=sys.argv[1:] or ['9005']; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']
import batteria as B; from misura import norm
os.environ['PORTA']=A[0]; B.F=[]
TIT=re.compile(r"^\((?:oggi|ieri|\d+ giorni fa|\w{3} \d|\d{1,2} \w{3})[^()]{0,90}\) ")
def voci(mem):
    o=[]
    for b in re.split(r"\n(?=\[)",mem):
        m=re.match(r"\[([^:\]]{1,90})[^:]*: ?\n?([\s\S]*)\]\s*$",b.strip())
        if not m: continue
        nome,c=re.split(r"[,(]",m[1])[0].strip()[:30],m[2]
        if re.search(r"^- ",c.strip()): o+=[(nome,x) for x in re.split(r"\n- ","\n"+c.strip())[1:]]
        else:
            v=[]
            for x in c.split(" · "):
                if not v or TIT.match(x+" "): v.append(x)
                else: v[-1]+=" · "+x
            o+=[(nome,x) for x in v]
    return o
if __name__=="__main__":
    B.fa(A[1] if len(A)>1 else "tutto+cmzdt",{}); n=collections.Counter(); q=collections.Counter(); posto=collections.Counter(); car=collections.Counter(); quante=[]; soli=0
    for ok,x in zip(B.fa.ultimo,B.fa.lunghi):
        V=voci(x.mem); buone=[any(re.search(k,norm(t)) or re.search(k,norm(t).lower()) for k in x.chiavi) for _,t in V]; quante.append(len(V))
        for (nome,t),b in zip(V,buone): n[nome]+=1; q[nome]+=b; car[nome]+=len(t)
        if ok: k=next((i for i,b in enumerate(buone) if b),None); posto["fuori dai ricordi" if k is None else k+1]+=1
    print("domande",len(quante),"con risposta",sum(B.fa.ultimo),"| ricordi a domanda: media",round(sum(quante)/len(quante),2),"distribuzione",sorted(collections.Counter(quante).items()))
    for k,v in n.most_common(): print(f"   {k:30s} righe {v:5d} | con la risposta {q[k]:4d} ({100*q[k]/v:.0f} %) | caratteri a domanda {car[k]/len(quante):.0f}")
    print("in che posto sta il primo ricordo giusto:",sorted(posto.items(),key=lambda z:(str(type(z[0])),z[0])))
