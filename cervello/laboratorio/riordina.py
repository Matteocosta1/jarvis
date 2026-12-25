# rifà gli indici del laboratorio dopo una prova di crescita: senza, quello veloce di JARVIS resta pieno di righe morte e lui trova di meno (265 invece di 279: visto il 25 dic)
import sys; sys.path.insert(0,'/home/claude/lab/run'); from sq import sq
for x in ("clone_memoria","clone_episodi","clone_ricordi","clone_vettori","clone_notte"): sq(f"reindex table {x}"); sq(f"vacuum analyze {x}")
print("tornata la memoria di oggi, indici rifatti")
