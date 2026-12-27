#!/bin/bash
# ricostruisce il clone e rifà il conto delle schede su un file di momenti: gira.sh momenti.json scatti.json
cd /home/claude/lab; python3 /home/claude/jarvis/cervello/costruisci.py /home/claude/vivo/jarvis_controllo23.ts clone_31.ts || exit 1
python3 - "$1" "$2" <<'P'
import sys
s=open('/home/claude/lab/clone_31.ts').read()
def p(a,b): i=s.index(a); return s[i:s.index(b,i)+len(b)]+"\n"
open('/home/claude/lab/corte/scatti.ts','w').write("const _organi={modo:true};\n"+p("const MODO_L","fine dell'organo 7").replace("async function modoAdesso","async function _m").replace("modoRighe()","([] as any)")+p("const CORTE_SCHEDE:","\n};\n")+p("type CorteMomento","fine dell'organo 13")+f'''
const F = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/{sys.argv[1]}"));
Deno.writeTextFileSync("/home/claude/lab/corte/{sys.argv[2]}", JSON.stringify(F.map((m: any) => ({{ ...m, s: corteQuali({{ f: m.f, p: m.p, j: m.j ?? "", note: "", foto: false, allegato: false, modalita: "" }}) }}))));
''')
P
./deno/node_modules/.bin/deno run --no-check --no-lock -A corte/scatti.ts 2>&1 | grep -i "error\|at " | head
