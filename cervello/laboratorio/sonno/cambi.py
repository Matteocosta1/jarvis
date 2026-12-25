# il discorso cambia argomento: la domanda arriva dopo uno scambio che non c'entra. Il contesto aiuta i seguiti: qui si controlla che non disturbi
import sys, json, random; sys.path.insert(0,'/home/claude/lab/sonno')
import voto_extra as X
from voto import M
from chiedi import chiedi
PRIMA=[("Che tempo fa domani?","Sereno, Sir, massima undici gradi."),("Metti un po' di musica.","Subito, Sir."),("Ho finito di sistemare l'icona.","Ottimo lavoro, Sir."),("Oggi sono stanco morto.","Si riposi un po', Sir."),("Hai letto l'ultima mail?","Sì, Sir: chiedono un preventivo.")]
D=random.Random(5).sample(M,25); R={}; X.manc.clear()
for m in X.MODI:
    R[m]=([X.ok(m,X.solo(d["domanda"]),d["chiavi"]) for d in D],[X.ok(m,[{"role":"user","content":PRIMA[i%5][0],"quando":X.ora-90000},{"role":"assistant","content":PRIMA[i%5][1],"quando":X.ora-80000},{"role":"user","content":d["domanda"],"quando":X.ora}],d["chiavi"]) for i,d in enumerate(D)])
if X.manc: json.dump(sorted(X.manc),open('/home/claude/lab/sonno/mancanti_cambi.json','w'),ensure_ascii=False,indent=0); print(len(X.manc),"testi senza vettore"); print("\n".join(sorted(X.manc))); sys.exit()
for m,(a,b) in R.items(): print(f"{m:8} da sola {sum(a)} su 25 | dopo un altro discorso {sum(b)} su 25")
