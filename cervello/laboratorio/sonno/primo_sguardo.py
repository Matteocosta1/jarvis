# le 85 domande nuove: la conversazione giusta a che posto arriva? e l'appunto della stessa conversazione? (tutto con vettori veri, memoria di oggi)
from dati_sonno import *
print("conversazioni",len(C),"fatti",len(F),"appunti",len(A),"domande",len(D))
posC=[];posA=[];posA2=[];riga=[]
for d,v in zip(D,VQ):
    sc=VC@v; k=np.where(IC==d["ep"])[0]; posC.append(1+int((sc>sc[k].max()).sum()))
    sa=VA@v; g=[i for i in range(len(A)) if EA[i]==d["ep"] and giusto(d,A[i][2])]           # un appunto che contiene la risposta
    g2=[i for i in range(len(A)) if EA[i]==d["ep"]]                                           # un appunto qualsiasi della conversazione giusta (come chiave)
    posA.append(1+int((sa>sa[g].max()).sum()) if g else None); posA2.append(1+int((sa>sa[g2].max()).sum()) if g2 else None)
f=lambda P,n: sum(1 for p in P if p and p<=n)
print("risposta in un appunto:",sum(1 for p in posA if p),"su",len(D),"| conversazione con almeno un appunto:",sum(1 for p in posA2 if p))
for nome,P in (("conversazione giusta",posC),("appunto con la risposta",posA),("un appunto di quella conversazione",posA2)):
    print(f"{nome:36} prima {f(P,1):2} | prime 2 {f(P,2):2} | prime 3 {f(P,3):2} | prime 5 {f(P,5):2} | prime 12 {f(P,12):2} | prime 30 {f(P,30):2}")
