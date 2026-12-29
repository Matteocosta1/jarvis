#!/bin/bash
# tutte le prove dei pezzi da soli, una riga per una
cd /home/claude/lab; O="banco.ts modo.ts dopamina.ts abitua.ts amigdala.ts mente.ts insula.ts cingolo.ts"
for x in cingolo/domande cingolo/errori cingolo/citate cingolo/momento cingolo/saluto cingolo/tu cingolo/unita cingolo/prova dopamina/impara dopamina/mosse dopamina/reazione insula/correzioni insula/freno insula/mese insula/unita mente/conta mente/filtro mente/perdire mente/tono vero/delicati vero/delicati2 vero/guasti vero/lettori vero/promesse vero/schermo_freno vero/segnali; do echo "$x | $(bash cingolo/pura.sh $x.ts $O 2>&1 | tail -1 | cut -c1-230)"; done
python3 talamo/pura.py
