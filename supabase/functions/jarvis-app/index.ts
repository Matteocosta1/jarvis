// JARVIS — APP (12 dic 2026, sezione App, pezzo 1: crea e legge; il signore, 12:02: «sì»). Funzione a parte: il cervello di
// JARVIS non cambia. Tabelle jarvis_app, jarvis_app_versioni, jarvis_app_dati, jarvis_automazioni (supabase/sql/2026-12-12-app.sql).
// POST, header x-jarvis-token (l'app) o x-chiave-interna (le prove dal database).
//   { azione: "elenco" } → { app: [...], automazioni: [...] }                     (senza il codice)
//   { azione: "leggi", id } → { app, codice, dati }                                (la versione in uso e i dati salvati)
//   { azione: "crea", descrizione, tipo?, nome?, stanotte? } → { app }            subito; la costruzione continua in sottofondo:
//     stato «costruzione» con percentuale e passo (Capisco · Codice · Prova · Pronta), poi «pronta» con la v1.
//     «stanotte»: resta «notte» e la costruisce il giro delle 3 (pezzo 2). Le automazioni arrivano in un pezzo loro.
//   { azione: "ora", id } → { app }        un'app «notte» (o finita in errore) costruita subito
//   { azione: "notte", forza? } → { avviate }   il giro delle 3 (pg_cron «jarvis-app-notte», alle 1 e alle 2 UTC: lavora solo
//                                              quando a Roma sono le 3, così d'inverno e d'estate è sempre alle 3)
//   { azione: "idee", nuove? } → { idee: [{ nome, frase, tipo }], costo, gia }   tre idee dalle sue giornate, una volta al giorno
//     (modello veloce, circa 0,001 $; la seconda volta nello stesso giorno sono quelle salvate, gratis)
//   «elenco» porta anche «mese»: quanto è costata la sezione App questo mese, per il riquadro COSTI.
// Pronta: la notifica sul telefono («Pronta: … La apro, Sir?»), toccata apre la sezione App.
// Costo: una chiamata al modello per app creata (circa 0,05–0,15 $), scritta in jarvis_consumi (servizio «app») e nel progetto.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { SignJWT, importPKCS8 } from "npm:jose@5";

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
function uguali(a: string, b: string) {
  if (!a || a.length !== b.length) return false;
  let x = 0; for (let k = 0; k < a.length; k++) x |= a.charCodeAt(k) ^ b.charCodeAt(k);
  return x === 0;
}
const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

const TIPI = ["APP", "SITO", "NEGOZIO", "PORTFOLIO", "PROGRAMMA"] as const;
type Tipo = typeof TIPI[number];
// lo stesso modello di tutti i giorni del cervello (Sonnet); prezzi in $ per milione di token: entrata, cache letta, uscita
const MODELLO = (Deno.env.get("MODELLO_RISERVA") || "claude-sonnet-5-5").split(",")[0].trim();
const PREZZI: Record<string, [number, number, number]> = { opus: [4, 0.2, 20], sonnet: [2, 0.1, 10], haiku: [0.1, 0.01, 0.5] };
const MAX_DESCRIZIONE = 2000;
const MODELLO_RAPIDO = Deno.env.get("MODELLO_RAPIDO") || "claude-haiku-5-5";
const prezzoDi = (m: string) => PREZZI[m.includes("opus") ? "opus" : m.includes("haiku") ? "haiku" : "sonnet"];
const giornoRoma = (d = new Date()) => new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Rome" }).format(d);   // AAAA-MM-GG
const oraRoma = () => Number(new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", hour12: false }).format(new Date()));

// ── la notifica sul telefono (le stesse chiavi Apple del resto di JARVIS) ──
let cacheJwt: { token: string; creato: number } | null = null;
async function jwtApple() {
  const p8 = Deno.env.get("APNS_KEY_P8"), keyId = Deno.env.get("APNS_KEY_ID"), teamId = Deno.env.get("APNS_TEAM_ID");
  if (!p8 || !keyId || !teamId) return null;
  if (cacheJwt && Date.now() - cacheJwt.creato < 40 * 60_000) return cacheJwt.token;
  const chiave = await importPKCS8(p8.replace(/\\n/g, "\n").trim(), "ES256");
  const token = await new SignJWT({}).setProtectedHeader({ alg: "ES256", kid: keyId }).setIssuer(teamId).setIssuedAt().sign(chiave);
  cacheJwt = { token, creato: Date.now() };
  return token;
}
async function push(host: string, jwt: string, token: string, corpo: unknown) {
  const r = await fetch(`${host}/3/device/${token}`, {
    method: "POST",
    headers: { authorization: `bearer ${jwt}`, "apns-topic": Deno.env.get("JARVIS_BUNDLE_ID") ?? "", "apns-push-type": "alert", "apns-priority": "10", "content-type": "application/json" },
    body: JSON.stringify(corpo),
  });
  let motivo = "";
  if (!r.ok) { try { motivo = (await r.json()).reason ?? ""; } catch { /* vuoto */ } }
  return { ok: r.ok, motivo };
}
/// «Pronta: …»: toccata, si apre la sezione App (jarvis_azione «app»).
async function avvisa(testo: string, id: string) {
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return 0;
  const { data } = await db.from("jarvis_dispositivi").select("token");
  const corpo = { aps: { alert: { title: "JARVIS", body: testo }, sound: "default" }, jarvis_azione: "app", jarvis_app: id, jarvis_testo: testo };
  let inviate = 0;
  for (const t of (data ?? []).map((d: any) => String(d.token))) {
    let e = await push("https://api.push.apple.com", jwt, t, corpo);
    if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, t, corpo);
    if (e.ok) inviate++;
  }
  return inviate;
}

// ── il tipo e il nome, se l'app non li manda (le stesse idee del mockup: «capisci») ──
function tipoDi(d: string): Tipo {
  const t = d.toLowerCase();
  if (/\b(python|script|programma|rinomin|converti|copia\b|backup)/.test(t)) return "PROGRAMMA";
  if (/\b(negozio|shop|e-?commerce|vendere|vendita|carrello)\b/.test(t)) return "NEGOZIO";
  if (/\bportfolio\b|i miei lavori|miei lavori/.test(t)) return "PORTFOLIO";
  if (/\b(sito|pagina|landing|evento|mostra)\b/.test(t)) return "SITO";
  return "APP";
}
const VUOTE = new Set(["un", "una", "uno", "il", "lo", "la", "i", "gli", "le", "per", "di", "del", "della", "dei", "delle", "da", "con", "che",
  "mi", "fammi", "crea", "creami", "fai", "app", "sito", "pagina", "negozio", "portfolio", "programma", "python", "script", "mio", "mia", "miei",
  "mie", "nuovo", "nuova", "piccolo", "piccola", "semplice", "e", "a", "in", "su", "dove", "quando", "tutti", "tutte", "jarvis",
  "vendere", "gestire", "tenere", "segnare", "contare", "prenotare", "fare", "mostrare", "raccogliere", "custom", "online"]);
// i verbi che da soli non dicono cosa fa: «Rinomina foto», «Copia archivio» (come nel mockup)
const DOPPI = new Set(["rinomina", "copia", "converti", "sposta", "ordina", "pulisci", "scarica"]);
function nomeDi(d: string): string {
  const parole = d.replace(/[«»"“”.,;:!?()'’]/g, " ").split(/\s+/).filter(Boolean);   // «un'app» → «un», «app»
  const k = parole.findIndex((w) => !VUOTE.has(w.toLowerCase()) && w.length > 2);
  if (k < 0) return "Progetto";
  let n = parole[k].toLowerCase();
  if (DOPPI.has(n)) { const dopo = parole.slice(k + 1).find((w) => !VUOTE.has(w.toLowerCase()) && w.length > 2); if (dopo) n += " " + dopo.toLowerCase(); }
  return n.charAt(0).toUpperCase() + n.slice(1);
}
const idDi = (nome: string) => nome.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 40) || "app";

async function idLibero(base: string): Promise<string> {
  const { data } = await db.from("jarvis_app").select("id").like("id", `${base}%`);
  const presi = new Set((data ?? []).map((r: any) => String(r.id)));
  if (!presi.has(base)) return base;
  for (let k = 2; k < 100; k++) if (!presi.has(`${base}-${k}`)) return `${base}-${k}`;
  return `${base}-${Date.now() % 100000}`;
}

// ── le istruzioni per costruire: un file solo, pronto da aprire nell'app ──
function istruzioni(tipo: Tipo): string {
  const comune = `Sei l'officina di JARVIS, l'assistente di Alessandro. Costruisci quello che chiede, in italiano, con testi brevi e chiari.
Rispondi SOLO con il codice del file, completo, senza spiegazioni e senza blocchi di markdown.`;
  if (tipo === "PROGRAMMA") return `${comune}
Scrivi UN programma Python 3 in un file solo: funzione main(), solo la libreria standard, commenti in italiano, messaggi chiari a schermo.
Se lavora su file o cartelle, chiede o riceve il percorso e non cancella mai niente senza conferma.`;
  const strumento = tipo === "APP";
  return `${comune}
Scrivi UNA pagina HTML completa in un file solo (CSS e JavaScript dentro, nessuna libreria esterna, nessun font esterno).
Si apre dentro l'app di JARVIS sull'iPhone: prima di tutto per il telefono (anche 375 px), poi tablet e computer; niente esce dai bordi.
${strumento
    ? `È uno strumento di JARVIS: colori di JARVIS (fondo #03080c, testo #e6f4f8, ciano #4fe3ff, linee rgba(79,227,255,.25)); tasti vuoti, solo bordo e scritta; titoli ed etichette di una parola.`
    : `È un ${tipo === "SITO" ? "sito" : tipo === "NEGOZIO" ? "negozio online" : "portfolio"}: colori suoi, scelti per il soggetto (di solito fondo chiaro), curato come un sito vero.`}
${tipo === "APP" || tipo === "NEGOZIO"
    ? `I dati li salva JARVIS: all'avvio leggi window.JARVIS_DATI (se non c'è, parti da un oggetto vuoto) e, a ogni modifica, manda tutto l'oggetto
con parent.postMessage({ app: window.JARVIS_APP, dati }, "*"). Non usare localStorage né altri salvataggi.${tipo === "NEGOZIO" ? `
Niente pagamenti veri: carrello e ordini restano nei dati; il pagamento si collega dopo.` : ""}`
    : `Niente dati da salvare: è una pagina da leggere.`}`;
}

function costoDi(u: any, modello = MODELLO): number {
  const [pin, pcache, pout] = prezzoDi(modello);
  const n = (v: unknown) => Number(v) || 0;
  const scritti = n(u?.cache_creation_input_tokens);
  return (n(u?.input_tokens) * pin + n(u?.cache_read_input_tokens) * pcache + scritti * pin * 1.25 + n(u?.output_tokens) * pout) / 1e6;
}

const passo = (id: string, p: string, pct: number, altro: Record<string, unknown> = {}) =>
  db.from("jarvis_app").update({ passo: p, pct, aggiornata: new Date().toISOString(), ...altro }).eq("id", id);

/// La costruzione: una chiamata al modello, il controllo che il file sia intero, la v1 salvata. Gira in sottofondo.
async function costruisci(id: string, nome: string, tipo: Tipo, descrizione: string) {
  const inizio = Date.now();
  try {
    await passo(id, "Capisco", 10);
    await passo(id, "Progetto", 20);
    await passo(id, "Codice", 30);
    const r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST", signal: AbortSignal.timeout(300_000),
      headers: { "content-type": "application/json", "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "", "anthropic-version": "2023-06-01" },
      body: JSON.stringify({
        model: MODELLO, max_tokens: 16000, system: istruzioni(tipo),
        messages: [{ role: "user", content: `Tipo: ${tipo}. Nome: ${nome}. Id: ${id}.\nRichiesta di Alessandro: «${descrizione}»` }],
      }),
    });
    if (!r.ok) throw new Error(`il modello non risponde (${r.status}): ${(await r.text()).slice(0, 160)}`);
    const d = await r.json();
    let codice = ((d.content ?? []) as any[]).filter((b) => b.type === "text").map((b) => b.text).join("").trim();
    codice = codice.replace(/^```[a-zA-Z]*\s*\n/, "").replace(/\n```\s*$/, "").trim();   // se scrive lo stesso i blocchi di markdown
    const costo = costoDi(d.usage);
    await db.from("jarvis_consumi").insert({ servizio: "app", modello: MODELLO, esito: d.stop_reason === "max_tokens" ? "app_troncata" : "app_crea",
      token_in: Number(d.usage?.input_tokens) || 0, token_cache: Number(d.usage?.cache_read_input_tokens) || 0,
      token_cache_scrittura: Number(d.usage?.cache_creation_input_tokens) || 0, token_out: Number(d.usage?.output_tokens) || 0,
      ms_totale: Date.now() - inizio, app: { app: id, tipo } });
    await passo(id, "Prova", 90, { costo });
    // la prova: il file è intero (una pagina chiusa, o un programma con main) e non è stato tagliato a metà
    const intero = tipo === "PROGRAMMA" ? /def\s+main\s*\(/.test(codice) : /<\/html>\s*$/i.test(codice);
    if (!codice || !intero || d.stop_reason === "max_tokens") throw new Error(d.stop_reason === "max_tokens" ? "il file era troppo lungo ed è stato tagliato" : "il file non è completo");
    const { error } = await db.from("jarvis_app_versioni").insert({ app: id, numero: 1, codice, nota: "Prima versione", costo });
    if (error) throw new Error(error.message);
    await passo(id, "Pronta", 100, { stato: "pronta", versione: 1 });
    await avvisa(`Pronta: ${nome}. La apro, Sir?`, id).catch(() => 0);
  } catch (e) {
    await passo(id, (e as Error).message.slice(0, 200), 0, { stato: "errore" });
    await avvisa(`Non sono riuscito a finire ${nome}, Sir. Tocchi Ora per riprovare.`, id).catch(() => 0);
  }
}

// ── IDEE: tre app da costruire, prese dalle sue giornate (le frasi a JARVIS degli ultimi 3 giorni) ──
async function idee(nuove: boolean) {
  const oggi = giornoRoma();
  const { data: c } = await db.from("jarvis_cache").select("valore").eq("chiave", "app_idee").maybeSingle();
  if (!nuove && c?.valore?.giorno === oggi && Array.isArray(c.valore.idee) && c.valore.idee.length) return { idee: c.valore.idee, costo: 0, gia: true };
  const [g, a] = await Promise.all([
    db.from("jarvis_giornata").select("signore, creato").gte("creato", new Date(Date.now() - 3 * 86400_000).toISOString()).not("signore", "is", null).order("creato", { ascending: false }).limit(300),
    db.from("jarvis_app").select("nome, tipo"),
  ]);
  let frasi = "", n = 0;
  for (const r of (g.data ?? []) as any[]) {
    const f = String(r.signore ?? "").replace(/\s+/g, " ").trim();
    if (f.length < 9) continue;
    const riga = `${giornoRoma(new Date(r.creato))} · ${f.slice(0, 300)}\n`;
    if (frasi.length + riga.length > 24_000) break;
    frasi += riga; n++;
  }
  const gia = ((a.data ?? []) as any[]).map((x) => `${x.nome} (${x.tipo})`).join(", ") || "nessuna";
  const sistema = `Sei JARVIS, l'assistente di Alessandro. Dalle frasi che ti ha detto negli ultimi giorni proponi TRE cose da costruirgli nella sezione App:
strumenti che gli farebbero risparmiare tempo nel suo lavoro e nelle sue giornate, concreti e piccoli (si costruiscono in un minuto).
Tipi possibili: APP (uno strumento con i suoi dati), SITO, NEGOZIO, PORTFOLIO, PROGRAMMA (Python).
Lascia fuori Discosizer, serate, locali e musica: hanno già la loro app. Non ripetere quelle che ha già.
Rispondi SOLO con il JSON, senza nessuna frase prima o dopo: [{"nome":"una parola","frase":"…","tipo":"APP"}].
«frase» continua «Un'app per …» con un verbo all'infinito, minuscola, senza punto, al massimo 12 parole; se parla di lui, gli dà del Lei.
Esempio: {"nome":"Spese","frase":"segnare le spese di casa con il totale del mese","tipo":"APP"}.`;
  const inizio = Date.now();
  const r = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST", signal: AbortSignal.timeout(30_000),
    headers: { "content-type": "application/json", "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "", "anthropic-version": "2023-06-01" },
    // Haiku 5.5 di suo ragiona prima di scrivere e i token finivano lì (le prove del 12 dic: testo vuoto, limite raggiunto):
    // il ragionamento spento (come il briefing del cervello) e ci si ferma alla chiusura dell'elenco
    body: JSON.stringify({ model: MODELLO_RAPIDO, max_tokens: 500, thinking: { type: "disabled" }, stop_sequences: ["]"], system: sistema,
      messages: [{ role: "user", content: `Le app che ha già: ${gia}.\nLe sue frasi (${n}), dalla più recente:\n${frasi || "(nessuna)"}` }] }),
  });
  if (!r.ok) throw new Error(`il modello non risponde (${r.status})`);
  const d = await r.json();
  const testo = ((d.content ?? []) as any[]).filter((b) => b.type === "text").map((b) => b.text).join("");
  const costo = costoDi(d.usage, MODELLO_RAPIDO);
  await db.from("jarvis_consumi").insert({ servizio: "app", modello: MODELLO_RAPIDO, esito: "app_idee",
    token_in: Number(d.usage?.input_tokens) || 0, token_cache: Number(d.usage?.cache_read_input_tokens) || 0,
    token_cache_scrittura: Number(d.usage?.cache_creation_input_tokens) || 0, token_out: Number(d.usage?.output_tokens) || 0,
    ms_totale: Date.now() - inizio, app: { idee: true } });
  // le idee una per una (ogni {…} intero), così un elenco chiuso male non le perde tutte
  const lista: any[] = [];
  for (const m of testo.matchAll(/\{[^{}]*\}/g)) { try { lista.push(JSON.parse(m[0])); } catch { /* quella si salta */ } }
  const pulite = lista.filter((x) => x && typeof x.nome === "string" && typeof x.frase === "string").slice(0, 3).map((x) => ({
    nome: x.nome.trim().split(/\s+/)[0].slice(0, 20), frase: x.frase.trim().replace(/[.!]+$/, "").replace(/^(un'app\s+)?per\s+/i, "").slice(0, 140),
    tipo: TIPI.includes(x.tipo) ? x.tipo : "APP" }));
  if (pulite.length) await db.from("jarvis_cache").upsert({ chiave: "app_idee", valore: { giorno: oggi, idee: pulite, costo }, aggiornato: new Date().toISOString() });
  else console.error("idee non leggibili", d.stop_reason, testo.slice(0, 300));
  return { idee: pulite, costo, gia: false };
}

// ── COSTI: la sezione App questo mese (le app create e il resto: idee, modifiche, voce) ──
async function mese() {
  const oggi = giornoRoma(), primo = new Date(`${oggi.slice(0, 7)}-01T00:00:00Z`);
  const { data } = await db.from("jarvis_consumi").select("creato, modello, esito, token_in, token_cache, token_cache_scrittura, token_out, app")
    .eq("servizio", "app").gte("creato", new Date(primo.getTime() - 2 * 3600_000).toISOString()).limit(2000);
  const righe = ((data ?? []) as any[]).filter((r) => giornoRoma(new Date(r.creato)).slice(0, 7) === oggi.slice(0, 7));   // il mese di Roma
  const costo = (r: any) => costoDi({ input_tokens: r.token_in, cache_read_input_tokens: r.token_cache, cache_creation_input_tokens: r.token_cache_scrittura, output_tokens: r.token_out }, String(r.modello ?? ""));
  const create = righe.filter((r) => r.esito === "app_crea" || r.esito === "app_troncata"), altro = righe.filter((r) => !create.includes(r));
  const ids = [...new Set(create.map((r) => String(r.app?.app ?? "")).filter(Boolean))];
  const { data: nomi } = ids.length ? await db.from("jarvis_app").select("id, nome").in("id", ids) : { data: [] };
  const nomeDiId = new Map(((nomi ?? []) as any[]).map((x) => [String(x.id), String(x.nome)]));
  const cara = create.map((r) => ({ nome: nomeDiId.get(String(r.app?.app ?? "")) ?? String(r.app?.app ?? "app"), costo: costo(r) })).sort((x, y) => y.costo - x.costo)[0] ?? null;
  const somma = (v: any[]) => v.reduce((t, r) => t + costo(r), 0);
  return { totale: somma(righe), create: { n: create.length, costo: somma(create) }, altro: { n: altro.length, costo: somma(altro) }, cara };
}

/// Un'app «notte» (o finita in errore) messa a costruire adesso.
async function avvia(a: any) {
  await db.from("jarvis_app").update({ stato: "costruzione", pct: 0, passo: "Capisco", aggiornata: new Date().toISOString() }).eq("id", a.id);
  EdgeRuntime.waitUntil(costruisci(a.id, a.nome, a.tipo, a.descrizione));
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ errore: "solo POST" }, 405);
  const segreto = Deno.env.get("JARVIS_TOKEN") ?? "";
  let ammesso = !!segreto && uguali(req.headers.get("x-jarvis-token") ?? "", segreto);
  if (!ammesso) {
    const interna = req.headers.get("x-chiave-interna") ?? "";
    const { data } = interna ? await db.rpc("verifica_chiave_interna", { p: interna }) : { data: false };
    ammesso = data === true;
  }
  if (!ammesso) return json({ errore: "parola d'ordine errata" }, 401);
  const corpo = await req.json().catch(() => null);
  const azione = String(corpo?.azione ?? "");

  if (azione === "elenco") {
    const [a, b] = await Promise.all([
      db.from("jarvis_app").select("id, nome, tipo, descrizione, stato, pct, passo, versione, online, dove, lingua, costo, creata, aggiornata").order("aggiornata", { ascending: false }).limit(200),
      db.from("jarvis_automazioni").select("id, nome, frase, orario, accesa, prossima, ultima, esito").order("creata", { ascending: false }).limit(100),
    ]);
    if (a.error || b.error) return json({ errore: (a.error ?? b.error)!.message }, 500);
    return json({ app: a.data ?? [], automazioni: b.data ?? [], mese: await mese().catch(() => null) });
  }

  if (azione === "leggi") {
    const id = String(corpo?.id ?? "");
    const { data: app } = await db.from("jarvis_app").select("*").eq("id", id).maybeSingle();
    if (!app) return json({ errore: "progetto non trovato" }, 404);
    const [v, d] = await Promise.all([
      app.versione > 0 ? db.from("jarvis_app_versioni").select("codice").eq("app", id).eq("numero", app.versione).maybeSingle() : Promise.resolve({ data: null }),
      db.from("jarvis_app_dati").select("dati").eq("app", id).maybeSingle(),
    ]);
    return json({ app, codice: (v as any).data?.codice ?? null, dati: d.data?.dati ?? {} });
  }

  if (azione === "crea") {
    const descrizione = String(corpo?.descrizione ?? "").trim().slice(0, MAX_DESCRIZIONE);
    if (!descrizione) return json({ errore: "manca la descrizione" }, 400);
    const tipo: Tipo = TIPI.includes(corpo?.tipo) ? corpo.tipo : tipoDi(descrizione);
    const nome = (typeof corpo?.nome === "string" && corpo.nome.trim() ? corpo.nome.trim() : nomeDi(descrizione)).slice(0, 60);
    const id = await idLibero(idDi(nome));
    const stanotte = corpo?.stanotte === true;
    const riga = { id, nome, tipo, descrizione, stato: stanotte ? "notte" : "costruzione", pct: 0, passo: stanotte ? "Stanotte" : "Capisco",
      dove: tipo === "PROGRAMMA" ? "Archivio" : tipo === "APP" || tipo === "NEGOZIO" ? "Supabase" : "GitHub", lingua: tipo === "PROGRAMMA" ? "Python" : "HTML · JS" };
    const { data, error } = await db.from("jarvis_app").insert(riga).select("*").single();
    if (error) return json({ errore: error.message }, 500);
    if (!stanotte) EdgeRuntime.waitUntil(costruisci(id, nome, tipo, descrizione));
    return json({ app: data });
  }

  if (azione === "ora") {
    const id = String(corpo?.id ?? "");
    const { data: a } = await db.from("jarvis_app").select("id, nome, tipo, descrizione, stato").eq("id", id).maybeSingle();
    if (!a) return json({ errore: "progetto non trovato" }, 404);
    if (a.stato !== "notte" && a.stato !== "errore") return json({ errore: "è già in costruzione o pronta" }, 409);
    await avvia(a);
    return json({ app: { ...a, stato: "costruzione", pct: 0, passo: "Capisco" } });
  }

  if (azione === "notte") {
    // il giro delle 3: pg_cron chiama alle 1 e alle 2 UTC, si lavora solo quando a Roma sono le 3 (d'inverno e d'estate)
    if (corpo?.forza !== true && oraRoma() !== 3) return json({ avviate: 0, saltato: `a Roma sono le ${oraRoma()}` });
    const { data } = await db.from("jarvis_app").select("id, nome, tipo, descrizione").eq("stato", "notte").order("creata").limit(4);
    for (const a of (data ?? []) as any[]) await avvia(a);
    return json({ avviate: (data ?? []).length });
  }

  if (azione === "idee") {
    try { return json(await idee(corpo?.nuove === true)); }
    catch (e) { return json({ errore: (e as Error).message }, 502); }
  }

  return json({ errore: "azione non valida" }, 400);
});
