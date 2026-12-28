// quanto ci mette a imparare un gusto vero, e quante volte ne inventa uno che non c'è. Un signore finto con gusti decisi da me; le frequenze (reazioni, mosse, errori del riconoscimento) sono quelle misurate
let seme = 20261228; const caso = () => { seme = (seme * 1664525 + 1013904223) >>> 0; return seme / 4294967296; };
const MOM: [string, number][] = [["chiacchiera", .55], ["lavoro", .30], ["giu", .08], ["su", .07]], MOS: [string, number][] = [["domanda", .32], ["consiglio", .12], ["battuta", .10], ["parere", .06], ["corta", .15], ["lunga", .04]];
const TURNI = 70, REAZIONI = .21, PRESE = .74, FALSE = .02;   // turni al giorno, reazioni vere, quante ne riconosce, quante ne vede dove non ci sono
type G = Record<string, number>;
function vita(gusti: G, giorni: number[], cambia?: { dopo: number; gusti: G }): Record<number, Record<string, { v: number; n: number }>> {
  const R: DopaRiga[] = [], out: any = {}, t0 = 1.7e12, max = Math.max(...giorni);
  for (let g = 0; g < max; g++) { const G0 = cambia && g >= cambia.dopo ? cambia.gusti : gusti;
    for (let k = 0; k < TURNI; k++) { let x = caso(); const m = MOM.find(([, p]) => (x -= p) < 0)?.[0] ?? "chiacchiera", mo = MOS.filter(([, p]) => caso() < p).map(([a]) => a); if (!mo.length) continue;
      const th = mo.reduce((s, a) => s + (G0[`${a}|${m}`] ?? 0), 0); let r = 0;
      if (caso() < REAZIONI) { const piu = 1 / (1 + Math.exp(-2.2 * th - .1)); const segno = caso() < piu ? 1 : -1; if (caso() < PRESE) r = segno * (caso() < .45 ? 2 : 1); } else if (caso() < FALSE) r = caso() < .5 ? 1 : -1;
      if (r) R.push({ quando: t0 + g * 86400_000 + k * 600_000, mosse: mo, momento: m, premio: r }); }
    if (giorni.includes(g + 1)) out[g + 1] = dopaValori(R, t0 + (g + 1) * 86400_000); }
  return out;
}
const mostra = (w?: { v: number; n: number }) => !!w && w.n >= DOPA.prove && Math.abs(w.v) >= DOPA.soglia;

const GG = [7, 14, 30], gusti: G = { "consiglio|chiacchiera": -.9, "battuta|chiacchiera": .9, "domanda|chiacchiera": -.6 };
// le stesse vite per tutte le manopole: si registrano le reazioni una volta sola
const N = 160, VITE: DopaRiga[][] = []; const vero = dopaValori; let presa: DopaRiga[] = [];
for (let i = 0; i < N; i++) { const R: DopaRiga[] = [], t0 = 1.7e12; for (let g = 0; g < 30; g++) for (let k = 0; k < TURNI; k++) { let x = caso(); const m = MOM.find(([, p]) => (x -= p) < 0)?.[0] ?? "chiacchiera", mo = MOS.filter(([, p]) => caso() < p).map(([a]) => a); if (!mo.length) continue;
  const th = mo.reduce((s, a) => s + (gusti[`${a}|${m}`] ?? 0), 0); let r = 0; if (caso() < REAZIONI) { const segno = caso() < 1 / (1 + Math.exp(-2.2 * th - .1)) ? 1 : -1; if (caso() < PRESE) r = segno * (caso() < .45 ? 2 : 1); } else if (caso() < FALSE) r = caso() < .5 ? 1 : -1;
  if (r) R.push({ quando: t0 + g * 86400_000 + k * 600_000, mosse: mo, momento: m, premio: r }); } VITE.push(R); }
for (const passoMin of [.04, .08]) for (const partenza of [2, 4]) for (const [soglia, prove] of [[.34, 4], [.28, 6], [.24, 8], [.2, 10]]) { Object.assign(DOPA, { passoMin, partenza, soglia, prove }); const si: number[] = [0, 0, 0], inv: number[] = [0, 0, 0], di: number[] = [0, 0, 0]; let contro = 0;
  for (const R of VITE) GG.forEach((g, q) => { const V = dopaValori(R.filter((r) => r.quando < 1.7e12 + g * 86400_000), 1.7e12 + g * 86400_000); for (const [k, w] of Object.entries(V)) { const m = mostra(w); if (gusti[k] !== undefined) { if (m && Math.sign(w.v) === Math.sign(gusti[k])) si[q]++; else if (m) contro++; } else { di[q]++; if (m) inv[q]++; } } });
  console.log(`passoMin ${passoMin} partenza ${partenza} soglia ${soglia} prove ${prove} | veri ${GG.map((g, q) => `${g}g ${(100 * si[q] / (3 * N)).toFixed(0)}`).join(" ")} | inventati ${GG.map((g, q) => `${g}g ${(100 * inv[q] / di[q]).toFixed(1)}`).join(" ")} | contro ${contro}`); }
