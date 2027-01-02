"""I programmi VERI della scheda grafica (LuceReattore.programma) fatti girare qui, e il loro disegno accanto a quello di prima. Vedi luce.sh"""
import json, re, struct, subprocess, sys, os
import numpy as np, skia
QUI, REPO, D = sys.argv[1:4]
s = open(REPO + "/Untitled Project/LuceReattore.swift", encoding="utf-8").read()
m = re.search(r'static let programma = """\n(.*?)\n    """', s, re.S); assert m, "non trovo il programma"
p = m.group(1)
p = re.sub(r"\bfloat([24])\(", r"f\1(", p)                                   # in C++ i costruttori hanno un altro nome
open(D + "/programma.metal", "w").write(p)
r = subprocess.run(["clang++", "-O2", "-std=c++20", "-w", "-I", QUI + "/metallo", "-I", D, QUI + "/luce.cpp", "-o", D + "/luce"], capture_output=True, text=True)
if r.returncode: print(r.stderr[:3000]); sys.exit(1)
sys.argv = ["x", D]; N = 1020
import importlib.util
sp = importlib.util.spec_from_file_location("reattore", QUI + "/reattore.py"); R = importlib.util.module_from_spec(sp); R.__name__ = "reattore"
src = open(QUI + "/reattore.py", encoding="utf-8").read().split("righe, male = [], 0")[0]; exec(compile(src, "reattore.py", "exec"), R.__dict__)
male, file = 0, []
for d in R.dati:
    b, foglio = bytearray(), bytearray(); n = 0
    for z in d["luce"]:
        if "r" in z: q = z["r"] + z["p"] + [x for c in z["s"] for x in c]; b += struct.pack("<i24f", 1, *q)
        else:
            v = z["v"]; q = z["c"] + z["f"] + [n, len(v), z["u"]]; n += len(v); foglio += b"".join(struct.pack("<4f", *x) for x in v); b += struct.pack("<i24f", 0, *(q + [0] * (24 - len(q))))
    open(D + "/pezzi.bin", "wb").write(struct.pack("<ii", len(d["luce"]), n) + b + foglio)
    fr = subprocess.run([D + "/luce", D + "/pezzi.bin", D + "/luce.rgba", str(N)], capture_output=True, text=True).stdout
    px = np.fromfile(D + "/luce.rgba", np.uint8).reshape(N, N, 4).copy()
    A = np.asarray(R.sopra(R.prima(d["anelli"], 320), R.prima(d["reattore"], 340)).toarray())[:, :, :3][:, :, ::-1].astype(float)
    a = px[:, :, 3:4] / 255; B = px[:, :, :3] + np.array(R.SFONDO) * (1 - a)
    f = lambda x: x.reshape(N // 3, 3, N // 3, 3, 3).mean((1, 3)); dp = np.abs(f(A) - f(B))
    if dp.mean() > 30: A = A[:, :, ::-1]; dp = np.abs(f(A) - f(B))
    print(f"{d['nome']:8s} differenza media {dp.mean():.2f} · 99 % entro {np.percentile(dp, 99):.1f} · massimo {dp.max():.0f} (su 255) · {int(fr) / 1e6:.2f} milioni di punti tirati")
    male += dp.mean() > 2.5; file.append(np.hstack([A, B]))
v = np.vstack([x[::2, ::2] for x in file]).clip(0, 255).astype(np.uint8)
skia.Image.fromarray(np.dstack([v, np.full(v.shape[:2], 255, np.uint8)]).copy(order="C"), colorType=skia.kRGBA_8888_ColorType).save(D + "/luce.png", skia.kPNG); print(D + "/luce.png")
sys.exit(1 if male else 0)
