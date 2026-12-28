#!/bin/bash
# prova un pezzo puro del clone da solo: pura.sh prova.ts pezzo1.ts pezzo2.ts … (le funzioni di JARVIS che servono sono finte in cima)
cd /home/claude/lab; P=$1; shift
{ echo 'const _organi: any = {}; const _DateVera = Date; const tecaSql: any = async () => []; const strumentiDelTurno = (_l: any[]) => 0; const utenteVero = (m: any) => m.role === "user"; const senzaNoteApp = (t: string) => t; const senzaContesto = (t: string) => t;'; case " $* " in *" banco.ts "*) ;; *) sed -n '/^const BANCO_VUOTE/,/split(" "));/p' /home/claude/jarvis/cervello/banco.ts;; esac; for f in "$@"; do cat /home/claude/jarvis/cervello/$f; done; cat $P; } > cingolo/_p.ts
./deno/node_modules/.bin/deno run --no-check --no-lock -A cingolo/_p.ts 2>&1 | grep -v "agent-proxy\|dl.deno\|Allowed\|Don't\|network\|Read tool\|If a host\|If you know"
