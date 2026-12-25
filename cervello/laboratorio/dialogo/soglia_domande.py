# quanto vale la misura centrata sul ricordo GIUSTO delle domande? Se è alta quasi sempre, il cancello può valere anche per le domande senza perderne
from centro_ep import *
def pc(a): a=np.sort(np.array(a)); return "min %.3f · 2%% %.3f · 5%% %.3f · 10%% %.3f · metà %.3f"%(a[0],np.quantile(a,.02),np.quantile(a,.05),np.quantile(a,.1),np.median(a))
print("=====")
dg=[float((EV[g]-em)@(WQ[j]-qm)) for j,g in D]; print("conversazione giusta (85):",pc(dg)); print("   sotto 0.045:",sum(x<.045 for x in dg),"sotto 0.035:",sum(x<.035 for x in dg),"sotto 0.025:",sum(x<.025 for x in dg))
fz=[max(float((FV[g]-fm)@(WQ[j]-qm)) for g in gg) for j,gg in dom]; print("fatto giusto (67):",pc(fz)); print("   sotto 0.05:",sum(x<.05 for x in fz),"sotto 0.04:",sum(x<.04 for x in fz),"sotto 0.03:",sum(x<.03 for x in fz))
# quanti altri fatti passano la stessa soglia, a domanda
for t in (0.03,0.04,0.05,0.06,0.07): print(f"   soglia {t}: fatti che passano a domanda, in media {np.mean([(((FV-fm)@(WQ[j]-qm))>=t).sum() for j,_ in dom]):.1f} | sulle 45 frasi vere {np.mean([(((FV-fm)@(WQ[j]-qm))>=t).sum() for j in JQ.values()]):.1f}")
