# organo 12: dopo quanto tempo torna su una cosa? La curva della dimenticanza sui dati veri (il metodo di Anderson e Schooler 1991: bisogno per ricordo, diviso quanti ricordi di quell'età c'erano)
import sys,json,numpy as np; sys.path[:0]=['/home/claude/lab/run','/home/claude/lab/sonno']; from sq import sq
E=sq("select id,inizio,fine,vettore_g::text,riassunto from clone_episodi where id>0 and id<1000000 and not banale and vettore_g is not null order by inizio")
A=sq("select n.id,n.episodio,n.quando,v.vettore::text,n.peso,n.testo from clone_notte n join clone_vettori v on v.impronta=n.impronta_riga where n.stato='valido' and n.episodio between 1 and 999999 order by n.id")
F=sq("select id,creata,vettore_g::text,categoria,fatto from clone_memoria where id>0 and id<1000000 and vettore_g is not null and categoria<>'jarvis'")
V=lambda L,k: (lambda M: M/np.linalg.norm(M,axis=1,keepdims=True))(np.array([json.loads(x[k]) for x in L]))
VE,VA,VF=V(E,3),V(A,3),V(F,2); g=lambda a,b:(a-b).total_seconds()/86400
# somiglianza tolta la parte comune (come il cancello): appunto di un giorno ↔ appunti dei giorni prima
c=VA.mean(0); X=VA-c; X/=np.linalg.norm(X,axis=1,keepdims=True); cf=VF.mean(0); Y=VF-cf; Y/=np.linalg.norm(Y,axis=1,keepdims=True)
BIN=[0.25,1,2,4,7,11,16,24,45]
def curva(nuovi,vecchi,S,q_n,q_v,ep_n=None,ep_v=None,soglia=.45):
    tot=np.zeros(len(BIN)-1); si=np.zeros(len(BIN)-1)
    for i in range(len(nuovi)):
        for j in range(len(vecchi)):
            d=g(q_n[i],q_v[j])
            if d<BIN[0] or d>=BIN[-1] or (ep_n and ep_n[i]==ep_v[j]): continue
            b=np.searchsorted(BIN,d,side='right')-1; tot[b]+=1; si[b]+=S[i,j]>=soglia
    return si,tot
def stampa(nome,si,tot):
    p=si/np.maximum(tot,1); m=np.sqrt(np.array(BIN[:-1])*np.array(BIN[1:])); ok=(si>0); b,a=np.polyfit(np.log(m[ok]),np.log(p[ok]),1); print(nome); print("  età (giorni):",[f"{BIN[k]}-{BIN[k+1]}" for k in range(len(BIN)-1)]); print("  tornano su mille:",np.round(p*1000,1).tolist(),"| casi",si.astype(int).tolist()); print(f"  legge di potenza: bisogno ~ età^{b:.2f}"); return p
if __name__=="__main__":
    for s in (.40,.45,.50,.55): stampa(f"appunti ↔ appunti di giorni prima, somiglianza ≥{s}",*curva(A,A,X@X.T,[a[2] for a in A],[a[2] for a in A],[a[1] for a in A],[a[1] for a in A],s))
    XF=VA-cf; XF/=np.linalg.norm(XF,axis=1,keepdims=True); stampa("appunti ↔ fatti già in memoria, ≥0.45",*curva(A,F,XF@Y.T,[a[2] for a in A],[f[1] for f in F],soglia=.45))
