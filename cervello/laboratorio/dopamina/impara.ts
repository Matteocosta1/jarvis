// quanto ci mette a imparare un gusto vero, e quante volte ne inventa uno che non c'è. Un signore finto con gusti decisi da me; le frequenze (reazioni, mosse, errori del riconoscimento) sono quelle misurate
let seme = 77; const caso = () => { seme = (seme * 1664525 + 1013904223) >>> 0; return seme / 4294967296; };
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
const N = 400, GG = [3, 7, 14, 30]; const gusti: G = { "consiglio|chiacchiera": -.9, "battuta|chiacchiera": .9, "domanda|chiacchiera": -.6 };
const si: any = {}, falsi: any = {}, contro: any = {};
for (let i = 0; i < N; i++) { const V = vita(gusti, GG); for (const g of GG) { for (const k of Object.keys(gusti)) { const w = V[g][k]; (si[k] ??= {})[g] = (si[k][g] ?? 0) + (mostra(w) && Math.sign(w.v) === Math.sign(gusti[k]) ? 1 : 0); contro[g] = (contro[g] ?? 0) + (mostra(w) && Math.sign(w.v) !== Math.sign(gusti[k]) ? 1 : 0); }
  for (const [a] of MOS) for (const [m] of MOM) { const k = `${a}|${m}`; if (gusti[k] !== undefined) continue; (falsi[g] ??= [0, 0]); falsi[g][1]++; if (mostra(V[g][k])) falsi[g][0]++; } } }
console.log("gusti veri riconosciuti, % delle vite finte"); for (const k of Object.keys(gusti)) console.log("  ", k.padEnd(24), GG.map((g) => `${g} giorni ${(100 * si[k][g] / N).toFixed(0)} %`).join(" · "));
console.log("al contrario del vero:", GG.map((g) => `${g}g ${contro[g]}`).join(" · "), "su", N * 3); console.log("gusti inventati (caselle senza un gusto vero):", GG.map((g) => `${g}g ${(100 * falsi[g][0] / falsi[g][1]).toFixed(1)} %`).join(" · "));
let g2 = 0, g3 = 0; for (let i = 0; i < N; i++) { const V = vita({ "battuta|chiacchiera": .9 }, [30, 60], { dopo: 30, gusti: { "battuta|chiacchiera": -.9 } }); if (mostra(V[30]["battuta|chiacchiera"]) && V[30]["battuta|chiacchiera"].v > 0) g2++; if (V[60]["battuta|chiacchiera"].v < 0) g3++; }
console.log(`cambia idea dopo 30 giorni: prima lo sapeva ${(100 * g2 / N).toFixed(0)} %, un mese dopo ha cambiato verso ${(100 * g3 / N).toFixed(0)} %`);
