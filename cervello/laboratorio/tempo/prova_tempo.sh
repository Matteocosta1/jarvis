#!/bin/bash
# il collaudo delle parole del tempo: nessun dato personale, nessuna rete
qui=$(dirname "$(readlink -f "$0")"); c="$qui/../.."; t=$(mktemp -d); { echo 'const tecaSql: any = null; let _al: string | null = null; const senzaAllegato = (x: string) => x, quandoBattuta = (_: any): number | null => null;'; cat "$c/sonno.ts" "$c/tempo.ts" "$c/banco.ts" "$qui/prova_tempo.ts"; } > "$t/p.ts"
NO_COLOR=1 "${DENO:-/home/claude/lab/deno/node_modules/.bin/deno}" run --no-check --no-lock "$t/p.ts"; e=$?; rm -r "$t"; exit $e
