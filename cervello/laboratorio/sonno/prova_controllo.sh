#!/bin/bash
# il controllo del sonno, su esempi inventati: nessun dato personale, nessuna rete
qui=$(dirname "$(readlink -f "$0")"); t=$(mktemp -d); cat "$qui/../../sonno.ts" "$qui/prova_controllo.ts" > "$t/p.ts"
NO_COLOR=1 "${DENO:-/home/claude/lab/deno/node_modules/.bin/deno}" run --no-check --no-lock "$t/p.ts"; e=$?; rm -r "$t"; exit $e
