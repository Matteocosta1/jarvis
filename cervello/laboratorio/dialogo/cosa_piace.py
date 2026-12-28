# esplorativo: nelle coppie decise dei due giri, che cosa hanno in comune le risposte scelte. Tante domande su poche coppie: serve a fare ipotesi, non a dimostrarle
import re,json,math
R=[]
esito1=dict(l.split()[1:3] for l in open('run/voti24_risultato.txt') if re.match(r"\d+ \d+-",l)); ab1={x["n"]:x for x in json.load(open('chiavi/prova24_ab.json'))}
for b in re.split(r"\n### ",open('run/coppie24.txt').read())[1:]:
    n=b.split("\n")[0].strip(); g=dict(re.findall(r"^  ([AB]): (.*)$",b,re.M)); R.append((1,n,ab1[n],g,esito1[n]))
V={int(n):v for n,v in re.findall(r"(\d+) (\w)","1 P, 2 A, 3 B, 4 B, 5 A, 6 A, 7 P, 8 B, 9 B, 10 B, 11 A, 12 B, 13 B, 14 A, 15 B, 16 P, 17 P, 18 B, 19 P, 20 A, 21 A, 22 P, 23 A, 24 P")}
ab2=json.load(open('chiavi/giro2_ab.json')); t=open('run/coppie_giro2.txt').read()
for i,b in enumerate(re.split(r"\n?\*\*\d+\.\*\*",t)[1:],1):
    g={k:v for k,v in re.findall(r"^\*\*([AB])\*\* · (.*)$",b,re.M)}; x=ab2[i-1]; R.append((2,x["n"],x,g,x[V[i]] if V[i] in "AB" else "pari"))
def pul(s): return re.sub(r"\*?[\[(]\{?.*?(?:argomenti|: \{\}).*$","",s).strip()
F={"più lunga":lambda s:len(s.split()),"dice Sir":lambda s:"Sir" in s,"fa una domanda":lambda s:"?" in s,"propone o si offre":lambda s:bool(re.search(r"\b(se vuole|le cerco|mi mandi|controllo|guardo|gliel|le dico|mi dica)\b",s,re.I))}
def binom(k,n): return min(1,2*sum(math.comb(n,j) for j in range(max(k,n-k),n+1))/2**n) if n else 1
for giro in (1,2,0):
    P=[r for r in R if giro in(0,r[0])]; w=lambda m:[len(pul(r[3]["A" if r[2]["A"]==m else "B"]).split()) for r in P]
    print("giro",giro or "tutti","| parole medie clone %.1f JARVIS %.1f"%(sum(w("clone"))/len(P),sum(w("JARVIS"))/len(P)))
    for nome,f in F.items():
        k=n=0
        for r in P:
            if r[4]=="pari": continue
            v="A" if r[2]["A"]==r[4] else "B"; a,b=f(pul(r[3][v])),f(pul(r[3]["B" if v=="A" else "A"]))
            if a!=b: n+=1; k+=a>b
        print(f"   {nome:20s} la scelta è quella che ce l'ha: {k} su {n}  (per caso {binom(k,n):.2f})")
