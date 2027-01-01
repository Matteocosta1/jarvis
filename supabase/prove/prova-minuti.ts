// Costi › SVILUPPO: i minuti di GitHub come li conta il cervello. sviluppo(), altriPrivati() e githubControllo() VERE, con GitHub,
// database e orologio finti. Gratis: node --experimental-strip-types --no-warnings supabase/prove/prova-minuti.ts
import { readFileSync } from "node:fs";
import { stripTypeScriptTypes } from "node:module";
const s = readFileSync(new URL("../functions/jarvis/index.ts", import.meta.url), "utf8");
const tra = (da: string, a: string) => { const i = s.indexOf(da), j = s.indexOf(a, i + 1); if (i < 0 || j < 0) throw new Error("manca " + da); return s.slice(i, j); };
const riga = (da: string) => tra(da, "\n");
const codice = [riga("const num = (x: unknown)"), riga("const r2 = (x: number)"), riga("const oggiRoma = "), riga("const fmtData = "), riga("const quando = (iso"),
  tra("function mezzanotteRoma(", "/// Dollari di una riga di consumi"), tra("const REPO_SVILUPPO = ", "// ───────── Scanner alimentare"),
  tra("/// L'ultimo controllo di compilazione", "/// 2C: il progetto Xcode")].join("\n");
type Mondo = any;
/// Un mondo finto fermo a un'ora: i giri di JARVIS, i lavori, il conto, il database.
function mondo(ora: string, m: Mondo) {
  m.cache ??= {}; m.lette = [] as string[];
  const T = Date.parse(ora);
  class Orologio extends Date { constructor(...a: any[]) { if (a.length) super(...(a as [any])); else super(T); } static now() { return T; } }
  const gh = async (q: string) => { m.lette.push(q);
    const l = q.match(/runs\/(\d+)\/jobs/); if (l) { const v = m.lavori[l[1]]; if (v === undefined) throw new Error("GitHub 502"); return { jobs: v }; }
    if (q.includes("/annotations")) return [];
    if (q.includes("/actions/runs?")) { const e = q.match(/status=(\w+)/)?.[1]; const g = m.giri.filter((x: any) => !e || x.conclusion === e); return { total_count: g.length, workflow_runs: g }; }
    if (q.startsWith("/user/repos")) return m.repo;
    if (q.includes("/settings/billing/usage")) { if (!m.conto) throw new Error("GitHub 403"); return { usageItems: m.conto }; }
    if (/^\/repos\/[^/]+\/[^/]+$/.test(q)) return { private: m.privato };
    return null; };
  const db = { from: (tab: string) => { const q: any = { select: () => q, gte: () => q, order: () => q, limit: async () => ({ data: m.report ?? [] }),
    eq: (_c: string, k: string) => ({ maybeSingle: async () => m.dbRotto ? { data: null, error: { message: "giù" } } : { data: m.cache[k] ? { valore: m.cache[k] } : null, error: null } }),
    upsert: async (r: any) => { m.cache[r.chiave] = r.valore; return {}; } }; return q; } };
  const f: any = {};
  new Function("m", "f", "Date", "gh", "db", "fetch", stripTypeScriptTypes(`const Deno = { env: { get: () => undefined } }; const GITHUB = "x", GH = ""; const RAMO_XCODE = {}; const ghRepo = async () => ({ name: "jarvis", full_name: "Matteocosta1/jarvis" });
${codice}\nf.sviluppo = sviluppo; f.controllo = githubControllo;`))(m, f, Orologio, gh, db, async () => ({ ok: false, status: 404 }));
  return f;
}
const piu = (t: string, min: number) => new Date(Date.parse(t) + min * 60000).toISOString();
let id = 100;
/// Un giro con i suoi lavori: [etichetta, minuti, com'è finito, macchina]
function giro(m: Mondo, t: string, conclusion: string, lavori: [string, number, string?, boolean?][], name = "Compila", titolo = "16.0 (1) · prova [compila]") {
  const n = id++, fine = Math.max(...lavori.map((l) => l[1]));
  m.giri.push({ id: n, name, display_title: titolo, conclusion, status: "completed", run_started_at: t, updated_at: piu(t, fine + 0.3), head_sha: "abcdef0", head_branch: "claude/build-23", html_url: "" });
  m.lavori[n] = lavori.map(([e, min, c = conclusion, con = true]) => ({ id: n, labels: [e], conclusion: c, runner_name: con ? "GitHub Actions 1" : "", steps: con ? [{ conclusion: c, name: "Compila" }] : [], started_at: t, completed_at: piu(t, min) }));
  return n;
}
const nuovo = (altro: any = {}): Mondo => ({ giri: [], lavori: {}, privato: true, conto: [], repo: [{ name: "jarvis", full_name: "Matteocosta1/jarvis", private: true }, { name: "Discogs", full_name: "Matteocosta1/Discogs", private: false },
  { name: "discosizer", full_name: "Matteocosta1/discosizer", private: true }], cache: { github_visibilita: { cambi: [{ dal: "2026-12-28T14:30:00.000Z", privato: true }] } }, ...altro });
const voce = (date: string, repositoryName: string, grossAmount: number, unitType = "Minutes") => ({ date, repositoryName, grossAmount, unitType, product: "actions" });
let no = 0, n = 0;
const prova = (nome: string, a: unknown, b: unknown) => { n++; const ok = JSON.stringify(a) === JSON.stringify(b); if (!ok) no++; console.log(ok ? "✓" : "✗", nome, "→", JSON.stringify(a), ok ? "" : `(atteso ${JSON.stringify(b)})`); };

{ // il 28 dicembre: prima delle 15:30 era pubblico, poi un controllo da 16 minuti
  const m = nuovo(); giro(m, "2026-12-27T23:03:55Z", "success", [["xcode-27", 16.3]]); giro(m, "2026-12-28T03:12:57Z", "success", [["xcode-27", 16.2]]);
  giro(m, "2026-12-28T03:44:39Z", "failure", [["xcode-27", 15, "cancelled", false]]); giro(m, "2026-12-13T16:58:00Z", "failure", [["xcode-27", 12]]);
  giro(m, "2026-12-28T04:20:18Z", "success", [["macos-15", 50], ["xcode-27", 58], ["ubuntu-latest", 0.4]], "Tocco", "Tutti i gesti"); giro(m, "2026-12-28T15:20:00Z", "success", [["xcode-27", 15.7]]);
  const v = await mondo("2026-12-28T16:00:00Z", m).sviluppo();
  prova("28 dic: minuti, soglia, restano, dollari", [v.minuti, v.soglia, v.restano, v.oltre, v.dollari, v.repository], [16, 193, 177, false, 0.99, "privato"]);
  prova("28 dic: controlli, verdi, rossi, annullati", [v.controlli, v.verdi, v.rossi, v.annullati], [6, 4, 1, 1]);
  prova("28 dic: ultimi", v.ultimi.slice(0, 4).map((u: any) => [u.cosa, u.costo, u.ko]), [["Compila 16.0 (1)", "16 min", false], ["Tocco", "gratis", false], ["Compila 16.0 (1)", "non partito", false], ["Compila 16.0 (1)", "gratis", false]]);
  prova("28 dic: legge solo i lavori che servono", m.lette.filter((q: string) => q.includes("/jobs")).length, 3);
}
{ // gennaio: tutto privato, un giro lungo da pubblico in mezzo, un altro repository privato
  const m = nuovo(); m.cache.github_visibilita.cambi.push({ dal: "2027-01-10T22:00:00.000Z", privato: false }, { dal: "2027-01-11T07:00:00.000Z", privato: true }); m.cache.github_privati = { discosizer: "" };
  for (let k = 2; k < 7; k++) giro(m, `2027-01-0${k}T10:00:00Z`, "success", [["xcode-27", 15.5]]);
  giro(m, "2027-01-11T01:00:00Z", "success", [["macos-15", 110], ["xcode-27", 120]], "Tocco"); giro(m, "2027-01-11T09:00:00Z", "cancelled", [["xcode-27", 4.2]]); giro(m, "2027-01-12T09:00:00Z", "cancelled", [["xcode-27", 0, "cancelled", false]]);
  m.conto = [voce("2027-01-03T10:00:00Z", "discosizer", 0.992), voce("2027-01-03T10:00:00Z", "Discogs", 19.592), voce("2027-01-03T10:00:00Z", "jarvis", 5), voce("2027-01-04T00:00:00Z", "discosizer", 3, "GigabyteHours")];
  const v = await mondo("2027-01-12T12:00:00Z", m).sviluppo();
  prova("gennaio: 5 × 16 + 5 di un annullato + 16 di discosizer; il giro da pubblico e Discogs no", [v.minuti, v.restano, v.rinnovo], [101, 92, "1 feb"]);
  prova("gennaio: annullato prima di partire = 0 min", v.ultimi[0].costo, "0 min");
}
{ // tredici controlli: oltre i minuti inclusi, poi GitHub li ferma
  const m = nuovo(); for (let k = 10; k < 23; k++) giro(m, `2027-01-${k}T10:00:00Z`, "success", [["xcode-27", 15.5]]);
  const ko = giro(m, "2027-01-23T10:00:00Z", "failure", [["xcode-27", 0.05, "failure", false]]);
  const f = mondo("2027-01-24T12:00:00Z", m), v = await f.sviluppo();
  prova("oltre la soglia", [v.minuti, v.oltre, v.restano, v.rossi, v.ultimi[0].costo, v.ultimi[0].ko], [208, true, 0, 0, "non partito", false]);
  m.giri = m.giri.filter((g: any) => g.id === ko); const c = await f.controllo({});
  prova("a voce: minuti finiti", [c.stato, c.minuti, c.nota], ["non partito", 0, "GitHub l'ha fermato, di solito perché i minuti inclusi del mese sono finiti: il codice non c'entra"]);
}
{ // a voce: senza Mac, e un rosso vero
  const m = nuovo(); giro(m, "2026-12-28T03:44:39Z", "failure", [["xcode-27", 15, "cancelled", false]]);
  const c = await mondo("2026-12-28T05:00:00Z", m).controllo({}); prova("a voce: GitHub senza Mac", [c.stato, c.nota, c.errori], ["non partito", "GitHub non aveva un Mac libero: il codice non c'entra", undefined]);
  const m2 = nuovo(); giro(m2, "2026-12-28T03:44:39Z", "failure", [["xcode-27", 12]]); const c2 = await mondo("2026-12-28T05:00:00Z", m2).controllo({});
  prova("a voce: rosso vero, col passo", [c2.stato, c2.passi_rossi], ["rosso", ["Compila"]]);
}
{ // quando qualcosa non si legge
  const m = nuovo(); const k = giro(m, "2027-01-05T10:00:00Z", "success", [["xcode-27", 15.5]]); delete m.lavori[k]; m.conto = null;
  const v = await mondo("2027-01-05T12:00:00Z", m).sviluppo();
  prova("lavori e conto illeggibili: stima dalla durata, e lo dice", [v.minuti, /1 controlli stimati/.test(v.nota), /altri repository privati non si sono letti/.test(v.nota)], [16, true, true]);
  const m2 = nuovo({ cache: {}, privato: false }); giro(m2, "2027-01-05T10:00:00Z", "success", [["xcode-27", 15.5]]);
  prova("pubblico e senza segni: gratis", (await mondo("2027-01-05T12:00:00Z", m2).sviluppo()).minuti, 0);
}
{ // un altro repository reso privato a metà mese: conta da quando lo si vede
  const m = nuovo({ cache: { github_visibilita: { cambi: [{ dal: "2026-12-28T14:30:00.000Z", privato: true }] }, github_privati: { discosizer: "" } } });
  m.repo[1].private = true; m.conto = [voce("2027-01-05T00:00:00Z", "Discogs", 9.3), voce("2027-01-09T08:00:00Z", "Discogs", 0.62)];
  prova("Discogs privato dall'8: i minuti di prima no", (await mondo("2027-01-08T12:00:00Z", m).sviluppo()).minuti, 10);
  prova("  segnato", m.cache.github_privati, { Discogs: "2027-01-08T12:00:00.000Z", discosizer: "" });
  const m2 = nuovo({ dbRotto: true, conto: [voce("2027-01-05T00:00:00Z", "discosizer", 0.62)] }); await mondo("2027-01-08T12:00:00Z", m2).sviluppo(); prova("database giù: non scrive", m2.cache.github_privati, undefined);
}
console.log(no ? `${no} ROSSE` : `TUTTE VERDI ${n}`);
if (no) process.exit(1);
