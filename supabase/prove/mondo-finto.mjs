// UN SUPABASE FINTO per provare jarvis-app col suo codice vero: il database in memoria (coi valori di partenza e i vincoli delle tabelle del
// Workshop), Apple, GitHub, i siti e il modello finti, e un orologio che può correre. Gratis, senza rete. Lo usa prova-laboratorio.mjs.
import { readFileSync } from "node:fs";
import { randomUUID } from "node:crypto";
import { stripTypeScriptTypes } from "node:module";

const SORGENTE = new URL("../functions/jarvis-app/index.ts", import.meta.url);
const STATI = { jarvis_app: { stato: ["costruzione", "notte", "pronta", "parziale", "errore"], tipo: ["APP", "SITO", "NEGOZIO", "PORTFOLIO", "PROGRAMMA"] },
  jarvis_prove: { lavoro: ["crea", "modifica", "riprova", "correggi"], stato: ["aperta", "finita"] },
  jarvis_chiamate: { tipo: ["richiesta", "prova", "briefing", "bea", "obiettivi", "pioggia", "workshop", "automazione"], stato: ["attesa", "partita", "squilla", "risposta", "persa", "annullata", "notifica"] },
  jarvis_chiamate_voci: { voce: ["briefing", "bea", "obiettivi", "pioggia", "workshop", "workshop_avvisi"] } };
const COLONNE = {
  jarvis_app: "id nome tipo descrizione stato pct passo versione online dove lingua costo creata aggiornata pubblicata fase scheda prove esempio lavora inizio avvisa_alle online_ok isola",
  jarvis_app_versioni: "id app numero codice nota costo creata prove", jarvis_app_dati: "app dati aggiornata",
  jarvis_prove: "id app lavoro token stato giro provato codice migliore migliore_giro scheda base base_codice giri richiesta fatto dati risposta manca motivo costo minuti creata arrivata vista fine",
  jarvis_automazioni: "id nome frase orario accesa prossima ultima esito creata regola passi memoria giri costo prove guasti",
  jarvis_avvii: "id app automazione stato token log caricati minuti creato inizio fine", jarvis_consumi: null, jarvis_cache: "chiave valore aggiornato",
  jarvis_chiamate: "id tipo quando motivo detto stato esito creata regola", jarvis_chiamate_voci: "voce accesa aggiornato", jarvis_voip: "token dispositivo aggiornato",
  jarvis_dispositivi: "token dispositivo creato aggiornato", jarvis_obiettivi: null, jarvis_giornata: null };
const CHIAVI = { jarvis_app_dati: "app", jarvis_cache: "chiave", jarvis_chiamate_voci: "voce" };

export function mondo({ corsa = 1, modello, macchina, siti = {}, github = {} } = {}) {
  const t0 = Date.now(), adesso = () => t0 + (Date.now() - t0) * corsa + m.salto;
  class Orologio extends Date { constructor(...a) { if (a.length) super(...a); else super(adesso()); } static now() { return adesso(); } }
  const aspetta = (f, ms = 0, ...x) => setTimeout(f, ms / corsa, ...x);
  const iso = () => new Orologio().toISOString();
  const partenza = {
    jarvis_app: () => ({ descrizione: "", stato: "costruzione", pct: 0, passo: null, versione: 0, online: null, dove: null, lingua: null, costo: 0, creata: iso(), aggiornata: iso(), pubblicata: null, fase: null, scheda: null, prove: null, esempio: null, lavora: null, inizio: null, avvisa_alle: null, online_ok: null, isola: null }),
    jarvis_app_versioni: () => ({ id: ++m.conta, nota: null, costo: 0, creata: iso(), prove: null }), jarvis_app_dati: () => ({ dati: {}, aggiornata: iso() }),
    jarvis_prove: () => ({ id: randomUUID(), lavoro: "crea", stato: "aperta", giro: -1, provato: -1, codice: null, migliore: null, migliore_giro: null, scheda: null, base: null, base_codice: null, giri: [], richiesta: null, fatto: null, dati: null, risposta: null, manca: null, motivo: null, costo: 0, minuti: null, creata: iso(), arrivata: null, vista: iso(), fine: null }),
    jarvis_automazioni: () => ({ id: ++m.conta, orario: null, accesa: true, prossima: null, ultima: null, esito: null, creata: iso(), regola: null, passi: [], memoria: {}, giri: 0, costo: 0, prove: null, guasti: 0 }),
    jarvis_avvii: () => ({ id: randomUUID(), automazione: null, stato: "coda", log: "", caricati: 0, minuti: null, creato: iso(), inizio: null, fine: null }),
    jarvis_consumi: () => ({ id: ++m.conta, creato: iso() }), jarvis_cache: () => ({ aggiornato: iso() }),
    jarvis_chiamate: () => ({ id: ++m.conta, tipo: "richiesta", quando: iso(), motivo: "", detto: "", stato: "attesa", esito: "", creata: iso(), regola: null }), jarvis_chiamate_voci: () => ({ accesa: true, aggiornato: iso() }) };
  const m = { salto: 0, conta: 0, tavole: Object.fromEntries(Object.keys(COLONNE).map((k) => [k, []])), notifiche: [], spinte: [], isole: [], morti: new Set(), modello: [], eventi: [], pagine: {}, dopo: new Set(), errori: [], segreti: { WORKSHOP: "1" }, iphone: true };

  // ── il database ──
  const vale = (r, k) => { const p = /^(\w+)->>(\w+)$/.exec(k); return p ? r[p[1]]?.[p[2]] ?? null : r[k]; };
  const ist = (v) => typeof v === "string" && /^\d{4}-\d\d-\d\dT/.test(v) ? Date.parse(v) : v;
  const dentro = (a, b) => Array.isArray(b) ? Array.isArray(a) && b.every((y) => a.some((x) => dentro(x, y))) : b && typeof b === "object" ? !!a && typeof a === "object" && Object.entries(b).every(([k, v]) => dentro(a[k], v)) : a === b;
  const controlla = (t, r) => {
    for (const [k, v] of Object.entries(STATI[t] ?? {})) if (k in r && !v.includes(r[k])) return `new row for relation "${t}" violates check constraint "${t}_${k}_check"`;
    const c = COLONNE[t]?.split(" "); if (c) for (const k of Object.keys(r)) if (!c.includes(k)) return `Could not find the '${k}' column of '${t}'`;
    return null; };
  class Query {
    constructor(t) { if (!(t in m.tavole)) throw new Error("tabella sconosciuta: " + t); Object.assign(this, { t, f: [], cosa: "leggi", dati: null, quante: 1e9, ord: null, colonne: null }); }
    select(c) { this.colonne = c ?? "*"; return this; }
    eq(k, v) { this.f.push((r) => ist(vale(r, k)) === ist(v)); return this; } neq(k, v) { this.f.push((r) => vale(r, k) !== v); return this; }
    lt(k, v) { this.f.push((r) => (vale(r, k) ?? null) !== null && ist(vale(r, k)) < ist(v)); return this; } lte(k, v) { this.f.push((r) => r[k] !== null && ist(r[k]) <= ist(v)); return this; }
    gt(k, v) { this.f.push((r) => r[k] !== null && ist(r[k]) > ist(v)); return this; } gte(k, v) { this.f.push((r) => r[k] !== null && ist(r[k]) >= ist(v)); return this; }
    in(k, v) { this.f.push((r) => v.includes(vale(r, k))); return this; } not(k, _o, v) { this.f.push((r) => (r[k] ?? null) !== v); return this; }
    like(k, v) { const q = new RegExp("^" + v.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/%/g, ".*") + "$"); this.f.push((r) => q.test(r[k])); return this; }
    contains(k, v) { this.f.push((r) => dentro(r[k], v)); return this; }
    order(k, o = {}) { this.ord ??= []; this.ord.push([k, o.ascending === false ? -1 : 1]); return this; } limit(n) { this.quante = n; return this; }
    insert(d) { this.cosa = "metti"; this.dati = d; return this; } update(d) { this.cosa = "cambia"; this.dati = d; return this; }
    upsert(d) { this.cosa = "sopra"; this.dati = d; return this; } delete() { this.cosa = "togli"; return this; }
    fai() {
      const T = m.tavole, mie = () => T[this.t].filter((r) => this.f.every((g) => g(r))), copia = (d) => JSON.parse(JSON.stringify(d ?? null)), scelte = this.colonne && this.colonne !== "*" ? this.colonne.split(",").map((x) => x.trim()) : null;
      const pulita = (d) => { const c = copia(d); return scelte && Array.isArray(c) ? c.map((r) => Object.fromEntries(scelte.map((k) => [k, r[k] ?? null]))) : c; };      // come il database: solo le colonne chieste
      if (this.colonne && COLONNE[this.t] && this.colonne !== "*") for (const c of this.colonne.split(",").map((x) => x.trim())) if (!COLONNE[this.t].split(" ").includes(c)) return { data: null, error: { message: `column ${this.t}.${c} does not exist` } };
      if (this.cosa === "metti" || this.cosa === "sopra") {
        const k = CHIAVI[this.t], vecchia = this.cosa === "sopra" ? T[this.t].find((r) => r[k] === this.dati[k]) : null;
        const r = vecchia ?? { ...(partenza[this.t]?.() ?? { id: ++m.conta }) }, nuova = { ...r, ...copia(this.dati) }, e = controlla(this.t, nuova);
        if (e) return { data: null, error: { message: e } };
        if (!vecchia && this.t === "jarvis_app" && T[this.t].some((x) => x.id === nuova.id)) return { data: null, error: { message: "duplicate key value" } };
        if (!vecchia && this.t === "jarvis_app_versioni" && T[this.t].some((x) => x.app === nuova.app && x.numero === nuova.numero)) return { data: null, error: { message: "duplicate key value" } };
        Object.assign(r, nuova); if (!vecchia) T[this.t].push(r); return { data: pulita([r]), error: null };
      }
      if (this.cosa === "cambia") { const x = mie(), d = copia(this.dati); for (const r of x) { const e = controlla(this.t, { ...r, ...d }); if (e) return { data: null, error: { message: e } }; } for (const r of x) Object.assign(r, structuredClone(d)); return { data: pulita(x), error: null }; }
      if (this.cosa === "togli") { const x = mie(); T[this.t] = T[this.t].filter((r) => !x.includes(r)); if (this.t === "jarvis_app") for (const a of x) for (const k of ["jarvis_app_versioni", "jarvis_app_dati", "jarvis_prove", "jarvis_avvii"]) T[k] = T[k].filter((r) => r.app !== a.id); return { data: pulita(x), error: null }; }
      const x = mie(); for (const [k, v] of [...(this.ord ?? [])].reverse()) x.sort((a, b) => (ist(a[k]) < ist(b[k]) ? -1 : ist(a[k]) > ist(b[k]) ? 1 : 0) * v);
      return { data: pulita(x.slice(0, this.quante)), error: null };
    }
    async single() { const r = this.fai(); if (r.error) return { data: null, error: r.error }; return r.data.length === 1 ? { data: r.data[0], error: null } : { data: null, error: { message: `righe ${r.data.length}` } }; }
    async maybeSingle() { const r = this.fai(); return { data: r.data?.[0] ?? null, error: r.error }; }
    then(si, no) { return Promise.resolve().then(() => { const r = this.fai(); if (r.error) m.errori.push(`${this.t}: ${r.error.message}`); return r; }).then(si, no); }
  }
  const archivio = { list: async () => ({ data: [{ id: null, name: "Foto" }] }), createSignedUrls: async () => ({ data: [] }), createSignedUploadUrl: async () => ({ data: { signedUrl: "https://x" } }) };
  const createClient = () => ({ from: (t) => new Query(t), rpc: async () => ({ data: true }), storage: { from: () => archivio } });

  // ── fuori: il modello, GitHub, Apple, i siti ──
  const dai = (o, s = 200) => new Response(typeof o === "string" ? o : JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });
  const rete = async (u, o = {}) => {
    const url = String(u);
    if (url.includes("api.anthropic.com")) {
      const c = JSON.parse(o.body), sis = typeof c.system === "string" ? c.system : (c.system ?? []).map((x) => x.text).join("\n"), ultimo = c.messages.at(-1).content, d = typeof ultimo === "string" ? ultimo : JSON.stringify(ultimo);
      const cosa = /collaudatore dell'officina/.test(sis) ? (/Qui l'app esiste già/.test(sis) ? "scheda+" : "scheda") : /alcune prove non passano/.test(sis) ? "correzione" : /MODIFICHI un file/.test(sis) ? "modifica" : /Costruisci quello che chiede/.test(sis) ? "codice"
        : /passi fissi/.test(sis) ? "automazione" : /Sei JARVIS dentro l'app/.test(sis) ? "voce" : /proponi TRE cose/.test(sis) ? "idee" : "altro";
      m.modello.push({ cosa, sistema: sis, domanda: d, messaggi: c.messages, modello: c.model });
      const r = await modello(cosa, { sistema: sis, domanda: d, n: m.modello.filter((x) => x.cosa === cosa).length, corpo: c });
      if (r?.stato) return dai(r.corpo ?? { error: { message: "errore" } }, r.stato);
      const testo = typeof r === "string" ? r : r.testo, tok = Math.ceil(testo.length / 3.2);
      if (r?.ms) await new Promise((x) => aspetta(x, r.ms));
      const scritti = Math.min(r?.token ?? tok, c.max_tokens), tagliato = r?.troncato || (r?.token ?? tok) > c.max_tokens;      // come il modello vero: oltre max_tokens si taglia
      return dai({ content: [{ type: "text", text: tagliato && !r?.troncato ? testo.slice(0, testo.length / 2) : testo }], stop_reason: tagliato ? "max_tokens" : "end_turn", usage: { input_tokens: Math.ceil((sis.length + c.messages.reduce((n, x) => n + JSON.stringify(x.content).length, 0)) / 3.2), output_tokens: scritti } });
    }
    if (url.includes("/dispatches")) { const b = JSON.parse(o.body); m.eventi.push(b); if (github.stato) return dai("", github.stato); if (macchina && b.event_type === "prova") EdgeRuntime.waitUntil(macchina(b.client_payload, m)); return new Response(null, { status: 204 }); }
    if (url.includes("api.github.com")) return github.risposta ? github.risposta(url, o, dai) : dai({ sha: "x" });
    if (url.includes("push.apple.com")) { const b = JSON.parse(o.body), a = url.split("/").pop();
      if (o.headers["apns-push-type"] === "liveactivity") { if (m.morti.has(a)) return dai({ reason: "BadDeviceToken" }, 400); m.isole.push({ gettone: a, evento: b.aps.event, urgente: o.headers["apns-priority"] === "10", ...b.aps["content-state"] }); return dai({}); }
      if (b.jarvis_chiamata) { m.spinte.push(b.jarvis_chiamata); const r = m.tavole.jarvis_chiamate.find((x) => x.id === b.jarvis_chiamata.id); if (r && m.iphone) r.stato = "squilla"; } else m.notifiche.push({ testo: b.aps.alert.body, suona: !!b.aps.sound, livello: b.aps["interruption-level"], insieme: o.headers["apns-collapse-id"] ?? null, azione: b.jarvis_azione, app: b.jarvis_app }); return dai({}); }
    if (url.startsWith("https://matteocosta1.github.io/")) { const k = url.split("/")[3]; return m.pagine[k] ? dai(m.pagine[k]) : dai("non c'è", 404); }
    const s = siti[url.split("?")[0]] ?? siti["*"]; if (!s) throw new TypeError("fetch failed"); const r = typeof s === "function" ? s() : s; return dai(r.testo ?? "", r.stato ?? 200);
  };
  const sorgente = stripTypeScriptTypes(readFileSync(SORGENTE, "utf8").replace(/^import .*$/gm, ""));
  let servizio = null;
  const Deno = { env: { get: (k) => ({ SUPABASE_URL: "http://finto", GITHUB_TOKEN: "x", JARVIS_TOKEN: "segreto", ANTHROPIC_API_KEY: "x", APNS_KEY_P8: "x", APNS_KEY_ID: "x", APNS_TEAM_ID: "x", JARVIS_BUNDLE_ID: "x", ...m.segreti })[k] }, serve: (f) => { servizio = f; } };
  const EdgeRuntime = { waitUntil: (p) => { const q = Promise.resolve(p).catch((e) => m.errori.push("in sottofondo: " + (e?.stack ?? e))).finally(() => m.dopo.delete(q)); m.dopo.add(q); } };
  class SignJWT { setProtectedHeader() { return this; } setIssuer() { return this; } setIssuedAt() { return this; } async sign() { return "finto"; } }
  const muta = { ...console, warn: () => {}, error: (...a) => m.errori.push(a.map((x) => x?.message ?? String(x)).join(" ")) };
  new Function("createClient", "SignJWT", "importPKCS8", "Deno", "EdgeRuntime", "fetch", "Date", "setTimeout", "console", "PROVE", sorgente + "\n;Object.assign(PROVE,{regolaDi,prossimaDa,quandoRoma,nonSo,formaDi,unisciForme,fuoriForma,pezziDa,applicaPezzi,schedaValida,testoProve,capisci,volteAlMese,fraseFine,passiLavoro,contenutoIsola,provaAutomazione,cambiaOrarioObi,partiRoma,quanteVoci,contoDati,contiFatti,idNuovi,fattoDa,comeContare,NUMERI_PAROLE})")(createClient, SignJWT, async () => "k", Deno, EdgeRuntime, rete, Orologio, aspetta, muta, m.funzioni = {});
  m.tavole.jarvis_dispositivi.push({ token: "b".repeat(64) }); m.tavole.jarvis_voip.push({ token: "a".repeat(64) });
  m.manda = (req) => servizio(req);
  m.chiama = async (corpo, chiave = "segreto") => { const r = await servizio(new Request("http://finto/", { method: "POST", headers: { "x-jarvis-token": chiave }, body: JSON.stringify(corpo) })); const t = await r.text(); return { stato: r.status, ...JSON.parse(t) }; };
  m.finisci = async (ms = 60_000) => { const fine = Date.now() + ms; while (m.dopo.size && Date.now() < fine) await Promise.race([...m.dopo, new Promise((r) => setTimeout(r, 50))]); return m.dopo.size === 0; };
  m.app = (id) => m.tavole.jarvis_app.find((x) => x.id === id);
  m.adesso = adesso; m.iso = iso; m.aspetta = (ms) => new Promise((r) => aspetta(r, ms));
  return m;
}
