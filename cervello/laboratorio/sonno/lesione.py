# esperimento di lesione: si tolgono dalla memoria i ricordi con la risposta e si guarda se il richiamo «se ne accorge». Coppie uguali in tutto tranne che per quel ricordo
import sys; sys.path.insert(0,'/home/claude/lab/sonno'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab')
from dati_sonno import *
from domande import E
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import GroupKFold
G=lambda ks,t: any(re.search(k,norm(t)) for k in ks); FV=[f for f in F if f[2]!="jarvis"]; VFV=VF[[i for i,f in enumerate(F) if f[2]!="jarvis"]]
dom=[(norm(e["domanda"]),e["chiavi"],"esame") for e in E if e["chiavi"]]+[(norm(d["domanda"]),d["chiavi"],"mie") for d in D]
def tr(v,mf,mc,ma): 
    a=np.sort((VFV@v)[mf])[::-1]; b=np.sort((VC@v)[mc])[::-1]; c=np.sort((VA@v)[ma])[::-1]; return [a[0],b[0],c[0],max(a[0],c[0])-np.mean(a[1:6]),b[0]-np.mean(b[1:6])]
X=[];Y=[];gr=[];tipo=[]
for i,(q,ks,chi) in enumerate(dom):
    v=QT[q]; gf=np.array([G(ks,f[1]) for f in FV]); gc=np.array([G(ks,c[1]) for c in C]); ga=np.array([G(ks,a[2]) for a in A]); conv=np.isin(EA,IC[gc])
    X.append(tr(v,~gf|True,gc|True,ga|True)); Y.append(1); gr.append(i); tipo.append("c'è")
    X.append(tr(v,~gf,np.ones(len(C),bool),~ga)) if False else None
    X.append(tr(v,~gf,~gc,~(ga|conv))); Y.append(0); gr.append(i); tipo.append("tolta")
X=np.array(X);Y=np.array(Y);gr=np.array(gr)
def auc(s,y): p,n=s[y==1],s[y==0]; return np.mean((p[:,None]>n[None])+.5*(p[:,None]==n[None]))
nomi=["miglior fatto","miglior conversazione","miglior appunto","stacco dei fatti/appunti","stacco delle conversazioni"]
print("coppie",len(dom)); [print(f"   {n:28} {auc(X[:,k],Y):.2f}") for k,n in enumerate(nomi)]
s=np.zeros(len(Y)); 
for a,b in GroupKFold(10).split(X,Y,gr): m=LogisticRegression(C=30,max_iter=2000).fit((X[a]-X[a].mean(0))/X[a].std(0),Y[a]); s[b]=m.predict_proba((X[b]-X[a].mean(0))/X[a].std(0))[:,1]
print(f"   insieme (domande mai viste)   {auc(s,Y):.2f}")
M=LogisticRegression(C=30,max_iter=2000).fit((X-X.mean(0))/X.std(0),Y); w=M.coef_[0]/X.std(0); b0=M.intercept_[0]-(w*X.mean(0)).sum(); print("pesi",np.round(w,2),"base",round(b0,2))
tutti=lambda q: tr(QT[q],np.ones(len(FV),bool),np.ones(len(C),bool),np.ones(len(A),bool)); f=lambda q: 1/(1+np.exp(-(w@np.array(tutti(q))+b0)))
no=[f(norm(e["domanda"])) for e in E if e["tipo"]=="mai dette"]; ns=[f(norm(e["domanda"])) for e in E if e["tipo"]=="non serve"]; si=s[Y==1]; tolte=s[Y==0]
for t in (.3,.4,.5): print(f"soglia {t}: avvisa «forse non lo sai» su mai dette {np.mean(np.array(no)<t)*100:.0f}%, risposta tolta {np.mean(tolte<t)*100:.0f}%, non serve {np.mean(np.array(ns)<t)*100:.0f}% | a torto, quando la risposta c'è: {np.mean(si<t)*100:.0f}%")
print("a parità di avvisi a torto:")
for fa in (.025,.05,.08,.10):
    t=np.quantile(si,fa); print(f"   a torto {fa*100:.1f}% (soglia {t:.2f}): mai dette {np.mean(np.array(no)<t)*100:.0f}%, risposta tolta {np.mean(tolte<t)*100:.0f}%, non serve {np.mean(np.array(ns)<t)*100:.0f}%")
sm=np.array([max(x[0],x[1],x[2]) for x in X]); print("solo «il ricordo più vicino»:",[f"a torto {fa*100:.0f}%: tolta {np.mean(sm[Y==0]<np.quantile(sm[Y==1],fa))*100:.0f}%" for fa in (.05,.10)])
g=lambda q: max(tutti(q)[:3]); no2=np.array([g(norm(e["domanda"])) for e in E if e["tipo"]=="mai dette"]); ns2=np.array([g(norm(e["domanda"])) for e in E if e["tipo"]=="non serve"]); pr=sm[Y==1]; es=np.array([gr[i]<sum(d[2]=="esame" for d in dom) for i in range(len(Y))])
print("regola semplice: il ricordo più vicino sotto T")
for T in (.64,.65,.66,.67,.68,.69,.70): print(f"   T {T:.2f}: a torto {np.mean(pr<T)*100:4.1f}% (esame {np.mean(sm[(Y==1)&es]<T)*100:.1f}%, mie {np.mean(sm[(Y==1)&~es]<T)*100:.1f}%) | mai dette {np.mean(no2<T)*100:.0f}% | tolta {np.mean(sm[Y==0]<T)*100:.0f}% | non serve {np.mean(ns2<T)*100:.0f}%")
