# la scala delle pause: quanto si guadagna e quante volte lo si taglia, se il ritmo può anche scendere. Le pause dentro il discorso non le conosciamo (in 359 turni non l'ha mai tagliato),
# quindi si provano tre signori diversi: chi fa pause corte, medie e lunghe. Attese di partenza: quelle vere dei 359 turni (chiusura richiamo e silenzio)
import json,re,random,statistics as st
t=open('/home/claude/lab/veloce/app.txt').read(); r=json.loads(t)["result"]; X=json.loads(re.search(r"\n(\[\{.*\}\])\n",r,re.S)[1])[0]["r"]
A=[x[4]["ms_frase"]/1000 for x in X if x[4].get("ms_frase") and x[4].get("chiusura") in ("richiamo","silenzio") and .3<x[4]["ms_frase"]/1000<2.9]; print("attese vere",len(A),"media %.2f"%st.mean(A))
R=random.Random(28)
# P(una pausa a metà frase, in un punto che sembra finito, supera t) = q0 * exp(-t/tau). q0: quante frasi hanno una pausa così
def vita(q0,tau,su,giu,minimo,frasi=6000,rampa=1000):
    f=1.0; tagli=0; att=[]; F=[]
    for k in range(frasi):
        w=R.choice(A)*f; taglia=R.random()<q0 and R.expovariate(1/tau)>w
        f=min(1.5,max(minimo,f+(su if taglia else -giu)))
        if k>=rampa: tagli+=taglia; att.append(w); F.append(f)
    return st.mean(att),100*tagli/(frasi-rampa),st.mean(F)
for nome,q0,tau in (("pause corte",.25,.25),("pause medie",.25,.45),("pause lunghe",.35,.7)):
    o=vita(q0,tau,.08,.01,1.0); print(f"{nome}: com'è oggi (mai sotto 1) attesa {o[0]:.2f} s, tagli {o[1]:.1f} %")
    for su,giu,m in ((.08,.002,.75),(.08,.0012,.75),(.08,.002,.6)):
        n=vita(q0,tau,su,giu,m); print(f"   −{giu} per frase, +{su} per taglio, minimo {m}: attesa {n[0]:.2f} s ({n[0]-o[0]:+.2f}), tagli {n[1]:.1f} %, ritmo medio {n[2]:.2f}")
print("frasi per arrivare da 1 a 0,75 senza tagli:",round(.25/.002),"con −0,002;",round(.25/.0012),"con −0,0012")
