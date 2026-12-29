# se si tenessero solo i primi m ricordi e le prime c conversazioni, quante risposte si perderebbero? Conto offline sui blocchi veri della batteria, gratis
import sys; P=(sys.argv[1:] or ['9005'])[0]; sys.argv=['x',P]
from righe_utili import *
os.environ['PORTA']=P; B.fa("tutto+cmzdt",{}); D=[]
for ok,x,s in zip(B.fa.ultimo,B.fa.lunghi,B.fa.sezioni):
    V=voci(x.mem); g=lambda t:any(re.search(k,norm(t)) or re.search(k,norm(t).lower()) for k in x.chiavi); M=[g(t) for n,t in V if n=="Memoria"]; C=[g(t) for n,t in V if n!="Memoria"]; lm=[len(t) for n,t in V if n=="Memoria"]; lc=[len(t) for n,t in V if n!="Memoria"]
    D.append((ok,M,C,lm,lc,s))
pos=lambda L: next((i+1 for i,b in enumerate(L) if b),None)
print("posto della risposta fra i ricordi:",sorted(collections.Counter(pos(M) for ok,M,*_ in D if ok and pos(M)).items())); print("posto della risposta fra le conversazioni:",sorted(collections.Counter(pos(C) for ok,M,C,*_ in D if ok and pos(C)).items()))
print("solo nei ricordi",sum(1 for ok,M,C,*_ in D if ok and any(M) and not any(C)),"| solo nelle conversazioni",sum(1 for ok,M,C,*_ in D if ok and any(C) and not any(M)),"| in tutte e due",sum(1 for ok,M,C,*_ in D if ok and any(C) and any(M)))
for m in (3,4,5,6,8,10,99):
    print(f"primi {m:2d} ricordi:"," | ".join(f"{c if c<99 else 'tutte'} conv: −{sum(1 for ok,M,C,*_ in D if ok and (any(M) or any(C)) and not (any(M[:m]) or any(C[:c])))} risposte, {sum(sum(lm[:m])+sum(lc[:c]) for *_,lm,lc,_ in D)/len(D):.0f} car." for c in (1,2,3,99)))
