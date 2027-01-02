// Una scheda grafica finta: esegue i programmi VERI del reattore (LuceReattore.programma) e disegna come Metal: quattro campioni per punto, lo stampo che fa
// valere un gruppo una volta sola, le due miscele (somma e sotto). Legge i pezzi da pezzi.bin, scrive luce.rgba.
#include "programma.metal"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
#include <cstdint>
#include <vector>
#include <cstring>
using std::vector;
struct Pezzo { int tipo; Gruppo g; Tonda t; };
int main(int n, char **v) {
    FILE *f = fopen(v[1], "rb"); int N = atoi(v[3]), quanti, tratti; fread(&quanti, 4, 1, f); fread(&tratti, 4, 1, f);
    vector<Pezzo> pezzi(quanti); vector<float4> foglio(tratti);
    for (auto &p : pezzi) { float q[24]; fread(&p.tipo, 4, 1, f); fread(q, 4, 24, f);
        if (p.tipo == 0) { memcpy(&p.g.colore, q, 16); memcpy(&p.g.forma, q + 4, 16); p.g.quali.x = (int)q[8]; p.g.quali.y = (int)q[9]; p.g.quali.z = (int)q[10]; p.g.quali.w = 0; } else memcpy(&p.t, q, 96); }
    for (auto &p : foglio) { float q[4]; fread(q, 4, 4, f); p = f4(q[0], q[1], q[2], q[3]); } fclose(f);
    vector<float> C((size_t)N * N * 16, 0); vector<uint8_t> S((size_t)N * N * 4, 0);
    const float PX[4] = {.375f, .875f, .125f, .625f}, PY[4] = {.125f, .375f, .625f, .875f};
    Vista vista; vista.s = f4(170, 170, N / 340.0f, 0);
    long frammenti = 0;
    auto triangolo = [&](const float2 *s, const float2 *p, int ref, bool sotto, auto luce) {
        float ar = (s[1].x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (s[1].y - s[0].y); if (std::fabs(ar) < 1e-9f) return;
        int x0 = std::max(0, (int)std::floor(std::min({s[0].x, s[1].x, s[2].x}))), x1 = std::min(N - 1, (int)std::floor(std::max({s[0].x, s[1].x, s[2].x})));
        int y0 = std::max(0, (int)std::floor(std::min({s[0].y, s[1].y, s[2].y}))), y1 = std::min(N - 1, (int)std::floor(std::max({s[0].y, s[1].y, s[2].y})));
        for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) { bool calcolato = false; float4 c;
            for (int k = 0; k < 4; k++) { float X = x + PX[k], Y = y + PY[k];
                float a = ((s[1].x - X) * (s[2].y - Y) - (s[2].x - X) * (s[1].y - Y)) / ar, b = ((s[2].x - X) * (s[0].y - Y) - (s[0].x - X) * (s[2].y - Y)) / ar, g = 1 - a - b;
                if (a < 0 || b < 0 || g < 0) continue; size_t i = ((size_t)y * N + x) * 4 + k;
                if (ref) { if (S[i] == ref) continue; S[i] = ref; }
                if (!calcolato) { float cx = x + .5f, cy = y + .5f, aa = ((s[1].x - cx) * (s[2].y - cy) - (s[2].x - cx) * (s[1].y - cy)) / ar, bb = ((s[2].x - cx) * (s[0].y - cy) - (s[0].x - cx) * (s[2].y - cy)) / ar;
                    c = luce(f4(cx, cy, 0, 1), p[0] * aa + p[1] * bb + p[2] * (1 - aa - bb)); calcolato = true; frammenti++; }
                float *q = &C[i * 4], da = sotto ? 1 - q[3] : 1; for (int j = 0; j < 4; j++) q[j] = std::round(std::min(1.0f, std::max(0.0f, q[j] + c[j] * da)) * 255) / 255; } } };
    int ref = 0;
    for (auto &p : pezzi) { ref++;
        if (p.tipo == 0) { int nv = p.g.forma.y == 1 || p.g.forma.y == 2 ? 18 : 4; for (int i = 0; i < p.g.quali.y; i++) { vector<Tratto> T(nv); vector<float2> s(nv), q(nv);
                for (int k = 0; k < nv; k++) { T[k] = trattoV(k, i, foglio.data(), vista, p.g); s[k] = f2((T[k].pos.x + 1) * .5f * N, (1 - T[k].pos.y) * .5f * N); q[k] = T[k].p; }
                for (int k = 0; k + 2 < nv; k++) triangolo(&s[k], &q[k], (ref - 1) % 255 + 1, p.g.quali.z == 1, [&](float4 pos, float2 pp) { Tratto t = T[k]; t.pos = pos; t.p = pp; return trattoF(t, vista); }); } }
        else { Alone T[4]; float2 s[4], q[4]; for (int k = 0; k < 4; k++) { T[k] = tondaV(k, vista, p.t); s[k] = f2((T[k].pos.x + 1) * .5f * N, (1 - T[k].pos.y) * .5f * N); q[k] = T[k].p; }
            for (int k = 0; k + 2 < 4; k++) triangolo(&s[k], &q[k], 0, false, [&](float4 pos, float2 pp) { Alone t; t.pos = pos; t.p = pp; return tondaF(t, vista, p.t); }); } }
    vector<uint8_t> o((size_t)N * N * 4); for (size_t i = 0; i < (size_t)N * N; i++) for (int j = 0; j < 4; j++) { float m = 0; for (int k = 0; k < 4; k++) m += C[(i * 4 + k) * 4 + j]; o[i * 4 + j] = (uint8_t)std::lround(m / 4 * 255); }
    f = fopen(v[2], "wb"); fwrite(o.data(), 1, o.size(), f); fclose(f); printf("%ld", frammenti); return 0; }
