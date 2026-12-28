const N = JSON.parse(Deno.readTextFileSync("/home/claude/lab/vero/nuove.json")), M = JSON.parse(Deno.readTextFileSync("/home/claude/lab/corte/momenti.json")); let a = 0, b = 0;
for (const x of [...M, ...N]) if (SUL_FUNZIONAMENTO.test(x.f)) { const s = menteSintomo(x.f); a++; if (s) b++; console.log(s ? "SÌ" : "no", x.f.slice(0, 175)); } console.log(b, "su", a);
