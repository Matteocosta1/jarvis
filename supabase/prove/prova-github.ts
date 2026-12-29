// I controlli di GitHub come li dice JARVIS: buildFinita, maiPartito e segnaVisibilita VERE, prese da jarvis-briefing, con GitHub e
// database finti e i casi veri di novembre e dicembre 2026. Gratis: node --experimental-strip-types --no-warnings supabase/prove/prova-github.ts
import { readFileSync } from "node:fs";
import { stripTypeScriptTypes } from "node:module";
const s = readFileSync(new URL("../functions/jarvis-briefing/index.ts", import.meta.url), "utf8");
const tra = (da: string, a: string) => { const i = s.indexOf(da), j = s.indexOf(a, i); if (i < 0 || j < 0) throw new Error("manca " + da); return s.slice(i, j); };
const codice = tra("const REPO_JARVIS", "// ───────── 26 ott sera: la Dynamic Island");
const mondo: any = {};
new Function("m", stripTypeScriptTypes(`const Deno = { env: { get: () => "x" } }; const fetch = (u, o) => m.fetch(u, o); const db = m.db; const mandaATutti = (...a) => m.manda(...a);\n${codice}\nm.buildFinita = buildFinita; m.maiPartito = maiPartito; m.segna = segnaVisibilita;`))(Object.assign(mondo, {
  cache: {} as Record<string, any>, mandate: [] as string[], attese: [] as any[], giri: [] as any[], lavori: {} as Record<string, any>, privato: true, dbRotto: false,
  manda: async (_t: string, testo: string) => { mondo.mandate.push(testo); return { inviate: 1 }; },
  fetch: async (u: string) => { const l = u.match(/runs\/(\d+)\/jobs/);
    if (l) { const v = mondo.lavori[l[1]]; return v === undefined ? { ok: false, status: 502 } : { ok: true, json: async () => ({ jobs: v }) }; }
    return { ok: true, json: async () => ({ workflow_runs: mondo.giri.map((g: any) => ({ repository: { private: mondo.privato }, ...g })) }) }; },
  db: { from: (tab: string) => ({
    select: () => ({ eq: (_c: string, k: string) => ({ maybeSingle: async () => mondo.dbRotto ? { data: null, error: { message: "giù" } } : { data: mondo.cache[k] ? { valore: mondo.cache[k] } : null, error: null } }) }),
    upsert: async (r: any) => { mondo.cache[r.chiave] = r.valore; return {}; },
    update: (r: any) => { const q: any = { eq: () => q, is: () => q, ilike: () => q, then: (f: any) => { mondo.attese.push(r.esito); return Promise.resolve({}).then(f); } }; return q; },
  }) },
}));
const ORA = () => new Date().toISOString();
const giro = (id: number, conclusion: string, altro: any = {}) => ({ id, name: "Compila", status: "completed", conclusion, run_attempt: 1, updated_at: ORA(), head_commit: { message: "16.0 (1) · prova [compila]" }, ...altro });
const VERO = [{ conclusion: "failure", runner_name: "GitHub Actions 1000000927", steps: Array(11).fill({}) }];       // 23 dic 16:34
const MAC = [{ conclusion: "cancelled", runner_name: "", steps: [] }];                                               // 28 dic 03:44, 23 dic (8 volte)…
const MINUTI = [{ conclusion: "failure", runner_name: "", steps: [] }];                                              // quota finita: GitHub non assegna nessuna macchina
let no = 0, n = 0;
const prova = (nome: string, a: unknown, b: unknown) => { n++; const ok = JSON.stringify(a) === JSON.stringify(b); if (!ok) no++; console.log(ok ? "✓" : "✗", nome, "→", a, ok ? "" : `(atteso ${JSON.stringify(b)})`); };
const dice = async (g: any, lavori?: any) => { mondo.cache.build_avvisata = { id: "1" }; mondo.mandate = []; mondo.attese = []; mondo.giri = [g]; mondo.lavori = lavori === undefined ? {} : { [g.id]: lavori }; await mondo.buildFinita(); return mondo.mandate; };

prova("verde", await dice(giro(10, "success")), ["Sir, il controllo della 1 è verde: può fare Archive."]);
prova("rosso vero", await dice(giro(11, "failure"), VERO), ["Sir, il controllo della 1 è rosso."]);
prova("GitHub senza Mac", await dice(giro(12, "failure"), MAC), ["Sir, il controllo della 1 non è partito: GitHub non aveva un Mac libero. Il codice non c'entra, va rilanciato."]);
prova("  e nel contesto del cervello", mondo.attese, ["il controllo di jarvis su claude/build-23 non è partito, GitHub non aveva un Mac libero"]);
prova("minuti finiti", await dice(giro(13, "failure"), MINUTI), ["Sir, il controllo della 1 non è partito: GitHub l'ha fermato, di solito perché i minuti inclusi del mese sono finiti. Il codice non c'entra."]);
prova("lavori illeggibili: resta rosso", await dice(giro(14, "failure")), ["Sir, il controllo della 1 è rosso."]);
prova("senza numero di build", await dice(giro(15, "success", { head_commit: { message: "prova" } })), ["Sir, il controllo di compilazione è verde: può fare Archive."]);
prova("annullato: niente", await dice(giro(16, "cancelled")), []);
prova("finito da un'ora: niente", await dice(giro(17, "success", { updated_at: new Date(Date.now() - 3600_000).toISOString() })), []);
// i 35 rossi da novembre: 14 senza Mac, 21 veri
let mac = 0, veri = 0; for (let k = 0; k < 35; k++) { mondo.lavori = { 1: k < 14 ? MAC : VERO }; (await mondo.maiPartito("r", 1, {})) ? mac++ : veri++; }
prova("i 35 rossi veri di novembre e dicembre", [mac, veri], [14, 21]);
// già detto, e il giro rilanciato da GitHub (stesso numero, tentativo 2)
mondo.cache.build_avvisata = { id: "52219081921" }; mondo.mandate = []; mondo.giri = [giro(52219081921, "failure")]; mondo.lavori = { 52219081921: MAC };
prova("già detta: niente doppioni", [(await mondo.buildFinita()).build, mondo.mandate.length], ["già detta", 0]);
mondo.giri = [giro(52219081921, "success", { run_attempt: 2 })]; await mondo.buildFinita(); await mondo.buildFinita();
prova("rilanciato da GitHub: lo dice, una volta sola", mondo.mandate, ["Sir, il controllo della 1 è verde: può fare Archive."]);
// pubblico e privato
mondo.cache.github_visibilita = { cambi: [{ dal: "2026-12-28T14:30:00.000Z", privato: true }] };
await mondo.segna(true); prova("ancora privato: non si riscrive", mondo.cache.github_visibilita.cambi.length, 1);
await mondo.segna(false); await mondo.segna(false); prova("riaperto: un cambio solo", mondo.cache.github_visibilita.cambi.map((c: any) => c.privato), [true, false]);
await mondo.segna(undefined); prova("GitHub non lo dice: niente", mondo.cache.github_visibilita.cambi.length, 2);
mondo.dbRotto = true; await mondo.segna(true); mondo.dbRotto = false; prova("database giù: la storia resta", mondo.cache.github_visibilita.cambi.length, 2);
console.log(no ? `${no} ROSSE` : `TUTTE VERDI ${n}`);
if (no) process.exit(1);
