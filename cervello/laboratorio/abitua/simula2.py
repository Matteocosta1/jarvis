import datetime,math,sys,os,contextlib,io
with contextlib.redirect_stdout(io.StringIO()):
    from temi import R,Z
    from famiglie import DI
    from lista_jarvis import lista,mezzanotte
    import prova_radici as pr_
C=pr_.C; G=86400; P=pr_.P; X=[pr_.rad(r[2]) for r in C]; W=[math.sqrt(sum(P[w]**2 for w in x)) or 1 for x in X]
S=[[0.0]*len(C) for _ in C]
for i in range(len(C)):
    for j in range(i): v=sum(P[w]**2 for w in X[i]&X[j])/(W[i]*W[j]); S[i][j]=S[j][i]=v
IDX={r[0]:k for k,r in enumerate(C)}
da=datetime.datetime(2026,11,27,tzinfo=Z).timestamp(); rip=[]
for k,r in enumerate(C):
    f=DI.get(r[0])
    if f and r[3]>=da:
        q=[z for z in C[:k] if z[3]<r[3]-1 and r[3]-z[3]<14*G and DI.get(z[0])==f]
        if q: rip.append((k,f,any(z[3]>=mezzanotte(r[3]) for z in q)))
def famiglie(k,soglia,tau,quante,M=S,finestra=21):
    s=C[k][3]; F=[]
    for j in range(k):
        if C[j][3]>=s-1 or s-C[j][3]>=finestra*G: continue
        b=max(((max(M[j][z] for z in f),n) for n,f in enumerate(F)),default=(0,None))
        if b[1] is not None and b[0]>=soglia: F[b[1]].append(j)
        else: F.append([j])
    return sorted(((sum(math.exp(-(s-C[z][3])/(tau*G)) for z in f),f) for f in F),key=lambda x:-x[0])[:quante]
if __name__=="__main__":
    print("ridetti",len(rip),"in giornata",sum(x[2] for x in rip))
    for soglia in (.2,.25,.32,.4):
        for quante in (6,10):
            ris=[any(DI.get(C[z][0])==f for p,g in famiglie(k,soglia,5,quante) for z in g) for k,f,o in rip]
            print("radici, soglia",soglia,"prime",quante,"→ in giornata",sum(c for c,x in zip(ris,rip) if x[2]),"· altro giorno",sum(c for c,x in zip(ris,rip) if not x[2]))
