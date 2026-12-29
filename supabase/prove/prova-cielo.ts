// Gli avvisi degli eventi del cielo: i conti e il giro VERI di jarvis-cielo, con database, Apple Meteo, notifiche e orologio finti. Gratis:
// node --experimental-strip-types --no-warnings supabase/prove/prova-cielo.ts      (la libreria degli astri la prende da prepara.sh)
import { readFileSync, existsSync } from "node:fs";
import { createRequire, stripTypeScriptTypes } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const qui = dirname(fileURLToPath(import.meta.url)), banco = process.env.BANCO ?? join(qui, "../../../banco-jarvis"), npm = join(banco, "npm/node_modules/astronomy-engine/astronomy.js");
if (!existsSync(npm)) { console.log("✗ manca astronomy-engine: bash tools/controlli/prepara.sh"); process.exit(1); }
const A = createRequire(import.meta.url)(npm);
const s = readFileSync(join(qui, "../functions/jarvis-cielo/index.ts"), "utf8"), da = s.indexOf("// ── inizio dei conti"), a = s.indexOf("Deno.serve(async");
if (da < 0 || a < 0) throw new Error("jarvis-cielo ha cambiato forma: aggiornare la prova");

// ── il mondo finto ──
const mondo: any = { ora: 0, pos: { lat: 45.4642, lon: 9.19 }, cache: null, dbRotto: false, nuvole: () => .1, meteoGiu: false, mandate: [] as string[], briefing: "ok", chiamate: 0 };
class Orologio extends Date { constructor(...v: any[]) { if (v.length) super(...(v as [number])); else super(mondo.ora); } static now() { return mondo.ora; } }
const db = { from: (t: string) => t === "jarvis_posizione"
  ? { select: () => ({ eq: () => ({ order: () => ({ limit: async () => ({ data: mondo.pos ? [mondo.pos] : [] }) }) }) }) }
  : { select: () => ({ eq: () => ({ maybeSingle: async () => mondo.dbRotto ? { data: null, error: { message: "giù" } } : { data: mondo.cache ? { valore: structuredClone(mondo.cache) } : null, error: null } }) }),
      upsert: async (r: any) => { if (mondo.dbRotto) return { error: { message: "giù" } }; mondo.cache = structuredClone(r.valore); return { error: null }; } } };
const chiaveFinta = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
const p8 = Buffer.from(await crypto.subtle.exportKey("pkcs8", chiaveFinta.privateKey)).toString("base64");
const rete = async (u: string, o: any) => {
  mondo.chiamate++;
  if (u.includes("weatherkit")) {
    if (mondo.meteoGiu) throw new Error("tempo scaduto");
    const q = new URL(u).searchParams, x = Date.parse(q.get("hourlyStart")!), y = Date.parse(q.get("hourlyEnd")!), hours = [];
    for (let t = Math.ceil(x / 36e5) * 36e5; t <= y; t += 36e5) hours.push({ forecastStart: new Date(t).toISOString(), cloudCover: mondo.nuvole(t) });
    return { ok: true, status: 200, json: async () => ({ forecastHourly: { hours } }) };
  }
  if (u.includes("open-meteo")) return { ok: true, json: async () => ({ timezone: mondo.fuso ?? "America/New_York" }) };
  if (u.endsWith("/jarvis-briefing")) {
    if (mondo.briefing === "perso") throw new Error("tempo scaduto");
    if (mondo.briefing === "no") return { ok: true, status: 200, json: async () => ({ errore: "nessun iPhone registrato" }) };
    const c = JSON.parse(o.body); mondo.mandate.push(c.titolo + " | " + c.testo); return { ok: true, status: 200, json: async () => ({ inviate: 1, dispositivi: 1 }) };
  }
  throw new Error("indirizzo inatteso " + u);
};
const m: any = {};
new Function("m", "A", "db", "fetch", "Deno", "Date", "console", stripTypeScriptTypes(s.slice(da, a)) + "\nObject.assign(m, { eventiDi, avvisoDi, notteDi, quandoDirlo, componi, nuvoleDi, osservatore, giornoLocale, posto, ore, giro });")(
  m, A, db, rete, { env: { get: (k: string) => k === "WEATHERKIT_P8" ? p8 : k === "SUPABASE_URL" ? "https://finto" : "x" } }, Orologio, { error() {}, log() {} });

let no = 0, n = 0;
const vero = (nome: string, ok: boolean, che: unknown = "") => { n++; if (!ok) { no++; console.log("✗", nome, "→", che); } };
const dice = (nome: string, x: unknown, y: unknown) => vero(nome, JSON.stringify(x) === JSON.stringify(y), `${JSON.stringify(x)} (atteso ${JSON.stringify(y)})`);
const MILANO = { lat: 45.4642, lon: 9.19, fuso: "Europe/Rome" }, GIORNO = 864e5;
const sera = (g: string, p: any = MILANO) => { const q = m.notteDi(Date.parse(g + "T12:00:00Z") - p.lon * 24e4, m.osservatore(p)); return q && m.avvisoDi(q, p); };
const locale = (t: number, f: string) => new Intl.DateTimeFormat("en-GB", { timeZone: f, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date(t));

// ── gli eventi veri, coi loro giorni e le loro frasi ──
const frase = (g: string, p: any = MILANO) => { const x = sera(g, p); return x ? locale(x.alle, p.fuso) + " " + m.componi(x.E, x.alle, "") : ""; };
dice("Quadrantidi 2027", frase("2027-01-03"), "21:30 Sir, stanotte le Quadrantidi, stelle cadenti: il meglio dalle 3:30 all'alba, fino a 80 all'ora lontano dalle luci.");
dice("  la sera prima niente", frase("2027-01-02"), ""); dice("  la sera dopo niente", frase("2027-01-04"), "");
dice("Luna piena di gennaio", frase("2027-01-22"), "18:30 Sir, stasera è Luna piena: già in cielo a est.");
dice("Luna accanto a Giove", frase("2027-01-23"), "19:16 Sir, stasera la Luna è accanto a Giove, a due gradi: già in cielo a est.");
dice("Giove al massimo", frase("2027-02-10"), "18:30 Sir, stanotte Giove è al massimo, il più vicino e luminoso dell'anno: già in cielo a est.");
dice("due la stessa sera", frase("2027-02-19"), "18:30 Sir, stasera la Luna è accanto a Giove, a due gradi: già in cielo a est. Marte è al massimo: già in cielo a est.");
dice("eclissi in penombra, e non anche Luna piena", frase("2027-02-20"), "21:30 Sir, stanotte eclissi di Luna in penombra: alle 0:15 la Luna si scurisce appena.");
dice("sciame con la Luna", frase("2027-04-22"), "21:30 Sir, stanotte le Liridi, stelle cadenti: il meglio dall'1 all'alba, ma con la Luna in cielo se ne vedono poche.");
dice("eclissi di Sole, la sera prima", frase("2027-08-01"), "21:30 Sir, domani eclissi di Sole: comincia alle 10, alle 11:10 è coperto al 62 per cento. Mai guardarla senza gli occhiali da eclissi.");
dice("  il giorno stesso, la sera, niente", frase("2027-08-02"), "");
dice("eclissi parziale di Luna prima dell'alba", frase("2028-01-11"), "21:30 Sir, domattina eclissi parziale di Luna: dalle 4:45 alle 5:40, il massimo alle 5:15.");
dice("eclissi totale già cominciata quando la Luna sorge", frase("2028-12-31"), "16:54 Sir, stasera eclissi totale di Luna: è già cominciata, tutta rossa dalle 17:15 alle 18:30.");
dice("eclissi totale in piena sera", frase("2029-12-20"), "21:30 Sir, stasera eclissi totale di Luna: comincia alle 21:55, tutta rossa dalle 23:15 alle 0:10.");
dice("eclissi di Sole al tramonto, la sera prima", frase("2028-01-25"), "21:30 Sir, domani eclissi di Sole: comincia alle 16:40, e tramonta coperto. Mai guardarla senza gli occhiali da eclissi.");
dice("bassa nel tramonto: si avvisa subito", frase("2027-11-30"), "16:57 Sir, stasera la Luna è accanto a Venere, a due gradi: già in cielo a sud-ovest, fino alle 17:50.");
dice("due pianeti", frase("2029-09-07"), "20:04 Sir, stasera Venere è accanto a Giove, a due gradi: già in cielo a sud-ovest, fino alle 20:50.");
dice("prima dell'alba", frase("2028-11-09"), "21:30 Sir, domattina Venere è accanto a Giove, a mezzo grado: dalle 5 a est.");
dice("Eta Aquaridi: da qui non si vedono, niente", frase("2027-05-06"), "");

// ── le regole: tre anni a Milano, duecento notti in altri sei posti ──
const POSTI: [string, any][] = [["Milano", MILANO], ["Viareggio", { lat: 43.87, lon: 10.25, fuso: "Europe/Rome" }], ["Lampedusa", { lat: 35.5, lon: 12.6, fuso: "Europe/Rome" }], ["New York", { lat: 40.71, lon: -74, fuso: "America/New_York" }],
  ["Tokyo", { lat: 35.68, lon: 139.7, fuso: "Asia/Tokyo" }], ["Sydney", { lat: -33.87, lon: 151.2, fuso: "Australia/Sydney" }], ["Reykjavik", { lat: 64.15, lon: -21.9, fuso: "Atlantic/Reykjavik" }]];
for (const [dove, p] of POSTI) {
  const o = m.osservatore(p), visti = new Map<string, number>(); let avvisi = 0, ultima = "";
  for (let g = dove === "Milano" ? 0 : 150; g < (dove === "Milano" ? 1096 : 350); g++) {
    const q = m.notteDi(Date.parse("2026-12-29T12:00:00Z") - p.lon * 24e4 + g * GIORNO, o); if (!q) continue;
    const x = m.avvisoDi(q, p); if (!x) continue;
    avvisi++;
    const t = m.componi(x.E, x.alle, "Sereno dalle 22 alle 3"), nome = `${dove} ${x.sera}`, hh = locale(x.alle, p.fuso);
    vero(nome + ": una sera, un avviso", x.sera !== ultima, x.sera); ultima = x.sera;
    vero(nome + ": dopo il tramonto e mai tardi", x.alle >= q.da + (x.E[0].id === "eclissi-Luna" ? 4 : 14) * 60e3 && ((hh <= "21:30" && hh >= "16:00") || x.alle <= q.da + 16 * 60e3), hh);
    vero(nome + ": prima che finisca", x.alle < x.E[0].a, hh);
    vero(nome + ": corta (con la voce)", t.length <= 350, t.length);
    vero(nome + ": scritta bene", /^Sir, [a-z]/.test(t) && !/undefined|NaN|null|\.\.|,,| ,| \.|  |: \.|alle all|\bIl il\b/.test(t) && (t.match(/Sir/g) ?? []).length === 1 && t.endsWith("."), t);
    vero(nome + ": sempre il Lei, niente inglese", !/\b(ti|tuo|tua|guarda|vedi|Moon|Mars|Jupiter|Saturn|Venus|Mercury|total|partial|penumbral)\b/.test(t), t);
    for (const e of x.E) { const prima = visti.get(e.id); vero(`${nome}: ${e.id} non due volte per lo stesso evento`, prima === undefined || q.mezzo - prima > 20 * GIORNO, e.id); visti.set(e.id, q.mezzo); }
  }
  vero(dove + ": né troppi né nessuno", dove === "Milano" ? avvisi > 50 && avvisi < 110 : avvisi > 6 && avvisi < 35, avvisi);
}

// ── le nuvole ──
const T0 = Date.parse("2027-01-03T20:00:00Z"), oreDi = (v: number[]) => v.map((quanto, k) => ({ ms: T0 + k * 36e5, quanto }));
const cielo = (v: number[], d = false) => m.nuvoleDi(oreDi(v), T0, T0 + v.length * 36e5, MILANO, d);
dice("sereno", cielo([.1, .1, .2, .1]), "Il cielo è sereno"); dice("coperto", cielo([.9, 1, 1, .8]), "Il cielo però è coperto"); dice("nuvoloso", cielo([.5, .6, .5, .6]), "Il cielo però è nuvoloso");
dice("sereno fino a", cielo([.1, .1, .9, .9]), "Sereno fino alle 23"); dice("sereno dopo", cielo([.9, .9, .1, .1]), "Sereno dalle 23"); dice("in mezzo", cielo([.9, .1, .1, .1, .1, .9]), "Sereno dalle 22 alle 2");
dice("mezzanotte", cielo([.1, .1, .1, .9, .9]), "Sereno fino a mezzanotte"); dice("l'una", cielo([.9, .9, .9, .9, .1, .1]), "Sereno dall'1"); dice("senza ore", cielo([]), "");
dice("un'ora sola in mezzo alle nuvole non conta", cielo([1, 1, .1, 1, 1]), "Il cielo però è coperto"); dice("domani", cielo([.5, .5], true), "Domani a quell'ora il cielo però è nuvoloso");

// ── il giro vero, minuto per minuto ──
const alle = (t: string) => { mondo.ora = Date.parse(t); };
const rifai = () => Object.assign(mondo, { cache: null, dbRotto: false, nuvole: () => .1, meteoGiu: false, mandate: [], briefing: "ok", pos: { lat: 45.4642, lon: 9.19 }, chiamate: 0, fuso: undefined });
const nottata = async (g: string, z = "+01:00") => { for (let k = 0; k < 144; k++) { mondo.ora = Date.parse(`${g}T12:05:00${z}`) + k * 6e5; await m.giro(); } };
rifai(); alle("2027-01-03T15:05:00+01:00"); dice("di giorno: niente, e nessuna chiamata", [(await m.giro()).motivo, mondo.chiamate], ["è giorno", 0]);
alle("2027-01-03T19:05:00+01:00"); dice("presto: più tardi", (await m.giro()).motivo, "più tardi");
rifai(); await nottata("2027-01-03"); dice("una notte intera: un avviso solo", mondo.mandate, ["Cielo | Sir, stanotte le Quadrantidi, stelle cadenti: il meglio dalle 3:30 all'alba, fino a 80 all'ora lontano dalle luci. A quell'ora il cielo è sereno."]);
rifai(); for (const g of ["2027-01-01", "2027-01-02", "2027-01-03", "2027-01-04", "2027-01-05"]) await nottata(g); dice("cinque notti: un avviso solo", mondo.mandate.length, 1);
rifai(); mondo.nuvole = (t: number) => t < Date.parse("2027-01-04T02:00:00Z") ? 1 : .1; await nottata("2027-01-03"); dice("sereno dalle 3", mondo.mandate[0].slice(-15), "Il cielo è sereno.".slice(-15));
rifai(); mondo.nuvole = () => 1; await nottata("2027-01-22"); dice("coperto: lo dice lo stesso", mondo.mandate, ["Cielo | Sir, stasera è Luna piena: già in cielo a est. Il cielo però è coperto."]);
rifai(); mondo.meteoGiu = true; await nottata("2027-01-22"); dice("Apple Meteo giù: parte senza", mondo.mandate, ["Cielo | Sir, stasera è Luna piena: già in cielo a est."]);
rifai(); mondo.briefing = "no"; alle("2027-01-22T18:35:00+01:00"); await m.giro(); dice("la notifica non parte: non si segna", [mondo.mandate.length, mondo.cache?.sera ?? null], [0, null]); mondo.briefing = "ok"; alle("2027-01-22T18:45:00+01:00"); await m.giro(); dice("  dieci minuti dopo riprova e va", mondo.mandate.length, 1);
rifai(); mondo.briefing = "perso"; alle("2027-01-22T18:35:00+01:00"); await m.giro(); mondo.briefing = "ok"; alle("2027-01-22T18:45:00+01:00"); dice("risposta persa: non la rimanda", [(await m.giro()).motivo, mondo.mandate.length], ["già detto stasera", 0]);
rifai(); mondo.dbRotto = true; await nottata("2027-01-22"); dice("database giù: non manda niente", mondo.mandate, []);
rifai(); mondo.cache = { spento: true }; await nottata("2027-01-22"); dice("spenti", mondo.mandate, []);
rifai(); await nottata("2027-08-01", "+02:00"); await nottata("2027-08-02", "+02:00"); dice("eclissi di Sole: la sera prima, col cielo di domani", mondo.mandate, ["Cielo | Sir, domani eclissi di Sole: comincia alle 10, alle 11:10 è coperto al 62 per cento. Mai guardarla senza gli occhiali da eclissi. Domani a quell'ora il cielo è sereno."]);
rifai(); for (let k = 0; k < 40; k++) { mondo.ora = Date.parse("2028-12-31T15:05:00+01:00") + k * 6e5; const q = await m.giro(); if (q.manda) mondo.quando = locale(mondo.ora, "Europe/Rome"); }
dice("eclissi del 31 dicembre 2028: prima che diventi rossa", [mondo.mandate.length, mondo.quando], [1, "16:55"]);
rifai(); await nottata("2026-12-29"); await nottata("2026-12-30"); await nottata("2026-12-31"); dice("stasera, domani e capodanno: niente", mondo.mandate, []);
rifai(); mondo.pos = null; await nottata("2027-01-22"); dice("senza posizione: Milano", mondo.mandate.length, 1);
rifai(); mondo.pos = { lat: 40.71, lon: -74 }; for (let k = 0; k < 144; k++) { mondo.ora = Date.parse("2027-01-21T12:05:00-05:00") + k * 6e5; const q = await m.giro(); if (q.manda) mondo.quando = locale(mondo.ora, "America/New_York"); }
dice("a New York: la sera di là, con l'ora di là", [mondo.mandate.length, mondo.quando >= "18:30" && mondo.quando < "18:45"], [1, true]);
rifai(); mondo.cache = { sera: "2026-12-01", dette: { "vecchio:2026-11-01": "2026-11-01T18:00:00Z" } }; alle("2027-01-22T18:35:00+01:00"); await m.giro(); dice("la memoria si pulisce da sola", Object.keys(mondo.cache.dette), ["luna-piena:2027-01-22"]);
console.log(no ? `ROSSO: ${no} su ${n}` : `avvisi del cielo: ${n} prove, tutte giuste`); process.exit(no ? 1 : 0);
