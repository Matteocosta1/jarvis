"""Ridisegna i due reattori (quello di prima e quello sulla scheda grafica) con lo stesso rasterizzatore e dice quanto sono diversi."""
import json, math, re, sys
import numpy as np, skia
D = sys.argv[1]; Q = 3; L = 340; N = L * Q
dati = json.load(open(D + "/reattore.json"))
SFONDO = (6, 7, 11)

def tinta(s):
    m = re.match(r"rgba?\(([^)]*)\)", s); v = [float(x) for x in m.group(1).split(",")]
    a = v[3] if len(v) > 3 else 1
    return skia.Color4f(v[0] / 255, v[1] / 255, v[2] / 255, a)

def via(p):
    q = skia.Path()
    for v in p:
        k = v[0]
        if k == "M": q.moveTo(v[1], v[2])
        elif k == "L": q.lineTo(v[1], v[2])
        elif k == "C": q.cubicTo(*v[1:])
        elif k == "U": q.quadTo(*v[1:])
        elif k == "Z": q.close()
        elif k == "R": q.addRect(skia.Rect.MakeXYWH(*v[1:5]))
        elif k == "E": q.addOval(skia.Rect.MakeLTRB(v[1] - v[3], v[2] - v[4], v[1] + v[3], v[2] + v[4]))
        elif k == "A":
            x, y, r, a0, a1, anti = v[1:7]
            sw = math.degrees(a1 - a0)
            if anti and sw > 0: sw -= 360
            if not anti and sw < 0: sw += 360
            q.arcTo(skia.Rect.MakeLTRB(x - r, y - r, x + r, y + r), math.degrees(math.fmod(a0, 2 * math.pi)), sw, False)   # gli angoli dell'app crescono col tempo: qui un giro solo
        else: raise SystemExit("forma sconosciuta " + k)
    return q

MODI = {"source-over": skia.BlendMode.kSrcOver, "lighter": skia.BlendMode.kPlus, "destination-over": skia.BlendMode.kDstOver}
CAPI = {"butt": skia.Paint.kButt_Cap, "round": skia.Paint.kRound_Cap, "square": skia.Paint.kSquare_Cap}

def prima(ops, lato):
    """Il disegno di prima: gli stessi ordini che l'app dava a SwiftUI."""
    s = skia.Surface(N, N); c = s.getCanvas(); c.clear(0)
    for o in ops:
        c.save(); c.translate((L - lato) / 2 * Q, (L - lato) / 2 * Q); c.scale(Q, Q)
        for t in o["t"]:
            m = skia.Matrix(); a = t["m"]; m.setAll(a[0], a[2], a[4], a[1], a[3], a[5], 0, 0, 1)
            p = via(t["p"]); p.transform(m); c.clipPath(p, True)
        a = o["m"]; m = skia.Matrix(); m.setAll(a[0], a[2], a[4], a[1], a[3], a[5], 0, 0, 1); c.concat(m)
        P = skia.Paint(AntiAlias=True); P.setBlendMode(MODI[o["b"]])
        if isinstance(o["s"], str): P.setColor4f(tinta(o["s"])); P.setAlphaf(P.getAlphaf() * o["o"])
        else:
            g = o["s"]; x0, y0, r0, r1 = g["r"]
            col = [tinta(k[1]) for k in g["s"]]; pos = [k[0] for k in g["s"]]
            P.setShader(skia.GradientShader.MakeTwoPointConical((x0, y0), r0, (x0, y0), r1, [k.toColor() for k in col], pos)); P.setAlphaf(o["o"])
        if o["k"] == "s":
            P.setStyle(skia.Paint.kStroke_Style); P.setStrokeWidth(o["lw"]); P.setStrokeCap(CAPI[o["lc"]])
            if o.get("da"): P.setPathEffect(skia.DashPathEffect.Make(o["da"], o["df"]))
        c.drawPath(via(o["p"]), P); c.restore()
    return s.makeImageSnapshot()

def dopo(pezzi):
    """Quello nuovo: i gruppi di tratti come li tira la scheda grafica (dove si toccano valgono una volta)."""
    s = skia.Surface(N, N); c = s.getCanvas(); c.clear(0); c.translate(N / 2, N / 2); c.scale(Q, Q)
    for z in pezzi:
        P = skia.Paint(AntiAlias=True); c.save()
        if "r" in z:
            r0, r1, cl, _ = z["r"]; P.setBlendMode(skia.BlendMode.kPlus)
            if cl: q = skia.Path(); q.addCircle(0, 0, cl); c.clipPath(q, True)
            stop = []
            for k in range(4):
                v = z["s"][k]; a = v[3]; stop.append((z["p"][k], skia.Color4f(*(min(1, x / a) if a else 0 for x in v[:3]), a)))
            usati = [stop[0]] + [stop[k] for k in range(1, 4) if stop[k][0] > stop[k - 1][0]]
            P.setShader(skia.GradientShader.MakeTwoPointConical((0, 0), r0, (0, 0), r1, [k[1].toColor() for k in usati], [k[0] for k in usati], skia.TileMode.kClamp, 1))   # 1: come la scheda grafica, i colori già moltiplicati
            c.drawCircle(0, 0, r1, P); c.restore(); continue
        col, f, sotto = z["c"], z["f"], z["u"]; hw, forma, cl, passi = f
        if cl: q = skia.Path(); q.addCircle(0, 0, cl); c.clipPath(q, True)
        a = col[3]; base = skia.Color4f(*(min(1, x / a) for x in col[:3]), a)
        P.setBlendMode(skia.BlendMode.kDstOver if sotto else skia.BlendMode.kPlus); P.setColor4f(base)
        if forma == 4:
            for i, v in enumerate(z["v"]):
                a0, a1, ri, re_ = v; q = skia.Path()
                q.addPoly([skia.Point(ri * math.cos(a0), ri * math.sin(a0)), skia.Point(re_ * math.cos(a0), re_ * math.sin(a0)), skia.Point(re_ * math.cos(a1), re_ * math.sin(a1)), skia.Point(ri * math.cos(a1), ri * math.sin(a1))], True)
                P.setColor4f(base); P.setAlphaf(a * (1 - i / passi)); c.drawPath(q, P)
            c.restore(); continue
        q = skia.Path(); q.setFillType(skia.PathFillType.kWinding)
        for x0, y0, x1, y1 in z["v"]:
            if forma == 2: q.addCircle(x0, y0, x1); continue
            if forma == 3: q.addRect(skia.Rect.MakeLTRB(x0, y0, x1, y1)); continue
            dx, dy = x1 - x0, y1 - y0; l = math.hypot(dx, dy) or 1; ux, uy = dx / l, dy / l; nx, ny = -uy * hw, ux * hw
            q.addPoly([skia.Point(x0 - nx, y0 - ny), skia.Point(x0 + nx, y0 + ny), skia.Point(x1 + nx, y1 + ny), skia.Point(x1 - nx, y1 - ny)], True)
            if forma == 1: q.addCircle(x0, y0, hw, skia.PathDirection.kCCW); q.addCircle(x1, y1, hw, skia.PathDirection.kCCW)
        c.drawPath(q, P); c.restore()
    return s.makeImageSnapshot()

def sopra(im, *strati):
    s = skia.Surface(N, N); c = s.getCanvas(); c.clear(skia.Color(*SFONDO))
    for x in (im, *strati): c.drawImage(x, 0, 0)
    return s.makeImageSnapshot()

righe, male = [], 0
for d in dati:
    a = sopra(prima(d["anelli"], 320), prima(d["reattore"], 340)); b = sopra(dopo(d["luce"]))
    A, B = (np.asarray(x.toarray())[:, :, :3].astype(float) for x in (a, b)); diff = np.abs(A - B)
    # la differenza che si vede: i due disegni visti da vicino (un punto dello schermo, tre pixel per tre)
    m = lambda x: x[:N // 3 * 3, :N // 3 * 3].reshape(N // 3, 3, N // 3, 3, 3).mean((1, 3)); dp = np.abs(m(A) - m(B))
    luce = m(A).mean()
    print(f"{d['nome']:8s} luce media {luce:5.1f} · differenza media {dp.mean():.2f} · il 99 % dei punti entro {np.percentile(dp, 99):.1f} · massimo {dp.max():.0f} (su 255) · tratti {d['tratti']} in {d['gruppi']} gruppi")
    male += dp.mean() > 2.5
    righe.append((a, b, diff))
s = skia.Surface(N * 3 // 2, N // 2 * len(righe)); c = s.getCanvas(); c.scale(.5, .5)
for k, (a, b, diff) in enumerate(righe):
    c.drawImage(a, 0, N * k); c.drawImage(b, N, N * k)
    z = np.dstack([np.clip(diff * 3, 0, 255), np.full(diff.shape[:2], 255)]).astype(np.uint8); c.drawImage(skia.Image.fromarray(z.copy(order="C")), 2 * N, N * k)
s.makeImageSnapshot().save(D + "/reattore.png", skia.kPNG); print(D + "/reattore.png")
sys.exit(1 if male else 0)
