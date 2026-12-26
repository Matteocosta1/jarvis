# la memoria ×10 al contrario: i ricordi finti diventano più NUOVI dei veri, così le domande chiedono cose vecchie di due anni. Uso: sposta.py avanti|indietro
import sys; sys.path.insert(0,'/home/claude/lab/run'); from sq import sq
G=756; s=f"interval '{G} days'"; v="+" if sys.argv[1]=="avanti" else "-"; f="(id<0 or id>=1000000)"
sq(f"update clone_memoria set creata=creata{v}{s} where {f}"); sq(f"update clone_episodi set inizio=inizio{v}{s}, fine=fine{v}{s}, creato=creato{v}{s} where {f}")
sq(f"update clone_ricordi set quando=quando{v}{s}, creato=creato{v}{s} where {f}"); sq(f"update clone_memoria_uso set primo=primo{v}{s}, ultimo=ultimo{v}{s} where (id_fatto<0 or id_fatto>=1000000)")
sq(f"update clone_notte set quando=quando{v}{s}, creata=creata{v}{s} where (episodio<0 or episodio>=1000000)")
for t in ("clone_memoria","clone_episodi","clone_notte","clone_ricordi"): sq("analyze "+t)
print(sq("select min(creata)::date, max(creata)::date from clone_memoria where id<0 or id>=1000000"), sq("select min(creata)::date, max(creata)::date from clone_memoria where id>0 and id<1000000"))
