#!/usr/bin/env python3
"""Nella spia del robot (spia.log): i momenti in cui la schermata non è in pari con sé stessa per più di N decimi (di base 0,5 s).
 · accesa ≠ davanti: la sezione accesa nello stato («acc…») non è quella davanti nella pila («sez…»): chiusa ma ancora lì, o chiesta e mai salita;
 · dita del palco con una sezione davanti («lib1»): un tocco sulla sezione prende anche l'icona che sta sotto.
E le righe «G»: quante volte la ronda di `seCambia` ha fatto girare un'azione saltata da SwiftUI.
   python3 incoerenti.py spia.log [secondi]"""
import collections, re, sys
minimo = float(sys.argv[-1]) if len(sys.argv) > 2 and re.fullmatch(r"[\d.]+", sys.argv[-1]) else 0.5
for f in [a for a in sys.argv[1:] if not re.fullmatch(r"[\d.]+", a)]:
    stati, ronde, fine, prova, prove = [], [], 0.0, "", []
    for l in open(f, encoding="utf-8", errors="replace"):
        p = l.rstrip("\n").split(" ", 2)
        if len(p) < 3: continue
        try: fine = float(p[0])
        except ValueError: continue
        if p[1] == "I" and p[2].startswith("prova "): prova = p[2][6:]
        elif p[1] == "G" and p[2].startswith("ronda "): ronde.append((fine, prova, p[2]))
        elif p[1] == "S":
            m = re.search(r"lib(\d).*? sez(.*?) n\d+ (?:acc(.*?) )?nav(\w+)", p[2])
            if m: stati.append((fine, m[1], m[2], m[3], m[4], prova))
    def tratti(strano):
        out = []
        for i, s in enumerate(stati):
            if not strano(s): continue
            t2 = stati[i + 1][0] if i + 1 < len(stati) else fine
            if out and abs(out[-1][1] - s[0]) < 0.02: out[-1][1] = t2; out[-1][2].append(s)
            else: out.append([s[0], t2, [s]])
        return [o for o in out if o[1] - o[0] > minimo]
    spaiate = tratti(lambda s: s[3] is not None and (s[3] or "-") != s[2])
    dita = tratti(lambda s: s[1] == "1" and s[2] != "-")
    print(f"== {f.split('/')[-1]}: {len(stati)} stati · accesa ≠ davanti {len(spaiate)} · dita del palco sotto una sezione {len(dita)} · ronde {len(ronde)}")
    for nome, v in (("accesa ≠ davanti", spaiate), ("dita del palco", dita)):
        for o in v[:25]: print(f"   {nome}: {o[0]:.2f} per {o[1] - o[0]:.2f} s · [{o[2][0][5]}] davanti {o[2][0][2]}, accesa {o[2][0][3]}")
    for (pr, che), n in collections.Counter((r[1], re.sub(r": da .*", "", r[2])) for r in ronde).most_common(30): print(f"   ronda ×{n} [{pr}] {che}")
