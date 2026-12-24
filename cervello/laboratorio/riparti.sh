#!/bin/bash
# ricostruisce il clone e riavvia i cervelli del laboratorio
cd /home/claude/lab; python3 /home/claude/jarvis/cervello/costruisci.py /home/claude/vivo/jarvis_controllo23.ts clone_nuovo.ts || exit 1
pkill -f 'deno run.*(vecchio|clone_nuovo|puro)' ; sleep 1
(nohup ./cervello.sh vecchio.ts 9002 > run/vecchio.log 2>&1 &); (nohup ./cervello.sh clone_nuovo.ts 9001 > run/nuovo.log 2>&1 &); (nohup ./cervello.sh puro.ts 9003 > run/puro.log 2>&1 &); sleep 8; tail -qn1 run/vecchio.log run/nuovo.log run/puro.log
