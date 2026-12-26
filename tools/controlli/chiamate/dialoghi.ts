// I dialoghi interi delle chiamate: l'app vera (compilata qui, banco.swift) che parla col server vero (le funzioni di jarvis-app, prova-chiamate.ts) su un database finto e lo
// stesso orologio fermo. Gratis, senza rete. dialoghi.txt: «== ora · titolo», «frase → quello che dice JARVIS», «= quello che resta in programma», «@ora → la telefonata».
//   node --experimental-strip-types --no-warnings dialoghi.ts <banco> <dialoghi.txt> [scrivi]      (`scrivi`: riscrive il file con le risposte di adesso, da rileggere)
import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { readFileSync, writeFileSync } from "node:fs";
import { serviChiamate, chiamateInProgramma, finisci, tavole, spinte, notifiche } from "../../../supabase/prove/prova-chiamate.ts";

const [banco, file, modo] = process.argv.slice(2), VeraData = Date;
const ferma = (quando: string) => { const t = +new VeraData(quando); (globalThis as any).Date = class extends VeraData { constructor(...a: any[]) { super(...(a.length ? a : [t]) as [any]); } static now() { return t; } }; };
const app = spawn(banco, [], { env: { ...process.env, TZ: "Europe/Rome" }, stdio: ["pipe", "pipe", "inherit"] });
const righe = createInterface({ input: app.stdout })[Symbol.asyncIterator]();
const manda = (x: unknown) => app.stdin.write(JSON.stringify(x) + "\n");
async function di(frase: string): Promise<string> {
  manda({ frase });
  for (;;) {
    const { value, done } = await righe.next();
    if (done) throw new Error("l'app si è chiusa su «" + frase + "»");
    if (value.startsWith("DICE ")) return value.slice(5);
    if (!value.startsWith("CHIAMA ")) continue;
    const c = JSON.parse(value.slice(7)), r: any = await serviChiamate(c.azione, c);
    await finisci();
    manda(r.corpo);
  }
}
const roma = (x: string) => new VeraData(x).toLocaleString("sv-SE", { timeZone: "Europe/Rome" }).slice(0, 16);
const resta = () => tavole.jarvis_chiamate.filter((c) => c.stato === "attesa").map((c) => roma(c.quando) + (c.regola ? ` [${c.regola.giorni.join("")}${c.regola.fino ? " fino " + c.regola.fino : ""}${c.regola.salta ? " salta " + c.regola.salta.join(" ") : ""}]` : "")).sort().join(" | ");
const uscita: string[] = [];
let si = 0, no = 0, titolo = "";
const vedi = (cosa: string, avuto: string, atteso: string | undefined) => {
  if (avuto === atteso) si++; else { no++; if (modo !== "scrivi") console.log(`✗ [${titolo}] ${cosa}\n    ora:    ${avuto}\n    doveva: ${atteso}`); }
};
for (const riga of readFileSync(file, "utf8").split("\n")) {
  const x = riga.trim();
  if (!x || x.startsWith("//")) { uscita.push(riga); continue; }
  if (x.startsWith("== ")) {
    const [, ora, nome] = x.match(/^== (\S+) · (.*)$/)!;
    titolo = nome; ferma(ora); manda({ ora });
    for (const k of Object.keys(tavole)) tavole[k] = [];
    tavole.jarvis_voip.push({ token: "a".repeat(64) }); spinte.length = 0; notifiche.length = 0;
    uscita.push(x);
  } else if (x.startsWith("@")) {
    const [ora, atteso] = x.slice(1).split(" → ");
    ferma(ora); manda({ ora });
    const n = await chiamateInProgramma(new Date()); await finisci();
    const avuto = n ? spinte.at(-1)?.detto ?? "" : "niente";
    vedi(x, avuto, atteso); uscita.push(`@${ora} → ${avuto}`);
  } else if (x.startsWith("=")) {
    vedi("in programma", resta(), x.slice(1).trim()); uscita.push(`= ${resta()}`.trim());
  } else {
    const [frase, atteso] = x.split(" → "), avuto = await di(frase);
    vedi(`«${frase}»`, avuto, atteso); uscita.push(`${frase} → ${avuto}`);
  }
}
app.stdin.end();
if (modo === "scrivi") writeFileSync(file, uscita.join("\n"));
console.log(modo === "scrivi" ? "riscritto: da rileggere riga per riga" : no ? `${no} ROSSE su ${si + no}` : `TUTTI GIUSTI ${si}`);
process.exit(no && modo !== "scrivi" ? 1 : 0);
