// Le chiamate di JARVIS (jarvis-app, `ch_*` e il giro del minuto): il codice vero della funzione con un database finto e l'orologio fermo, senza rete.
// Gratis: node --experimental-strip-types --no-warnings supabase/prove/prova-chiamate.ts
import { readFileSync } from "node:fs";
import { stripTypeScriptTypes } from "node:module";

// ── il database finto: quel poco di supabase-js che le chiamate usano ──
export type Riga = Record<string, any>;
export const tavole: Record<string, Riga[]> = { jarvis_chiamate: [], jarvis_chiamate_voci: [], jarvis_voip: [], jarvis_dispositivi: [] };
let contatore = 0;
const uguali = (a: any, b: any) => (typeof a === "string" && /^\d{4}-\d\d-\d\dT/.test(a) ? new Date(a).getTime() === new Date(b).getTime() : a === b);
class Query {
  tavola: string; filtri: ((r: Riga) => boolean)[] = []; cosa = "leggi"; dati: any = null; quante = 1e9; ordine = "";
  constructor(t: string) { this.tavola = t; }
  select() { return this; }
  eq(k: string, v: any) { this.filtri.push((r) => uguali(r[k], v)); return this; }
  lte(k: string, v: any) { this.filtri.push((r) => new Date(r[k]) <= new Date(v)); return this; }
  in(k: string, v: any[]) { this.filtri.push((r) => v.includes(r[k])); return this; }
  order(k: string) { this.ordine = k; return this; }
  limit(n: number) { this.quante = n; return this; }
  insert(d: any) { this.cosa = "scrivi"; this.dati = d; return this; }
  update(d: any) { this.cosa = "cambia"; this.dati = d; return this; }
  upsert(d: any) { this.cosa = "metti"; this.dati = d; return this; }
  delete() { this.cosa = "togli"; return this; }
  fai(): Riga[] {
    const t = tavole[this.tavola], mie = () => t.filter((r) => this.filtri.every((f) => f(r)));
    if (this.cosa === "scrivi") { const r = { id: ++contatore, quando: new Date().toISOString(), motivo: "", detto: "", stato: "attesa", esito: "", regola: null, ...structuredClone(this.dati) }; t.push(r); return [r]; }
    if (this.cosa === "cambia") { const m = mie(); for (const r of m) Object.assign(r, structuredClone(this.dati)); return m; }
    if (this.cosa === "metti") { t.push(structuredClone(this.dati)); return [this.dati]; }
    if (this.cosa === "togli") { const m = mie(); tavole[this.tavola] = t.filter((r) => !m.includes(r)); return m; }
    const m = mie(); if (this.ordine) m.sort((a, b) => +new Date(a[this.ordine]) - +new Date(b[this.ordine]));
    return m.slice(0, this.quante);
  }
  async single() { const r = this.fai(); return r.length === 1 ? { data: structuredClone(r[0]), error: null } : { data: null, error: { message: "righe " + r.length } }; }
  async maybeSingle() { return { data: structuredClone(this.fai()[0] ?? null), error: null }; }
  then(si: any, no: any) { return Promise.resolve({ data: structuredClone(this.fai()), error: null }).then(si, no); }
}

// ── il codice vero ──
const s = readFileSync(new URL("../functions/jarvis-app/index.ts", import.meta.url), "utf8");
const prendi = (da: RegExp) => { const i = s.search(da); if (i < 0) throw new Error("manca " + da); let p = 0, j = i, a = false; for (; j < s.length; j++) { if (s[j] === "{") { p++; a = true; } else if (s[j] === "}") { p--; if (a && p === 0) { j++; break; } } } return s.slice(i, j); };
const riga = (da: RegExp) => { const i = s.search(da); if (i < 0) throw new Error("manca " + da); return s.slice(i, s.indexOf("\n", i)); };
const inizio = s.search(/const VOCI_CH = /);
if (inizio < 0) throw new Error("manca la parte delle chiamate");
const codice = [prendi(/function partiRoma\(/), prendi(/function istanteRoma\(/), riga(/const maiuscola = /), s.slice(inizio),
  "globalThis.__ch = { serviChiamate, chiamateInProgramma, prossimaCh, regolaCh, dettoCh, saltaCh };"].join("\n");
export const spinte: any[] = [], notifiche: string[] = [];
const finto = {
  db: { from: (t: string) => new Query(t) },
  json: (o: any, stato = 200) => ({ stato, corpo: o }),
  jwtApple: async () => "finto", push: async (_h: string, _j: string, _t: string, c: any) => { notifiche.push(c.aps.alert.body); return { ok: true, stato: 200, motivo: "" }; },
  Deno: { env: { get: () => "finto" } }, EdgeRuntime: { waitUntil: (p: Promise<any>) => { dopo.push(p); } },
  // Apple prende la spinta e l'iPhone dice subito che squilla (se no, a 25 secondi, parte la notifica)
  fetch: async (_u: string, o: any) => { const c = JSON.parse(o.body).jarvis_chiamata; spinte.push(c); const r = tavole.jarvis_chiamate.find((x) => x.id === c.id); if (r && iphone.squilla) r.stato = "squilla"; return { ok: true, status: 200, json: async () => ({}) }; },
  setTimeout: (f: () => void) => { f(); return 0; },
};
const dopo: Promise<any>[] = [];
export const iphone = { squilla: true };
new Function(...Object.keys(finto), stripTypeScriptTypes(codice))(...Object.values(finto));
export const { serviChiamate, chiamateInProgramma, prossimaCh, regolaCh, dettoCh } = (globalThis as any).__ch;
export const finisci = async () => { while (dopo.length) await dopo.shift(); };

// ── le prove ──
if (process.argv[1]?.endsWith("prova-chiamate.ts")) {
  let no = 0, si = 0;
  const vedi = (nome: string, avuto: any, atteso: any) => { const a = JSON.stringify(avuto), b = JSON.stringify(atteso); if (a === b) si++; else { no++; console.log("✗", nome, "→", a, "invece di", b); } };
  const roma = (x: string) => new Date(new Date(x).toLocaleString("sv-SE", { timeZone: "Europe/Rome" }).replace(" ", "T") + "Z").toISOString().slice(0, 16).replace("T", " ");
  const VeraData = Date;
  const ferma = (quando: string) => { const t = +new VeraData(quando); (globalThis as any).Date = class extends VeraData { constructor(...a: any[]) { super(...(a.length ? a : [t]) as [any]); } static now() { return t; } }; };
  const pulisci = (voip = true) => { for (const k of Object.keys(tavole)) tavole[k] = []; if (voip) tavole.jarvis_voip.push({ token: "a".repeat(64) }); tavole.jarvis_dispositivi.push({ token: "b".repeat(64) }); spinte.length = 0; notifiche.length = 0; };
  const fai = async (corpo: any) => { const r = await serviChiamate(corpo.azione, corpo); await finisci(); return r.corpo; };
  const giro = async (quando: string) => { ferma(quando); const n = await chiamateInProgramma(new Date()); await finisci(); return n; };
  const attesa = () => tavole.jarvis_chiamate.filter((c) => c.stato === "attesa").map((c) => roma(c.quando) + (c.regola ? ` [${c.regola.giorni.join("")}${c.regola.fino ? " fino " + c.regola.fino : ""}${c.regola.salta ? " salta " + c.regola.salta : ""}]` : "")).sort();
  const tutti = [0, 1, 2, 3, 4, 5, 6];

  // sabato 26 dic 2026, ore 10 a Roma
  ferma("2026-12-26T09:00:00Z"); pulisci();
  vedi("ogni mattina alle 8", roma((await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", motivo: "", regola: { giorni: tutti, h: 8, m: 0 } })).chiamata.quando), "2026-12-27 08:00");
  vedi("la stessa detta due volte è una", (await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", motivo: "la palestra", regola: { giorni: tutti, h: 8, m: 0 } })).programmate.map((c: any) => c.motivo), ["la palestra"]);
  vedi("il giro fuori orario non fa niente", [await giro("2026-12-27T06:59:50Z"), attesa()], [0, ["2026-12-27 08:00 [0123456]"]]);
  vedi("squilla e passa a domani", [await giro("2026-12-27T07:00:00Z"), attesa(), spinte.map((x) => x.detto)], [1, ["2026-12-28 08:00 [0123456]"], ["Buongiorno, Sir. Sono le 8:00: mi aveva chiesto di chiamarla per la palestra."]]);
  vedi("il secondo giro dello stesso minuto", [await giro("2026-12-27T07:00:40Z"), spinte.length], [0, 1]);
  vedi("nel registro c'è la telefonata", tavole.jarvis_chiamate.filter((c) => c.stato !== "attesa").length, 1);
  vedi("domani no", [(await fai({ azione: "ch_annulla", ids: [1], salta: ["2026-12-28"] })).saltate.map((c: any) => roma(c.quando)), attesa()], [["2026-12-29 08:00"], ["2026-12-29 08:00 [0123456 salta 2026-12-28]"]]);
  vedi("il 28 non squilla", [await giro("2026-12-28T07:00:00Z"), spinte.length], [0, 1]);
  vedi("il 29 sì, e il giorno saltato si dimentica alla prossima", [await giro("2026-12-29T07:00:00Z"), spinte.length, (await fai({ azione: "ch_annulla", ids: [1], salta: ["2026-12-31"] })).saltate[0].regola.salta], [1, 2, ["2026-12-31"]]);
  vedi("il server fermo due giorni: una notifica sola, poi riprende", [await giro("2027-01-02T10:00:00Z"), notifiche.length, attesa()], [1, 1, ["2027-01-03 08:00 [0123456 salta 2026-12-31]"]]);
  vedi("annullata", [(await fai({ azione: "ch_annulla", ora: 8 })).annullate.length, attesa()], [1, []]);

  // l'ora legale: alle 8 di Roma prima e dopo il 28 marzo
  ferma("2027-03-26T09:00:00Z"); pulisci();
  await fai({ azione: "ch_programma", quando: "2027-03-27T07:00:00Z", regola: { giorni: tutti, h: 8, m: 0 } });
  await giro("2027-03-27T07:00:00Z"); vedi("il giorno dell'ora legale", [attesa(), tavole.jarvis_chiamate[0].quando], [["2027-03-28 08:00 [0123456]"], "2027-03-28T06:00:00.000Z"]);
  ferma("2027-03-26T09:00:00Z"); pulisci(); await fai({ azione: "ch_programma", quando: "2027-03-27T01:30:00Z", regola: { giorni: tutti, h: 2, m: 30 } });
  await giro("2027-03-27T01:30:00Z"); await giro("2027-03-28T01:30:00Z"); vedi("le 2:30 che quel giorno non esistono: poi tornano le 2:30", attesa(), ["2027-03-29 02:30 [0123456]"]);

  // dal lunedì al venerdì fino al 31; una data; insieme allo stesso minuto
  ferma("2026-12-26T09:00:00Z"); pulisci();
  await fai({ azione: "ch_programma", quando: "2026-12-28T07:00:00Z", motivo: "", regola: { giorni: [1, 2, 3, 4, 5], h: 8, m: 0, fino: "2026-12-29" } });
  await fai({ azione: "ch_programma", quando: "2026-12-28T07:00:00Z", motivo: "la visita" });
  vedi("due in programma", attesa(), ["2026-12-28 08:00", "2026-12-28 08:00 [12345 fino 2026-12-29]"]);
  vedi("allo stesso minuto una telefonata sola", [await giro("2026-12-28T07:00:05Z"), spinte.map((x) => x.detto), attesa()], [1, ["Sir, sono le 8:00: mi aveva chiesto di chiamarla per la visita."], ["2026-12-29 08:00 [12345 fino 2026-12-29]"]]);
  vedi("l'ultimo giorno squilla e finisce", [await giro("2026-12-29T07:00:00Z"), spinte.length, spinte[1].detto, attesa()], [1, 2, "Buongiorno, Sir. Sono le 8:00.", []]);

  // spostare
  ferma("2026-12-26T09:00:00Z"); pulisci();
  const una = (await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", motivo: "il treno" })).chiamata.id;
  vedi("sposta una volta sola", [(await fai({ azione: "ch_sposta", id: una, quando: "2026-12-27T08:00:00Z" })).chiamata.motivo, attesa()], ["il treno", ["2026-12-27 09:00"]]);
  const fissa = (await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", motivo: "", regola: { giorni: tutti, h: 8, m: 0 } })).chiamata.id;
  const solo = await fai({ azione: "ch_sposta", id: fissa, quando: "2026-12-27T09:30:00Z", salta: "2026-12-27" });
  vedi("di una fissa solo domani", [roma(solo.chiamata.quando), roma(solo.fissa.quando), attesa()], ["2026-12-27 10:30", "2026-12-28 08:00", ["2026-12-27 09:00", "2026-12-27 10:30", "2026-12-28 08:00 [0123456 salta 2026-12-27]"]]);
  const spostata = await fai({ azione: "ch_sposta", id: fissa, quando: "2026-12-28T08:15:00Z", giorni: tutti });
  vedi("tutta", [spostata.chiamata.regola.h, spostata.chiamata.regola.m, roma(spostata.chiamata.quando)], [9, 15, "2026-12-28 09:15"]);
  vedi("non c'è più", (await fai({ azione: "ch_sposta", id: 999, quando: "2026-12-28T08:15:00Z" })).errore, "la chiamata non c'è più");

  // una fissa che comincia più avanti («ogni mattina alle 8 dal 7 gennaio»): saltarne un giorno, o spostarne uno, non la fa partire prima (trovato provandola dal vivo)
  pulisci(); const gennaio = (await fai({ azione: "ch_programma", quando: "2027-01-07T07:00:00Z", regola: { giorni: tutti, h: 8, m: 0 } })).chiamata.id;
  vedi("dal 7 gennaio, il 9 no", [roma((await fai({ azione: "ch_annulla", ids: [gennaio], salta: ["2027-01-09"] })).saltate[0].quando), attesa()], ["2027-01-07 08:00", ["2027-01-07 08:00 [0123456 salta 2027-01-09]"]]);
  vedi("nemmeno il 7: comincia l'8", roma((await fai({ azione: "ch_annulla", ids: [gennaio], salta: ["2027-01-07"] })).saltate[0].quando), "2027-01-08 08:00");
  vedi("il 10 alle 10 invece che alle 8", [roma((await fai({ azione: "ch_sposta", id: gennaio, quando: "2027-01-10T09:00:00Z", salta: "2027-01-10" })).fissa.quando), attesa()], ["2027-01-08 08:00", ["2027-01-08 08:00 [0123456 salta 2027-01-07,2027-01-09,2027-01-10]", "2027-01-10 10:00"]]);

  // la stessa ora con altri giorni è quella di prima, cambiata; con un altro motivo, solo per qualche giorno, o in giorni che non aveva, sono due
  pulisci(); const programma = (quando: string, giorni: number[], altro = {}, motivo = "") => fai({ azione: "ch_programma", quando, motivo, regola: { giorni, h: 8, m: 0, ...altro } });
  await programma("2026-12-27T07:00:00Z", tutti);
  vedi("dal lunedì al venerdì, e prima era ogni mattina", [(await programma("2026-12-28T07:00:00Z", [1, 2, 3, 4, 5])).prima, attesa()], [tutti, ["2026-12-28 08:00 [12345]"]]);
  vedi("di nuovo ogni mattina", [(await programma("2026-12-27T07:00:00Z", tutti)).prima, attesa()], [[1, 2, 3, 4, 5], ["2026-12-27 08:00 [0123456]"]]);
  vedi("il lunedì per la palestra: sono due", [(await programma("2026-12-28T07:00:00Z", [1], {}, "la palestra")).prima, attesa().length], [undefined, 2]);
  vedi("domani e lunedì e basta: sono tre", (await programma("2026-12-27T07:00:00Z", [0, 1], { fino: "2026-12-28" })).programmate.length, 3);
  pulisci(); await programma("2026-12-28T07:00:00Z", [1, 2, 3, 4, 5]); vedi("e il sabato", [(await programma("2027-01-02T07:00:00Z", [6])).prima, attesa().length], [undefined, 2]);
  pulisci(); const pausa = (await programma("2026-12-27T07:00:00Z", tutti)).chiamata.id, ferie = Array.from({ length: 31 }, (_, k) => new VeraData(VeraData.UTC(2026, 11, 27 + k)).toISOString().slice(0, 10));
  vedi("un mese di ferie", roma((await fai({ azione: "ch_annulla", ids: [pausa], salta: ferie })).saltate[0].quando), "2027-01-27 08:00");
  vedi("riprende domani", [(await programma("2026-12-27T07:00:00Z", tutti)).chiamata.regola.salta, attesa()], [undefined, ["2026-12-27 08:00 [0123456]"]]);

  pulisci(); await fai({ azione: "ch_programma", quando: "2026-12-26T23:00:00Z" }); await fai({ azione: "ch_programma", quando: "2026-12-27T11:00:00Z" });
  vedi("annulla quella di mezzanotte, non mezzogiorno", [(await fai({ azione: "ch_annulla", ora: 0 })).annullate.length, attesa()], [1, ["2026-12-27 12:00"]]);

  // adesso, e quello che non va
  pulisci(); vedi("adesso", [(await fai({ azione: "ch_programma", adesso: true, motivo: "" })), spinte.map((x) => x.detto), notifiche.length], [{ ok: true, iphone: 1 }, ["Eccomi, Sir. Mi dica."], 0]);
  iphone.squilla = false; pulisci(); await fai({ azione: "ch_programma", adesso: true, motivo: "la riunione" }); vedi("adesso, iPhone spento: la notifica", notifiche, ["L'ho chiamata per la riunione, Sir: non ha risposto."]); iphone.squilla = true;
  pulisci(false); vedi("adesso, senza iPhone registrato: niente, nemmeno la notifica", [(await fai({ azione: "ch_programma", adesso: true })), spinte.length, notifiche.length, tavole.jarvis_chiamate.length], [{ ok: false, iphone: 0 }, 0, 0, 0]);
  pulisci();
  vedi("fra un anno sì, fra due no", [(await fai({ azione: "ch_programma", quando: "2027-12-20T08:00:00Z" })).errore, (await fai({ azione: "ch_programma", quando: "2028-12-20T08:00:00Z" })).errore], [undefined, "orario non valido"]);
  vedi("regola storta", (await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", regola: { giorni: [9], h: 8, m: 0 } })).errore, "orario non valido");
  pulisci(false); await fai({ azione: "ch_programma", quando: "2026-12-27T07:00:00Z", regola: { giorni: tutti, h: 8, m: 0 } });
  vedi("fissa senza iPhone registrato: la notifica, e domani di nuovo", [await giro("2026-12-27T07:00:00Z"), notifiche, attesa()], [1, ["Mi aveva chiesto di chiamarla alle 8:00, Sir."], ["2026-12-28 08:00 [0123456]"]]);

  // le frasi al telefono
  for (const [q, m, f, a] of [["2026-12-27T07:00:00Z", [], false, "Sir, sono le 8:00: mi aveva chiesto di chiamarla."], ["2026-12-27T07:00:00Z", ["la riunione", "la visita"], false, "Sir, sono le 8:00: mi aveva chiesto di chiamarla per la riunione e per la visita."],
    ["2026-12-27T21:00:00Z", [], true, "Buonasera, Sir. Sono le 22:00."], ["2026-12-27T14:00:00Z", [], true, "Buon pomeriggio, Sir. Sono le 15:00."], ["2026-12-27T01:00:00Z", [], true, "Sir, sono le 2:00."], ["2026-12-27T12:00:00Z", [], true, "Buon pomeriggio, Sir. Sono le 13:00."],
    ["2026-12-31T23:00:00Z", [], false, "Buon anno, Sir. È mezzanotte."], ["2026-12-28T23:00:00Z", [], false, "Sir, è mezzanotte: mi aveva chiesto di chiamarla."], ["2026-12-27T00:10:00Z", [], false, "Sir, è l'1:10: mi aveva chiesto di chiamarla."]] as any[]) vedi("detto " + q, dettoCh(new Date(q), m, f), a);
  console.log(no ? `${no} ROSSE su ${si + no}` : `TUTTE VERDI ${si}`);
  if (no) process.exit(1);
}
