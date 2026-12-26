# secondo giro: conta i voti, apre la busta e applica la regola scritta il 26 dicembre (run/regola_giro2.json) al totale dei due giri. Uso: conta_due_giri.py "1 A, 2 P, …"
import sys,json,re,math,collections
V={int(n):v.upper()[0] for n,v in re.findall(r"(\d+)\s*[:.]?\s*(A|B|P(?:ari)?|-)",sys.argv[1],re.I)}; AB=json.load(open('/home/claude/lab/chiavi/giro2_ab.json')); assert set(V)==set(range(1,len(AB)+1)),"mancano voti"
R=json.load(open('/home/claude/lab/run/regola_giro2.json')); c=collections.Counter(x[V[i]] if V[i] in "AB" else "pari" for i,x in enumerate(AB,1)); [print(i,x["n"],x[V[i]] if V[i] in "AB" else "pari") for i,x in enumerate(AB,1)]
p=R["primo_giro"]; a,b=c["clone"]+p["clone"],c["JARVIS"]+p["JARVIS"]; D=a+b; s=R["soglie_totale"][str(D)]; caso=2*sum(math.comb(D,j) for j in range(max(a,b),D+1))/2**D
print("secondo giro:",dict(c)); print(f"in tutto: clone {a}, JARVIS {b}, pari {c['pari']+p['pari']} | ne servono {s} su {D} → {'PASSA il clone' if a>=s else 'PASSA JARVIS' if b>=s else 'non dimostrato'} | per caso {100*min(1,caso):.1f} %")
