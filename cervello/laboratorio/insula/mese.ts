// quattrocento mesi di vita finta con le frequenze vere (295 frasi, 72 conversazioni, 43 giorni): com'è l'umore quando gli chiede come sta, e se resta incastrato
let S = 7; const r = () => (S = (S * 16807) % 2147483647) / 2147483647, pois = (l: number) => { let k = 0, p = 1; const L = Math.exp(-l); do { k++; p *= r(); } while (p > L); return k - 1; };
const H = 3600_000, conta: Record<string, number> = {}, serieDi: Record<string, number> = {}, oreDi: Record<string, number> = {}; let chiede = 0, neg = 0, ore = 0, lungo = 0, cambi = 0, conv = 0, massimo = 0, sen = 0, mist = 0;
for (let m = 0; m < 150; m++) {
  const premi: any[] = [], stati: any[] = []; let serie = 0, chi = "", ser2 = 0;
  for (let g = 0; g < 30; g++) {
    const G = Date.parse("2026-11-08T00:00:00+01:00") + (m * 0 + g) * 24 * H, C = Array.from({ length: pois(4) }, () => G + (8 + r() * 18) * H).sort((a, b) => a - b);
    for (const t0 of C) {
      conv++; if (r() < .14) { chiede++; const u = insulaUmore(insulaEventi(stati.filter((s) => s.quando <= t0), premi.filter((p) => p.quando <= t0), t0, 0), t0); conta[u.nome] = (conta[u.nome] ?? 0) + 1; if (u.misto) mist++; if (u.nome === "sereno") sen++; }
      let segno = 0; const n = 1 + pois(4), giuC = r() < .1, suC = !giuC && r() < .18;
      for (let k = 0; k < n; k++) { const t = t0 + k * 60_000, x = r();
        if (x < .081) premi.push({ quando: t, mosse: r() < .3 ? ["battuta"] : [], momento: "su", premio: r() < .7 ? 2 : 1 }); else if (x < .128) premi.push({ quando: t, mosse: ["corta"], momento: "lavoro", premio: r() < .5 ? -2 : -1 });
        if (r() < .5) stati.push({ quando: t, vuole: "", sta: giuC ? (r() < .5 ? "stanco" : "giù") : suC ? "allegro" : "neutro", mosse: [], momento: "" });
        const v = insulaUmore(insulaEventi(stati, premi.slice(-80), t), t).v; if (segno && v && Math.sign(v) !== segno) cambi++; if (v) segno = Math.sign(v); massimo = Math.max(massimo, Math.abs(v)); } }
    for (let h = 0; h < 24; h++) { const t = G + h * H, U = insulaUmore(insulaEventi(stati.filter((s) => s.quando <= t), premi.filter((p) => p.quando <= t).slice(-80), t), t); ore++; oreDi[U.nome] = (oreDi[U.nome] ?? 0) + 1; ser2 = U.nome === chi ? ser2 + 1 : 1; chi = U.nome; serieDi[chi] = Math.max(serieDi[chi] ?? 0, ser2); const v = U.v; if (v < 0) { neg++; serie++; lungo = Math.max(lungo, serie); } else serie = 0; }
  }
}
const pc = (x: number, y: number) => `${Math.round(1000 * x / y) / 10} %`;
console.log("quando gli chiede come sta:", Object.entries(conta).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${pc(n, chiede)}`).join(" · "), "| misto", pc(mist, chiede)); console.log("ore con l'umore sotto zero", pc(neg, ore), "| serie più lunga", lungo, "ore | cambi di segno a conversazione", (cambi / conv).toFixed(3), "| massimo", massimo.toFixed(2));

console.log("ore:", Object.entries(oreDi).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${pc(n, ore)} (di fila al massimo ${serieDi[k]} h)`).join(" · "));
