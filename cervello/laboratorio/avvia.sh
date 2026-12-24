#!/bin/bash
# avvia il laboratorio: database, accesso alle tabelle, porta. Uso: avvia.sh
cd /home/claude/lab; ./avvia_pg.sh
pkill -f 'postgrest postgrest.conf' 2>/dev/null; pkill -f 'node porta.mjs' 2>/dev/null; sleep 0.5
nohup ./postgrest postgrest.conf > run/postgrest.log 2>&1 &
nohup node porta.mjs > run/porta.log 2>&1 &
sleep 2; K=$(node chiave.mjs); curl -s --noproxy '*' "http://127.0.0.1:54321/rest/v1/clone_memoria?select=id&limit=2" -H "apikey: $K" -H "Authorization: Bearer $K"; echo
