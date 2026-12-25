# conviene aggiungere, accanto agli appunti, le frasi della conversazione come sono (a coppie, ognuna col suo vettore)? Stima solo sui ricordi veri, gratis. Dell'esame solo totali
from stima import *
P=sq("select p.id_episodio, p.n, p.testo, v.vettore::text from clone_pezzi p join clone_vettori v on v.impronta=clone_impronta_riga(p.testo) join clone_episodi e on e.id=p.id_episodio and not e.banale and e.riservato is null order by 1,2"); VP=V([r[3] for r in P]); EP=np.array([r[0] for r in P])
print("pezzi",len(P),"conversazioni",len(set(EP)),"caratteri medi",round(np.mean([len(r[2]) for r in P])),"| appunti",len(A),"caratteri medi",round(np.mean([len(a[2]) for a in A])))
def tavola(nome,VQ,TC,TA,TP):
    SC,SA,SP=VQ@VC.T,VQ@VA.T,VQ@VP.T; zc,za,zp=code(SC,TC),code(SA,TA),code(SP,TP); n=len(VQ)
    c=lambda K,k:prob(SC,TC,K,k,zc); a=lambda K,k:prob(SA,TA,K,k,za); p=lambda K,k:prob(SP,TP,K,k,zp); o=lambda *x:(1-np.prod([1-y for y in x],axis=0)).sum()
    print(f"\n{nome} ({n})"); print(f"{'':58}"+"".join(f"{'x'+str(K):>8}" for K in (1,3,10)))
    for t,f in (("conversazioni, prime 2 (com'è JARVIS)",lambda K:o(c(K,2))),("600 caratteri: 6 appunti",lambda K:o(c(K,2),a(K,6))),("600 caratteri: 3 pezzi",lambda K:o(c(K,2),p(K,3))),("600 caratteri: 4 appunti + 1 pezzo",lambda K:o(c(K,2),a(K,4),p(K,1))),
                ("1.200 caratteri: 12 appunti",lambda K:o(c(K,2),a(K,12))),("1.200 caratteri: 6 pezzi",lambda K:o(c(K,2),p(K,6))),("1.200 caratteri: 6 appunti + 3 pezzi",lambda K:o(c(K,2),a(K,6),p(K,3)))): print(f"{t:58}"+"".join(f"{f(K):8.1f}" for K in (1,3,10)))
TP=np.array([[EP[i]==d["ep"] and giusto(d,P[i][2]) for i in range(len(P))] for d in D]); tavola("mie domande sulle conversazioni",VQ,TC,TA,TP)
sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab'); from domande import E
EE=[e for e in E if e["chiavi"]]; G=lambda e,t: any(re.search(k,norm(t)) for k in e["chiavi"])
TCe=np.array([[G(e,c[1]) for c in C] for e in EE]); TAe=np.array([[G(e,a[2]) for a in A] for e in EE]); TPe=np.array([[G(e,p[2]) for p in P] for e in EE]); TFe=np.array([[G(e,f[1]) for f in F] for e in EE]); VE=np.array([QT[norm(e["domanda"])] for e in EE])
con=np.where(TCe.any(1))[0]; solo=np.where(TCe.any(1)&~TFe.any(1))[0]
tavola("esame, risposta in una conversazione",VE[con],TCe[con],TAe[con],TPe[con]); tavola("esame, risposta solo lì",VE[solo],TCe[solo],TAe[solo],TPe[solo])
