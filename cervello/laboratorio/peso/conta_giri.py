# conta_giri.py file base modo…: per ogni sezione le domande pronte, e contro la base chi ne guadagna e chi ne perde
import sys,json
from math import comb
R=json.load(open(sys.argv[1])); base=sys.argv[2]; M=sys.argv[3:]; S=R['sezioni']; o=list(dict.fromkeys(S))
def p(v,s): n=v+s; return sum(comb(n,k) for k in range(max(v,s),n+1))/2**n if n else 1.0
print("sezione".ljust(14),"n".rjust(4),*[m.rjust(12) for m in [base]+M])
for s in o+['TUTTE']:
    I=[i for i in range(len(S)) if s in (S[i],'TUTTE')]; print(s.ljust(14),str(len(I)).rjust(4),*[str(sum(R[m][i] for i in I)).rjust(12) for m in [base]+M])
for m in M:
    v=sum(R[m][i] and not R[base][i] for i in range(len(S))); q=sum(R[base][i] and not R[m][i] for i in range(len(S))); print(f"{m} contro {base}: +{v} −{q} (caso {p(v,q):.5f})")
