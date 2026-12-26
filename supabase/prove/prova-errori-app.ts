// Gli errori di jarvis-app come li legge il signore: le funzioni vere (umano, alleCh, sonoLeCh) prese dal file della funzione, senza rete.
// Gratis: node --experimental-strip-types --no-warnings supabase/prove/prova-errori-app.ts
import { readFileSync } from "node:fs";
const s = readFileSync(new URL("../functions/jarvis-app/index.ts", import.meta.url), "utf8");
const prendi = (da: RegExp) => { const i = s.search(da); if (i < 0) throw new Error("manca " + da); let p = 0, j = i, a = false; for (; j < s.length; j++) { if (s[j] === "{") { p++; a = true; } else if (s[j] === "}") { p--; if (a && p === 0) { j++; break; } } } return s.slice(i, j); };
const riga = (da: RegExp) => { const i = s.search(da); if (i < 0) throw new Error("manca " + da); return s.slice(i, s.indexOf("\n", i)); };
const codice = "class Detto extends Error {}\n" + prendi(/function umano\(/) + "\n" + riga(/const alleCh/) + "\n" + riga(/const sonoLeCh/) + "\nglobalThis.__f = { umano, alleCh, sonoLeCh, Detto };";
import { stripTypeScriptTypes } from "node:module";
new Function(stripTypeScriptTypes(codice))();
const { umano, alleCh, sonoLeCh, Detto } = (globalThis as any).__f;
const corpo = '{"type":"error","error":{"type":"invalid_request_error","message":"Your credit balance is too low to access the Anthropic API. Please go to Plans & Billing to upgrade or purchase credits."},"request_id":"x"}'.slice(0, 160);
const prove: [string, string, string][] = [
  ["credito finito", umano(new Error(`il modello non risponde (400): ${corpo}`)), "il credito Anthropic è finito"],
  ["400 qualsiasi", umano(new Error('il modello non risponde (400): {"type":"error","error":{"type":"invalid_request_error","message":"max_tokens: too large"}}')), "il modello non ha accettato la richiesta"],
  ["429", umano(new Error('il modello non risponde (429): {}')), "il modello ha troppe richieste in questo momento"],
  ["529", umano(new Error('il modello non risponde (529): overloaded')), "il modello è occupato"],
  ["401", umano(new Error('il modello non risponde (401): {}')), "la chiave del modello non va"],
  ["tempo", umano(Object.assign(new Error("signal timed out"), { name: "TimeoutError" }), "la ricerca"), "la ricerca non ha risposto in tempo"],
  ["detto", umano(new Detto("il file non è completo")), "il file non è completo"],
  ["alle", alleCh("8:00"), "alle 8:00"], ["all'una", alleCh("1:10"), "all'1:10"], ["alle 10", alleCh("10:10"), "alle 10:10"], ["alle 13", alleCh("13:05"), "alle 13:05"],
  ["sono le", sonoLeCh("16:55"), "sono le 16:55"], ["è l'una", sonoLeCh("1:10"), "è l'1:10"], ["sono le 11", sonoLeCh("11:00"), "sono le 11:00"],
];
let no = 0; for (const [n, a, b] of prove) { const ok = a === b; if (!ok) no++; console.log(ok ? "✓" : "✗", n, "→", a); }
console.log(no ? `${no} ROSSE` : `TUTTE VERDI ${prove.length}`);
if (no) process.exit(1);
