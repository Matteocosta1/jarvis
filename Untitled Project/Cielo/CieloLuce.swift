import Foundation

// MARK: - CIELO · il programma della scheda grafica (29 dic 2026)
// Le stelle e le righe delle figure stanno già nella scheda grafica: a ogni fotogramma il telefono manda solo dove si guarda e le poche forme
// che cambiano (nomi, mirino, freccia). Il programma si compila la prima volta che si aprono gli Occhi, fuori dallo schermo, e iOS lo tiene pronto.
// È scritto qui, e non in un file .metal, perché per quelli Xcode vuole un pezzo da scaricare a parte. Le prove lo compilano davvero sul Mac
// di GitHub (.github/prove/cielo/ProvaLuce.swift).

/// I numeri di un fotogramma, uguali a `Vista` nello shader: quindici gruppi di quattro.
nonisolated struct VistaCieloGPU {
    var r0 = SIMD4<Float>.zero, r1 = SIMD4<Float>.zero, r2 = SIMD4<Float>.zero
    var F = SIMD4<Float>.zero, R = SIMD4<Float>.zero, U = SIMD4<Float>.zero
    var s = SIMD4<Float>.zero, a = SIMD4<Float>.zero, b = SIMD4<Float>.zero, t = SIMD4<Float>.zero
    var k0 = SIMD4<Float>.zero, k1 = SIMD4<Float>.zero, k2 = SIMD4<Float>.zero, k3 = SIMD4<Float>.zero, g = SIMD4<Float>.zero
}

nonisolated enum LuceCielo {
    static let programma = """
    #include <metal_stdlib>
    using namespace metal;

    struct Vista {
        float4 r0, r1, r2;     // da J2000 a nord, ovest, alto
        float4 F, R, U;        // avanti (w: la focale in punti), destra, su
        float4 s;              // larghezza e altezza (punti), pixel per punto, secondi
        float4 a;              // fin dove sono fiorite, luce delle figure, giorno, cielo disegnato
        float4 b;              // stelle a occhio fino a, deboli fino a, deboli da, quanto sono grandi
        float4 t;              // il ciano, la figura agganciata
        float4 k0, k1, k2, k3; // il cielo disegnato: zenit, a mezza altezza, basso, orizzonte
        float4 g;              // il terreno, le luci della citta
    };
    static float4 posto(float2 p, constant Vista& V) { return float4(p.x / V.s.x * 2.0 - 1.0, 1.0 - p.y / V.s.y * 2.0, 0.0, 1.0); }
    static float2 angolo(uint v) { return float2((v & 1u) != 0u ? 1.0 : -1.0, (v & 2u) != 0u ? 1.0 : -1.0); }
    static float3 gira(float3 d, constant Vista& V) { return float3(dot(V.r0.xyz, d), dot(V.r1.xyz, d), dot(V.r2.xyz, d)); }
    static float2 punto(float3 h, float z, constant Vista& V) {
        return float2(V.s.x * 0.5 + V.F.w * dot(h, V.R.xyz) / z, V.s.y * 0.5 - V.F.w * dot(h, V.U.xyz) / z);
    }
    static float tetto(float3 h, const device float* tetti) {
        float az = atan2(-h.y, h.x) * 57.29578;
        if (az < 0.0) { az += 360.0; }
        return max(0.35, tetti[clamp(int(az * 2.0), 0, 720)]);
    }

    // ── il cielo disegnato (a mano, o senza fotocamera) ──
    struct CieloV { float4 pos [[position]]; };
    vertex CieloV cieloV(uint v [[vertex_id]]) {
        CieloV o;
        o.pos = float4(v == 1u ? 3.0 : -1.0, v == 2u ? 3.0 : -1.0, 0.0, 1.0);
        return o;
    }
    static float3 verso(float2 pixel, constant Vista& V) {
        float2 p = pixel / V.s.z;
        return normalize(V.F.xyz * V.F.w + V.R.xyz * (p.x - V.s.x * 0.5) - V.U.xyz * (p.y - V.s.y * 0.5));
    }
    fragment float4 cieloF(CieloV o [[stage_in]], constant Vista& V [[buffer(1)]]) {
        float al = asin(clamp(verso(o.pos.xy, V).z, -1.0, 1.0)) * 57.29578;
        float3 q = mix(V.k2.rgb, V.k3.rgb, 0.55) * V.g.w, c;
        if (al > 42.0) { c = mix(V.k1.rgb, V.k0.rgb, clamp((al - 42.0) / 33.0, 0.0, 1.0)); }
        else if (al > 16.0) { c = mix(V.k2.rgb, V.k1.rgb, (al - 16.0) / 26.0); }
        else if (al > 5.0) { c = mix(q, V.k2.rgb, (al - 5.0) / 11.0); }
        else { c = mix(V.k3.rgb * V.g.w, q, clamp(al / 5.0, 0.0, 1.0)); }
        c += (fract(sin(dot(o.pos.xy, float2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;   // senza, il buio farebbe le strisce
        return float4(clamp(c, 0.0, 1.0) * V.a.w, V.a.w);
    }

    // il terreno coi tetti: sopra a stelle, pianeti e bagliore del Sole
    fragment float4 terraF(CieloV o [[stage_in]], constant Vista& V [[buffer(1)]], const device float* tetti [[buffer(2)]]) {
        float3 d = verso(o.pos.xy, V);
        float a = clamp((tetto(d, tetti) - asin(clamp(d.z, -1.0, 1.0)) * 57.29578) * V.s.z * V.F.w * 0.0174533 + 0.5, 0.0, 1.0) * V.a.w;
        return float4(V.g.rgb * a, a);
    }

    // ── le stelle ──
    struct Stella { float4 d; float4 c; };       // direzione J2000 e luminosita; colore e scintillio
    struct StellaV { float4 pos [[position]]; float2 l; float4 c [[flat]]; float4 k [[flat]]; };
    vertex StellaV stellaV(uint v [[vertex_id]], uint i [[instance_id]], const device Stella* S [[buffer(0)]], constant Vista& V [[buffer(1)]]) {
        StellaV o;
        o.pos = float4(2.0, 2.0, 2.0, 1.0); o.l = float2(0.0, 0.0); o.c = float4(0.0, 0.0, 0.0, 0.0); o.k = float4(0.0, 0.0, 0.0, 0.0);
        float3 h = gira(S[i].d.xyz, V);
        float m = S[i].d.w, z = dot(h, V.F.xyz);
        if (h.z < 0.0 || z < 0.03) { return o; }
        float2 p = punto(h, z, V);
        if (p.x < -12.0 || p.x > V.s.x + 12.0 || p.y < -12.0 || p.y > V.s.y + 12.0) { return o; }
        float e = clamp((V.a.x - length(p - V.s.xy * 0.5)) / 90.0, 0.0, 1.0);       // fioriscono dal centro
        // quelle che si vedono a occhio: bianche, gialle, azzurre; basse sull'orizzonte si spengono
        float bassa = m + (h.z < 0.3 ? (0.3 - h.z) * 6.0 : 0.0), a = 0.0, r = max(0.85, 2.25 - bassa * 0.34) * V.b.w;
        if (V.b.x > -1.6 && h.z > 0.02 && m < V.b.x + 0.8) { a = clamp((V.b.x - bassa) / 1.1 + 0.25, 0.0, 1.0) * e; }
        a *= 0.86 + 0.14 * sin(V.s.w * 5.0 + S[i].c.w);
        if (a <= 0.02) { a = 0.0; }
        // quelle deboli, che aggiunge JARVIS
        float w = 0.0, rw = m < 2.4 ? 1.5 : m < 3.6 ? 0.95 : 0.7;
        if (m < V.b.y && m >= V.b.z) { w = (m < 2.0 ? 0.5 : 0.5 - (m - 2.0) * 0.13) * e * (1.0 - 0.3 * V.a.z); }
        if (w < 0.04) { w = 0.0; }
        if (a <= 0.0 && w <= 0.0) { return o; }
        float alone = a > 0.0 && bassa < 1.8 ? r * 3.2 : 0.0;
        float2 q = angolo(v) * (max(max(a > 0.0 ? r : 0.0, alone), w > 0.0 ? rw : 0.0) + 1.0);
        o.pos = posto(p + q, V); o.l = q; o.c = float4(S[i].c.rgb, a); o.k = float4(r, alone, w, rw);
        return o;
    }
    fragment float4 stellaF(StellaV o [[stage_in]], constant Vista& V [[buffer(1)]]) {
        float d = length(o.l), n = clamp((o.k.x - d) * V.s.z + 0.5, 0.0, 1.0) * o.c.a;
        float g = o.k.y > 0.0 ? 0.22 * o.c.a * (1.0 - smoothstep(o.k.x * 0.6, o.k.y, d)) : 0.0;
        float w = clamp((o.k.w - d) * V.s.z + 0.5, 0.0, 1.0) * o.k.z, a = n + g * (1.0 - n);
        return float4(V.t.rgb * w + o.c.rgb * a * (1.0 - w), w + a * (1.0 - w));
    }

    // ── le righe delle figure ──
    struct Linea { float4 a; float4 b; };        // due stelle (J2000); quanto e nota la figura, quale figura
    struct LineaV { float4 pos [[position]]; float l; float w [[flat]]; float c [[flat]]; };
    vertex LineaV lineaV(uint v [[vertex_id]], uint i [[instance_id]], const device Linea* L [[buffer(0)]], constant Vista& V [[buffer(1)]]) {
        LineaV o;
        o.pos = float4(2.0, 2.0, 2.0, 1.0); o.l = 0.0; o.w = 0.0; o.c = 0.0;
        if (abs(L[i].b.w - V.t.w) < 0.5) { return o; }                             // l'agganciata la disegna la scena
        float3 a = gira(L[i].a.xyz, V), b = gira(L[i].b.xyz, V);
        if (a.z < -0.03 && b.z < -0.03) { return o; }
        float za = dot(a, V.F.xyz), zb = dot(b, V.F.xyz);
        if (za < 0.05 && zb < 0.05) { return o; }
        if (za < 0.05) { a = mix(a, b, (0.05 - za) / (zb - za)); za = 0.05; }
        else if (zb < 0.05) { b = mix(b, a, (0.05 - zb) / (za - zb)); zb = 0.05; }
        float2 p = punto(a, za, V), q = punto(b, zb, V), d = q - p;
        float n = length(d);
        if (n < 0.01) { return o; }
        float nota = L[i].a.w, w = nota < 1.5 ? 0.55 : 0.45, m = w + 1.0;
        float2 e = float2(-d.y, d.x) / n;
        float lato = (v & 2u) != 0u ? m : -m;
        o.pos = posto(((v & 1u) != 0u ? q : p) + e * lato, V); o.l = lato; o.w = w;
        o.c = (nota < 1.5 ? 0.36 : nota < 2.5 ? 0.24 : 0.13) * V.a.y * (1.0 + 0.5 * V.a.z);
        return o;
    }
    fragment float4 lineaF(LineaV o [[stage_in]], constant Vista& V [[buffer(1)]]) {
        float a = clamp((o.w - abs(o.l)) * V.s.z + 0.5, 0.0, 1.0) * o.c;
        return float4(V.t.rgb * a, a);
    }

    // ── le forme: riquadri, lettere, dischi, cerchi, bagliori, righe, la Luna, mezzi anelli ──
    struct Forma { float4 p; float4 q; float4 c; float4 u; };
    struct FormaV { float4 pos [[position]]; float2 l; float2 m [[flat]]; float2 uv; float4 q [[flat]]; float4 c [[flat]]; float4 u [[flat]]; };
    vertex FormaV formaV(uint v [[vertex_id]], uint i [[instance_id]], const device Forma* A [[buffer(0)]], constant Vista& V [[buffer(1)]]) {
        FormaV o;
        float4 p = A[i].p, q = A[i].q;
        float2 e = angolo(v);
        float bordo = q.z == 1.0 || q.z == 4.0 ? 0.0 : 1.0;                         // un punto in piu, per i bordi morbidi
        float2 l = e * (p.zw + bordo);
        o.l = l; o.m = p.zw; o.uv = mix(A[i].u.xy, A[i].u.zw, e * 0.5 + 0.5); o.q = q; o.c = A[i].c; o.u = A[i].u;
        o.pos = posto(p.xy + float2(l.x * q.x - l.y * q.y, l.x * q.y + l.y * q.x), V);
        return o;
    }
    fragment float4 formaF(FormaV o [[stage_in]], constant Vista& V [[buffer(1)]], texture2d<float> lettere [[texture(0)]]) {
        constexpr sampler liscio(filter::linear, address::clamp_to_edge);
        float s = V.s.z, a = 1.0;
        int k = int(o.q.z + 0.5);
        float4 c = o.c;
        if (k == 0) { a = clamp(min(o.m.x - abs(o.l.x), o.m.y - abs(o.l.y)) * s + 0.5, 0.0, 1.0); }
        else if (k == 1) { a = lettere.sample(liscio, o.uv).r; }
        else if (k == 2) { a = clamp((o.m.x - length(o.l)) * s + 0.5, 0.0, 1.0); }
        else if (k == 3) { a = clamp((o.q.w * 0.5 - abs(length(o.l) - (o.m.x - o.q.w * 0.5))) * s + 0.5, 0.0, 1.0); }
        else if (k == 4) { float d = length(o.l) / o.m.x; a = d < 0.35 ? mix(1.0, 0.3, d / 0.35) : 0.3 * clamp((1.0 - d) / 0.65, 0.0, 1.0); }
        else if (k == 5) {
            if (o.u.w > 0.5) { a = clamp((o.m.y - length(float2(max(abs(o.l.x) - (o.m.x - o.m.y), 0.0), o.l.y))) * s + 0.5, 0.0, 1.0); }
            else { a = clamp((o.m.y - abs(o.l.y)) * s + 0.5, 0.0, 1.0) * clamp((o.m.x - abs(o.l.x)) * s + 0.5, 0.0, 1.0); }
            if (o.u.x > 0.0) {
                float giro = o.u.x + o.u.y, x = o.l.x + o.m.x + o.u.z;
                x = x - giro * floor(x / giro);
                a *= clamp(min(x, o.u.x - x) * s + 0.5, 0.0, 1.0) + clamp((x - giro) * s + 0.5, 0.0, 1.0);
            }
        }
        else if (k == 7) {
            float2 e = float2(o.l.x, o.l.y / o.u.y), n = float2(o.l.x, o.l.y / (o.u.y * o.u.y));
            float r = length(e), g = max(length(n) / max(r, 0.001), 0.001);
            a = clamp((o.q.w * 0.5 - abs(r - o.u.x) / g) * s + 0.5, 0.0, 1.0) * clamp(o.l.y * o.u.z * s + 0.5, 0.0, 1.0);
        }
        else {
            float r = o.m.x, y = clamp(o.l.y / r, -1.0, 1.0), lume = clamp((o.l.x - r * (1.0 - 2.0 * o.u.x) * sqrt(1.0 - y * y)) * s + 0.5, 0.0, 1.0);
            float tondo = clamp((r - length(o.l)) * s + 0.5, 0.0, 1.0), sc = o.u.y * (1.0 - lume * c.a);
            float3 mista = c.rgb * c.a * lume + float3(0.47, 0.5, 0.557) * sc;
            float tutta = (c.a * lume + sc) * tondo;
            return float4(mista * tondo, tutta);
        }
        a = clamp(a, 0.0, 1.0) * c.a;
        return float4(c.rgb * a, a);
    }
    """
}

// MARK: - Quello che va alla scheda grafica

extension ScenaCielo {
    /// I numeri di questo fotogramma. `scala`: quanti pixel per punto.
    func vista(scala: Double) -> VistaCieloGPU {
        func f(_ v: V3, _ w: Double = 0) -> SIMD4<Float> { SIMD4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }
        let c = cielo, l = luci
        var v = VistaCieloGPU()
        v.r0 = f(c.r0); v.r1 = f(c.r1); v.r2 = f(c.r2)
        v.F = f(cam.F, cam.f); v.R = f(cam.R); v.U = f(cam.U)
        // i secondi ripartono ogni dieci minuti di 2π tondi: lo scintillio non perde precisione col telefono acceso da giorni
        v.s = SIMD4(Float(W), Float(H), Float(scala), Float(calmo ? 0 : ora.truncatingRemainder(dividingBy: 200 * Double.pi)))
        v.a = SIMD4(Float(l.aperta), Float(l.figure), Float(l.giorno), Float(velo))
        v.b = SIMD4(Float(l.occhio), Float(l.deboli), Float(l.da), Float(l.grandi))
        v.t = SIMD4(ScenaCielo.ciano.x, ScenaCielo.ciano.y, ScenaCielo.ciano.z, Float(l.scelta))
        v.k0 = f(l.zenit); v.k1 = f(l.mezzo); v.k2 = f(l.sotto); v.k3 = f(l.orizzonte); v.g = f(l.terra, l.citta)
        return v
    }

    /// Le stelle, una volta sola: direzione e luminosità, colore e scintillio.
    nonisolated static func stelle(_ d: DatiCielo) -> [SIMD4<Float>] {
        let col: [(Double, V3)] = [(-0.35, V3(165, 195, 255)), (0, V3(214, 226, 255)), (0.35, V3(250, 248, 245)), (0.75, V3(255, 238, 212)), (1.15, V3(255, 216, 170)), (1.7, V3(255, 190, 135))]
        var out: [SIMD4<Float>] = []
        out.reserveCapacity(d.n * 2)
        for i in 0..<d.n {
            let bv = d.tinta[i], k = min(col.count - 1, max(1, col.firstIndex { bv <= $0.0 } ?? col.count - 1)), a = col[k - 1], b = col[k]
            let u: Double = max(0, min(1, (bv - a.0) / (b.0 - a.0))), passo: V3 = (b.1 - a.1) * u, c: V3 = (a.1 + passo) / 255, v = d.dir[i]
            out.append(SIMD4(Float(v.x), Float(v.y), Float(v.z), Float(d.mag[i])))
            out.append(SIMD4(Float(c.x), Float(c.y), Float(c.z), Float((Double(i) * 1.7).truncatingRemainder(dividingBy: 2 * Double.pi))))
        }
        return out
    }
    /// Le righe delle figure: le due stelle, quanto è nota la figura, quale figura.
    nonisolated static func linee(_ d: DatiCielo) -> [SIMD4<Float>] {
        var out: [SIMD4<Float>] = []
        for (k, f) in d.figure.enumerated() {
            for l in f.linee where l.count > 1 {
                for i in 1..<l.count {
                    let a = d.dir[l[i - 1]], b = d.dir[l[i]]
                    out.append(SIMD4(Float(a.x), Float(a.y), Float(a.z), Float(f.rango)))
                    out.append(SIMD4(Float(b.x), Float(b.y), Float(b.z), Float(k)))
                }
            }
        }
        return out
    }
}
