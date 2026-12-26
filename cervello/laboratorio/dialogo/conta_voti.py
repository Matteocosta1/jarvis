# conta i voti di Sir sulle coppie e SOLO ALLORA apre la busta. Uso: conta_voti.py GIRO "1 A, 2 P, 3 B, …" (P = pari, - = saltata)
import sys,json,re,math
giro,t=sys.argv[1],sys.argv[2]; V={int(n):v.upper() for n,v in re.findall(r"(\d+)\s*[:.]?\s*(A|B|P(?:ari)?|-)",t,re.I)}; V={n:v[0] for n,v in V.items()}
AB=json.load(open(f"/home/claude/lab/chiavi/{giro}_ab.json")); assert set(V)==set(range(1,len(AB)+1)),("mancano o avanzano voti",sorted(set(range(1,len(AB)+1))-set(V)),sorted(set(V)-set(range(1,len(AB)+1))))
import collections; c=collections.Counter(); righe=[]
for i,x in enumerate(AB,1): w=x[V[i]] if V[i] in "AB" else ("pari" if V[i]=="P" else "saltata"); c[w]+=1; righe.append((i,x["n"],w))
print(dict(c)); ver=sorted({AB[0]["A"],AB[0]["B"]}); a,b=c[ver[0]],c[ver[1]]; n=a+b; k=max(a,b); p=min(1,2*sum(math.comb(n,j) for j in range(k,n+1))/2**n) if n else 1
soglia=next(j for j in range(n//2,n+1) if 2*sum(math.comb(n,z) for z in range(j,n+1))/2**n<=.05) if n>5 else n
print(f"decise {n}: {ver[0]} {a}, {ver[1]} {b} | caso al {100*p:.1f} % | per la regola servirebbero {soglia} su {n}"); [print(*r) for r in righe]
f=f"/home/claude/lab/run/mie_etichette{'24' if giro=='prova24' else '8'}.json"; M=json.load(open(f))["voti"]; m=collections.Counter(x[M[x["n"]]] if M[x["n"]]!="P" else "pari" for x in AB); print("i miei, scritti prima:",dict(m),"| d'accordo con lui",sum((V[i][0])==M[x["n"]] for i,x in enumerate(AB,1)),"su",len(AB))
