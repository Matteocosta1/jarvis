# l'appunto come chiave della conversazione (indice dell'ippocampo): voto della conversazione = miscuglio fra il suo e quello del suo appunto migliore
from stima import *
sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab')
from domande import E
G=lambda e,t: any(re.search(k,norm(t)) for k in e["chiavi"]); EE=[e for e in E if e["chiavi"] and any(G(e,c[1]) for c in C)]
VE=np.array([QT[norm(e["domanda"])] for e in EE]); TCe=np.array([[G(e,c[1]) for c in C] for e in EE])
def chiave(VX):   # per ogni domanda e conversazione, il voto del suo appunto migliore (se non ne ha: quello della conversazione)
    S=VX@VA.T; Z=VX@VC.T; M=np.full(Z.shape,-1.)
    for j,i in enumerate(IC):
        m=EA==i
        if m.any(): M[:,j]=S[:,m].max(1)
    return Z,M
def tab(nome,VX,T,righe):
    Z,M=chiave(VX); ha=M>-1; print(nome,len(T),"domande"); print(f"{'':44}"+"".join(f"{'x'+str(K)+' pr2':>9}{'pr3':>6}" for K in (1,3,10)))
    for et,f in righe:
        S=np.where(ha,f(Z,M),Z); z=code(S,T); print(f"{et:44}"+"".join(f"{prob(S,T,K,2,z).sum():9.1f}{prob(S,T,K,3,z).sum():6.1f}" for K in (1,3,10)))
righe=[("solo la conversazione",lambda Z,M:Z),("il migliore dei due",lambda Z,M:np.maximum(Z,M)),("il migliore, appunto −0,02",lambda Z,M:np.maximum(Z,M-.02)),("il migliore, appunto −0,04",lambda Z,M:np.maximum(Z,M-.04)),
 ("metà e metà",lambda Z,M:.5*Z+.5*M),("un terzo appunto",lambda Z,M:.67*Z+.33*M),("due terzi appunto",lambda Z,M:.33*Z+.67*M)]
rng=np.random.default_rng(1); o=rng.permutation(len(D)); A1,B1=np.sort(o[:43]),np.sort(o[43:])
tab("MIE DOMANDE, prima metà (per scegliere)",VQ[A1],TC[A1],righe); tab("MIE DOMANDE, seconda metà (per controllare)",VQ[B1],TC[B1],righe); tab("ESAME, solo totali",VE,TCe,righe)
