// le 41 risposte vere che JARVIS aveva segnato come «promessa vuota»: che cosa fa il freno, frase per frase
const P = JSON.parse(Deno.readTextFileSync("/home/claude/lab/vero/promesse_vuote.json"));
P.forEach((x: any, i: number) => {
  const c: any = { davanti: "", sua: "", parole: [], vuole: "", ora: null, mie: [], strumenti: [] }; const F = String(x.x).split(/(?<=[.!?…])\s+|\n+/).filter((f) => /\p{L}/u.test(f)); let prima = true;
  for (const f of F) { const e = cingoloGuarda(f, c, prima); prima = false; if (e.length) console.log(i, e.map((z) => z.perche + ":" + z.cosa.slice(0, 40)).join(" | "), "→", f.slice(0, 170)); }
});
