# la risposta anticipata: oggi l'app ci prova al massimo 3 volte, a ogni pausa di 0,35 s. Nei discorsi lunghi le spende tutte all'inizio e alla fine non ne ha più: 78 turni su 303 (dati veri, 7–19 dic)
# Numero di pause vere ricavato da «buttati» (0: 106+26, 1: 50, 2: 38, 3 o più: 80); durata delle pause dentro il discorso: non si conosce, si prova con tre valori
import random,statistics as st
R=random.Random(28); N=40000
def turno(tau):
    # pause di almeno 0,35 s dentro il discorso, prima della fine: 0 nel 45 % dei turni, poi ogni volta ce n'è un'altra nel 69 % dei casi
    n=0
    if R.random()<.555:
        n=1
        while R.random()<.69 and n<25: n+=1
    return [.35+R.expovariate(1/tau) for _ in range(n)]
def prova(tau,soglie,attesa=1.3):
    P=[];C=[];G=[]
    for _ in range(N):
        k=0
        for p in turno(tau):
            if k<len(soglie) and p>soglie[k]: k+=1            # partita e buttata
        ok=k<len(soglie) and soglie[k]<attesa; C.append(k+1); P.append(ok); G.append(attesa-soglie[k] if ok else 0)   # la chiamata finale c'è sempre, anticipata o no
    return 100*st.mean(P),st.mean(C),st.mean(G)
for tau in (.2,.35,.6):
    print(f"pause dentro il discorso: media {.35+tau:.2f} s"); b=prova(tau,(.35,)*3)
    for nome,s in (("oggi: 3 prove a 0,35",(.35,)*3),("3 prove a 0,35 · 0,5 · 0,8",(.35,.5,.8)),("3 prove a 0,35 · 0,6 · 1,0",(.35,.6,1.0)),("4 prove a 0,35 · 0,45 · 0,6 · 0,8",(.35,.45,.6,.8)),("5 prove a 0,35 · 0,4 · 0,5 · 0,65 · 0,8",(.35,.4,.5,.65,.8)),("6 prove a 0,35",(.35,)*6)):
        o=prova(tau,s); print(f"   {nome:42s} finale coperto {o[0]:.0f} % · chiamate a turno {o[1]:.2f} ({100*(o[1]/b[1]-1):+.0f} %) · vantaggio medio {o[2]:.2f} s ({o[2]-b[2]:+.2f})")
