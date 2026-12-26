#!/usr/bin/env python3
"""I tipi di tutte le funzioni di Supabase, con tsc e una finta di Deno (gratis, senza rete).
Gli avvisi già noti (stanno nel codice in linea da settimane, visti uno per uno) sono in noti.txt: qui si segnalano solo quelli NUOVI.
  python3 tools/controlli/server/prova_server.py            → esce con 1 se c'è un avviso nuovo
  python3 tools/controlli/server/prova_server.py --segna    → riscrive noti.txt con quelli di adesso (solo dopo averli letti)"""
import glob, os, re, shutil, subprocess, sys
QUI = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(QUI, "..", "..", ".."))
BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(REPO), "banco-jarvis")
dove = os.path.join(BANCO, "server"); os.makedirs(dove, exist_ok=True)
shutil.copy(os.path.join(QUI, "deno.d.ts"), dove)
tsc = os.path.join(BANCO, "npm", "node_modules", "typescript", "bin", "tsc")
adesso, dove_sono = set(), {}
funzioni = sorted(glob.glob(os.path.join(REPO, "supabase", "functions", "*", "index.ts")))
for f in funzioni:
    nome = f.split(os.sep)[-2]
    shutil.copy(f, os.path.join(dove, nome + ".ts"))
    r = subprocess.run(["node", tsc, "--noEmit", "--strict", "--noImplicitAny", "false", "--target", "esnext", "--module", "esnext",
                        "--moduleResolution", "bundler", "--lib", "esnext,dom,dom.iterable", "--skipLibCheck", "--types", "",
                        "deno.d.ts", nome + ".ts"], cwd=dove, capture_output=True, text=True)
    for riga, codice, testo in re.findall(r"\.ts\((\d+),\d+\): error (TS\d+): (.*)", r.stdout):
        k = f"{nome} {codice} {testo[:160]}"
        adesso.add(k); dove_sono.setdefault(k, riga)
    if r.returncode and not r.stdout: adesso.add(f"{nome} tsc non è partito: {r.stderr[:160]}")
file_noti = os.path.join(QUI, "noti.txt")
if "--segna" in sys.argv:
    open(file_noti, "w", encoding="utf-8").write("\n".join(sorted(adesso)) + "\n"); print(len(adesso), "avvisi segnati come noti"); sys.exit(0)
noti = set(open(file_noti, encoding="utf-8").read().splitlines()) if os.path.exists(file_noti) else set()
nuovi = sorted(adesso - noti)
for k in nuovi: print("  ✗", k, f"(riga {dove_sono.get(k, '?')})")
print(f"{len(funzioni)} funzioni, {len(adesso & noti)} avvisi noti, {len(nuovi)} nuovi")
sys.exit(1 if nuovi else 0)
