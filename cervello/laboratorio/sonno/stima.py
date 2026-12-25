# con la memoria K volte più grande: quante volte arriva davanti la risposta? Solo ricordi veri: per ogni domanda si conta quanto spesso una conversazione
# (o un appunto) vera qualsiasi batterebbe quella giusta, e si moltiplica (Poisson), come in crescita/stima_vera.py
from dati_sonno import *
from math import exp, factorial
def code(S,T):   # voti standardizzati dei ricordi sbagliati, tutti insieme
    z=[]
    for r in range(len(S)):
        ok=~T[r]; z.append((S[r][ok]-S[r][ok].mean())/S[r][ok].std())
    return np.sort(np.concatenate(z))
def prob(S,T,K,k,z):   # per ogni domanda: probabilità che il migliore dei giusti stia nei primi k (0 se non c'è)
    out=[]
    for r in range(len(S)):
        if not T[r].any(): out.append(0.); continue
        ok=~T[r]; x=S[r][T[r]].max(); a=(x-S[r][ok].mean())/S[r][ok].std(); b=int((S[r][ok]>x).sum())
        p=(len(z)-np.searchsorted(z,a,side="right")+.5)/(len(z)+1); l=(K-1)*S.shape[1]*p
        out.append(sum(exp(-l)*l**j/factorial(j) for j in range(0,k-b)) if b<k else 0.)
    return np.array(out)
SC=VQ@VC.T; TC=np.array([[i==d["ep"] for i in IC] for d in D])
SA=VQ@VA.T; TA=np.array([[EA[i]==d["ep"] and giusto(d,A[i][2]) for i in range(len(A))] for d in D]); TK=np.array([[EA[i]==d["ep"] for i in range(len(A))] for d in D])
if __name__=="__main__":
    zc,za,zk=code(SC,TC),code(SA,TA),code(SA,TK); n=len(D)
    print(f"{'':58}"+"".join(f"{'x'+str(K):>8}" for K in (1,3,10)))
    def riga(nome,f): print(f"{nome:58}"+"".join(f"{f(K):8.1f}" for K in (1,3,10)))
    riga("conversazione giusta nelle prime 2 (com'è ora)",lambda K:prob(SC,TC,K,2,zc).sum())
    riga("conversazione giusta nelle prime 3",lambda K:prob(SC,TC,K,3,zc).sum())
    for k in (5,8,12): riga(f"appunto con la risposta nei primi {k}",lambda K:prob(SA,TA,K,k,za).sum())
    for k in (1,3,5): riga(f"appunto qualsiasi della conversazione giusta nei primi {k}",lambda K:prob(SA,TK,K,k,zk).sum())
    for k in (5,8,12):
        riga(f"conversazione nelle prime 2 OPPURE appunto nei primi {k}",lambda K:(1-(1-prob(SC,TC,K,2,zc))*(1-prob(SA,TA,K,k,za))).sum())
