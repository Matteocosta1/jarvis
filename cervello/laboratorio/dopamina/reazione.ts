// le reazioni riconosciute dal codice contro le mie etichette. Taratura: 295 frasi (viste mentre scrivevo le regole); prova: 40 frasi etichettate prima delle regole
const M = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/momenti.json")), E = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/etichette_reazione.json")).reazione;
const M2 = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/momenti2.json")), E2 = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/etichette_reazione2.json"));
function misura(nome: string, X: any[], e: Record<string, number | null>, mostra: boolean) {
  let vp = 0, fp = 0, fn = 0, versoSbagliato = 0, giusti = 0; const err: string[] = [];
  X.forEach((x, i) => { const v = e[String(i)]; if (v === null) return; const a = Math.sign(v ?? 0), r = Math.sign(dopaReazione(x.f, x.p));
    if (r === a) { giusti++; if (a) vp++; } else { if (r) fp++; if (a) fn++; if (r && a) versoSbagliato++; err.push(`${i} ${a}→${r} | ${x.f.slice(0, 130)}`); } });
  console.log(`${nome}: precisione ${vp}/${vp + fp} = ${(100 * vp / (vp + fp)).toFixed(0)} % · trovate ${vp}/${vp + fn} = ${(100 * vp / (vp + fn)).toFixed(0)} % · verso opposto ${versoSbagliato} · giuste ${giusti}/${X.length}`);
  if (mostra) for (const s of err) console.log("   ", s);
}
misura("taratura", M, E, true); misura("prova", M2, E2, true);
