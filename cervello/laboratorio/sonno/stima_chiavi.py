# la conversazione giusta fra le prime 3, quando a richiamarla sono anche gli appunti e le sue frasi: solo ricordi veri, con la memoria 1, 3 e 10 volte più grande. Dell'esame solo totali
from stima import *
P=sq("select p.id_episodio, p.n, p.testo, v.vettore::text from clone_pezzi p join clone_vettori v on v.impronta=clone_impronta_riga(p.testo) join clone_episodi e on e.id=p.id_episodio and not e.banale and e.riservato is null order by 1,2"); VP=V([r[3] for r in P]); EP=np.array([r[0] for r in P])
def per_conv(S,E): return np.stack([S[:,E==i].max(1) if (E==i).any() else np.full(len(S),-1.) for i in IC],1)
def tavola(nome,VQ,TC,TA):
    SC=VQ@VC.T; A1=per_conv(VQ@VA.T,EA)-.02; P1=per_conv(VQ@VP.T,EP)-.02; za=code(VQ@VA.T,TA)
    print(f"\n{nome} ({len(VQ)}): la conversazione giusta fra le prime 3"); print(f"{'':58}"+"".join(f"{'x'+str(K):>8}" for K in (1,3,10)))
    M={"dal suo riassunto intero":SC,"… o dagli appunti":np.maximum(SC,A1),"… o dalle sue frasi (gratis)":np.maximum(SC,P1),"… o da tutti e due":np.maximum(SC,np.maximum(A1,P1))}
    for t,S in M.items():
        z=code(S,TC); print(f"{t:58}"+"".join(f"{prob(S,TC,K,3,z).sum():8.1f}" for K in (1,3,10)))
    print("più le 6 righe di appunti:")
    for t,S in M.items():
        z=code(S,TC); print(f"{t:58}"+"".join(f"{(1-(1-prob(S,TC,K,3,z))*(1-prob(VQ@VA.T,TA,K,6,za))).sum():8.1f}" for K in (1,3,10)))
tavola("mie domande sulle conversazioni",VQ,TC,TA)
sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab'); from domande import E
EE=[e for e in E if e["chiavi"]]; G=lambda e,t: any(re.search(k,norm(t)) for k in e["chiavi"])
TCe=np.array([[G(e,c[1]) for c in C] for e in EE]); TAe=np.array([[G(e,a[2]) for a in A] for e in EE]); VE=np.array([QT[norm(e["domanda"])] for e in EE]); con=np.where(TCe.any(1))[0]
tavola("esame, risposta in una conversazione",VE[con],TCe[con],TAe[con])
