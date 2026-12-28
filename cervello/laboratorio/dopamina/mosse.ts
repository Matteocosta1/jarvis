const X = JSON.parse(Deno.readTextFileSync("/home/claude/lab/cingolo/risposte.json")); const c: Record<string, number> = {}; const es: Record<string, string[]> = {};
for (const x of X) for (const m of [...dopaMossa(x.r), ...(dopaMossa(x.r).length ? [] : ["niente"])]) { c[m] = (c[m] ?? 0) + 1; (es[m] ??= []).push(x.r.slice(0, 150)); }
console.log(X.length, JSON.stringify(c)); for (const m of ["consiglio", "domanda", "battuta", "parere"]) { console.log("·", m); for (const e of (es[m] ?? []).slice(0, 14)) console.log("    ", e.replace(/\n/g, " ")); }
