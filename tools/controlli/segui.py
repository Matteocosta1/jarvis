#!/usr/bin/env python3
"""Segue il controllo di GitHub (workflow Compila) dell'ultimo commit di questa cartella e dice com'è andato, con gli errori e le righe.
Dura circa 17 minuti: lanciarlo in sottofondo e guardare il registro.
  nohup python3 -u tools/controlli/segui.py > /tmp/segui.log 2>&1 &        → VERDE, ROSSO (con gli errori) o SENZA MAC
  … segui.py --rilancia        → se GitHub non ha un Mac libero (succede: il giro muore dopo 15 minuti senza partire) lo rifà da solo, con un commit
                                 vuoto [compila] sullo stesso ramo remoto (dal 28 dic anche quello di Xcode: un giro mai partito non costa).
Esce con 0 se è verde, 1 se è rosso, 2 se non è mai partito."""
import json, os, re, subprocess, sys, time, urllib.error, urllib.request
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
API = "https://api.github.com/repos/Matteocosta1/jarvis/"


def g(u): return json.load(urllib.request.urlopen(API + u, timeout=20))
def sh(*a): return subprocess.run(a, cwd=REPO, capture_output=True, text=True, check=True).stdout.strip()
def dico(*a): print(time.strftime("%H:%M:%S"), *a, flush=True)


fine, prima, visto = time.time() + (6600 if "--rilancia" in sys.argv else 3000), None, False
while time.time() < fine:
    sha = sh("git", "rev-parse", "HEAD")
    try:
        giri = [r for r in g("actions/runs?per_page=10")["workflow_runs"] if r["name"] == "Compila" and r["head_sha"] == sha]
        giri = [r for r in giri if r["conclusion"] != "skipped"]
        if giri:
            r = giri[0]; lavori = g(f"actions/runs/{r['id']}/jobs")["jobs"]; j = lavori[0] if lavori else {}
            ora = [s["name"] for s in j.get("steps", []) if s["status"] == "in_progress"]
            stato = (r["status"], r["conclusion"], tuple(ora))
            if stato != prima: dico(sha[:7], "giro", r["id"], r["status"], r["conclusion"] or "", *ora); prima = stato
            if r["status"] == "completed":
                note = g(f"check-runs/{j['id']}/annotations?per_page=50") if j else []
                if r["conclusion"] == "success":
                    dico("VERDE ·", next((n["message"] for n in note if n["message"].startswith("Risultato")), "")); sys.exit(0)
                if r["conclusion"] == "cancelled": dico("ANNULLATO (un push durante il controllo?)"); sys.exit(1)
                senza_mac = any("not acquired" in (n["message"] or "") for n in note) and not j.get("steps")
                if not senza_mac:
                    passi = [s["name"] for s in j.get("steps", []) if s["conclusion"] == "failure"]
                    dico("ROSSO · passi:", ", ".join(passi))
                    for n in note:
                        if n["annotation_level"] != "notice" and n["path"] != ".github": print("   ", n["path"], n["start_line"], n["message"][:300], flush=True)
                    sys.exit(1)
                if "--rilancia" not in sys.argv: dico("SENZA MAC: GitHub non ne aveva uno libero, il controllo non è partito"); sys.exit(2)
                if sh("git", "status", "--porcelain"): dico("la cartella ha modifiche non salvate: non rilancio"); sys.exit(2)
                ramo = r["head_branch"]
                build = re.match(r"\d+\.\d+ \(\d+\)", r["display_title"] or "")          # JARVIS legge il numero della build dal messaggio
                sh("git", "commit", "--allow-empty", "-m", (build.group(0) + " · altro" if build else "Altro") + " giro del controllo: GitHub era senza Mac liberi [compila]")
                sh("git", "push", "-q", "origin", f"HEAD:refs/heads/{ramo}"); dico("rilanciato su", ramo, sh("git", "rev-parse", "--short", "HEAD")); time.sleep(12)
        elif prima is None and not visto: dico(sha[:7], "nessun controllo per questo commit, per ora"); visto = True
    except urllib.error.URLError as e: dico("rete:", str(e)[:100])
    time.sleep(30)
dico("tempo finito"); sys.exit(2)
