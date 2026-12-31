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
// Pezzo 3 (12 dic, l'app aperta a schermo pieno):
//   { azione: "salva_dati", id, dati } → { ok }               i dati dell'app (dalla pagina, con le dita); gratis
//   { azione: "voce", id, frase } → { risposta, dati, costo } JARVIS scrive o legge i dati a voce (modello veloce, ~0,001 $)
//   { azione: "modifica", id, richiesta } → { versione, fatto, costo }   Sonnet cambia solo i pezzi che servono (~0,02–0,05 $)
//   { azione: "versioni", id } → { versioni }   { azione: "torna", id, numero } → { versione }   gratis
//   { azione: "pubblica", id, prova? } → { online }          su GitHub Pages (matteocosta1.github.io/<id>), gratis;
//     «prova»: controlla solo che la chiave veda il repository, senza scrivere niente
// Pezzo 6 (12 dic, automazioni e AVVIA; la spiegazione sta sopra a `regolaDi`):
//   { azione: "crea", descrizione, tipo: "AUTOMAZIONE" (o capita con auto) } → { automazione, detta, prima, costo, programma? }
//     o 422 { errore } col motivo detto da JARVIS («Non posso leggere la sua posta da qui…»)
//   { azione: "auto_accendi", id, accesa } → { automazione }     la leva della riga
//   { azione: "auto_elimina", id } → { ok }                       ELIMINA › CONFERMA nel riquadro (15.0 (14))
//   { azione: "elimina", id } → { ok }      14 dic: un progetto via per sempre (lo swipe sulla riga, poi CONFERMA nel riquadro);
//     se è online la pagina esce anche da GitHub Pages. No (409) se si sta costruendo, se un programma sta girando o se
//     un'automazione lo usa. Gratis
//   { azione: "avvia", id } → { avvio }                          un programma su GitHub (jarvis-programmi, privato)
//   { azione: "avvio", id } → { avvio }                          l'ultimo avvio del programma (stato, registro, minuti)
//   { azione: "giro" } → { fatte, fermi }                        pg_cron «jarvis-app-auto», ogni minuto solo se serve
//   avvio_inizio · avvio_carica · avvio_fine: il runner di GitHub, con la chiave del suo avvio
// 30 dic 2026 · IL LABORATORIO: quello che si costruisce o si cambia si prova davvero prima di dirlo pronto (le prove, le correzioni, gli
//   avvisi: la spiegazione sta sopra a `Lavoro`). «crea» e «modifica» passano da lì; «pronta» vuol dire: tutte le prove passate.
//   { azione: "modifica", id, richiesta, subito: true } → { lavora }   non aspetta: l'app segue con «stato» (16.0 (2) in su)
//   { azione: "pubblica", id, conferma? } → 409 { conferma: true, errore }   se la versione ha prove non passate, prima lo chiede
// Costo: per progetto creato circa 0,03–0,17 $, misurati il 31 dic (le prove, il file, le correzioni), scritto in jarvis_consumi (servizio «app») e nel progetto.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { SignJWT, importPKCS8 } from "npm:jose@5";

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
/// 14 dic (debug): gli errori imprevisti detti come li direbbe JARVIS, in italiano, senza testo tecnico né punto finale (l'app li mette
/// in una frase: «Non ci sono riuscito, Sir: …»). Prima arrivavano a schermo e a voce così com'erano: «signal timed out», il JSON del
/// modello, i messaggi del database in inglese. Il motivo tecnico resta nei registri della funzione (console.error).
class Detto extends Error {}            // un errore già scritto come lo dice JARVIS
function umano(e: unknown, chi = "il modello", altrimenti = "qualcosa non è andato"): string {
  if (e instanceof Detto) return e.message;
  const nome = e instanceof Error ? e.name : "";
  const m = String(e instanceof Error ? e.message : (e as { message?: unknown } | null)?.message ?? e ?? "");
  // 25 dic (debug): col credito delle API finito il modello risponde 400 e si leggeva «il modello non ha accettato la richiesta»
  if (/credit balance|purchase credits/i.test(m)) return "il credito Anthropic è finito";
  const st = Number(/il modello non risponde \((\d{3})\)/.exec(m)?.[1] ?? 0);
  if (st) return st === 429 ? "il modello ha troppe richieste in questo momento" : st === 401 || st === 403 ? "la chiave del modello non va"
    : st >= 500 ? "il modello è occupato" : "il modello non ha accettato la richiesta";
  if (nome === "TimeoutError" || nome === "AbortError" || /timed out|timeout|aborted/i.test(m)) return `${chi} non ha risposto in tempo`;
  if (/duplicate key|already exists/i.test(m)) return "c'è già";
  if (nome === "SyntaxError" || /\bJSON\b|Unexpected (token|end)/i.test(m)) return "la risposta non era leggibile";
  if (/error sending request|fetch failed|failed to fetch|connection|dns error|tcp connect/i.test(m)) return `${chi} non è raggiungibile`;
  return altrimenti;
}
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
const GITHUB = Deno.env.get("GITHUB_TOKEN") || "";
const GH_H = { authorization: `Bearer ${GITHUB}`, accept: "application/vnd.github+json", "x-github-api-version": "2022-11-28", "user-agent": "JARVIS" };
const PAGINE = "Matteocosta1/matteocosta1.github.io";   // il repository di GitHub Pages (scelta del signore, 12 dic: «la terza strada»)
const MAX_DATI = 512_000;                                 // i dati di un'app (JSON): oltre, non si salva
const MAX_VOCE = 250_000;                                 // dati + codice per VOCE: sotto i 100.000 token (Haiku non passa a ×5)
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
async function push(host: string, jwt: string, token: string, corpo: unknown, testa: Record<string, string> = {}) {
  const r = await fetch(`${host}/3/device/${token}`, {
    method: "POST",
    headers: { authorization: `bearer ${jwt}`, "apns-topic": Deno.env.get("JARVIS_BUNDLE_ID") ?? "", "apns-push-type": "alert", "apns-priority": "10", "content-type": "application/json", ...testa },
    body: JSON.stringify(corpo),
  });
  let motivo = "";
  if (!r.ok) { try { motivo = (await r.json()).reason ?? ""; } catch { /* vuoto */ } }
  return { ok: r.ok, motivo };
}
/// «Pronta: …»: toccata, si apre il progetto (jarvis_azione «app»). 14 dic (debug): senza progetto (l'esito di un'automazione o di un
/// programma) «leggi»: toccata, JARVIS la ripete a voce e ascolta (issue 42), come le altre notifiche; prima si apriva il Workshop in silenzio.
async function avvisa(testo: string, id: string) {
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return 0;
  const { data } = await db.from("jarvis_dispositivi").select("token");
  const corpo = { aps: { alert: { title: "JARVIS", body: testo }, sound: "default" }, jarvis_azione: id ? "app" : "leggi", jarvis_app: id, jarvis_testo: testo };
  let inviate = 0;
  for (const t of (data ?? []).map((d: any) => String(d.token))) {
    let e = await push("https://api.push.apple.com", jwt, t, corpo);
    if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, t, corpo);
    if (e.ok) inviate++;
  }
  return inviate;
}

// ── «auto» (pezzo 5: dal polso e dalla tab, dove si detta e basta): tipo, nome e lavoro lungo come il CREA dell'iPhone
//    (`capisci` del mockup, riportato uguale; lo stesso di CapisciApp in SezioneApp.swift) ──
const VUOTE_C = new Set(("un una uno il lo la i gli le l di da del della dello dei degli delle per con su che e ed a al alla allo ai agli alle in nel nella "
  + "nei mi me ti mio mia miei mie suo sua dell dall nell sull all coi col tutti tutte nuovo nuova nuovi nuove app applicazione sito negozio portfolio "
  + "programma script automazione jarvis python javascript codice mattina sera pomeriggio notte giorno giorni settimana mese ora ore oggi domani").split(" "));
const DOPPI_C = /^(rinomina|riduce|riduci|converte|converti|scarica|carica|sposta|ordina|conta|calcola|pulisce|pulisci|unisce|unisci|comprime|traduce|traduci|copia|backup|riassunto|elenco|lista|controllo|registro)$/;
const COMANDI_C = /\b(fammi|fai|crea|creami|costruisci|costruiscimi|voglio|vorrei|serve|servirebbe|mandami|manda|inviami|controlla|controllami|segna|segnami|tieni|tenere|fare|avvisami|ricordami|dimmi|riassumi|riassumimi|avvisa|scrivimi|guarda|verifica|aggiornami)\b/gi;
const maiuscola = (x: string) => x.charAt(0).toUpperCase() + x.slice(1);
// 13 dic (debug): anche «tutti i giorni», «ogni pomeriggio», «ogni notte», «ogni 2 ore» (quest'ultima per dire che non si può, invece
// di costruire un'app a pagamento); «ogni servizio», «ogni ordine» no
const AUTO_C = /(ogni|tutti i|tutte le)\s+(\d+\s+(minut|or[ae]|giorn|settiman|mes)|giorn[oi]\b|mattin[ae]\b|ser[ae]\b|pomerigg|nott[ei]\b|or[ae]\b|settiman[ae]\b|mes[ei]\b|luned|marted|mercoled|gioved|venerd|sabat[oi]\b|domenic)/;
const G_C = "(?:luned|marted|mercoled|gioved|venerd|sabat|domenic)[a-zì]*";
const AUTO2_C = new RegExp(`\\bda(?:l|lla)?\\s+${G_C}\\s+a(?:l|lla)?\\s+${G_C}|\\b(?:il|la)\\s+${G_C}(?:\\s*,\\s*(?:il\\s+|la\\s+)?${G_C})*\\s+e\\s+(?:il|la)\\s+${G_C}|giorn[oi]\\s+(?:ferial|lavorativ)|weekend|fine ?settimana|ogni\\s+(?:due|tre|quattro|sei|otto|dodici)\\s+(?:ore|minut|giorn|settiman|mes)|(?:il|ogni|l')\\s*(?:\\d{1,2}|primo|ultimo)\\s+(?:giorno\\s+)?(?:del|di\\s+ogni)\\s+mese|fine\\s+mese`);
const FARE_C = /\b(avvisami|avvertimi|ricordami|mandami|inviami|controlla|controllami|guarda|verifica|dimmi|riassumimi?|riassumi|aggiornami|chiamami|telefonami|scrivimi|avvia|fai girare|lancia)\b/;
function capisci(desc: string): { tipo: Tipo | "AUTOMAZIONE"; nome: string } {
  const t = desc.toLowerCase();
  const ti = AUTO_C.test(t) || AUTO2_C.test(t) && FARE_C.test(t) ? "AUTOMAZIONE"
    : /negozi|e-?commerce|vend[eo]r|shop/.test(t) ? "NEGOZIO" : /portfoli|i miei lavori|galleria/.test(t) ? "PORTFOLIO"
    : /python|script|programm/.test(t) ? "PROGRAMMA" : /\bapp\b|lista|tracker|gestional|tenere il conto|segnare|scorte|lotti|spese/.test(t) ? "APP" : "SITO";
  const m = desc.match(/[«"“]([^»"”]{2,30})[»"”]/) || desc.match(/(?:chiamat[oa]|si chiama)\s+([A-Za-zÀ-ÿ0-9][\wÀ-ÿ' ]{1,24})/i);
  if (m) return { tipo: ti, nome: maiuscola(m[1].trim()) };
  const q = desc.match(/\bper\s+(?:[a-zà-ù]{2,}(?:are|ere|ire)\s+)?(?:(?:il|la|lo|i|le|gli|un|una|mio|mia|miei|mie)\s+|l['’])*([A-Za-zÀ-ÿ][\wÀ-ÿ]{2,20})/i);
  if (q && !VUOTE_C.has(q[1].toLowerCase())) return { tipo: ti, nome: maiuscola(q[1]) };
  const x = t.replace(/ogni\s+\S+/g, " ").replace(new RegExp(`\\b${G_C}|\\bferial\\w*|\\blavorativ\\w*|\\bweekend|\\bprimo\\b|\\bultimo\\b`, "g"), " ").replace(/\balle?\s+\d{1,2}(?:[:.]\d{2})?/g, " ").replace(COMANDI_C, " ");
  const p = x.split(/[^a-zà-ÿ0-9]+/).filter((w) => w.length > 2 && !VUOTE_C.has(w));
  return { tipo: ti, nome: p.length ? maiuscola(DOPPI_C.test(p[0]) && p[1] ? `${p[0]} ${p[1]}` : p[0]) : "App nuova" };
}
const lungoC = (d: string) => /complet|gestional|tante pagine|molte pagine|con (?:login|accesso|pagamenti)/i.test(d) || d.length > 180;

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

const COMUNE_COSTRUISCI = `Sei l'officina di JARVIS, l'assistente di Alessandro. Costruisci quello che chiede, in italiano, con testi brevi e chiari.
Rispondi SOLO con il codice del file, completo, senza spiegazioni e senza blocchi di markdown.`;

/// Le regole di ogni tipo (le stesse per costruire e per modificare).
function regole(tipo: Tipo, cartelle: string[] = []): string {
  // pezzo 6 (AVVIA): il programma gira su GitHub da solo, nella copia di una cartella dell'Archivio di JARVIS
  if (tipo === "PROGRAMMA") return `Scrivi UN programma Python 3 in un file solo: funzione main() chiamata in fondo, commenti in italiano.
Gira su GitHub (Linux, Python 3.12) da solo, quando il signore tocca AVVIA o all'ora di un'automazione: lavora senza input() e senza finestre.
La prima riga del file è «# CARTELLA: <nome>»: la cartella dell'Archivio di JARVIS su cui lavora (quelle che ci sono: ${cartelle.length ? cartelle.join(", ") : "nessuna"}; una nuova se serve; «programmi» se non lavora su file).
I file: Path("archivio") qui accanto è la copia di quella cartella; quello che il programma crea o cambia lì dentro torna nell'Archivio. I risultati in una sottocartella nuova (es. archivio/ridotte); i file del signore restano tutti.
Librerie: la libreria standard; per le immagini Pillow (from PIL import Image); per il web urllib.request.
A schermo (print) una riga breve per ogni passo, in italiano, coi numeri (es. «47 foto trovate», «38 MB → 9 MB»): è il registro che il signore legge nell'app.`;
  const strumento = tipo === "APP";
  return `Scrivi UNA pagina HTML completa in un file solo (CSS e JavaScript dentro, nessuna libreria esterna, nessun font esterno).
Si apre dentro l'app di JARVIS sull'iPhone: prima di tutto per il telefono (anche 375 px), poi tablet e computer; niente esce dai bordi, i menu che si aprono restano dentro lo schermo e i testi stanno ad almeno 16 px dai lati.
Sull'iPhone alert(), confirm(), prompt(), window.open() e print() non fanno niente: conferme e messaggi stanno nella pagina, le pagine fuori sono collegamenti <a href>. I campi hanno caratteri da almeno 16 px, i tasti sono alti almeno 40 px. Se un pezzo si nasconde con hidden, nel CSS c'è [hidden]{display:none !important}.
Mail, telefoni, indirizzi, prezzi e nomi: solo quelli che dà lui. Quello che manca non si inventa e non si mette: si scrive nella prima riga del file, <!-- MANCA: mail, telefono -->.
${strumento
    ? `È uno strumento di JARVIS: colori di JARVIS (fondo #03080c, testo #e6f4f8, ciano #4fe3ff, linee rgba(79,227,255,.25)); tasti vuoti, solo bordo e scritta; titoli ed etichette di una parola.`
    : `È un ${tipo === "SITO" ? "sito" : tipo === "NEGOZIO" ? "negozio online" : "portfolio"}: colori suoi, scelti per il soggetto (di solito fondo chiaro), curato come un sito vero.`}
${tipo === "APP" || tipo === "NEGOZIO"
    ? `I dati li salva JARVIS: all'avvio leggi window.JARVIS_DATI (se non c'è, parti da un oggetto vuoto) e, a ogni modifica, manda tutto l'oggetto
con parent.postMessage({ app: window.JARVIS_APP, dati }, "*"). Non usare localStorage né altri salvataggi.${tipo === "NEGOZIO" ? `
Niente pagamenti veri: carrello e ordini restano nei dati; il pagamento si collega dopo.` : ""}`
    : `Niente dati da salvare: è una pagina da leggere.`}${strumento ? `
${STRUMENTI}` : ""}`;
}

// 15.0 (15) (13 dic, strada 1): gli strumenti di JARVIS dentro le app (window.JARVIS, il ponte dell'iPhone; gratis). Solo per le APP:
// siti e portfolio vanno online, dove JARVIS non c'è. Circa 250 token in più a costruzione o modifica (~0,0005 $ con Sonnet).
const STRUMENTI = `Strumenti di JARVIS (usali solo se servono all'app; window.JARVIS c'è solo dentro JARVIS: se manca, i loro tasti non si mostrano):
- await JARVIS.scansiona() → il codice letto (a barre o QR) o null se chiuso: prodotti, seriali, inventari.
- await JARVIS.excel(nome, colonne, righe) → {ok}: un file Excel vero da salvare o mandare; colonne ["Prodotto", {nome:"Prezzo", euro:true}], righe = liste di valori (i numeri come numeri); le colonne euro hanno € e il totale.
- await JARVIS.web(url) → il testo della pagina o del JSON (JSON.parse), null se non risponde. È l'unica strada per internet: la pagina da sola non va in rete. Prodotti dal codice a barre: https://world.openfoodfacts.org/api/v2/product/<codice>.json (product.product_name).
- await JARVIS.promemoria(testo, quando) → {ok, detto}: la notifica di JARVIS all'ora data (Date o testo ISO), anche ad app chiusa; toccata riapre l'app. Testo breve; a schermo «Promemoria: » + detto.`;

// ── le istruzioni per costruire: un file solo, pronto da aprire nell'app ──
function istruzioni(tipo: Tipo, cartelle: string[] = []): string {
  return `${COMUNE_COSTRUISCI}\n${regole(tipo, cartelle)}`;
}

function costoDi(u: any, modello = MODELLO): number {
  const [pin, pcache, pout] = prezzoDi(modello);
  const n = (v: unknown) => Number(v) || 0;
  const scritti = n(u?.cache_creation_input_tokens);
  // 13 dic (debug): Haiku 5.5 con una domanda sopra i 100.000 token (cache compresa) paga tutto ×5 (listino Anthropic)
  const k = modello.includes("haiku") && n(u?.input_tokens) + n(u?.cache_read_input_tokens) + scritti > 100_000 ? 5 : 1;
  return k * (n(u?.input_tokens) * pin + n(u?.cache_read_input_tokens) * pcache + scritti * pin * 1.25 + n(u?.output_tokens) * pout) / 1e6;
}

const passo = (id: string, p: string, pct: number, altro: Record<string, unknown> = {}) =>
  db.from("jarvis_app").update({ passo: p, pct, aggiornata: new Date().toISOString(), ...altro }).eq("id", id);

/// Il file, scritto dal modello in una chiamata; se arriva tagliato a metà, una seconda volta più corto. `conto`: la spesa, anche se va male.
async function scriviFile(id: string, nome: string, tipo: Tipo, descrizione: string, cartelle: string[], scheda: Scheda | null, conto: { costo: number }): Promise<{ codice: string; manca: string[] }> {
  const domanda = `Tipo: ${tipo}. Nome: ${nome}. Id: ${id}.\nRichiesta di Alessandro: «${descrizione}»`;
  for (let k = 0; ; k++) {
    const r = await chiedi(id, "app_crea", { model: MODELLO, max_tokens: 16000, system: istruzioni(tipo, cartelle) + testoProve(tipo, scheda),
      messages: [{ role: "user", content: k ? `${domanda}\nTienila compatta: solo quello che la richiesta dice, al massimo 500 righe. Il file deve arrivare intero.` : domanda }] }, 300_000, { tipo });
    conto.costo += r.costo;
    const codice = r.testo.trim().replace(/^```[a-zA-Z]*\s*\n/, "").replace(/\n```\s*$/, "").trim();   // se scrive lo stesso i blocchi di markdown
    // il file è intero (una pagina chiusa, o un programma con main) e non è stato tagliato a metà
    if (codice && !r.troncato && intero(tipo, codice)) {
      return togliManca(codice);
    }
    if (k || conto.costo + 0.17 > LIMITI.crea.costo) throw new Detto(r.troncato ? "il file era troppo lungo ed è stato tagliato" : "il file non è completo");
  }
}

/// La costruzione, in sottofondo: le prove dalla sua richiesta, la macchina che parte, il file, poi le prove vere (da lì in poi guidano la
/// macchina e `decidi`). `libero`: il tipo l'ha capito il codice dalle parole, e chi scrive le prove può correggerlo.
async function costruisci(id: string, nome: string, tipo: Tipo, descrizione: string, libero = false) {
  const conto = { costo: 0 };
  let corsa = "", prove = false;
  try {
    prove = await proveAccese(id);
    await passo(id, "Capisco", 10, { fase: "capisco", inizio: adessoIso(), prove: null, scheda: null });
    let scheda: Scheda | null = null;
    if (prove) {
      const s = await scriviScheda(id, nome, tipo, descrizione, libero);
      conto.costo += s.costo; scheda = s.scheda;
      if (s.tipo !== tipo) {
        tipo = s.tipo;
        await db.from("jarvis_app").update({ tipo, dove: tipo === "PROGRAMMA" ? "Archivio" : letturaDi(tipo) ? "GitHub" : "Supabase", lingua: tipo === "PROGRAMMA" ? "Python" : "HTML · JS" }).eq("id", id);
      }
    }
    await passo(id, "Progetto", 20, { scheda });
    EdgeRuntime.waitUntil(isolaLavoro(id));
    const c = prove ? await apriCorsa({ id, nome, tipo }, "crea", { scheda, costo: conto.costo }) : null;
    corsa = c?.id ?? "";
    await passo(id, "Codice", 30, { fase: "codice" });
    EdgeRuntime.waitUntil(isolaLavoro(id));
    if (prove) EdgeRuntime.waitUntil(andamento(id, "scrivo il codice"));
    const { codice, manca } = await scriviFile(id, nome, tipo, descrizione, tipo === "PROGRAMMA" ? await cartelleArchivio() : [], scheda, conto);
    await passo(id, "Prova", 90, { fase: "prova" });
    EdgeRuntime.waitUntil(isolaLavoro(id));
    if (c) {
      await consegna(c.id, 0, codice, { costo: conto.costo, manca });
      if (c.fermo) await chiudiCorsa(c.id, c.fermo); else await aspettaMacchina(c.id, 45);
      return;
    }
    // la strada di prima (il laboratorio è spento, o il database non ha aperto la corsa): si guarda solo che il file sia intero
    const { data: a } = await db.from("jarvis_app").select("costo, avvisa_alle").eq("id", id).maybeSingle();
    const versione = await versioneNuova(id, codice, "Prima versione", conto.costo, null);
    await passo(id, prove ? "Da provare" : "Pronta", 100, { stato: prove ? "parziale" : "pronta", fase: prove ? "daprovare" : null, versione, costo: Number((a as any)?.costo || 0) + conto.costo });
    if (prove) await dilloFine({ id, nome, avvisa_alle: (a as any)?.avvisa_alle }, `${nome} è scritta ma non l'ho provata, Sir. Si apre lo stesso.`);
    else await avvisa(`Pronta: ${nome}. La apro, Sir?`, id).catch(() => 0);
  } catch (e) {
    if (!(e instanceof Detto)) console.error("jarvis-app costruisci", id, e);
    if (corsa) await db.from("jarvis_prove").update({ stato: "finita", fine: adessoIso(), motivo: umano(e).slice(0, 200), codice: null, token: "", costo: conto.costo }).eq("id", corsa).eq("stato", "aperta");
    const { data: a } = await db.from("jarvis_app").select("costo, avvisa_alle").eq("id", id).maybeSingle();
    await passo(id, umano(e).slice(0, 200), 0, { stato: "errore", fase: null, costo: Number((a as any)?.costo || 0) + conto.costo });
    if (tipo === "PROGRAMMA") await fermaAutomazioni(id, `${nome} non è finito`);
    const testo = `Non sono riuscito a finire ${nome}, Sir. Tocchi Ora per riprovare.`;
    if (prove) await dilloFine({ id, nome, avvisa_alle: (a as any)?.avvisa_alle }, testo); else await avvisa(testo, id).catch(() => 0);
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
  if (!r.ok) throw new Error(`il modello non risponde (${r.status}): ${(await r.text()).slice(0, 160)}`);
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
  // 15.0 (16) (debug, fluidità): i consumi e gli avvii del mese letti insieme (prima uno dopo l'altro)
  const [{ data }, { data: av }, { data: pr }] = await Promise.all([
    db.from("jarvis_consumi").select("creato, modello, esito, token_in, token_cache, token_cache_scrittura, token_out, app")
      .eq("servizio", "app").gte("creato", new Date(primo.getTime() - 2 * 3600_000).toISOString()).limit(2000),
    db.from("jarvis_avvii").select("minuti, creato").gte("creato", new Date(primo.getTime() - 2 * 3600_000).toISOString()).limit(5000),
    db.from("jarvis_prove").select("minuti, creata").gte("creata", new Date(primo.getTime() - 2 * 3600_000).toISOString()).limit(5000),
  ]);
  const righe = ((data ?? []) as any[]).filter((r) => giornoRoma(new Date(r.creato)).slice(0, 7) === oggi.slice(0, 7));   // il mese di Roma
  const costo = (r: any) => costoDi({ input_tokens: r.token_in, cache_read_input_tokens: r.token_cache, cache_creation_input_tokens: r.token_cache_scrittura, output_tokens: r.token_out }, String(r.modello ?? ""));
  // 30 dic: la costruzione di un progetto è il file più le sue prove e le correzioni (la modifica no: sta in «altro»)
  const nate = new Set(righe.filter((r) => r.esito === "app_crea" || r.esito === "app_troncata").map((r) => String(r.app?.app ?? "")));
  const create = righe.filter((r) => ["app_crea", "app_troncata", "app_scheda", "app_correzione"].includes(String(r.esito)) && nate.has(String(r.app?.app ?? "")) && !r.app?.modifica), altro = righe.filter((r) => !create.includes(r));
  const ids = [...new Set(create.map((r) => String(r.app?.app ?? "")).filter(Boolean))];
  const { data: nomi } = ids.length ? await db.from("jarvis_app").select("id, nome").in("id", ids) : { data: [] };
  const nomeDiId = new Map(((nomi ?? []) as any[]).map((x) => [String(x.id), String(x.nome)]));
  // 14 dic: un progetto eliminato tiene il suo nome nella riga della creazione (lo scrive `elimina`), così il conto resta vero
  const nomeVecchio = (id: string) => create.map((r) => String(r.app?.app ?? "") === id ? String(r.app?.nome ?? "") : "").find(Boolean);
  const cara = ids.map((id) => ({ nome: nomeDiId.get(id) ?? nomeVecchio(id) ?? "un'app eliminata", costo: create.filter((r) => String(r.app?.app ?? "") === id).reduce((n, r) => n + costo(r), 0) }))
    .sort((x, y) => y.costo - x.costo)[0] ?? null;
  const somma = (v: any[]) => v.reduce((t, r) => t + costo(r), 0);
  // pezzo 6: i programmi avviati su GitHub questo mese (minuti del repository privato, dentro i gratis del piano)
  const avvii = ((av ?? []) as any[]).filter((r) => giornoRoma(new Date(r.creato)).slice(0, 7) === oggi.slice(0, 7));
  const corse = ((pr ?? []) as any[]).filter((r) => r.minuti && giornoRoma(new Date(r.creata)).slice(0, 7) === oggi.slice(0, 7));
  return { totale: somma(righe), create: { n: nate.size, costo: somma(create) }, altro: { n: altro.length, costo: somma(altro) }, cara,
    prove: { corse: corse.length, minuti: corse.reduce((t, r) => t + Number(r.minuti), 0) },
    programmi: { avvii: avvii.length, minuti: avvii.reduce((t, r) => t + (Number(r.minuti) || 0), 0) } };
}

/// Un'app «notte» (o finita in errore) messa a costruire adesso.
async function avvia(a: any) {
  await db.from("jarvis_app").update({ stato: "costruzione", pct: 0, passo: "Capisco", aggiornata: new Date().toISOString() }).eq("id", a.id);
  EdgeRuntime.waitUntil(costruisci(a.id, a.nome, a.tipo, a.descrizione));
}

// ── PEZZO 3: l'app aperta ──
async function progetto(id: string) {
  const { data: a } = await db.from("jarvis_app").select("*").eq("id", id).maybeSingle();
  if (!a) return null;
  const [v, d] = await Promise.all([
    a.versione > 0 ? db.from("jarvis_app_versioni").select("codice").eq("app", id).eq("numero", a.versione).maybeSingle() : Promise.resolve({ data: null }),
    db.from("jarvis_app_dati").select("dati").eq("app", id).maybeSingle(),
  ]);
  return { a, codice: String((v as any).data?.codice ?? ""), dati: (d.data?.dati ?? {}) as Record<string, unknown> };
}

/// Il testo in base64 (UTF-8), a blocchi (un file grande non sfora gli argomenti di una chiamata).
function base64(testo: string): string {
  const b = new TextEncoder().encode(testo);
  let s = "";
  for (let i = 0; i < b.length; i += 0x8000) s += String.fromCharCode(...b.subarray(i, i + 0x8000));
  return btoa(s);
}

/// Il JSON dentro una risposta del modello (dal primo «{» all'ultimo «}»).
function jsonDa(testo: string): any {
  const i = testo.indexOf("{"), j = testo.lastIndexOf("}");
  if (i < 0 || j <= i) return null;
  try { return JSON.parse(testo.slice(i, j + 1)); } catch { return null; }
}

async function chiamaModello(corpo: Record<string, unknown>, ms: number) {
  const manda = (b: Record<string, unknown>) => fetch("https://api.anthropic.com/v1/messages", {
    method: "POST", signal: AbortSignal.timeout(ms),
    headers: { "content-type": "application/json", "x-api-key": Deno.env.get("ANTHROPIC_API_KEY") ?? "", "anthropic-version": "2023-06-01" },
    body: JSON.stringify(b),
  });
  let r = await manda(corpo);
  // come il cervello: se il modello non accetta lo sforzo («effort»), si richiede senza
  if (r.status === 400 && corpo.output_config) {
    const t = await r.clone().text().catch(() => "");
    if (/effort|output_config/i.test(t)) { const { output_config: _, ...senza } = corpo; r = await manda(senza); }
  }
  if (!r.ok) throw new Error(`il modello non risponde (${r.status}): ${(await r.text()).slice(0, 160)}`);
  const d = await r.json();
  return { d, testo: ((d.content ?? []) as any[]).filter((b) => b.type === "text").map((b) => b.text).join("") };
}

async function segnaConsumo(modello: string, esito: string, u: any, inizio: number, app: Record<string, unknown>) {
  await db.from("jarvis_consumi").insert({ servizio: "app", modello, esito, token_in: Number(u?.input_tokens) || 0, token_cache: Number(u?.cache_read_input_tokens) || 0,
    token_cache_scrittura: Number(u?.cache_creation_input_tokens) || 0, token_out: Number(u?.output_tokens) || 0, ms_totale: Date.now() - inizio, app });
}

// ── la forma dei dati (VOCE non deve rovinare i dati di un'app) ──
// Presa dai dati veri e da quelli finti usciti dalle prove: i nomi dei campi, i tipi, le liste. Quello che il modello riscrive a voce deve
// avere la stessa forma, se no non si salva.
type Forma = { t: string[]; campi?: Record<string, Forma>; forse?: string[]; voci?: Forma; chiavi?: Forma } | null;
const tipoDato = (x: unknown) => x === null || x === undefined ? "niente" : Array.isArray(x) ? "lista" : typeof x === "object" ? "oggetto" : typeof x;
/// Le chiavi sono date, numeri o codici (un'agenda «2026-12-30»), non nomi di campi.
const chiaviLibere = (k: string[]) => k.length > 0 && k.every((c) => /^\d/.test(c) || /^[0-9a-f-]{16,}$/i.test(c));
function formaDi(x: unknown, p = 0): Forma {
  const t = tipoDato(x);
  if (p > 6) return { t: [t] };
  if (t === "lista") return { t: [t], voci: (x as unknown[]).slice(0, 120).map((y) => formaDi(y, p + 1)).reduce<Forma>(unisciForme, null) };
  if (t !== "oggetto") return { t: [t] };
  const o = x as Record<string, unknown>, k = Object.keys(o).slice(0, 120);
  if (chiaviLibere(k)) return { t: [t], chiavi: k.map((c) => formaDi(o[c], p + 1)).reduce<Forma>(unisciForme, null) };
  return { t: [t], campi: Object.fromEntries(k.map((c) => [c, formaDi(o[c], p + 1)])), forse: [] };
}
function unisciForme(a: Forma, b: Forma): Forma {
  if (!a) return b;
  if (!b) return a;
  const f: Forma = { t: [...new Set([...a.t, ...b.t])] };
  if (a.voci !== undefined || b.voci !== undefined) f.voci = unisciForme(a.voci ?? null, b.voci ?? null);
  if (a.chiavi !== undefined || b.chiavi !== undefined) f.chiavi = unisciForme(a.chiavi ?? null, b.chiavi ?? null);
  if (a.campi || b.campi) {
    const ca = a.campi ?? {}, cb = b.campi ?? {}, tutti = [...new Set([...Object.keys(ca), ...Object.keys(cb)])];
    f.campi = Object.fromEntries(tutti.map((k) => [k, unisciForme(ca[k] ?? null, cb[k] ?? null)]));
    // un campo che non c'è dappertutto può mancare (ma se uno dei due è un oggetto vuoto, non dice niente)
    f.forse = tutti.filter((k) => (a.forse ?? []).includes(k) || (b.forse ?? []).includes(k) || (a.campi && b.campi && (!(k in ca) || !(k in cb))));
  }
  return f;
}
const NOMI_TIPO: Record<string, string> = { string: "un testo", number: "un numero", boolean: "un sì o no", lista: "una lista", oggetto: "un oggetto", niente: "vuoto" };
/// Cosa non torna fra i dati e la forma (vuoto: tutto a posto).
function fuoriForma(x: unknown, f: Forma, dove = "i dati"): string {
  if (!f) return "";
  const t = tipoDato(x);
  if (!f.t.includes(t)) return `${dove} è ${NOMI_TIPO[t] ?? t}, doveva essere ${NOMI_TIPO[f.t.find((y) => y !== "niente") ?? f.t[0]] ?? f.t[0]}`;
  if (t === "lista") { for (const [i, y] of (x as unknown[]).entries()) { const e = fuoriForma(y, f.voci ?? null, `${dove}[${i}]`); if (e) return e; } return ""; }
  if (t !== "oggetto") return typeof x === "number" && !Number.isFinite(x) ? `${dove} non è un numero` : "";
  const o = x as Record<string, unknown>, k = Object.keys(o), giu = (c: string) => dove === "i dati" ? c : `${dove}.${c}`;
  if (f.chiavi !== undefined && (!f.campi || chiaviLibere(k))) { for (const c of k) { const e = fuoriForma(o[c], f.chiavi, giu(c)); if (e) return e; } return ""; }
  for (const c of k) { if (!f.campi || !(c in f.campi)) return `${giu(c)} non c'è nei dati di questa app`; const e = fuoriForma(o[c], f.campi[c], giu(c)); if (e) return e; }
  const manca = Object.keys(f.campi ?? {}).find((c) => !(c in o) && !(f.forse ?? []).includes(c));
  return manca ? `manca ${giu(manca)}` : "";
}
/// Quante voci hanno tutte le liste (per accorgersi se a voce ne sparisce qualcuna).
const quanteVoci = (x: unknown): number => Array.isArray(x) ? x.length + x.reduce<number>((n, y) => n + (y && typeof y === "object" ? quanteVoci(y) : 0), 0)
  : x && typeof x === "object" ? Object.values(x as Record<string, unknown>).reduce<number>((n, y) => n + quanteVoci(y), 0) : 0;
const TOGLIE = /\b(togl\w*|elimin\w*|cancell\w*|rimuov\w*|leva\w*|svuot\w*|butt\w*|azzer\w*|via)\b/i;

/// I conti della risposta li fa il codice, sui dati veri (31 dic: il modello veloce a mente diceva 550 invece di 700). Un conto: «interi*15+bar»,
/// «somma(spese, importo)», «conta(lotti)», «media(lotti, prezzo)», anche con una condizione in fondo: «conta(lotti, pezzi < 5)»,
/// «somma(spese, importo, nome = 'musica')», «conta(ospiti, arrivato = false)». Null: non si legge.
function contoDati(conto: string, dati: any): number | null {
  const pezzi = conto.match(/'[^']*'|\d+(?:\.\d+)?|[\p{L}_][\p{L}\d_]*(?:\.[\p{L}_][\p{L}\d_]*)*|[<>!]=|[-+*/(),<>=]/gu) ?? []; let i = 0;
  if (!pezzi.length || pezzi.join("").replace(/\s+/g, "") !== conto.replace(/\s+/g, "")) return null;
  const no = (): never => { throw new Error("conto"); }, vuole = (c: string) => { if (pezzi[i++] !== c) no(); };
  const strada = (nome: string, da: any) => nome.replace(/^dati\./, "").split(".").reduce((x: any, k) => x && typeof x === "object" && Object.hasOwn(x, k) ? x[k] : undefined, da);
  const vale = (nome: string, dove: any[]) => { for (const d of dove) { const v = strada(nome, d); if (v !== undefined && v !== null) return v; } return no(); };
  const numero = (v: any): number => { const n = typeof v === "number" ? v : typeof v === "string" && /\d/.test(v) ? Number(/,\d{1,2}(?!\d)/.test(v) ? v.replace(/[^\d,-]/g, "").replace(",", ".") : v.replace(/[^\d.-]/g, "")) : NaN; return Number.isFinite(n) ? n : no(); };
  const somma = (dove: any[]): number => { let v = per(dove); while (pezzi[i] === "+" || pezzi[i] === "-") v = pezzi[i++] === "+" ? v + per(dove) : v - per(dove); return v; };
  const per = (dove: any[]): number => { let v = uno(dove); while (pezzi[i] === "*" || pezzi[i] === "/") v = pezzi[i++] === "*" ? v * uno(dove) : v / uno(dove); return v; };
  const uno = (dove: any[]): number => {
    const p = pezzi[i++] ?? "";
    if (p === "-") return -uno(dove);
    if (p === "(") { const v = somma(dove); vuole(")"); return v; }
    if (/^\d/.test(p)) return Number(p);
    if (!/^[\p{L}_]/u.test(p)) return no();
    return pezzi[i] === "(" ? lista(p, dove) : numero(vale(p, dove));
  };
  const parole = (v: unknown) => String(v ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim();
  const condizione = (dove: any[]): boolean => {
    // un sì o no: «arrivato = false», o il campo da solo
    if (/^(true|false|vero|falso)$/.test(pezzi[i + 2] ?? "") && /^!?=$/.test(pezzi[i + 1] ?? "")) { const v = vale(pezzi[i], dove), x = /^(true|vero)$/.test(pezzi[i + 2]); if (typeof v !== "boolean") return no(); const uguale = pezzi[i + 1] === "="; i += 3; return (v === x) === uguale; }
    if (/^[\p{L}_]/u.test(pezzi[i] ?? "") && /^[,)]$/.test(pezzi[i + 1] ?? "")) { const v = vale(pezzi[i], dove); if (typeof v !== "boolean") return no(); i++; return v; }
    const campo = /^[\p{L}_]/u.test(pezzi[i] ?? "") && /^([<>!]=|[<>=])$/.test(pezzi[i + 1] ?? "") && /^'/.test(pezzi[i + 2] ?? "") ? pezzi[i] : "";
    if (campo) { const v = parole(vale(campo, dove)), op = pezzi[i + 1], x = parole(pezzi[i + 2].slice(1, -1)); i += 3; return op === "=" ? v.includes(x) : op === "!=" ? !v.includes(x) : no(); }
    const a = somma(dove), op = pezzi[i++], b = somma(dove);
    return op === "=" ? Math.abs(a - b) < 1e-9 : op === "!=" ? Math.abs(a - b) >= 1e-9 : op === ">" ? a > b : op === "<" ? a < b : op === ">=" ? a >= b : op === "<=" ? a <= b : no();
  };
  const lista = (f: string, dove: any[]): number => {
    if (!["somma", "conta", "media", "max", "min"].includes(f)) return no();
    vuole("("); const nome = pezzi[i++] ?? "", una = Object.values(dati ?? {}).filter(Array.isArray), l = nome === "lista" && una.length === 1 && !dati.lista ? una[0] : vale(nome, dove); if (!Array.isArray(l)) return no();
    const qui = i, buoni: number[] = [];
    // la parentesi che chiude: serve anche con la lista vuota
    let fine = i; for (let k = 1; k; fine++) { if (fine >= pezzi.length) return no(); if (pezzi[fine] === "(") k++; if (pezzi[fine] === ")") k--; }
    if (f !== "conta" && pezzi[qui] !== ",") return no();
    for (const x of l) {
      i = qui; let v = 1, si = true;
      if (f !== "conta") { vuole(","); v = somma([x, ...dove]); }
      while (pezzi[i] === ",") { i++; si = condizione([x, ...dove]) && si; }
      if (i !== fine - 1) return no();
      if (si) buoni.push(v);
    }
    i = fine;
    const tot = buoni.reduce((a, b) => a + b, 0);
    return f === "somma" || f === "conta" ? tot : !buoni.length ? no() : f === "media" ? tot / buoni.length : f === "max" ? Math.max(...buoni) : Math.min(...buoni);
  };
  try { const v = somma([dati]); return i === pezzi.length && Number.isFinite(v) ? Math.round(v * 100) / 100 : null; } catch { return null; }
}
/// Come si chiede al modello di non fare i conti a mente (VOCE e il passo «chiedi» delle automazioni), coi nomi veri di questi dati: con dei
/// nomi d'esempio li copiava («somma(lista, importo)»).
function comeContare(f: Forma): string {
  const numeri: string[] = [], liste: { nome: string; num: string[]; testi: string[]; si: string[] }[] = [];
  const giu = (x: Forma, p: string, n: number) => { for (const [k, v] of Object.entries(x?.campi ?? {})) {
    const nome = p ? `${p}.${k}` : k;
    if (v?.t.includes("lista")) { const c = Object.entries(v.voci?.campi ?? {}).filter(([y]) => !/^(id|uid|_id|key|chiave)$/i.test(y)); liste.push({ nome, num: c.filter(([, y]) => y?.t.includes("number")).map(([y]) => y), testi: c.filter(([, y]) => y?.t.includes("string")).map(([y]) => y), si: c.filter(([, y]) => y?.t.includes("boolean")).map(([y]) => y) }); }
    else if (v?.t.includes("number")) numeri.push(nome); else if (v?.campi && n < 2) giu(v, nome, n + 1);
  } };
  giu(f, "", 0); numeri.splice(24); liste.splice(8); for (const x of liste) for (const y of [x.num, x.testi, x.si]) y.splice(8);
  const l = liste.find((x) => x.num.length) ?? liste[0], [a, b] = l?.num ?? [], forme = [numeri.length ? `{${numeri.slice(0, 2).join("+")}}` : "",
    ...(l ? [a && `{somma(${l.nome}, ${a})}`, b && `{somma(${l.nome}, ${a}*${b})}`, a && l.testi[0] && `{somma(${l.nome}, ${a}, ${l.testi[0]} = 'parola')}`, `{conta(${l.nome})}`, a && `{conta(${l.nome}, ${a} < 5)}`, l.si[0] && `{conta(${l.nome}, ${l.si[0]} = false)}`, a && l.si[0] && `{somma(${l.nome}, ${a}, ${l.si[0]} = false)}`, a && `{media(${l.nome}, ${a})}`, a && `{max(${l.nome}, ${a})}`, a && `{min(${l.nome}, ${a})}`] : [])].filter(Boolean);
  const cosa = [numeri.length ? `numeri: ${numeri.join(", ")}` : "", ...liste.map((x) => `${x.nome} è una lista${x.num.length + x.testi.length + x.si.length ? `, ogni voce ha ${[...x.testi.map((y) => `${y} (testo)`), ...x.num.map((y) => `${y} (numero)`), ...x.si.map((y) => `${y} (true o false)`)].join(", ")}` : ""}`)].filter(Boolean).join("; ");
  return `I conti li fa il sistema. Un numero che sta già nei dati si scrive com'è (la quantità di una voce, un prezzo). Un numero da calcolare (una somma, una differenza, una media, quante voci) si scrive come conto fra graffe, ${cosa ? `coi nomi di questi dati (${cosa})` : "coi nomi che l'app dà ai campi"}, e la frase dice che cos'è.${forme.length ? ` Per esempio: ${forme.join(", ")}; si combinano con + - * / e le parentesi.` : ""}`;
}
/// I dati, con a zero i campi che ancora non ci sono (li dice l'esempio delle prove): «quanto ho incassato?» su un'app vuota fa 0.
const azzerati = (x: any): any => Array.isArray(x) ? [] : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, azzerati(v)])) : typeof x === "number" ? 0 : "";
const conVuoti = (dati: any, esempio: any) => ({ ...(esempio && typeof esempio === "object" && !Array.isArray(esempio) ? azzerati(esempio) : {}), ...(dati ?? {}) });
/// «1 pezzi» → «1 pezzo»: chi scrive la frase il numero non lo sa ancora.
const UNO: Record<string, string> = { pezzi: "pezzo", lotti: "lotto", articoli: "articolo", prodotti: "prodotto", spese: "spesa", voci: "voce", ingressi: "ingresso", persone: "persona", ordini: "ordine", clienti: "cliente", copie: "copia", ore: "ora", giorni: "giorno", minuti: "minuto" };
const scritto = (n: number) => n.toLocaleString("it-IT", { useGrouping: "always", minimumFractionDigits: Number.isInteger(n) ? 0 : 2, maximumFractionDigits: 2 } as any);
/// I numeri detti a parole («cinque», «venticinque», «centoventi», «duemilacinquecento»): la voce li scrive spesso così.
const NUMERI_PAROLE = (() => {
  const U = "zero uno due tre quattro cinque sei sette otto nove dieci undici dodici tredici quattordici quindici sedici diciassette diciotto diciannove".split(" "), D = "venti trenta quaranta cinquanta sessanta settanta ottanta novanta".split(" ");
  const sotto = (n: number): string => n < 20 ? U[n] : n < 100 ? (n % 10 === 1 || n % 10 === 8 ? D[Math.floor(n / 10) - 2].slice(0, -1) : D[Math.floor(n / 10) - 2]) + (n % 10 ? U[n % 10] : "") : (n < 200 ? "" : U[Math.floor(n / 100)]) + "cento" + (n % 100 ? sotto(n % 100) : "");
  const m = new Map<string, number>([["un", 1], ["una", 1], ["mille", 1000], ["mezzo", 0.5], ["mezza", 30], ["dozzina", 12]]);
  for (let n = 0; n < 1000; n++) { const p = sotto(n); m.set(p, n); if (n) { m.set(`mille${p}`, 1000 + n); m.set(`${n === 1 ? "un" : p}mila`, n * 1000); } }
  for (let k = 2; k < 10; k++) for (let n = 1; n < 1000; n++) m.set(`${U[k]}mila${sotto(n)}`, k * 1000 + n);
  return m;
})();
/// La risposta coi conti fatti. `mancano`: i conti che non si leggono e i numeri che non stanno né nei dati né in quello che si sa (`altro`: la
/// sua frase, la descrizione, la pagina); `giusti`: per ognuno il conto da cui viene, se è stato chiesto.
function contiFatti(risposta: string, dati: any, prima: any, altro: string, giusti = new Map<string, string>()): { testo: string; mancano: string[] } {
  const noti = new Set<number>([0]), letture = (m: string) => [Number(m.replace(/[.,]/g, "")), Number(m.replace(/\./g, "").replace(",", ".")), Number(m.replace(",", "."))].filter(Number.isFinite);
  const metti = (x: string) => { for (const m of x.match(/\d+(?:[.,]\d+)*/g) ?? []) for (const n of [...letture(m), ...m.split(/[.,]/).map(Number)]) noti.add(n); };
  const quando = (d: Date) => { if (Number.isNaN(d.getTime())) return; const p = partiRoma(d); for (const n of [p.y, p.mo, p.d, p.h, p.mi]) noti.add(n); };       // un istante nei dati: l'ora che si dice è quella di Roma
  const giu = (x: any) => { if (Array.isArray(x)) { noti.add(x.length); x.forEach(giu); } else if (x && typeof x === "object") Object.values(x).forEach(giu); else if (typeof x === "number") { noti.add(Math.abs(x)); if (x > 1e11 && x < 1e13) quando(new Date(x)); } else if (typeof x === "string") { metti(x); if (/^\d{4}-\d\d-\d\dT/.test(x)) quando(new Date(x)); } };
  giu(dati); giu(prima); metti(altro); metti(giornoRoma());
  for (const w of altro.toLowerCase().replace(/é/g, "e").match(/\p{L}+/gu) ?? []) { const n = NUMERI_PAROLE.get(w); if (n !== undefined) noti.add(n); }
  const certo = (n: number) => { for (const k of noti) if (Math.abs(k - n) < 0.006) return true; return false; };
  // un conto fatto di soli numeri («{700}») vale se quei numeri si sanno
  const fa = (c: string) => /[\p{L}_]/u.test(c) || (c.match(/\d+(?:\.\d+)?/g) ?? []).every((n) => certo(Number(n))) ? contoDati(c, dati) : null;
  const segni: string[] = [], mancano: string[] = [];
  const metto = (com: string, conto: string | undefined) => { const v = conto === undefined ? null : fa(conto); if (v === null) { mancano.push(com); return com; } segni.push(scritto(v)); return `\u0001${segni.length - 1}\u0001`; };
  const t = risposta.replace(/\{([^{}]{1,600})\}/g, (tutto, c) => metto(tutto, giusti.get(tutto) ?? c)).split(/(\u0001\d+\u0001|\{[^{}]*\})/)
    .map((p) => /^[\u0001{]/.test(p) ? p : p.replace(/\d+(?:[.,]\d+)*/g, (m) => letture(m).some(certo) ? m : metto(m, giusti.get(m)))).join("");
  return { testo: t.replace(/\u0001(\d+)\u0001(\s+(\p{L}+))?/gu, (_, k, coda, x) => segni[Number(k)] + (segni[Number(k)] === "1" && UNO[x] ? ` ${UNO[x]}` : coda ?? "")), mancano: [...new Set(mancano)] };
}
/// La frase coi numeri certi: per un numero detto a mente si chiede da che conto viene, e vale il conto. Null: non torna, e non si dice.
async function fraseCerta(frase: string, dati: any, prima: any, altro: string, richiedi: (domanda: string) => Promise<string>): Promise<string | null> {
  const c = contiFatti(frase, dati, prima, altro);
  if (!c.mancano.length) return c.testo;
  const detto = await richiedi(`Questi numeri della risposta non stanno scritti nei dati:\n${c.mancano.map((x, i) => `${i + 1}) ${x}`).join("\n")}\nPer ognuno scrivi solo una riga col conto da cui viene, coi nomi dei dati: 1 = {…}`), giusti = new Map<string, string>();
  for (const [, n, x] of detto.matchAll(/(\d+)"?\s*[).:=]+\s*"?\{([^{}]+)\}/g)) if (c.mancano[Number(n) - 1]) giusti.set(c.mancano[Number(n) - 1], x);
  const d = contiFatti(frase, dati, prima, altro, giusti);
  if (d.mancano.length) console.warn("jarvis-app conto che non torna", d.mancano.join(" · ").slice(0, 200));
  return d.mancano.length ? null : d.testo;
}
/// Quello che la pagina dice di suo («Interi 15 €, ridotti 10 €»): numeri veri, anche se non stanno nei dati.
const testoPagina = (codice: string) => codice.replace(/<(script|style|svg)\b[\s\S]*?<\/\1>/gi, " ").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").slice(0, 4000);
/// Una voce nuova segnata a voce ha un id suo: quello copiato dall'esempio delle prove, o doppio nella sua lista, si cambia (31 dic: se no
/// ELIMINA ne toglieva due).
function idNuovi(dati: any, prima: any, esempio: any): any {
  const campo = (o: any) => o && typeof o === "object" && !Array.isArray(o) ? Object.keys(o).find((k) => /^(id|uid|_id|key|chiave)$/i.test(k)) : undefined;
  const ids = (x: any, v = new Set<unknown>()): Set<unknown> => { if (Array.isArray(x)) x.forEach((y) => ids(y, v)); else if (x && typeof x === "object") { const c = campo(x); if (c) v.add(x[c]); Object.values(x).forEach((y) => ids(y, v)); } return v; };
  const nuovo = () => `${Date.now()}-${crypto.randomUUID().slice(0, 5)}`, gia = ids(prima), cambi = new Map<string, string>();
  for (const f of ids(esempio)) if (typeof f === "string" && f.length > 5 && /\d/.test(f) && !gia.has(f)) cambi.set(f, nuovo());
  const giu = (x: any, y: any): any => {
    if (typeof x === "string") return cambi.get(x) ?? x;
    if (Array.isArray(x)) {
      const vecchie = new Map(((Array.isArray(y) ? y : []) as any[]).map((o) => [JSON.stringify(o), o])), presi = new Set<unknown>();
      for (const o of x) { const c = campo(o); if (c && vecchie.has(JSON.stringify(o))) presi.add(o[c]); }                // quelle rimaste uguali tengono il loro
      return x.map((o) => {
        const c = campo(o), z = giu(o, Array.isArray(y) && c ? y.find((q) => q?.[c] === o[c]) : undefined);
        if (!c || vecchie.has(JSON.stringify(o))) return z;
        if (presi.has(z[c])) z[c] = typeof z[c] === "number" ? Math.max(0, ...(x as any[]).map((q) => Number(q?.[c]) || 0), ...[...presi].map((q) => Number(q) || 0)) + 1 : nuovo();
        presi.add(z[c]); return z;
      });
    }
    return x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, giu(v, y?.[k])])) : x;
  };
  return giu(dati, prima);
}
/// VOCE (scelta B del signore, 11:48): il modello veloce legge il codice (per la forma dei dati) e i dati, e risponde col JSON nuovo.
/// 30 dic: quello che torna si salva solo se ha la stessa forma dei dati dell'app e se non è sparita nessuna voce che lui non ha tolto;
/// se no si richiede una volta, e se non basta non si tocca niente.
async function voce(id: string, frase: string) {
  const p = await progetto(id);
  if (!p) return { errore: "progetto non trovato", stato: 404 };
  if (p.a.tipo !== "APP" && p.a.tipo !== "NEGOZIO") return { risposta: "Questa è una pagina da leggere, Sir: non ha dati da segnare.", dati: null, costo: 0 };
  if (!p.codice) return { errore: "l'app non ha ancora una versione", stato: 409 };
  const datiTesto = JSON.stringify(p.dati ?? {}), esempio = p.a.esempio && typeof p.a.esempio === "object" ? p.a.esempio : null;
  // 13 dic (debug): oltre questa misura la domanda supera i 100.000 token e Haiku costa ×5: la voce non parte (gratis)
  if (datiTesto.length + p.codice.length > MAX_VOCE) return { risposta: "I dati di questa app sono troppi per la voce, Sir: la usi dalla pagina.", dati: null, costo: 0 };
  const forma = unisciForme(esempio ? formaDi(esempio) : null, Object.keys(p.dati ?? {}).length ? formaDi(p.dati) : null), prima = quanteVoci(p.dati);
  const sistema = [
    { type: "text", text: `Sei JARVIS dentro l'app «${p.a.nome}» di Alessandro (${p.a.descrizione}). I dati dell'app sono un oggetto JSON: è quello che l'app legge in window.JARVIS_DATI; la forma (nomi dei campi, tipi, liste) la vedi nel codice qui sotto.
Il signore ti dice a voce cosa segnare, cambiare, togliere o sapere. Mantieni esattamente la forma che l'app si aspetta e non inventare niente che lui non abbia detto.
Rispondi SOLO con JSON: {"dati": l'oggetto intero aggiornato (null se non cambia niente), "risposta": "una o due frasi brevi col Lei: cosa hai fatto o la risposta, coi numeri calcolati scritti come conto fra graffe"}.
${comeContare(forma)} Valgono i dati aggiornati.
${esempio ? `\nUn esempio di dati nella forma giusta (finti, servono solo per la forma): ${JSON.stringify(esempio).slice(0, 3000)}\n` : ""}
Il codice dell'app:
${p.codice}` , cache_control: { type: "ephemeral" } },
  ];
  const messaggi: any[] = [{ role: "user", content: `Dati attuali: ${datiTesto}\nOggi è ${giornoRoma()}. Il signore: «${frase}»` }];
  let costo = 0, dati: Record<string, unknown> | null = null, risposta = "";
  const domanda = async (m: any[], quanti: number, altro: Record<string, unknown> = {}) => {
    const inizio = Date.now(), r = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: quanti, thinking: { type: "disabled" }, system: sistema, messages: m }, 45_000);
    await segnaConsumo(MODELLO_RAPIDO, "app_voce", r.d.usage, inizio, { app: id, ...altro });
    costo += costoDi(r.d.usage, MODELLO_RAPIDO); return r;
  };
  for (let k = 0; k < 2; k++) {
    const { d, testo } = await domanda(messaggi, Math.min(8000, 400 + Math.ceil(datiTesto.length / 2.5)), k ? { seconda: true } : {});
    // 13 dic (debug): la risposta tagliata (i dati da riscrivere erano troppi) non è «non ho capito»
    if (d.stop_reason === "max_tokens") { risposta = "Sono troppi dati da riscrivere a voce, Sir: questa la segni dalla pagina."; break; }
    const r = jsonDa(testo);
    if (!r || typeof r.risposta !== "string") { risposta = "Non ho capito bene, Sir: me lo ripete?"; break; }
    const cambia = !!r.dati && typeof r.dati === "object" && !Array.isArray(r.dati) && JSON.stringify(r.dati) !== datiTesto && JSON.stringify(r.dati).length <= MAX_DATI;
    const perse = !cambia || TOGLIE.test(frase) ? 0 : prima - quanteVoci(r.dati), no = !cambia ? "" : fuoriForma(r.dati, forma) || (perse > 0 ? `sono sparite ${perse} voci che lui non ha tolto` : "");
    if (!no) {
      if (cambia) dati = idNuovi(r.dati, p.dati ?? {}, esempio);
      // un numero che non torna non si dice: si dice solo quello che è certo
      risposta = (await fraseCerta(r.risposta.slice(0, 900), conVuoti(dati ?? p.dati, esempio), p.dati ?? {}, `${frase} ${p.a.descrizione} ${testoPagina(p.codice)}`,
        async (q) => (await domanda([...messaggi, { role: "assistant", content: testo }, { role: "user", content: q }], 300, { conti: true })).testo).catch(() => null))?.slice(0, 400)
        ?? (dati ? "Segnato, Sir. I conti li vede nella pagina." : "Questo conto a voce non mi torna, Sir: lo guardi nella pagina.");
      break;
    }
    risposta = "Non l'ho segnato, Sir: avrei rovinato i dati di questa app. Lo scriva dalla pagina.";
    messaggi.push({ role: "assistant", content: testo }, { role: "user", content: `Così l'app si rompe: ${no}. Rimanda il JSON intero, con la forma dei dati attuali e tutte le voci che c'erano.` });
  }
  if (dati) await db.from("jarvis_app_dati").upsert({ app: id, dati, aggiornata: new Date().toISOString() });
  await db.from("jarvis_app").update({ aggiornata: new Date().toISOString(), costo: Number(p.a.costo || 0) + costo }).eq("id", id);
  return { risposta, dati, costo };
}

/// Una modifica o una riprova in corso su un progetto (dopo 7 minuti si considera ferma).
const inLavoro = (a: any) => !!a?.lavora && secondiDa(a.lavora.dal) < 420;
const sistemaModifica = (tipo: Tipo, cartelle: string[], scheda: Scheda | null) => `Sei l'officina di JARVIS, l'assistente di Alessandro. MODIFICHI un file che esiste già: cambia solo quello che chiede, il resto resta identico.
Le regole del file restano queste:
${regole(tipo, cartelle)}${testoProve(tipo, scheda)}
${PEZZI}${tipo === "PROGRAMMA" ? "" : `
Sotto FATTO aggiungi la riga «MANCA: …»: i dati che servono alla pagina e che lui non ha ancora detto, contando anche questa richiesta («MANCA: niente» se ci sono tutti).`}`;

/// MODIFICA: Sonnet cambia solo i pezzi che servono (le stesse regole della costruzione); ogni modifica è una versione nuova.
/// 30 dic: dopo la modifica si rifanno le prove; se rompe qualcosa che prima andava si corregge, e se non basta resta la versione di prima.
async function modifica(id: string, richiesta: string, subito: boolean): Promise<any> {
  const p = await progetto(id);
  if (!p) return { errore: "progetto non trovato", stato: 404 };
  if (!p.codice) return { errore: "l'app non ha ancora una versione", stato: 409 };
  if (p.a.stato === "costruzione") return { errore: "la sto ancora costruendo", stato: 409 };
  if (inLavoro(p.a)) return { errore: "la sto già cambiando", stato: 409 };
  if (!(await proveAccese(id))) return await modificaSemplice(p, richiesta);
  await segnaPasso(id, "modifica", null, "capisco", "Capisco", 10);
  const lavoro = modificaProvata(p, richiesta);
  if (subito) { EdgeRuntime.waitUntil(lavoro); return { lavora: true }; }
  return await lavoro;
}
/// La strada di prima (laboratorio spento): il file cambiato entra in uso se è intero.
async function modificaSemplice(p: any, richiesta: string): Promise<any> {
  const id = p.a.id as string, tipo = p.a.tipo as Tipo, cartelle = tipo === "PROGRAMMA" ? await cartelleArchivio() : [];
  const r = await pezziNuovi(id, "app_modifica", tipo, sistemaModifica(tipo, cartelle, null), `Il file attuale (${tipo}, «${p.a.nome}»):\n${p.codice}\n\nCosa cambiare: «${richiesta}»`, p.codice, 110_000, LIMITI.modifica.costo);
  if (!r.nuovo) return { errore: "il file resta com'era", costo: r.costo, stato: 422 };
  const versione = await versioneNuova(id, r.nuovo, richiesta, r.costo, null);
  await db.from("jarvis_app").update({ versione, prove: null, fase: null, aggiornata: adessoIso(), costo: Number(p.a.costo || 0) + r.costo }).eq("id", id);
  return { versione, fatto: r.fatto || "fatto", costo: r.costo };
}
async function modificaProvata(p: any, richiesta: string): Promise<any> {
  const a = p.a, tipo = a.tipo as Tipo;
  let corsa = "", costo = 0;
  try {
    // la macchina parte subito. Se com'è adesso non si sa, intanto prova la versione in uso: quello che già non passava non conta contro la modifica
    const gia = a.prove?.tot ? { elenco: a.prove.elenco, ok: a.prove.ok, tot: a.prove.tot } : null;
    const c = await apriCorsa(a, "modifica", { scheda: a.scheda ?? { prove: [] }, richiesta, ...(gia ? { base: gia } : { base_codice: p.codice }) });
    if (!c) throw new Detto("il database non risponde");
    corsa = c.id;
    const s = await aggiornaScheda(a, richiesta), mancava = (a.prove?.manca ?? []) as string[];
    costo += s.costo;
    await segnaPasso(a.id, "modifica", corsa, "codice", "Codice", 35);
    const r = await pezziNuovi(a.id, "app_modifica", tipo, sistemaModifica(tipo, tipo === "PROGRAMMA" ? await cartelleArchivio() : [], s.scheda),
      `Il file attuale (${tipo}, «${a.nome}»):\n${p.codice}\n\n${mancava.length ? `Finora mancava: ${mancava.join(", ")}.\n` : ""}Cosa cambiare: «${richiesta}»`, p.codice, 110_000, LIMITI.modifica.costo - costo);
    costo += r.costo;
    // quello che mancava e che lui adesso ha detto («gli orari sono…») non manca più: lo dice chi ha cambiato la pagina, se no le parole uguali
    const manca = r.manca ?? mancava.filter((m) => !richiesta.toLowerCase().includes(m.toLowerCase()));
    await db.from("jarvis_prove").update({ costo, fatto: r.fatto, scheda: s.scheda, manca }).eq("id", corsa);
    if (!r.nuovo) await chiudiCorsa(corsa, "il file resta com'era");
    else {
      await segnaPasso(a.id, "modifica", corsa, "prova", "Prova", 90);
      await consegna(corsa, 1, r.nuovo);
      if (c.fermo) await chiudiCorsa(corsa, c.fermo); else await aspettaMacchina(corsa, 45);
    }
  } catch (e) {
    if (!(e instanceof Detto)) console.error("jarvis-app modifica", a.id, e);
    if (!corsa) { await db.from("jarvis_app").update({ lavora: null }).eq("id", a.id); return { errore: umano(e), costo, stato: 502 }; }
    await db.from("jarvis_prove").update({ costo }).eq("id", corsa).eq("stato", "aperta");
    await chiudiCorsa(corsa, umano(e));
  }
  return (await aspettaCorsa(corsa, 240_000)) ?? { errore: "ci sto mettendo più del solito: glielo dico io quando ho finito", costo };
}
/// PROVA e CORREGGI: la versione in uso si riprova (gratis); con «correggi» quello che non passa si sistema, come in una costruzione.
async function riprova(id: string, lavoro: "riprova" | "correggi"): Promise<any> {
  const p = await progetto(id);
  if (!p) return { errore: "progetto non trovato", stato: 404 };
  if (!p.codice) return { errore: "l'app non ha ancora una versione", stato: 409 };
  if (p.a.stato === "costruzione" || inLavoro(p.a)) return { errore: "ci sto già lavorando", stato: 409 };
  await segnaPasso(id, lavoro, null, "prova", "Prova", 30);
  const c = await apriCorsa(p.a, lavoro, { scheda: p.a.scheda ?? { prove: [] }, giro: 0, codice: p.codice, manca: p.a.prove?.manca ?? null });
  if (!c) { await db.from("jarvis_app").update({ lavora: null }).eq("id", id); return { errore: "il database non risponde", stato: 502 }; }
  if (c.fermo) { await chiudiCorsa(c.id, c.fermo); return { errore: c.fermo, stato: 502 }; }
  EdgeRuntime.waitUntil(aspettaMacchina(c.id, 60));
  return { lavora: true, corsa: c.id };
}
/// Una risposta lunga che resta viva: uno spazio ogni 10 secondi, poi il JSON (gli spazi davanti non contano).
function conFiato(lavoro: () => Promise<any>): Response {
  const e = new TextEncoder(), p = lavoro();
  EdgeRuntime.waitUntil(p);                              // se l'app se ne va, il lavoro finisce lo stesso
  let t = 0;
  return new Response(new ReadableStream({
    async start(c) {
      const manda = (x: string) => { try { c.enqueue(e.encode(x)); } catch { /* l'app se n'è andata */ } };
      manda(" ");
      t = setInterval(() => manda(" "), 10_000) as unknown as number;
      const { stato: _, ...r } = await p;
      clearInterval(t);
      manda(JSON.stringify(r));
      try { c.close(); } catch { /* già chiusa */ }
    },
    cancel() { clearInterval(t); },
  }), { headers: { "content-type": "application/json" } });
}

/// PUBBLICA: il file della versione in uso in <id>/index.html del repository di GitHub Pages.
async function pubblica(id: string, prova: boolean, conferma?: boolean) {
  if (!GITHUB) return { errore: "manca la chiave di GitHub", stato: 500 };
  const r0 = await fetch(`https://api.github.com/repos/${PAGINE}`, { headers: GH_H });
  if (!r0.ok) return { errore: r0.status === 404 ? "la chiave di GitHub non vede il repository matteocosta1.github.io: va aggiunto ai repository della chiave" : `GitHub risponde ${r0.status}`, stato: 502 };
  if (prova) { const g = await r0.json(); return { ok: true, repository: g.full_name, ramo: g.default_branch, pagine: g.has_pages === true }; }
  const p = await progetto(id);
  if (!p) return { errore: "progetto non trovato", stato: 404 };
  // 15.0 (14) (il signore: «SI»): nemmeno le APP coi dati: i dati vivono qui, online si aprirebbero vuote
  if (p.a.tipo === "PROGRAMMA" || p.a.tipo === "NEGOZIO" || p.a.tipo === "APP") return { errore: "questo tipo non va su GitHub Pages", stato: 409 };
  if (!p.codice) return { errore: "l'app non ha ancora una versione", stato: 409 };
  // 30 dic: online va quello che passa le prove; se qualcosa non passa lo dice e aspetta la sua conferma (`conferma`: la chiede l'app 16.0 (2))
  const male = ((p.a.prove?.elenco ?? []) as Prova[]).filter((e) => !e.ok);
  if (conferma === false && male.length) return { conferma: true, errore: `${male.length === 1 ? "una prova non passa" : `${male.length} prove non passano`}${male.length > 3 ? ", tra cui" : ":"} ${elenca(male.slice(0, 3).map((e) => `«${e.n}»`))}`, stato: 409 };
  const percorso = `${id}/index.html`;
  const g = await fetch(`https://api.github.com/repos/${PAGINE}/contents/${percorso}`, { headers: GH_H });
  const sha = g.ok ? (await g.json()).sha : undefined;
  const contenuto = base64(p.codice);
  const w = await fetch(`https://api.github.com/repos/${PAGINE}/contents/${percorso}`, {
    method: "PUT", headers: { ...GH_H, "content-type": "application/json" },
    body: JSON.stringify({ message: `JARVIS: pubblica ${p.a.nome} v${p.a.versione}`, content: contenuto, ...(sha ? { sha } : {}) }),
  });
  if (!w.ok) return { errore: w.status === 403 || w.status === 404 ? "la chiave di GitHub non può scrivere in matteocosta1.github.io (serve Contents: lettura e scrittura)" : `GitHub risponde ${w.status}`, stato: 502 };
  const online = `matteocosta1.github.io/${id}`;
  await db.from("jarvis_app").update({ online, pubblicata: p.a.versione, online_ok: null, aggiornata: new Date().toISOString() }).eq("id", id);
  EdgeRuntime.waitUntil(controllaOnline(id, p.a.nome, p.a.versione, p.codice));
  return { online, versione: p.a.versione };
}
/// Online davvero: GitHub Pages ci mette da mezzo minuto a un paio; qui si rilegge la pagina finché è quella appena pubblicata. Se dopo
/// tre minuti non lo è, glielo dice.
async function controllaOnline(id: string, nome: string, versione: number, codice: string) {
  const attesa = await impronta(codice);
  for (const fine = Date.now() + 180_000; Date.now() < fine;) {
    await pausa(8000);
    try {
      const r = await fetch(`https://matteocosta1.github.io/${id}/?v=${versione}.${Date.now()}`, { signal: AbortSignal.timeout(10_000), headers: { "cache-control": "no-cache" } });
      if (r.ok && await impronta(await r.text()) === attesa) { await db.from("jarvis_app").update({ online_ok: new Date().toISOString() }).eq("id", id).eq("pubblicata", versione); return; }
      if (!r.ok) await r.body?.cancel();
    } catch { /* si riprova */ }
  }
  const { data: a } = await db.from("jarvis_app").select("pubblicata, online").eq("id", id).maybeSingle();
  if ((a as any)?.pubblicata === versione && (a as any).online) await avvisa(`${nome} non è ancora online, Sir: GitHub ci sta mettendo più del solito. La ricontrolli fra qualche minuto.`, id).catch(() => 0);
}

// ── PEZZO 6 (12 dic, il signore 14:01: «falle insieme»; scelte: repository privato, passi fissi + programmi) ──
// AUTOMAZIONI: l'orario capito dalla frase (come `orarioDi` del mockup) e i passi fissi scritti dal modello veloce una volta sola:
//   sito (risponde? è cambiato?) · dati (una sua app: ci sono elementi nuovi?) · chiedi (il modello veloce, coi dati letti prima) ·
//   programma (avvia un suo programma) · avvisa (la notifica) · chiama (la telefonata, 30 dic). Un passo con «se» falso ferma il giro:
//   niente notifiche a vuoto. 30 dic: prima di accendersi fa un giro di prova, e due giri andati male di fila glieli dice.
//   Il giro: pg_cron ogni minuto guarda nel database se qualcuna deve partire e solo allora chiama «giro» (sveglia_jarvis_auto).
// AVVIA: il programma gira su GitHub nel repository privato jarvis-programmi (Linux leggero). JARVIS manda l'evento «avvia»
//   (l'avvio e la sua chiave, niente codice né file): parte il workflow «Avvia», che chiede qui il codice e i link dei file
//   (avvio_inizio), lo fa girare nella copia della cartella dell'Archivio, rimette i file nuovi o cambiati (avvio_carica) e manda il
//   registro (avvio_fine). La chiave vale per quell'avvio solo.
const PROGRAMMI = "Matteocosta1/jarvis-programmi";
const QUI = `${Deno.env.get("SUPABASE_URL")}/functions/v1/jarvis-app`;
const GIORNI_B = ["dom", "lun", "mar", "mer", "gio", "ven", "sab"], MESI_B = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"];
const GIORNI_L = ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"];
const due = (n: number) => String(n).padStart(2, "0");
type Regola = { ogni: "ora" | "giorno" | "settimana" | "mese"; h: number; m: number; dow?: number; giorni?: number[]; ore?: [number, number][]; g?: number; passo?: number };

/// «tutti i giorni» = «ogni giorno», «tutte le sere» = «ogni sera»… (13 dic, debug: prima «tutti i lunedì» diventava ogni giorno).
const COME_OGNI: [RegExp, string][] = [[/tutti i giorni/g, "ogni giorno"], [/tutte le mattine/g, "ogni mattina"], [/tutte le sere/g, "ogni sera"],
  [/tutti i pomeriggi/g, "ogni pomeriggio"], [/tutte le notti/g, "ogni notte"], [/tutte le ore/g, "ogni ora"], [/tutte le settimane/g, "ogni settimana"],
  [/tutti i mesi/g, "ogni mese"], [/tutti i (luned|marted|mercoled|gioved|venerd)[iì]/g, "ogni $1ì"], [/tutti i sabati/g, "ogni sabato"],
  [/tutte le domeniche/g, "ogni domenica"], [/(?:tutti i |ogni |nei |i )?giorn(?:i (?:feriali|lavorativi|di lavoro)|o (?:feriale|lavorativo|di lavoro))/g, "dal lunedì al venerdì"],
  [/(?:tutti i |ogni |nei |nel |il )?(?:weekend|fine ?settimana)/g, "ogni sabato e domenica"]];
const comeOgni = (t: string) => COME_OGNI.reduce((x, [r, v]) => x.replace(r, v), t);
const NUMERI_ORE: Record<string, number> = { due: 2, tre: 3, quattro: 4, sei: 6, otto: 8, dodici: 12 };
/// «ogni 2 ore»: ogni quante (solo quelle che dividono il giorno, così le ore sono sempre le stesse). 1: ogni ora.
function ogniQuanteOre(t: string): number | null {
  const m = t.match(/ogni\s+(\d+|due|tre|quattro|sei|otto|dodici)\s+ore\b/), n = m ? NUMERI_ORE[m[1]] ?? Number(m[1]) : 0;
  return n && n > 1 && 24 % n === 0 && n < 24 ? n : null;
}
/// «dalle 9 alle 19» in un ritmo a ore: le ore di quel tratto, da mattina a sera o a cavallo della notte (31 dic: prima non lo guardava, e
/// «ogni due ore, dalle 9 alle 19, ricordami di bere» suonava anche alle 4 di notte). Coi soli giorni («ogni ora dal lunedì al venerdì»): tutte le ore.
function fasciaDi(t: string, ogni: number, giorni: boolean): { ore: [number, number][]; corta: string; detta: string } | null {
  const parte = "(?:\\s+(?:di|del|della)\\s+(mattin\\w*|pomeriggio|sera|notte))?";
  const f = new RegExp(`\\bdalle?\\s+(\\d{1,2})(?:[:.](\\d{2}))?${parte}\\s+(?:fino\\s+)?(?:alle?|a)\\s+(\\d{1,2}|mezzogiorno|mezzanotte)(?:[:.](\\d{2}))?${parte}`).exec(t);
  if (!f) return giorni ? { ore: Array.from({ length: Math.ceil(24 / ogni) }, (_, k) => [k * ogni, 0] as [number, number]), corta: "", detta: "" } : null;
  const dopo = (h: number, p?: string) => h < 12 && /pomeriggio|sera/.test(p ?? "") ? h + 12 : h;
  const da = dopo(Number(f[1]), f[3]), m = Math.min(59, Number(f[2] ?? 0)), ma = Math.min(59, Number(f[5] ?? 0));
  let a = f[4] === "mezzogiorno" ? 12 : f[4] === "mezzanotte" ? 24 : dopo(Number(f[4]), f[6]);
  if (da > 23 || a > 24) return null;
  if (a * 60 + ma <= da * 60 + m) a += da < 12 && a < 12 && !f[6] ? 12 : 24;                    // «dalle 9 alle 7» finisce alle 19, «dalle 22 alle 6» la mattina dopo
  const ore: [number, number][] = [];
  for (let h = da; h * 60 + m <= a * 60 + ma && ore.length < 24; h += ogni) ore.push([h % 24, m]);
  const x = `${da}:${due(m)}`, y = `${a % 24}:${due(ma)}`;
  return { ore: ore.sort((p, q) => p[0] - q[0]), corta: ` ${x}-${y}`, detta: ` dalle ${x} alle ${y}` };
}
/// Un ritmo che le regole non hanno («ogni 5 minuti», «ogni 3 giorni»): la frase di JARVIS, detta prima di spendere (null: si può).
function nonSo(frase: string): string | null {
  const t = frase.toLowerCase(), m = t.match(/ogni\s+(\d+|due|tre|quattro|cinque|sei|sette|otto|dieci|dodici|quindici|venti|trenta)\s+(minut\w*|or[ae]|giorn\w*|settiman\w*|mes[ei])/);
  return m && !ogniQuanteOre(t) ? `«${m[0]}» non lo so ancora fare, Sir: posso ogni ora, ogni 2, 3, 4, 6, 8 o 12 ore, ogni giorno, i giorni della settimana che vuole o ogni mese.` : null;
}

const daLunedi = (x: number) => (x + 6) % 7, inFila = (v: number[]) => v.sort((a, b) => daLunedi(a) - daLunedi(b));
const GIORNO_R = "luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato|domenica";
/// I giorni della settimana del ritmo: «ogni lunedì e giovedì», «dal lunedì al venerdì» (quelli detti altrove nella frase non c'entrano).
function giorniDi(t: string): number[] {
  const n = (x: string) => GIORNI_B.indexOf(x.slice(0, 3)), da = new RegExp(`\\bda(?:l|lla)?\\s+(${GIORNO_R})\\s+a(?:l|lla)?\\s+(${GIORNO_R})`).exec(t);
  if (da) { const fuori = [n(da[1])]; while (fuori[fuori.length - 1] !== n(da[2]) && fuori.length < 7) fuori.push((fuori[fuori.length - 1] + 1) % 7); return inFila(fuori); }
  const g = new RegExp(`ogni\\s+((?:${GIORNO_R})(?:\\s*,\\s*(?:ogni\\s+|il\\s+|la\\s+)?(?:${GIORNO_R}))*(?:\\s*,?\\s+e\\s+(?:ogni\\s+|il\\s+|la\\s+)?(?:${GIORNO_R}))?)`).exec(t)
    ?? new RegExp(`\\b(il\\s+(?:${GIORNO_R})(?:\\s*,\\s*(?:il\\s+|la\\s+)?(?:${GIORNO_R}))*\\s+e\\s+(?:il\\s+|la\\s+)?(?:${GIORNO_R}))`).exec(t);
  return g ? inFila([...new Set([...g[1].matchAll(new RegExp(GIORNO_R, "g"))].map((x) => n(x[0])))]) : [];
}
/// Le ore dette: «alle 9 e mezza», «alle 9 e alle 18», «alle 9, alle 13 e alle 18». `h` com'è detta: pomeriggio, sera e notte dopo.
function oreDi(t: string): [number, number][] {
  const una = "alle?\\s+(\\d{1,2})(?:[:.](\\d{2})|\\s+e\\s+(mezza|mezzo|un quarto|tre quarti|\\d{2}(?!\\s*[:.\\d])))?", prima = new RegExp(`\\b${una}(?:\\s*(?:,|e|,\\s*e)\\s*${una}){0,5}`).exec(t);
  if (!prima) return [];
  return [...prima[0].matchAll(new RegExp(una, "g"))].map((x) => {
    const m = x[2] ? Number(x[2]) : x[3] ? (x[3].startsWith("mezz") ? 30 : x[3] === "un quarto" ? 15 : x[3] === "tre quarti" ? 45 : Number(x[3])) : 0;
    return [Number(x[1]), Math.min(59, m)] as [number, number];
  });
}
/// L'orario dalla frase («ogni domenica alle 3», «dal lunedì al venerdì alle 8», «ogni giorno alle 9 e alle 18», «ogni 15 del mese»,
/// «ogni 2 ore»): la regola, come si scrive nella riga e come lo dice JARVIS.
function regolaDi(frase: string): { regola: Regola; orario: string; detta: string } {
  const t = comeOgni(frase.toLowerCase()), dette = oreDi(t), quante = ogniQuanteOre(t), aOre = !!quante || /ogni\s+ora\b/.test(t), g = giorniDi(t);
  const fascia = aOre ? fasciaDi(t, quante ?? 1, g.length > 0 && g.length < 7) : null, ritmo = quante ? `ogni ${quante} ore` : "ogni ora";
  if (aOre && !fascia) {
    const mm = Number(/\bal(?:\s+minuto)?\s+(\d{1,2})\b/.exec(t)?.[1] ?? 0) || (dette[0]?.[1] ?? 0), o = mm ? `${ritmo} ai :${due(mm)}` : ritmo;
    return { regola: { ogni: "ora", h: 0, m: Math.min(59, mm), ...(quante ? { passo: quante } : {}) }, orario: o, detta: o };
  }
  // senza «alle»: mezzogiorno 12, mezzanotte 0, mattina 8, pomeriggio 15, sera 20, notte 3 (come il giro delle app), se no 9
  // (13 dic, debug: «a mezzogiorno», «ogni pomeriggio» e «ogni notte» partivano alle 9)
  const sola: [number, number] = [/mezzogiorno/.test(t) ? 12 : /mezzanotte/.test(t) ? 0 : /mattin/.test(t) ? 8 : /pomerigg/.test(t) ? 15 : /sera/.test(t) ? 20 : /nott/.test(t) ? 3 : 9, 0];
  const giusta = ([h, m]: [number, number]): [number, number] => {
    if (h < 12 && /pomeriggio|sera/.test(t)) h += 12;           // «ogni sera alle 8» = 20:00 (il mockup diceva 8:00: corretto anche lì)
    if (h >= 7 && h < 12 && /nott/.test(t)) h += 12;            // «alle 11 di notte» = 23:00; «alle 3 di notte» resta 3:00
    return [h === 24 ? 0 : Math.min(23, h), m];
  };
  const ore = fascia ? fascia.ore : (dette.length ? dette.map(dette.length > 1 ? ([h, m]) => [h === 24 ? 0 : Math.min(23, h), m] as [number, number] : giusta) : [sola]).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  const [h, m] = ore[0], scritte = ore.map(([a, b]) => `${a}:${due(b)}`), piu = ore.length > 1 ? { ore } : {};
  const ora = fascia ? ritmo + fascia.corta : elenca(scritte), alle = fascia ? ritmo + fascia.detta : elenca(scritte.map((x) => `alle ${x}`));
  const giorni = g.length ? g : /ogni\s+settimana/.test(t) ? [1] : [];
  if (giorni.length && giorni.length < 7) {
    const fila = giorni.length > 2 && giorni.every((x, i) => !i || daLunedi(x) === daLunedi(giorni[i - 1]) + 1);          // lun-ven
    const corti = fila ? `${GIORNI_B[giorni[0]]}-${GIORNI_B[giorni[giorni.length - 1]]}` : elenca(giorni.map((x) => GIORNI_B[x]));
    const lunghi = fila ? `da${giorni[0] ? "l" : "lla"} ${GIORNI_L[giorni[0]]} a${giorni[giorni.length - 1] ? "l" : "lla"} ${GIORNI_L[giorni[giorni.length - 1]]}` : `ogni ${elenca(giorni.map((x) => GIORNI_L[x]))}`;
    return { regola: { ogni: "settimana", h, m, dow: giorni[0], ...(giorni.length > 1 ? { giorni } : {}), ...piu }, orario: `${fila || fascia ? "" : "ogni "}${corti} ${ora}`, detta: `${lunghi}${fascia ? "," : ""} ${alle}` };
  }
  const ultimo = /(?:ultimo\s+(?:giorno\s+)?del(?:l'ultimo)?\s+mese|fine\s+mese|ultimo\s+(?:giorno\s+)?di\s+ogni\s+mese)/.test(t);
  const del = /\b(?:ogni|il)\s+(\d{1,2})\s+(?:del|di\s+ogni)\s+mese/.exec(t) ?? /\bogni\s+mese\s+il\s+(\d{1,2})\b/.exec(t);
  if (ultimo || del || /ogni\s+mese|(?:il|ogni)\s+primo\s+(?:del|di\s+ogni)\s+mese/.test(t)) {
    const n = ultimo ? 31 : del ? Math.max(1, Math.min(31, Number(del[1]))) : 1;
    return { regola: { ogni: "mese", h, m, ...(n > 1 ? { g: n } : {}), ...piu }, orario: ultimo ? `ogni ultimo del mese ${ora}` : `ogni ${n === 1 ? "1°" : n} del mese ${ora}`, detta: `${ultimo ? "l'ultimo" : n === 1 ? "il primo" : `il ${n}`} del mese ${alle}` };
  }
  return { regola: { ogni: "giorno", h, m, ...piu }, orario: fascia ? ora : `ogni giorno ${ora}`, detta: fascia ? alle : `ogni giorno ${alle}` };
}
/// Quante volte al mese parte una regola (per le stime dei costi).
const volteAlMese = (r: Regola) => r.ogni === "ora" ? 720 / (r.passo ?? 1) : (r.ogni === "mese" ? 1 : r.ogni === "settimana" ? 4.3 * (r.giorni?.length ?? 1) : 30) * (r.ore?.length ?? 1);

/// Le parti dell'ora di Roma di un istante.
function partiRoma(d: Date) {
  const p = Object.fromEntries(new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/Rome", year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", minute: "2-digit", weekday: "short", hourCycle: "h23" }).formatToParts(d).map((x) => [x.type, x.value]));
  return { y: Number(p.year), mo: Number(p.month), d: Number(p.day), h: Number(p.hour), mi: Number(p.minute),
    dow: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(String(p.weekday)) };
}
/// L'istante di un'ora di Roma (d'inverno +1, d'estate +2: lo dice Intl, niente tabelle).
function istanteRoma(y: number, mo: number, d: number, h: number, mi: number): Date {
  const voluto = Date.UTC(y, mo - 1, d, h, mi);
  let t = voluto;
  for (let k = 0; k < 2; k++) { const q = partiRoma(new Date(t)); t -= Date.UTC(q.y, q.mo - 1, q.d, q.h, q.mi) - voluto; }
  return new Date(t);
}
/// La prossima volta dopo `dopo`.
function prossimaDa(r: Regola, dopo = new Date()): Date {
  const a = partiRoma(dopo);
  if (r.ogni === "ora") {
    for (let k = 0, n = istanteRoma(a.y, a.mo, a.d, a.h, r.m).getTime(); k < 50; k++, n += 3600_000)
      if (n > dopo.getTime() && partiRoma(new Date(n)).h % (r.passo ?? 1) === 0) return new Date(n);
  }
  const ore: [number, number][] = r.ore?.length ? r.ore : [[r.h, r.m]];
  for (let k = 0; k < 64; k++) {
    const g = new Date(Date.UTC(a.y, a.mo - 1, a.d + k)), ultimo = new Date(Date.UTC(g.getUTCFullYear(), g.getUTCMonth() + 1, 0)).getUTCDate();
    if (r.ogni === "settimana" && !(r.giorni ?? [r.dow ?? 1]).includes(g.getUTCDay())) continue;
    if (r.ogni === "mese" && g.getUTCDate() !== Math.min(r.g ?? 1, ultimo)) continue;
    for (const [h, m] of ore) { const n = istanteRoma(g.getUTCFullYear(), g.getUTCMonth() + 1, g.getUTCDate(), h, m); if (n > dopo) return n; }
  }
  return new Date(dopo.getTime() + 86400_000);
}
/// «oggi 9:00», «domani 9:00», «lun 14 dic 9:00», «fra 23 min» (come `prossima` del mockup).
function quandoRoma(n: Date, r: Regola, adesso = new Date()): string {
  if (r.ogni === "ora") return `fra ${Math.max(1, Math.round((n.getTime() - adesso.getTime()) / 60000))} min`;
  const p = partiRoma(n), g = giornoRoma(n), ora = `${p.h}:${due(p.mi)}`;
  if (g === giornoRoma(adesso)) return `oggi ${ora}`;
  if (g === giornoRoma(new Date(adesso.getTime() + 86400_000))) return `domani ${ora}`;
  return `${GIORNI_B[p.dow]} ${p.d} ${MESI_B[p.mo - 1]} ${ora}`;
}

const PASSI = new Set(["sito", "dati", "chiedi", "programma", "avvisa", "chiama"]);
/// I passi fissi: tipi noti, app e programmi che esistono, testi corti. Quelli fuori posto si scartano.
function passiValidi(v: unknown, ids: Map<string, string>): any[] {
  if (!Array.isArray(v)) return [];
  const fuori: any[] = [];
  for (const x of v.slice(0, 6) as any[]) {
    if (!x || typeof x !== "object" || !PASSI.has(x.fai)) continue;
    if (x.fai === "sito" && /^https?:\/\/[^\s]+$/i.test(String(x.url ?? ""))) fuori.push({ fai: "sito", url: String(x.url).slice(0, 300), ...(x.se === "giu" || x.se === "cambiato" ? { se: x.se } : {}) });
    if (x.fai === "dati" && ids.get(String(x.app)) && ids.get(String(x.app)) !== "PROGRAMMA") fuori.push({ fai: "dati", app: String(x.app), ...(x.se === "nuovi" || x.se === "cambiati" ? { se: x.se } : {}) });
    if (x.fai === "chiedi" && String(x.domanda ?? "").trim()) fuori.push({ fai: "chiedi", domanda: String(x.domanda).trim().slice(0, 400) });
    if (x.fai === "programma" && ids.get(String(x.app)) === "PROGRAMMA") { fuori.push({ fai: "programma", app: String(x.app) }); break; }   // l'esito lo manda lui a fine lavoro: dopo non parte altro
    if (x.fai === "avvisa" || x.fai === "chiama") fuori.push({ fai: x.fai, testo: String(x.testo ?? "").trim().slice(0, 300) });
  }
  return fuori;
}

/// Le prossime tre volte di un'automazione accesa, pronte da scrivere (gli orari li sa solo il server).
function conProssime(x: any): any {
  if (x?.accesa && x.regola) { let t = new Date(); x.prossime = [0, 1, 2].map(() => quandoRoma(t = prossimaDa(x.regola, t), { ...x.regola, ogni: x.regola.ogni === "ora" ? "giorno" : x.regola.ogni })); }
  return x;
}
/// Una frase in un'automazione: l'orario dal codice, i passi dal modello veloce (circa 0,001 $). Se serve un programma, lo costruisce.
/// 30 dic: prima di accenderla si fa un giro di prova (`provaAutomazione`); se qualcosa non va si corregge, e se non basta resta spenta.
async function creaAutomazione(frase: string, nomeDato: string | null) {
  const no = nonSo(frase);
  if (no) return { errore: no, stato: 422, costo: 0 };
  const o = regolaDi(frase);
  const { data: app } = await db.from("jarvis_app").select("id, nome, tipo, descrizione").order("aggiornata", { ascending: false }).limit(60);
  const { data: auto } = await db.from("jarvis_automazioni").select("nome");
  const ids = new Map(((app ?? []) as any[]).map((a) => [String(a.id), String(a.tipo)]));
  const usati = new Set([...((app ?? []) as any[]), ...((auto ?? []) as any[])].map((x) => String(x.nome).toLowerCase()));
  const elenco = ((app ?? []) as any[]).map((a) => `- ${a.id} (${a.tipo}, «${a.nome}»): ${String(a.descrizione).slice(0, 120)}`).join("\n") || "- nessuna";
  const sistema = `Trasformi la frase di un'automazione di Alessandro in passi fissi. L'orario lo gestisce il sistema: tu scrivi solo cosa fare a ogni giro.
I passi (JSON), in ordine:
- {"fai":"sito","url":"https://…","se":"giu"|"cambiato"}: apre un sito. Con "giu" il giro va avanti solo se il sito non risponde; con "cambiato" solo se la pagina è cambiata dall'ultimo giro; senza "se" va sempre avanti.
- {"fai":"dati","app":"<id>","se":"nuovi"|"cambiati"}: legge i dati di una sua app (elenco sotto). Con "nuovi" va avanti solo se ci sono elementi nuovi dall'ultimo giro.
- {"fai":"chiedi","domanda":"…"}: risponde in due frasi vedendo i dati e i siti letti prima: riassunti, consigli e conti (somme, medie, quante voci con una condizione: li fa il sistema, precisi).
- {"fai":"programma","app":"<id>"}: avvia un suo programma Python (tipo PROGRAMMA nell'elenco); a fine lavoro il signore riceve l'esito.
- {"fai":"avvisa","testo":"…"}: la notifica sul telefono, una frase breve col Lei e con «Sir» (es. «È ora di un bicchiere d'acqua, Sir.»). {dettaglio} è quello che hanno trovato i passi prima, già in parole («mostra.it è cambiato», «2 nuovi (Anna; Luca)»), e la frase lo usa una volta sola: «Sir, {dettaglio}.», «Sir, ordini di Denim: {dettaglio}.». {risposta} è la risposta di chiedi.
- {"fai":"chiama","testo":"…"}: come avvisa, ma JARVIS gli telefona e dice il testo a voce. Solo se nella frase chiede di essere chiamato («chiamami», «telefonami»).
Rispondi SOLO con JSON, uno di questi:
{"nome":"una o due parole chiare sul soggetto","passi":[…]} quando i passi bastano;
{"nome":"…","programma":"cosa deve fare il programma Python, in una frase"} quando serve lavorare sui file dell'Archivio (il programma lo scrive l'officina e l'automazione lo avvia; vede solo quei file, non i dati delle app);
{"no":"il motivo in una frase breve col Lei, con «Sir»"} quando serve qualcosa che JARVIS da qui non vede (es. «Da qui non vedo la sua posta, Sir: questa non la posso fare.»).
Esempio: «ogni giorno alle 9 controlla gli ordini di Denim e avvisami» → {"nome":"Ordini Denim","passi":[{"fai":"dati","app":"denim","se":"nuovi"},{"fai":"avvisa","testo":"Sir, ordini di Denim: {dettaglio}."}]}
Le sue app:
${elenco}`;
  const detto = frase.toLowerCase(), nominati = ((app ?? []) as any[]).filter((a) => detto.includes(String(a.nome).toLowerCase()));
  const citata = /\b(file|foto|cartell|archivi|pdf|csv|immagin|video|audio|document)/.test(detto) || nominati.some((a) => a.tipo === "PROGRAMMA") ? null : nominati[0] ?? null;
  const messaggi: any[] = [{ role: "user", content: `«${frase}»` }];
  let costo = 0, nome = "", passi: any[] = [], programma: any = null, prove: any = null;
  for (let giro = 0; giro < 3; giro++) {
    const inizio = Date.now();
    const { d, testo } = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: 700, thinking: { type: "disabled" }, system: sistema, messages: messaggi }, 45_000);
    costo += costoDi(d.usage, MODELLO_RAPIDO);
    const r = jsonDa(testo);
    // il nome: quello del modello (capisce il soggetto: «Sito mostra», non «Matteocosta1»), se no quello dato o capito; mai doppio
    const suo = typeof r?.nome === "string" ? r.nome.trim().replace(/[«»"]/g, "") : "";
    nome = suo && suo.length <= 30 && suo.split(/\s+/).length <= 3 ? maiuscola(suo) : (nomeDato ?? "").trim() || capisci(frase).nome;
    if (usati.has(nome.toLowerCase())) nome = maiuscola(`automazione ${nome.toLowerCase()}`);
    nome = nome.slice(0, 60);
    await segnaConsumo(MODELLO_RAPIDO, "app_automazione", d.usage, inizio, { automazione: nome, ...(giro ? { correzione: giro } : {}) });
    if (r && typeof r.no === "string" && r.no.trim()) return { errore: r.no.trim().slice(0, 300), stato: 422, costo };
    passi = r ? passiValidi(r.passi, ids) : [];
    // 31 dic: «quanto ho guadagnato con Cassa» sono dati di un'app: un programma non li vede (e costruirlo costa cento volte tanto)
    if (citata && (typeof r?.programma === "string" && r.programma.trim() || passi.some((x) => x.fai === "programma"))) {
      messaggi.push({ role: "assistant", content: testo }, { role: "user", content: `Un programma non vede i dati di «${citata.nome}»: usa i passi "dati" e "chiedi". Rimanda il JSON.` });
      passi = []; continue;
    }
    if (r && typeof r.programma === "string" && r.programma.trim() && !passi.length) {
      // serve un programma: lo costruisce l'officina (come CREA, con le sue prove) e l'automazione lo avvia
      const pnome = maiuscola(`programma ${nome.toLowerCase()}`).slice(0, 60), pid = await idLibero(idDi(pnome));
      const desc = `${r.programma.trim().slice(0, 600)} (lo avvia l'automazione «${nome}»: ${o.detta})`;
      const { data: p, error } = await db.from("jarvis_app").insert({ id: pid, nome: pnome, tipo: "PROGRAMMA", descrizione: desc, stato: "costruzione",
        pct: 0, passo: "Capisco", dove: "Archivio", lingua: "Python" }).select("*").single();
      if (error) { console.error("jarvis-app programma", error.message); return { errore: "il database non ha salvato il programma", stato: 500, costo }; }
      EdgeRuntime.waitUntil(costruisci(pid, pnome, "PROGRAMMA", desc));
      programma = p; prove = null;                        // le prove di un tentativo di prima non c'entrano: la prova la fa il programma
      passi = [{ fai: "programma", app: pid }];
      break;
    }
    if (passi.length) {
      if (!passi.some((x) => x.fai === "avvisa" || x.fai === "chiama" || x.fai === "programma")) passi.push({ fai: "avvisa", testo: "" });   // un giro senza esito non serve
      prove = await provaAutomazione({ id: 0, nome, frase, regola: o.regola, passi });
      costo += prove.costo;
      if (prove.ok === prove.tot) break;
    }
    const non = passi.length ? (prove.elenco as Prova[]).filter((e) => !e.ok).map((e) => `${e.n}: ${e.detto}`).join("; ") : "i passi non si leggono, o parlano di app che non ci sono";
    messaggi.push({ role: "assistant", content: testo || "(vuoto)" }, { role: "user", content: `Il giro di prova non va: ${non}. Rimanda il JSON corretto; se con questi passi non si può fare, rispondi col "no".` });
  }
  if (!passi.length) return { errore: "Non ho capito cosa fare a ogni giro, Sir: me lo descriva con altre parole.", stato: 422, costo };
  const buona = !prove || prove.ok === prove.tot, prossima = prossimaDa(o.regola), perche = buona ? "" : (prove.elenco as Prova[]).filter((e) => !e.ok).map((e) => e.detto).join(", ");
  const { data: a, error } = await db.from("jarvis_automazioni").insert({ nome, frase, orario: o.orario, regola: o.regola, passi, accesa: buona,
    prossima: prossima.toISOString(), costo, prove, ...(buona ? {} : { esito: `spenta: ${perche}`.slice(0, 300) }) }).select("*").single();
  if (error) { console.error("jarvis-app automazione", error.message); return { errore: "il database non ha salvato l'automazione", stato: 500, costo }; }
  if (!buona) return { errore: `L'ho scritta ma resta spenta, Sir: ${perche}.`, stato: 422, costo, automazione: a };
  return { automazione: conProssime(a), detta: o.detta, prima: quandoRoma(prossima, o.regola), costo, programma, prove };
}

const impronta = async (t: string) => Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t))))
  .slice(0, 8).map((b) => b.toString(16).padStart(2, "0")).join("");
/// Gli elementi delle liste di un'app (le liste in cima e dentro gli oggetti in cima), uno per riga.
function elementi(dati: unknown): unknown[] {
  const fuori: unknown[] = [];
  const guarda = (v: unknown, prof: number) => {
    if (Array.isArray(v)) { for (const x of v) fuori.push(x); return; }
    if (v && typeof v === "object" && prof < 2) for (const x of Object.values(v as Record<string, unknown>)) guarda(x, prof + 1);
  };
  guarda(dati, 0);
  return fuori.slice(-2000);                 // gli ultimi: quelli nuovi di solito arrivano in fondo
}
/// Un elemento in una riga da leggere («Luca · Giacca dipinta · 180»).
function riga(x: unknown): string {
  if (Array.isArray(x)) return x.filter((v) => v !== null && v !== "" && typeof v !== "boolean").map(String).join(" · ").slice(0, 120);
  if (x && typeof x === "object") return Object.entries(x as Record<string, unknown>).filter(([k, v]) => !/^(id|uid|key|chiave)$/i.test(k) && v !== null && v !== "" && typeof v !== "object" && typeof v !== "boolean").map(([, v]) => String(v)).join(" · ").slice(0, 120);
  return String(x).slice(0, 120);
}

/// Il mondo di un giro: quello vero (legge i dati e i siti, manda le notifiche, telefona, avvia i programmi) o quello finto delle prove.
type Mondo = {
  dati: (app: string) => Promise<Record<string, unknown>>; sito: (url: string) => Promise<{ ok: boolean; motivo: string; testo: string }>;
  chiedi: (a: any, domanda: string, contesto: string, letti: Record<string, any>) => Promise<{ risposta: string; costo: number; no?: string }>; avvisa: (t: string) => Promise<unknown>;
  chiama: (t: string) => Promise<unknown>; programma: (app: string, automazione: number) => Promise<string>;
};
const VERO: Mondo = {
  dati: async (app) => ((await db.from("jarvis_app_dati").select("dati").eq("app", app).maybeSingle()).data as any)?.dati ?? {},
  sito: async (url) => {
    try {
      const r = await fetch(url, { signal: AbortSignal.timeout(15_000), redirect: "follow", headers: { "user-agent": "JARVIS" } });
      const testo = (await r.text()).replace(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>/gi, " ").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
      return { ok: r.ok, motivo: String(r.status), testo };
    } catch (e) { return { ok: false, motivo: e instanceof Error && e.name === "TimeoutError" ? "non risponde in 15 s" : "non raggiungibile", testo: "" }; }
  },
  chiedi: async (a, domanda, contesto, letti) => {
    // 31 dic: i conti sui dati di un'app li fa il codice, anche qui; un numero che non torna due volte non si manda (`no`)
    const app = Object.keys(letti), { data: es } = app.length ? await db.from("jarvis_app").select("id, nome, descrizione, esempio").in("id", app) : { data: [] };
    const cosa = ((es ?? []) as any[]).map((x) => `«${x.nome}» è: ${String(x.descrizione).slice(0, 400)}`).join("\n");      // i prezzi e le regole stanno lì, non nei dati
    const piena = (id: string) => conVuoti(letti[id], ((es ?? []) as any[]).find((x) => x.id === id)?.esempio);
    const base = app.length === 1 ? piena(app[0]) : Object.fromEntries(app.map((id) => [id.replace(/-/g, "_"), piena(id)]));
    const messaggi: any[] = [{ role: "user", content: `${domanda}\n${cosa ? `\n${cosa}\n` : ""}${contesto ? `\nQuello che ho letto:${contesto}` : ""}` }];
    const sistema = `Sei JARVIS, l'assistente di Alessandro. Rispondi col Lei e chiamalo Sir, in una o due frasi brevi, coi numeri, solo con quello che vedi qui.${app.length ? `\n${comeContare(formaDi(base))}` : ""}`;
    let costo = 0;
    const domandaA = async (m: any[]) => {
      const inizio = Date.now(), r = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: 300, thinking: { type: "disabled" }, system: sistema, messages: m }, 45_000);
      await segnaConsumo(MODELLO_RAPIDO, "app_automazione_giro", r.d.usage, inizio, { automazione: a.id, ...(m.length > 1 ? { conti: true } : {}) });
      costo += costoDi(r.d.usage, MODELLO_RAPIDO); return r.testo.trim().replace(/\s+/g, " ");
    };
    const testo = await domandaA(messaggi);
    if (!app.length) return { risposta: testo.slice(0, 400), costo };
    const certa = await fraseCerta(testo.slice(0, 900), base, {}, `${domanda} ${contesto} ${cosa}`, (q) => domandaA([...messaggi, { role: "assistant", content: testo || "(vuoto)" }, { role: "user", content: q }]));
    return certa === null ? { risposta: "", costo, no: "il conto non torna" } : { risposta: certa.slice(0, 400), costo };
  },
  avvisa: (t) => avvisa(t, ""),
  chiama: (t) => chiamaCh("automazione", aVoce(t, ""), { titolo: "JARVIS", testo: t, azione: "leggi" }, { ripiego: true }),
  programma: async (app, automazione) => { const r = await avviaProgramma(app, automazione); return "errore" in r ? r.errore : ""; },
};
type GiroAuto = { esito: string; memoria: Record<string, unknown>; costo: number; guasto?: boolean };

/// Un giro di un'automazione: i passi in fila; un «se» falso ferma il giro. Restituisce l'esito da scrivere nella riga («guasto»: non è
/// andato, e al secondo di fila lui lo sa).
async function eseguiAutomazione(a: any, m: Mondo = VERO): Promise<GiroAuto> {
  const memoria: Record<string, any> = { ...(a.memoria ?? {}) };
  const letti: Record<string, any> = {};
  let dettaglio = "", risposta = "", costo = 0, contesto = "";
  for (const [k, p] of ((a.passi ?? []) as any[]).entries()) {
    const chiave = `p${k}`;
    if (p.fai === "sito") {
      const { ok, motivo, testo } = await m.sito(p.url), host = (() => { try { return new URL(p.url).host; } catch { return p.url; } })();
      contesto += `\nIl sito ${host}: ${ok ? testo.slice(0, 3000) : "non risponde"}`;
      if (p.se === "giu") { if (ok) return { esito: `${host} risponde`, memoria, costo }; dettaglio = `${host} non risponde (${motivo})`; }
      else if (p.se === "cambiato") {
        if (!ok) return { esito: `${host} non risponde (${motivo})`, memoria, costo, guasto: true };   // 30 dic: la pagina di prima resta in memoria
        const imp = await impronta(testo), prima = memoria[chiave];
        memoria[chiave] = imp;
        if (!prima || prima === imp) return { esito: prima ? `${host} uguale` : `${host} letto la prima volta`, memoria, costo };
        dettaglio = `${host} è cambiato`;
      } else dettaglio = ok ? `${host} risponde` : `${host} non risponde (${motivo})`;
    } else if (p.fai === "dati") {
      const dati = letti[p.app] = await m.dati(p.app);
      contesto += `\nI dati dell'app ${p.app}: ${JSON.stringify(dati).slice(0, 6000)}`;
      if (p.se === "nuovi") {
        const tutti = elementi(dati), imp = await Promise.all(tutti.map((x) => impronta(JSON.stringify(x))));
        const prima = Array.isArray(memoria[chiave]) ? new Set(memoria[chiave] as string[]) : null;
        memoria[chiave] = imp;                     // 13 dic (debug): tutte (prima 1000: oltre, gli altri tornavano «nuovi» a ogni giro)
        const nuovi = prima ? tutti.filter((_, i) => !prima.has(imp[i])) : [];
        if (!nuovi.length) return { esito: prima ? "niente di nuovo" : `${tutti.length} elementi letti la prima volta`, memoria, costo };
        dettaglio = `${nuovi.length} ${nuovi.length === 1 ? "nuovo" : "nuovi"} (${nuovi.slice(0, 3).map(riga).join("; ")}${nuovi.length > 3 ? "…" : ""})`;
      } else if (p.se === "cambiati") {
        const imp = await impronta(JSON.stringify(dati)), prima = memoria[chiave];
        memoria[chiave] = imp;
        if (!prima || prima === imp) return { esito: prima ? "niente di cambiato" : "dati letti la prima volta", memoria, costo };
        dettaglio = "i dati sono cambiati";
      } else { const n = elementi(dati).length; dettaglio = `${n} ${n === 1 ? "elemento" : "elementi"}`; }
    } else if (p.fai === "chiedi") {
      const r = await m.chiedi(a, p.domanda, contesto, letti);
      costo += r.costo; risposta = r.risposta;
      if (r.no) return { esito: "il conto non torna", memoria, costo, guasto: true };
    } else if (p.fai === "programma") {
      const no = await m.programma(p.app, Number(a.id));
      if (no) return { esito: `il programma non parte: ${no}`, memoria, costo, guasto: true };
      return { esito: "programma avviato", memoria, costo };   // l'esito lo manda il programma a fine lavoro (avvio_fine)
    } else if (p.fai === "avvisa" || p.fai === "chiama") {
      const forma = String(p.testo || (risposta ? "{risposta}" : `${a.nome}: {dettaglio}, Sir.`));
      const detta = /\bSir\b/.test(forma) ? risposta.replace(/^Sir,\s*/, "").replace(/,\s*Sir(?=[.!?]?$)/, "") : risposta;        // «Sir» una volta sola, quello della frase
      const t = forma.replaceAll("{dettaglio}", dettaglio || "fatto").replaceAll("{risposta}", detta || dettaglio || "fatto").replaceAll("{nome}", a.nome)
        .replace(/^Sir, (?=[^]*\bSir\b)(\p{L})/u, (_, x) => x.toUpperCase()).replace(/([.!?])[.,]\s*Sir\b/g, "$1").replace(/(\bSir\b[^]*?)(?:,\s*Sir)(?=[.!?]?\s*$)/, "$1").replace(/([.!?])\1+/g, "$1").slice(0, 300);
      if (p.fai === "chiama") await m.chiama(t); else await m.avvisa(t);
      return { esito: `${p.fai === "chiama" ? "chiamato" : "avvisato"}: ${t.slice(0, 200)}`, memoria, costo };
    }
  }
  return { esito: risposta || dettaglio || "fatto", memoria, costo };
}

/// Il giro di prova di un'automazione, col mondo finto: legge davvero i siti e i dati, ma non manda niente, non telefona, non avvia
/// programmi e non ricorda. Guarda che l'orario torni, che i passi ci siano, che con una novità arrivi l'avviso giusto (scritto bene)
/// e che senza novità resti zitta. `notifica`: quella che gli arriverebbe.
async function provaAutomazione(a: any): Promise<{ ok: number; tot: number; elenco: Prova[]; notifica: string; prossime: string[]; costo: number; quando: string }> {
  const elenco: Prova[] = [], passi = (a.passi ?? []) as any[], r: Regola = a.regola ?? regolaDi(a.frase).regola;
  const segna = (n: string, ok: boolean, detto = "", parziale = "") => { elenco.push({ n, ok, ...(ok ? {} : { detto }), ...(parziale ? { parziale } : {}) }); };
  const prossime: string[] = [];
  for (let k = 0, t = new Date(); k < 3; k++) { t = prossimaDa(r, t); prossime.push(quandoRoma(t, { ...r, ogni: r.ogni === "ora" ? "giorno" : r.ogni })); }
  segna("ORARIO", new Set(prossime).size === 3, "l'orario non torna");
  // i passi: quello che legge o avvia c'è e risponde
  let male = "", meta = "", veri: Record<string, Record<string, unknown>> = {};
  const siti: Record<string, { ok: boolean; motivo: string; testo: string }> = {};
  for (const p of passi) {
    if (p.fai === "sito") {
      const s = siti[p.url] = await VERO.sito(p.url), host = (() => { try { return new URL(p.url).host; } catch { return p.url; } })();
      if (!s.ok) { if (p.se === "giu") meta = `${host} non risponde già adesso`; else male = `${host} non risponde (${s.motivo})`; }
      else if (p.se === "cambiato" && s.testo.length < 20) male = `${host} non si legge: la pagina arriva vuota`;
    } else if (p.fai === "dati") {
      const { data } = await db.from("jarvis_app").select("nome, esempio").eq("id", p.app).maybeSingle(), x = data as any, dati = await VERO.dati(p.app);
      if (!x) male = "l'app da leggere non c'è più";
      else if (elementi(dati).length) veri[p.app] = dati;
      else if (x.esempio && elementi(x.esempio).length) { veri[p.app] = x.esempio; meta = `${x.nome} è ancora vuota: provata con dati finti`; }
      else { veri[p.app] = {}; meta = `${x.nome} è ancora vuota`; }
    } else if (p.fai === "programma") {
      const { data } = await db.from("jarvis_app").select("nome, stato, versione").eq("id", p.app).maybeSingle(), x = data as any;
      if (!x) male = "il programma non c'è più";
      else if (x.stato === "costruzione" || x.stato === "notte") meta = "il programma si sta costruendo";
      else if (!x.versione) male = `${x.nome} non è finito`;
      else if (x.stato !== "pronta") male = `${x.nome} non passa tutte le prove`;
    }
  }
  segna("PASSI", !male, male, meta);
  // il giro intero, tre volte: la prima legge e ricorda, la seconda trova una novità, la terza niente
  let notifica = "", costo = 0, mandati: string[] = [], novita = 0, chiesto = "";
  const finto: Mondo = {
    sito: async (u) => { const p = passi.find((x) => x.url === u); return p?.se === "giu" ? (novita ? { ok: false, motivo: "503", testo: "" } : { ok: true, motivo: "200", testo: "" })
      : p?.se === "cambiato" ? { ok: true, motivo: "200", testo: `${siti[u]?.testo ?? ""}${novita ? " novità" : ""}` } : siti[u] ?? { ok: true, motivo: "200", testo: "" }; },
    dati: async (app) => conNovita(veri[app] ?? {}, novita),
    chiedi: async (x, d, c, l) => { if (chiesto) return { risposta: chiesto, costo: 0 }; const z = await VERO.chiedi(x, d, c, l); chiesto = z.risposta; costo += z.costo; return z; },
    avvisa: async (t) => { mandati.push(t); }, chiama: async (t) => { mandati.push(t); }, programma: async () => "",
  };
  const conSe = passi.some((p) => p.se), soloProgramma = passi.some((p) => p.fai === "programma");
  if (!male && !soloProgramma) {
    try {
      const uno = await eseguiAutomazione({ ...a, memoria: {} }, finto);
      if (conSe) { mandati = []; novita = 1; }
      const due_ = conSe ? await eseguiAutomazione({ ...a, memoria: uno.memoria }, finto) : uno;
      notifica = mandati[0] ?? "";
      const vuota = passi.some((p) => p.fai === "dati" && p.se && !elementi(veri[p.app]).length);
      const guasto = [due_, uno].find((x) => x.guasto)?.esito;
      const storto = !notifica ? guasto ?? "con una novità non arriva niente" : /[{}]|undefined|null|NaN/.test(notifica) ? `la notifica è scritta male («${notifica.slice(0, 80)}»)` : !/\bSir\b/.test(notifica) ? "la notifica non dice «Sir»" : notifica.length < 8 ? "la notifica è vuota" : "";
      if (vuota && !notifica) segna("AVVISO", true, "", "si prova davvero al primo dato");
      else segna("AVVISO", !storto, storto);
      if (conSe) { mandati = []; novita = passi.some((p) => p.se === "giu") ? 0 : 1; await eseguiAutomazione({ ...a, memoria: due_.memoria }, finto); segna("SILENZIO", !mandati.length, "avvisa anche quando non c'è niente di nuovo"); }
    } catch (e) { console.error("jarvis-app provaAutomazione", e); segna("AVVISO", false, umano(e)); }
  }
  return { ok: elenco.filter((e) => e.ok).length, tot: elenco.length, elenco, notifica, prossime, costo, quando: adessoIso() };
}
/// Gli stessi dati con una voce in più nella prima lista (per vedere cosa direbbe).
function conNovita(dati: Record<string, unknown>, quante: number): Record<string, unknown> {
  if (!quante) return dati;
  const c = structuredClone(dati);
  const cerca = (v: any, p: number): any[] | null => { if (Array.isArray(v)) return v.length ? v : null; if (v && typeof v === "object" && p < 2) for (const x of Object.values(v)) { const r = cerca(x, p + 1); if (r) return r; } return null; };
  const l = cerca(c, 0);
  if (!l) return { ...c, prova: true };
  const x = structuredClone(l[l.length - 1]);
  if (x && typeof x === "object") { const k = Object.keys(x).find((y) => typeof x[y] === "string" && !/^(id|uid|key|chiave)$/i.test(y) && !/^\d{4}-\d\d/.test(x[y])); if (k) x[k] = "Prova"; else x.prova = 1; }
  l.push(x && typeof x === "object" ? x : "Prova");
  return c;
}

/// Il giro (ogni minuto, solo se serve): le automazioni arrivate all'ora e gli avvii fermi da 20 minuti.
async function giro() {
  const adesso = new Date();
  const chiamate = await chiamateInProgramma(adesso);   // 16.0 (35): prima di tutto le chiamate chieste a voce (puntuali al minuto)
  const { data } = await db.from("jarvis_automazioni").select("*").eq("accesa", true).lte("prossima", adesso.toISOString()).order("prossima").limit(20);
  let fatte = 0;
  for (const a of (data ?? []) as any[]) {
    // prima la prossima volta: un errore non la fa ripartire a ogni minuto
    const r: Regola = a.regola ?? regolaDi(a.frase).regola;
    // 13 dic (debug): la prende solo chi trova ancora la sua «prossima» (un giro lungo e quello del minuto dopo non la fanno due volte)
    const { data: presa } = await db.from("jarvis_automazioni").update({ prossima: prossimaDa(r, adesso).toISOString(), ultima: adesso.toISOString(),
      giri: Number(a.giri || 0) + 1 }).eq("id", a.id).eq("prossima", a.prossima).select("id");
    if (!presa?.length) continue;
    let e: GiroAuto;
    try { e = await eseguiAutomazione(a); } catch (x) {
      console.error("jarvis-app giro", a.id, x);
      const u = umano(x, "il modello", "");
      e = { esito: u ? `non è andato: ${u}` : "non è andato", memoria: a.memoria ?? {}, costo: 0, guasto: true };
    }
    const guasti = e.guasto ? Number(a.guasti || 0) + 1 : 0;
    await db.from("jarvis_automazioni").update({ esito: e.esito.slice(0, 300), memoria: e.memoria, costo: Number(a.costo || 0) + e.costo, guasti }).eq("id", a.id);
    if (guasti === 2) await avvisa(`${a.nome} non va da due giri, Sir: ${e.esito.replace(/^non è andato: /, "")}.`, "").catch(() => 0);   // una volta, poi tace
    fatte++;
  }
  const obiettivi = await giroObiettivi(adesso);   // 21 dic: OBIETTIVI, con la stessa sveglia
  const laboratorio = await giroLaboratorio(adesso).catch((e) => { console.error("jarvis-app laboratorio", e); return null; });   // 30 dic: le corse ferme, gli avvisi delle 7
  const limite = new Date(adesso.getTime() - 20 * 60_000).toISOString();
  const { data: fermi } = await db.from("jarvis_avvii").select("id, log").in("stato", ["coda", "corsa"]).lt("creato", limite);
  for (const v of (fermi ?? []) as any[]) await chiudiAvvio(v.id, "errore", `${v.log ? v.log + "\n" : ""}GitHub non ha finito in 20 minuti: fermato.`, null);
  return { fatte, obiettivi, chiamate, laboratorio, fermi: (fermi ?? []).length };
}

// ── AVVIA ──
const nuovaChiave = () => Array.from(crypto.getRandomValues(new Uint8Array(24))).map((b) => b.toString(16).padStart(2, "0")).join("");
/// La cartella dell'Archivio di un programma: la prima riga «# CARTELLA: …», se no programmi/<id>.
function cartellaDi(codice: string, id: string): string {
  const m = codice.match(/^#\s*CARTELLA:\s*([^\n]+)/m);
  const c = (m?.[1] ?? "").trim().replace(/\\/g, "/").replace(/^\/+|\/+$/g, "");
  if (!c || /(^|\/)\.\.?(\/|$)/.test(c) || !/^[\wÀ-ÿ .\-/]+$/.test(c) || c.toLowerCase() === "programmi") return `programmi/${id}`;
  return c.slice(0, 120);
}
async function cartelleArchivio(): Promise<string[]> {
  const { data } = await db.storage.from("archivio").list("", { limit: 100 });
  return ((data ?? []) as any[]).filter((x) => x.id === null && x.name !== "programmi").map((x) => String(x.name));
}
/// I file di una cartella dell'Archivio (fino a 3 livelli, 300 file, 300 MB).
async function fileArchivio(cartella: string): Promise<{ percorso: string; byte: number }[]> {
  const fuori: { percorso: string; byte: number }[] = [];
  let totale = 0;
  const giu = async (dentro: string, prof: number) => {
    const { data } = await db.storage.from("archivio").list(`${cartella}${dentro ? "/" + dentro : ""}`, { limit: 1000 });
    for (const x of (data ?? []) as any[]) {
      if (fuori.length >= 300 || totale > 300_000_000) return;
      const rel = dentro ? `${dentro}/${x.name}` : String(x.name);
      if (x.id === null) { if (prof < 3) await giu(rel, prof + 1); }
      else if (x.name !== ".emptyFolderPlaceholder") { const b = Number(x.metadata?.size) || 0; totale += b; fuori.push({ percorso: rel, byte: b }); }
    }
  };
  await giu("", 0);
  return fuori;
}

async function avviaProgramma(id: string, automazione: number | null): Promise<{ avvio: any } | { errore: string; stato: number }> {
  if (!GITHUB) return { errore: "manca la chiave di GitHub", stato: 500 };
  const p = await progetto(id);
  if (!p) return { errore: "programma non trovato", stato: 404 };
  if (p.a.tipo !== "PROGRAMMA") return { errore: "solo i programmi si avviano", stato: 409 };
  if (!p.codice) return { errore: "il programma non ha ancora una versione", stato: 409 };
  const { data: gia } = await db.from("jarvis_avvii").select("*").eq("app", id).in("stato", ["coda", "corsa"]).order("creato", { ascending: false }).limit(1);
  if (gia?.length) return { avvio: gia[0] };                       // già in corsa: niente doppioni
  const token = nuovaChiave();
  const { data: v, error } = await db.from("jarvis_avvii").insert({ app: id, automazione, token }).select("id, app, stato, log, creato").single();
  if (error) { console.error("jarvis-app avvia", id, error.message); return { errore: "il database non ha segnato l'avvio", stato: 500 }; }
  const corpo = { avvio: v.id, token, indirizzo: QUI };
  // 30 dic: un evento al posto di un file scritto nel repository (due commit in meno a ogni avvio): dal tocco alla fine 16 secondi (erano 35-50)
  const w = await fetch(`https://api.github.com/repos/${PROGRAMMI}/dispatches`, {
    method: "POST", headers: { ...GH_H, "content-type": "application/json" },
    body: JSON.stringify({ event_type: "avvia", client_payload: { ...corpo, nome: p.a.nome } }),
  });
  if (!w.ok) {
    const motivo = w.status === 404 || w.status === 403 ? "la chiave di GitHub non vede il repository jarvis-programmi" : `GitHub risponde ${w.status}`;
    await chiudiAvvio(v.id, "errore", `Non partito: ${motivo}.`, null);
    return { errore: motivo, stato: 502 };
  }
  return { avvio: v };
}

/// Fine di un avvio: stato, registro, minuti; se l'ha avviato un'automazione, la notifica con l'esito.
async function chiudiAvvio(avvio: string, stato: "fatto" | "errore", log: string, caricati: number | null) {
  const { data: v } = await db.from("jarvis_avvii").select("id, app, automazione, inizio, creato, stato").eq("id", avvio).maybeSingle();
  if (!v || (v.stato !== "coda" && v.stato !== "corsa")) return;
  const fine = new Date(), da = new Date(v.inizio ?? v.creato);
  const minuti = v.inizio ? Math.max(1, Math.ceil((fine.getTime() - da.getTime()) / 60000 + 0.5)) : null;   // GitHub arrotonda al minuto (più la preparazione)
  await db.from("jarvis_avvii").update({ stato, log: log.slice(-20000), fine: fine.toISOString(), minuti, ...(caricati !== null ? { caricati } : {}) }).eq("id", avvio);
  const { data: a } = await db.from("jarvis_app").select("nome").eq("id", v.app).maybeSingle();
  const ultima = log.split("\n").map((r) => r.trim()).filter(Boolean).pop() ?? "";
  if (v.automazione) {
    const testo = stato === "fatto" ? `${a?.nome ?? "Programma"}: fatto${ultima ? ` · ${ultima}` : ""}` : `${a?.nome ?? "Programma"}: non è finito, Sir${ultima ? ` · ${ultima}` : ""}`;
    await db.from("jarvis_automazioni").update({ esito: testo.slice(0, 300) }).eq("id", v.automazione);
    await avvisa(testo.slice(0, 300), "");
  }
}

/// Le chiamate del runner di GitHub: con la chiave del suo avvio (niente parola d'ordine di JARVIS).
async function runner(azione: string, corpo: any) {
  const id = String(corpo?.avvio ?? "");
  if (!/^[0-9a-f-]{36}$/.test(id)) return json({ errore: "avvio non valido" }, 400);
  const { data: v } = await db.from("jarvis_avvii").select("id, app, stato, token, caricati").eq("id", id).maybeSingle();
  if (!v || !uguali(String(corpo?.token ?? ""), String(v.token))) return json({ errore: "chiave errata" }, 401);
  if (azione === "avvio_inizio") {
    if (v.stato !== "coda") return json({ errore: "già avviato" }, 409);
    const p = await progetto(v.app);
    if (!p?.codice) { await chiudiAvvio(id, "errore", "Il programma non c'è più.", 0); return json({ errore: "programma non trovato" }, 404); }
    const cartella = cartellaDi(p.codice, v.app);
    const file = await fileArchivio(cartella);
    const firmati = file.length ? (await db.storage.from("archivio").createSignedUrls(file.map((f) => `${cartella}/${f.percorso}`), 3600)).data ?? [] : [];
    await db.from("jarvis_avvii").update({ stato: "corsa", inizio: new Date().toISOString() }).eq("id", id);
    return json({ codice: p.codice, nome: p.a.nome, cartella, file: file.map((f, i) => ({ percorso: f.percorso, url: (firmati[i] as any)?.signedUrl ?? null })).filter((f) => f.url) });
  }
  if (v.stato !== "corsa") return json({ errore: "avvio chiuso" }, 409);
  if (azione === "avvio_carica") {
    const rel = String(corpo?.percorso ?? "").replace(/\\/g, "/").replace(/^\/+/, "");
    if (!rel || rel.length > 300 || /(^|\/)\.\.?(\/|$)/.test(rel)) return json({ errore: "percorso non valido" }, 400);
    const p = await progetto(v.app);
    const cartella = cartellaDi(p?.codice ?? "", v.app);
    const { data, error } = await db.storage.from("archivio").createSignedUploadUrl(`${cartella}/${rel}`, { upsert: true });
    if (error || !data) return json({ errore: error?.message ?? "Archivio non raggiungibile" }, 502);
    await db.from("jarvis_avvii").update({ caricati: Number(v.caricati || 0) + 1 }).eq("id", id);
    return json({ url: data.signedUrl });
  }
  if (azione === "avvio_fine") {
    await chiudiAvvio(id, corpo?.esito === "fatto" ? "fatto" : "errore", String(corpo?.log ?? ""), Number.isFinite(Number(corpo?.caricati)) ? Number(corpo.caricati) : null);
    return json({ ok: true });
  }
  return json({ errore: "azione sconosciuta" }, 400);
}

Deno.serve(async (req) => {
  // 13 dic (debug): un errore non previsto (il modello o GitHub che non rispondono) torna come JSON con il motivo: prima la risposta
  // non era JSON e l'app diceva «Non raggiungo il workshop» anche quando il workshop rispondeva
  try { return await servi(req); }
  catch (e) { console.error("jarvis-app", e); return json({ errore: umano(e, "il servizio") }, 502); }
});

async function servi(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ errore: "solo POST" }, 405);
  // pezzo 6: il runner di GitHub entra con la chiave del suo avvio (solo queste tre azioni)
  const corpo = await req.json().catch(() => null);
  const azione = String(corpo?.azione ?? "");
  if (azione === "avvio_inizio" || azione === "avvio_carica" || azione === "avvio_fine") return await runner(azione, corpo);
  // 30 dic: la macchina delle prove, con la chiave della sua corsa (solo queste quattro)
  if (azione === "prova_inizio" || azione === "prova_prossima" || azione === "prova_esito" || azione === "prova_guasto") return await macchina(azione, corpo);
  const segreto = Deno.env.get("JARVIS_TOKEN") ?? "";
  let ammesso = !!segreto && uguali(req.headers.get("x-jarvis-token") ?? "", segreto);
  if (!ammesso) {
    const interna = req.headers.get("x-chiave-interna") ?? "";
    const { data } = interna ? await db.rpc("verifica_chiave_interna", { p: interna }) : { data: false };
    ammesso = data === true;
  }
  if (!ammesso) return json({ errore: "parola d'ordine errata" }, 401);

  if (azione === "elenco") {
    // 15.0 (16) (debug, fluidità): il conto del mese insieme alle due letture, non dopo (l'iPhone legge l'elenco ogni 2 secondi
    // mentre costruisce, e all'apertura della sezione)
    // 15.0 (16) (debug): «voci», quante ne hanno i dati (funzione voci() in Postgres, senza portare i dati): l'ESPLOSO diceva «DATI · 0».
    // Se la funzione non si legge (la cache del database non l'ha ancora vista), l'elenco arriva lo stesso, senza le voci
    const colonne = "id, nome, tipo, descrizione, stato, pct, passo, versione, pubblicata, online, dove, lingua, costo, creata, aggiornata, fase, prove, lavora, inizio, online_ok";
    const leggiApp = async () => {
      const r = await db.from("jarvis_app").select(colonne + ", voci").order("aggiornata", { ascending: false }).limit(200);
      return r.error ? await db.from("jarvis_app").select(colonne).order("aggiornata", { ascending: false }).limit(200) : r;
    };
    const [a, b, m] = await Promise.all([
      leggiApp(),
      db.from("jarvis_automazioni").select("id, nome, frase, orario, regola, accesa, prossima, ultima, esito, giri, costo, passi, prove, guasti").order("creata", { ascending: false }).limit(100),
      mese().catch(() => null),
    ]);
    if (a.error || b.error) { console.error("jarvis-app elenco", (a.error ?? b.error)!.message); return json({ errore: "Non riesco a leggere l'elenco, Sir: il database non risponde." }, 500); }
    // 15.0 (16) (debug): una costruzione ferma da oltre 12 minuti (la funzione fermata a metà: una pubblicazione, un limite di tempo)
    // restava «in costruzione» per sempre e l'iPhone rileggeva ogni 2 secondi: si segna interrotta, col tasto Ora per riprovare
    const app = (a.data ?? []) as any[];
    const ferme = app.filter((x) => x.stato === "costruzione" && Date.now() - Date.parse(x.aggiornata) > 12 * 60_000);
    if (ferme.length) {
      const passo = "si è interrotta a metà";
      await db.from("jarvis_app").update({ stato: "errore", passo, pct: 0 }).in("id", ferme.map((x) => x.id));
      for (const x of ferme) Object.assign(x, { stato: "errore", passo, pct: 0 });
    }
    // 30 dic: mentre JARVIS lavora e lui guarda (l'elenco si rilegge ogni 2 secondi), niente notifiche né telefonate
    for (const x of app) { if (x.lavora && !inLavoro(x)) x.lavora = null; if (x.lavora || x.stato === "costruzione") x.passi = passiLavoro(x.lavora?.cosa ?? "crea", String((x.lavora ?? x).fase ?? ""), String((x.lavora ?? x).passo ?? ""), (x.lavora ?? x).prove); if (x.lavora?.prove) x.lavora.prove = proveCorte(x.lavora.prove); x.prove = proveCorte(x.prove) ?? null; }
    if (corpo?.guarda !== false && app.some((x) => x.stato === "costruzione" || x.lavora)) await segnaGuarda();
    return json({ app, automazioni: ((b.data ?? []) as any[]).map(conProssime), mese: m });
  }

  if (azione === "leggi") {
    const id = String(corpo?.id ?? "");
    const { data: app } = await db.from("jarvis_app").select("*").eq("id", id).maybeSingle();
    if (!app) return json({ errore: "progetto non trovato" }, 404);
    const [v, d] = await Promise.all([
      app.versione > 0 ? db.from("jarvis_app_versioni").select("codice").eq("app", id).eq("numero", app.versione).maybeSingle() : Promise.resolve({ data: null }),
      db.from("jarvis_app_dati").select("dati").eq("app", id).maybeSingle(),
    ]);
    for (const k of ["isola", "scheda", "esempio"]) delete (app as any)[k];                 // roba del server
    if ((app as any).lavora && !inLavoro(app)) (app as any).lavora = null;
    if ((app as any).lavora) { const l = (app as any).lavora; (app as any).passi = passiLavoro(String(l.cosa ?? ""), String(l.fase ?? ""), String(l.passo ?? ""), l.prove); }
    return json({ app, codice: (v as any).data?.codice ?? null, dati: d.data?.dati ?? {} });
  }

  if (azione === "crea") {
    const descrizione = String(corpo?.descrizione ?? "").trim().slice(0, MAX_DESCRIZIONE);
    if (!descrizione) return json({ errore: "manca la descrizione" }, 400);
    let tipo: Tipo, nome: string, stanotte = corpo?.stanotte === true;
    // pezzo 6: le automazioni (dall'iPhone col tipo scelto o capito; dal polso e dalla tab capite qui)
    const auto = corpo?.auto === true ? capisci(descrizione) : null;
    if (corpo?.tipo === "AUTOMAZIONE" || auto?.tipo === "AUTOMAZIONE") {
      const r: any = await creaAutomazione(descrizione, auto ? null : (typeof corpo?.nome === "string" ? corpo.nome : null));
      // 422: la frase di JARVIS col motivo («Non vedo la sua posta da qui, Sir…»), da mostrare così com'è
      if ("errore" in r) return json({ errore: r.errore, ...(r.stato === 422 ? { frase: r.errore } : {}), costo: r.costo, ...(r.automazione ? { spenta: r.automazione } : {}) }, r.stato);
      return json(r);
    }
    if (auto) {
      // dal polso e dalla tab: come il CREA dell'iPhone (tipo, nome mai doppio, nemmeno con le automazioni; il lavoro lungo va stanotte)
      const c = { tipo: auto.tipo as Tipo, nome: auto.nome };
      tipo = c.tipo;
      const [{ data: gia }, { data: gia2 }] = await Promise.all([db.from("jarvis_app").select("nome"), db.from("jarvis_automazioni").select("nome")]);
      const usati = new Set([...((gia ?? []) as any[]), ...((gia2 ?? []) as any[])].map((x) => String(x.nome).toLowerCase()));
      nome = usati.has(c.nome.toLowerCase()) ? maiuscola(`${tipo.toLowerCase()} ${c.nome.toLowerCase()}`) : c.nome;
      stanotte = stanotte || lungoC(descrizione);
    } else {
      tipo = TIPI.includes(corpo?.tipo) ? corpo.tipo : tipoDi(descrizione);
      nome = typeof corpo?.nome === "string" && corpo.nome.trim() ? corpo.nome.trim() : nomeDi(descrizione);
    }
    nome = nome.slice(0, 60);
    const id = await idLibero(idDi(nome));
    const riga = { id, nome, tipo, descrizione, stato: stanotte ? "notte" : "costruzione", pct: 0, passo: stanotte ? "Stanotte" : "Capisco",
      dove: tipo === "PROGRAMMA" ? "Archivio" : tipo === "APP" || tipo === "NEGOZIO" ? "Supabase" : "GitHub", lingua: tipo === "PROGRAMMA" ? "Python" : "HTML · JS" };
    const { data, error } = await db.from("jarvis_app").insert(riga).select("*").single();
    if (error) { console.error("jarvis-app crea", error.message); return json({ errore: umano(error, "il database", "il database non l'ha salvata") }, 500); }
    // 30 dic: il tipo capito dalle parole (dal polso, dalla tab, o dall'iPhone quando non l'ha scelto lui) lo ricontrolla chi scrive le prove
    if (!stanotte) EdgeRuntime.waitUntil(costruisci(id, nome, tipo, descrizione, !!auto || corpo?.scelto === false));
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
    // 30 dic: quello che si costruisce adesso glielo dice alle 7, tutto insieme
    const p = partiRoma(new Date()), sette = istanteRoma(p.y, p.mo, p.d, 7, 0);
    for (const a of (data ?? []) as any[]) {
      if (sette > new Date() && await proveAccese(a.id)) await db.from("jarvis_app").update({ avvisa_alle: sette.toISOString() }).eq("id", a.id);
      await avvia(a);
    }
    return json({ avviate: (data ?? []).length });
  }

  if (azione === "idee") {
    try { return json(await idee(corpo?.nuove === true)); }
    catch (e) { console.error("jarvis-app idee", e); return json({ errore: umano(e) }, 502); }
  }

  if (azione === "salva_dati") {
    const id = String(corpo?.id ?? ""), dati = corpo?.dati;
    if (!dati || typeof dati !== "object" || Array.isArray(dati)) return json({ errore: "dati non validi" }, 400);
    if (JSON.stringify(dati).length > MAX_DATI) return json({ errore: "dati troppo grandi" }, 413);
    const { data: a } = await db.from("jarvis_app").select("id").eq("id", id).maybeSingle();
    if (!a) return json({ errore: "progetto non trovato" }, 404);
    const ora = new Date().toISOString();
    const { error } = await db.from("jarvis_app_dati").upsert({ app: id, dati, aggiornata: ora });
    if (error) { console.error("jarvis-app salva_dati", id, error.message); return json({ errore: "il database non li ha salvati" }, 500); }
    await db.from("jarvis_app").update({ aggiornata: ora }).eq("id", id);
    return json({ ok: true });
  }

  if (azione === "voce") {
    const frase = String(corpo?.frase ?? "").trim().slice(0, 600);
    if (!frase) return json({ errore: "manca la frase" }, 400);
    try { const r: any = await voce(String(corpo?.id ?? ""), frase); return json(r, r.stato ?? 200); }
    catch (e) { console.error("jarvis-app voce", e); return json({ errore: umano(e) }, 502); }
  }

  if (azione === "modifica") {
    const richiesta = String(corpo?.richiesta ?? "").trim().slice(0, MAX_DESCRIZIONE);
    if (!richiesta) return json({ errore: "manca la richiesta" }, 400);
    // 30 dic: `subito` (l'app 16.0 (2)): risponde e lavora, l'app segue con «stato». Senza, si aspetta come prima (la 16.0 (1)): la risposta
    // comincia subito con degli spazi, così la connessione resta viva fino alla fine delle prove (Supabase chiude quelle zitte da 150 secondi)
    const lavoro = () => modifica(String(corpo?.id ?? ""), richiesta, corpo?.subito === true).catch((e) => { console.error("jarvis-app modifica", e); return { errore: umano(e), stato: 502 } as any; });
    if (corpo?.subito === true) { const r: any = await lavoro(); return json(r, r.stato ?? 200); }
    return conFiato(lavoro);
  }

  if (azione === "versioni") {
    const { data, error } = await db.from("jarvis_app_versioni").select("numero, nota, costo, creata, prove").eq("app", String(corpo?.id ?? "")).order("numero", { ascending: false }).limit(100);
    if (error) { console.error("jarvis-app versioni", error.message); return json({ errore: "non riesco a leggere le versioni" }, 500); }
    return json({ versioni: data ?? [] });
  }

  if (azione === "torna") {
    const id = String(corpo?.id ?? ""), numero = Number(corpo?.numero);
    const { data: v } = await db.from("jarvis_app_versioni").select("numero, prove").eq("app", id).eq("numero", numero).maybeSingle();
    if (!v) return json({ errore: "versione non trovata" }, 404);
    const { data: a } = await db.from("jarvis_app").select("lavora").eq("id", id).maybeSingle();
    if (inLavoro(a)) return json({ errore: "la sto cambiando adesso" }, 409);
    // 30 dic: torna anche com'era messa quella versione (le prove passate, o non finita)
    const pv = (v as any).prove, com = !pv ? { prove: null, fase: null, stato: "pronta", passo: "Pronta" } : !pv.tot ? { prove: pv, fase: "daprovare", stato: "parziale", passo: "Da provare" }
      : pv.ok === pv.tot ? { prove: pv, fase: "pronta", stato: "pronta", passo: "Pronta" } : { prove: pv, fase: "nonfinita", stato: "parziale", passo: nonFinita(pv) };
    await db.from("jarvis_app").update({ versione: numero, aggiornata: new Date().toISOString(), ...com }).eq("id", id);
    return json({ versione: numero, prove: pv ?? null });
  }

  if (azione === "pubblica") {
    try { const r: any = await pubblica(String(corpo?.id ?? ""), corpo?.prova === true, typeof corpo?.conferma === "boolean" ? corpo.conferma : undefined); return json(r, r.stato ?? 200); }
    catch (e) { console.error("jarvis-app pubblica", e); return json({ errore: umano(e, "GitHub") }, 502); }
  }

  // ── 30 dic: il laboratorio ──
  if (azione === "stato") {
    // com'è adesso un progetto: l'app lo rilegge ogni secondo e mezzo mentre JARVIS lavora (gratis); `esito`: com'è finita l'ultima modifica
    const id = String(corpo?.id ?? "");
    const [{ data: a }, { data: c }] = await Promise.all([
      db.from("jarvis_app").select("id, nome, tipo, stato, fase, pct, passo, versione, prove, lavora, inizio, costo, aggiornata").eq("id", id).maybeSingle(),
      db.from("jarvis_prove").select("id, lavoro, fine, risposta, motivo").eq("app", id).neq("lavoro", "crea").order("creata", { ascending: false }).limit(1),
    ]);
    if (!a) return json({ errore: "progetto non trovato" }, 404);
    if (corpo?.guarda !== false && ((a as any).stato === "costruzione" || (a as any).lavora)) await segnaGuarda();
    const u = c?.[0] as any, r = u?.fine && secondiDa(u.fine) < 900 ? u.risposta : null;
    if ((a as any).stato === "costruzione" || inLavoro(a)) { const l = (a as any).lavora ?? a; (a as any).passi = passiLavoro(l.cosa ?? "crea", String(l.fase ?? ""), String(l.passo ?? ""), l.prove); }
    return json({ app: a, esito: r && (r.versione || r.errore) ? { corsa: u.id, lavoro: u.lavoro, ...r, dati: undefined, da: Math.round(secondiDa(u.fine)) } : null });
  }
  if (azione === "guarda") { await segnaGuarda(corpo?.su === true); return json({ ok: true }); }      // è uscito dal Workshop (o da JARVIS) mentre lavora
  if (azione === "isola") {
    // il gettone dell'isola accesa dall'iPhone per questo lavoro (vuoto: l'ha nascosta lui, col tasto); da qui in poi la aggiorna il server
    const id = String(corpo?.id ?? ""), g = String(corpo?.gettone ?? "").replace(/[^0-9a-f]/gi, "").slice(0, 1200);
    const { data: a } = await db.from("jarvis_app").update({ isola: g || NASCOSTA }).eq("id", id).select("stato, lavora").maybeSingle();
    if (!a) return json({ errore: "progetto non trovato" }, 404);
    if (g) EdgeRuntime.waitUntil(isolaLavoro(id, (a as any).stato === "costruzione" || inLavoro(a) ? undefined : {}));      // già finito mentre il gettone arrivava: dice com'è andata e si chiude
    return json({ ok: true });
  }
  if (azione === "prova" || azione === "correggi") { const r: any = await riprova(String(corpo?.id ?? ""), azione === "prova" ? "riprova" : "correggi"); return json(r, r.stato ?? 200); }
  if (azione === "auto_prova") {
    const { data: a } = await db.from("jarvis_automazioni").select("*").eq("id", Number(corpo?.id)).maybeSingle();
    if (!a) return json({ errore: "automazione non trovata" }, 404);
    const p = await provaAutomazione(a);
    await db.from("jarvis_automazioni").update({ prove: p, costo: Number((a as any).costo || 0) + p.costo }).eq("id", (a as any).id);
    return json({ prove: p, notifica: p.notifica, prossime: p.prossime });
  }
  // ── pezzo 6 ──
  if (azione === "auto_accendi") {
    // la leva della riga: accesa riparte dalla prossima volta da adesso; spenta resta ferma
    const id = Number(corpo?.id), accesa = corpo?.accesa === true;
    const { data: a } = await db.from("jarvis_automazioni").select("id, frase, regola, esito").eq("id", id).maybeSingle();
    if (!a) return json({ errore: "automazione non trovata" }, 404);
    const r: Regola = (a as any).regola ?? regolaDi(String((a as any).frase)).regola;
    const { data, error } = await db.from("jarvis_automazioni").update({ accesa, ...(accesa ? { prossima: prossimaDa(r).toISOString(), guasti: 0, ...(String((a as any).esito ?? "").startsWith("spenta:") ? { esito: null } : {}) } : {}) })
      .eq("id", id).select("id, nome, frase, orario, regola, accesa, prossima, ultima, esito, giri, costo, passi, prove, guasti").single();
    if (error) { console.error("jarvis-app auto_accendi", id, error.message); return json({ errore: "il database non l'ha cambiata" }, 500); }
    return json({ automazione: conProssime(data) });
  }
  if (azione === "auto_elimina") {
    // 15.0 (14): ELIMINA › CONFERMA nel riquadro (gli avvii già fatti restano, senza automazione)
    const { data, error } = await db.from("jarvis_automazioni").delete().eq("id", Number(corpo?.id)).select("id");
    if (error) { console.error("jarvis-app auto_elimina", error.message); return json({ errore: "il database non l'ha eliminata" }, 500); }
    if (!data?.length) return json({ errore: "automazione non trovata" }, 404);
    return json({ ok: true });
  }
  if (azione === "elimina") {
    // 14 dic (il signore: «si fa uno swipe e ci chiede se dobbiamo eliminare il progetto»): versioni, dati e avvii se ne vanno
    // con lui (ON DELETE CASCADE); la pagina online esce prima da GitHub Pages, così niente resta in giro
    const id = String(corpo?.id ?? "");
    const { data: a } = await db.from("jarvis_app").select("id, nome, stato, online, lavora").eq("id", id).maybeSingle();
    if (!a) return json({ errore: "progetto non trovato" }, 404);
    if ((a as any).stato === "costruzione") return json({ errore: "la sto ancora costruendo" }, 409);
    if (inLavoro(a)) return json({ errore: "la sto cambiando adesso" }, 409);
    const { data: usi } = await db.from("jarvis_automazioni").select("nome").contains("passi", [{ app: id }]).limit(3);
    if (usi?.length) return json({ errore: `la usa l'automazione «${(usi[0] as any).nome}»: elimini prima quella` }, 409);
    const { data: gira } = await db.from("jarvis_avvii").select("id").eq("app", id).in("stato", ["coda", "corsa"]).limit(1);
    if (gira?.length) return json({ errore: "sta girando adesso" }, 409);
    if ((a as any).online) {
      if (!GITHUB) return json({ errore: "manca la chiave di GitHub per toglierla da internet" }, 500);
      const percorso = `https://api.github.com/repos/${PAGINE}/contents/${id}/index.html`;
      const g = await fetch(percorso, { headers: GH_H });
      if (g.ok) {
        const sha = (await g.json()).sha;
        const d = await fetch(percorso, { method: "DELETE", headers: { ...GH_H, "content-type": "application/json" },
          body: JSON.stringify({ message: `JARVIS: elimina ${(a as any).nome}`, sha }) });
        if (!d.ok) { console.error("jarvis-app elimina GitHub", id, d.status); return json({ errore: "non riesco a toglierla da internet: resta online" }, 502); }
      } else if (g.status !== 404) { console.error("jarvis-app elimina GitHub", id, g.status); return json({ errore: "GitHub non risponde: resta online" }, 502); }
    }
    // i costi restano veri: la riga della creazione si tiene il nome (il conto del mese dice ancora «La più cara: Mostra»)
    const { data: spese } = await db.from("jarvis_consumi").select("id, app").eq("servizio", "app").eq("app->>app", id).in("esito", ["app_crea", "app_troncata"]).limit(20);
    await Promise.all(((spese ?? []) as any[]).map((r) => db.from("jarvis_consumi").update({ app: { ...(r.app ?? {}), nome: (a as any).nome } }).eq("id", r.id)));
    const { data, error } = await db.from("jarvis_app").delete().eq("id", id).select("id");
    if (error) { console.error("jarvis-app elimina", id, error.message); return json({ errore: "il database non l'ha eliminata" }, 500); }
    if (!data?.length) return json({ errore: "progetto non trovato" }, 404);
    return json({ ok: true });
  }
  if (azione === "avvia") {
    const r = await avviaProgramma(String(corpo?.id ?? ""), null);
    return "errore" in r ? json({ errore: r.errore }, r.stato) : json(r);
  }
  if (azione === "avvio") {
    // l'ultimo avvio di un programma (l'app lo rilegge ogni 2 secondi mentre gira): gratis
    const { data } = await db.from("jarvis_avvii").select("id, stato, log, caricati, minuti, creato, inizio, fine").eq("app", String(corpo?.id ?? ""))
      .order("creato", { ascending: false }).limit(1);
    return json({ avvio: data?.[0] ?? null });
  }
  if (azione.startsWith("obi_")) { const r = await serviObiettivi(azione, corpo); if (r) return r; }   // 21 dic: OBIETTIVI
  if (azione.startsWith("ch_")) { const r = await serviChiamate(azione, corpo); if (r) return r; }    // 16.0 (35): JARVIS che chiama
  if (azione === "giro") return json(await giro());

  return json({ errore: "azione non valida" }, 400);
}

// ── IL LABORATORIO (30 dic 2026, il signore: «tutto» · «deve diventare un vero laboratorio efficiente e preciso») ──
// Quello che JARVIS costruisce o cambia si prova davvero prima di dirlo pronto. Le prove le scrive una chiamata a parte, dalla sola
// richiesta e prima del codice; le esegue una macchina di GitHub (jarvis-programmi, `.jarvis/`), che apre l'app come l'iPhone, tocca e
// conta. Il voto lo dà quel codice, non il modello. Quello che non passa si corregge e si riprova: al massimo 3 correzioni, 0,40 $ e 6
// minuti a progetto, e lo stesso errore due volte di fila ferma. Alla fine: «pronta» (passate tutte), «parziale» NON FINITA (si apre
// lo stesso, col giro migliore) o DA PROVARE (GitHub fermo), «errore» (nessuna versione).
//   crea → scheda delle prove → la macchina parte → codice → prova_* → correggi → … → chiudiCorsa
//   jarvis_prove: una riga per corsa (una macchina). provato < giro: c'è un file da provare; provato = giro: si sta correggendo.
//   { azione: "stato", id } → { app }                    com'è adesso (fase, passo, prove, lavora): l'app lo rilegge mentre lavora; gratis
//   { azione: "prova", id } → { lavora }                 rifà le prove alla versione in uso; niente modello (minuti di GitHub)
//   { azione: "correggi", id } → { lavora }              prova la versione in uso e corregge quello che non passa (circa 0,02 $ a correzione)
//   { azione: "auto_prova", id } → { prove, notifica }   il giro di prova di un'automazione: niente notifiche vere, niente memoria
//   prova_inizio · prova_prossima · prova_esito · prova_guasto: la macchina, con la chiave della sua corsa
// L'interruttore è in jarvis_cache, «workshop_prove»: {"accese": false} torna alla strada di prima (una chiamata e via) senza pubblicare
// niente; con "solo": "prova-" resta acceso per i progetti che cominciano così (per provarlo dal vero senza toccare i suoi).
type Lavoro = "crea" | "modifica" | "riprova" | "correggi";
type Prova = { n: string; ok: boolean; detto?: string; tecnico?: string; parziale?: string; guasto?: boolean; passo?: number; valori?: Record<string, unknown> };
type Scheda = { campi?: string[]; tasti?: string[]; numeri?: string[]; liste?: string[]; cartella?: string; campioni?: any[]; prove: any[] };
const LIMITI: Record<Lavoro, { correzioni: number; costo: number; secondi: number }> = {
  crea: { correzioni: 3, costo: 0.40, secondi: 360 }, correggi: { correzioni: 3, costo: 0.40, secondi: 360 },
  modifica: { correzioni: 2, costo: 0.25, secondi: 300 }, riprova: { correzioni: 0, costo: 0, secondi: 300 } };
const secondiDa = (t: unknown) => (Date.now() - Date.parse(String(t))) / 1000;
const pausa = (ms: number) => new Promise((r) => setTimeout(r, ms));
const adessoIso = () => new Date().toISOString();

const regoleProve = async () => ((await db.from("jarvis_cache").select("valore").eq("chiave", "workshop_prove").maybeSingle()).data as any)?.valore;
async function proveAccese(id: string): Promise<boolean> {
  if (!GITHUB) return false;
  const v = await regoleProve();
  return v?.accese !== false || (typeof v.solo === "string" && !!v.solo && id.startsWith(v.solo));
}
/// Una chiamata al modello, col suo consumo segnato. Se è occupato (429, 5xx: non si paga) si riprova una volta dopo cinque secondi.
async function chiedi(app: string, esito: string, corpo: Record<string, unknown>, ms: number, altro: Record<string, unknown> = {}) {
  const inizio = Date.now(), chiama = () => chiamaModello(corpo, Math.round(ms));
  const { d, testo } = await chiama().catch(async (e) => { if (!/non risponde \((429|5\d\d)\)/.test(String(e?.message)) || ms < 30_000) throw e; await pausa(5000); return chiama(); });
  const modello = String(corpo.model), troncato = d.stop_reason === "max_tokens";
  await segnaConsumo(modello, troncato && esito === "app_crea" ? "app_troncata" : esito, d.usage, inizio, { app, ...altro });
  return { testo, costo: costoDi(d.usage, modello), troncato };
}

// ── la scheda: le prove, scritte prima del codice ──
const SCHEDA_PAGINA = `Sei il collaudatore dell'officina di JARVIS. Prima che l'app venga scritta, dalla richiesta di Alessandro scrivi le prove che deve passare: quelle che farebbe lui col dito.
Le esegue una macchina su un telefono: apre l'app da vuota, scrive, tocca, guarda. Chi scrive l'app riceve i nomi degli elementi e «cosa», non i valori.
Rispondi SOLO con JSON: {"campi":[…],"tasti":[…],"numeri":[…],"prove":[{"n":"…","cosa":"…","valori":{…},"passi":[…]}]}
- campi, tasti, numeri: i nomi degli elementi (una parola minuscola senza accenti): dove si scrive o si sceglie, cosa si tocca, i numeri calcolati. Tasti che fanno cose diverse hanno nomi diversi. Una riga di una lista si chiama «riga»; con due liste l'altra ha il suo nome, scritto in "liste":["prodotto"], e i suoi passi dicono "di":"prodotto".
- prove: da 3 a 6, le cose che contano di più nella richiesta. "n": due, tre o quattro parole («Somma due lotti»). "cosa": che cosa deve succedere, in una frase, senza i valori.
- valori: i numeri della prova con i loro limiti, {"p":{"v":10,"da":2,"a":40}}: cambiano da soli a ogni giro. Nei passi si scrivono $p, anche nei conti: "$p*$z".
- passi, in ordine; ogni prova parte dall'app vuota e si crea da sola quello che le serve (in un negozio: prima mette il prodotto in catalogo col suo prezzo, poi lo compra, e il totale è un conto):
  {"fa":"scrivi","in":"nome","v":"Lotto A"}  scrive in un campo (una data: "oggi", "domani", "fra 3 giorni")
  {"fa":"scegli","in":"categoria","v":"Casa"}  sceglie una voce di un menù o di un gruppo di tasti
  {"fa":"tocca","su":"aggiungi"}  tocca un tasto; dentro una riga: {"fa":"tocca","su":"elimina","riga":"Lotto A"}; di un'altra lista: {"fa":"tocca","su":"compra","riga":"Stampa A","di":"prodotto"}
  {"fa":"righe","n":1}  quante righe si vedono
  {"fa":"vedi","testo":"Lotto A"}  si legge a schermo; {"fa":"nonvedi","testo":"Lotto A"} il contrario
  {"fa":"numero","in":"totale","v":"$p*$z"}  quanto dice un numero calcolato
  {"fa":"riapri"}  chiude e riapre l'app: i dati ci sono ancora
  {"fa":"chiamato","cosa":"excel","righe":1}  è partito il file Excel; anche "promemoria"
  {"fa":"scanner","v":"8001234567890"}  il codice che lo scanner leggerà al prossimo tocco
Prova solo quello che la richiesta dice o che per lei è ovvio. «vedi» e «nonvedi» vogliono testi scritti dalla prova stessa o dati da lui nella richiesta: titoli, scritte e colori li sceglie chi costruisce.
Eliminare può chiedere conferma nella pagina: se la richiesta non parla di conferma, dopo «elimina» la riga sparisce subito.
Esempio, per «i lotti in magazzino con pezzi, prezzo e totale»:
{"campi":["nome","pezzi","prezzo"],"tasti":["aggiungi","elimina"],"numeri":["totale"],"prove":[{"n":"Aggiunge un lotto","cosa":"scritti nome, pezzi e prezzo, AGGIUNGI mette la riga e TOTALE è pezzi per prezzo","valori":{"p":{"v":10,"da":2,"a":40},"z":{"v":5,"da":2,"a":90}},"passi":[{"fa":"scrivi","in":"nome","v":"Lotto A"},{"fa":"scrivi","in":"pezzi","v":"$p"},{"fa":"scrivi","in":"prezzo","v":"$z"},{"fa":"tocca","su":"aggiungi"},{"fa":"righe","n":1},{"fa":"vedi","testo":"Lotto A"},{"fa":"numero","in":"totale","v":"$p*$z"}]}]}`;
const SCHEDA_LETTURA = `
Questa è una pagina da leggere (un sito o un portfolio), senza dati da salvare: le prove, da 1 a 4, guardano che ci sia quello che lui ha scritto nella richiesta (nomi, date, prezzi, indirizzi, così come li ha detti) e che i tasti facciano vedere quello che promettono.`;
const SCHEDA_PROGRAMMA = `Sei il collaudatore dell'officina di JARVIS. Prima che il programma Python venga scritto, dalla richiesta di Alessandro scrivi le prove che deve passare.
Le esegue una macchina: mette dei file finti in una cartella, fa girare il programma (senza internet) e guarda i file che ha creato e quello che ha scritto.
Rispondi SOLO con JSON: {"cartella":"Foto","campioni":[…],"prove":[{"n":"…","cosa":"…","campioni":[…],"attesi":[…]}]}
- cartella: la cartella dell'Archivio su cui lavora («programmi» se non lavora su file).
- campioni: i file finti messi prima di partire, {"tipo":"jpg","n":5,"lato":3000}. tipo: jpg, png, txt, csv, json, pdf, xlsx, zip, wav, md. Le immagini hanno «lato» (punti), i testi «testo», csv e xlsx «righe» ([["Nome","Prezzo"],["A",10]]), json «dati»; «nome» se conta il nome, «in» per una sottocartella. Una prova può avere i suoi, se no usa quelli in cima.
- prove: da 1 a 5. "n": due, tre o quattro parole; "cosa": che cosa deve succedere, in una frase, col nome della sottocartella o del file dei risultati.
- attesi, su quello che il programma ha creato (la sottocartella si dice in «in»):
  {"fa":"file","in":"ridotte","n":5,"tipo":"jpg"}  quanti file nuovi
  {"fa":"leggeri","in":"ridotte"}  pesano meno degli originali
  {"fa":"lato","in":"ridotte","max":2048}  immagini al massimo così larghe
  {"fa":"stessi_nomi","in":"ridotte"}  si chiamano come gli originali
  {"fa":"nomi","in":"rinominate","come":"^2026-"}  il nome segue questa espressione regolare
  {"fa":"apre","in":"ridotte"}  si aprono
  {"fa":"contiene","file":"riassunto.csv","testo":"Totale"}  un file creato contiene un testo
  {"fa":"scritto","v":"5"}  nel registro (quello che stampa) c'è questo numero o questa parola
Prova solo quello che la richiesta dice. Se il lavoro ha bisogno di internet o di un suo file preciso che non si può inventare, "prove" resta vuota.`;

const nomeProva = (v: unknown) => String(v ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9_-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 24);
const CONTO_PROVA = /^[\d\s.,+\-*/()×÷$a-z_]+$/i, GUARDA = new Set(["righe", "vedi", "nonvedi", "numero", "chiamato", "riapri"]);
/// Un passo di una prova, pulito (null: non è un passo che la macchina sa fare, e la prova si butta).
function passoProva(p: any, valori: Record<string, unknown>, nomi: { campi: Set<string>; tasti: Set<string>; numeri: Set<string>; liste: Set<string> }): any {
  const fa = String(p?.fa ?? ""), noti = (t: unknown) => [...String(t ?? "").matchAll(/\$([a-zA-Z_]\w*)/g)].every((m) => m[1] in valori);
  const conto = (t: unknown) => CONTO_PROVA.test(String(t ?? "")) && noti(t) && !/[a-z_]/i.test(String(t).replace(/\$[a-zA-Z_]\w*/g, ""));
  const altra = nomeProva(p?.di), di = altra && altra !== "riga" ? { di: altra } : {};           // la lista, se non è quella principale
  const riga = p?.riga === undefined || p?.riga === null || p?.riga === "" ? {} : { riga: typeof p.riga === "number" ? p.riga : String(p.riga).slice(0, 80), ...di };
  if (di.di && (fa === "righe" || "riga" in riga)) nomi.liste.add(di.di);
  if (fa === "scrivi" || fa === "scegli") {
    const c = nomeProva(p.in);
    if (!c || p.v === undefined || p.v === null || !noti(p.v)) return null;
    nomi.campi.add(c); return { fa, in: c, v: String(p.v).slice(0, 300), ...riga };
  }
  if (fa === "tocca") { const c = nomeProva(p.su ?? p.in); if (!c) return null; nomi.tasti.add(c); return { fa, su: c, ...riga }; }
  if (fa === "vedi" || fa === "nonvedi") { const t = String(p.testo ?? p.v ?? "").trim(); return t && noti(t) ? { fa, testo: t.slice(0, 160) } : null; }
  if (fa === "righe") return conto(p.n ?? p.v) ? { fa, n: String(p.n ?? p.v), ...di } : null;
  if (fa === "numero") { const c = nomeProva(p.in); if (!c || !conto(p.v)) return null; nomi.numeri.add(c); return { fa, in: c, v: String(p.v).slice(0, 120) }; }
  if (fa === "riapri") return { fa };
  if (fa === "chiamato") return ["excel", "promemoria", "scansiona", "web"].includes(p.cosa) ? { fa, cosa: p.cosa, ...(p.righe !== undefined && conto(p.righe) ? { righe: String(p.righe) } : {}) } : null;
  if (fa === "scanner") { const c = String(p.v ?? "").trim().slice(0, 80); return c ? { fa, v: c } : null; }
  if (fa === "aspetta") return { fa, ms: Math.min(1500, Number(p.ms) || 300) };
  return null;
}
/// La scheda pulita: solo passi che la macchina sa fare, nomi di una parola, prove che guardano davvero qualcosa.
function schedaValida(tipo: string, x: any): Scheda {
  const lista = (v: unknown) => (Array.isArray(v) ? v : []) as any[], prove: any[] = [];
  const testo = (v: unknown, n: number) => String(v ?? "").replace(/\s+/g, " ").trim().replace(/[.!]+$/, "").slice(0, n);
  if (tipo === "PROGRAMMA") {
    const FA = new Set(["file", "leggeri", "lato", "stessi_nomi", "nomi", "apre", "contiene", "scritto"]);
    const campioni = (v: unknown) => lista(v).filter((c) => c && typeof c === "object" && c.tipo).slice(0, 8);
    for (const t of lista(x?.prove).slice(0, 6)) {
      const attesi = lista(t?.attesi).filter((a) => a && FA.has(String(a.fa))).slice(0, 8), n = testo(t?.n, 40);
      if (n && attesi.length) prove.push({ n, cosa: testo(t.cosa, 240), ...(campioni(t.campioni).length ? { campioni: campioni(t.campioni) } : {}), attesi });
    }
    return { cartella: testo(x?.cartella, 60), campioni: campioni(x?.campioni), prove };
  }
  const nomi = { campi: new Set<string>(), tasti: new Set<string>(), numeri: new Set<string>(), liste: new Set<string>() };
  for (const k of ["campi", "tasti", "numeri", "liste"] as const) for (const v of lista(x?.[k]).slice(0, 24)) { const n = nomeProva(v); if (n && n !== "riga") nomi[k].add(n); }
  for (const t of lista(x?.prove).slice(0, 8)) {
    const n = testo(t?.n, 40), valori: Record<string, unknown> = {};
    for (const [k, v] of Object.entries((t?.valori ?? {}) as Record<string, any>).slice(0, 10)) if (/^[a-z]\w{0,11}$/i.test(k)) valori[k] = v && typeof v === "object" ? { v: v.v, da: v.da, a: v.a } : { v };
    const passi: any[] = [];
    let buona = !!n;
    for (const p of lista(t?.passi).slice(0, 40)) { const q = passoProva(p, valori, nomi); if (!q) { buona = false; break; } passi.push(q); }
    if (buona && passi.some((p) => GUARDA.has(p.fa))) prove.push({ n, cosa: testo(t.cosa, 240), valori, passi });
  }
  return { campi: [...nomi.campi], tasti: [...nomi.tasti], numeri: [...nomi.numeri], ...(nomi.liste.size ? { liste: [...nomi.liste] } : {}), prove: prove.slice(0, 7) };
}
const letturaDi = (tipo: string) => tipo === "SITO" || tipo === "PORTFOLIO";
const sistemaScheda = (tipo: string) => tipo === "PROGRAMMA" ? SCHEDA_PROGRAMMA : SCHEDA_PAGINA + (letturaDi(tipo) ? SCHEDA_LETTURA : "");

/// Le prove dalla sua richiesta. Se il modello non le scrive bene due volte, restano quelle uguali per tutti. `libero`: il tipo l'ha capito il
/// codice dalle parole («inventario» → SITO): qui si può correggere.
async function scriviScheda(id: string, nome: string, tipo: Tipo, descrizione: string, libero = false): Promise<{ scheda: Scheda; costo: number; tipo: Tipo }> {
  let costo = 0;
  const domanda = (t: Tipo, l: boolean) => [{ role: "user", content: `Tipo: ${t}. Nome: ${nome}.\nRichiesta di Alessandro: «${descrizione}»${l ? `\nIl tipo l'ha indovinato un programma dalle parole. Aggiungi in cima al JSON "tipo", quello giusto: APP (uno strumento coi suoi dati), SITO (una pagina da leggere), NEGOZIO (vende), PORTFOLIO (mostra dei lavori), PROGRAMMA (un lavoro su dei file, in Python); le prove sono per quello.` : ""}` }] as any[];
  let messaggi = domanda(tipo, libero);
  for (let k = 0; k < 3; k++) {
    const r = await chiedi(id, "app_scheda", { model: MODELLO, max_tokens: 4000, output_config: { effort: "low" }, system: sistemaScheda(tipo), messages: messaggi }, 60_000);
    costo += r.costo;
    const x = jsonDa(r.testo);
    if (libero && x && TIPI.includes(x.tipo) && x.tipo !== tipo) {
      const altre = (x.tipo === "PROGRAMMA") !== (tipo === "PROGRAMMA");          // da pagina a programma: le prove si scrivono in un altro modo
      tipo = x.tipo; libero = false;
      if (altre) { messaggi = domanda(tipo, false); continue; }
    }
    const s = schedaValida(tipo, x);
    if (s.prove.length || (x && tipo === "PROGRAMMA")) return { scheda: s, costo, tipo };
    if (k) break;
    messaggi.push({ role: "assistant", content: r.testo || "(vuoto)" }, { role: "user", content: "Le prove non si leggono: rimanda solo il JSON, coi passi scritti come nell'elenco." });
  }
  return { scheda: { prove: [] }, costo, tipo };
}
/// MODIFICA: le prove dopo il cambiamento chiesto (quelle di prima che restano vere, più quelle della cosa nuova).
async function aggiornaScheda(a: any, richiesta: string): Promise<{ scheda: Scheda; costo: number }> {
  const prima = (a.scheda ?? { prove: [] }) as Scheda;
  if (letturaDi(a.tipo) && !prima.prove?.length) return { scheda: prima, costo: 0 };
  const r = await chiedi(a.id, "app_scheda", { model: MODELLO, max_tokens: 4000, output_config: { effort: "low" },
    system: `${sistemaScheda(a.tipo)}\nQui l'app esiste già e lui chiede di cambiarla. Ti do le prove di adesso: tieni quelle che restano vere (coi loro nomi), cambia quelle che il cambiamento tocca, togli quelle che non hanno più senso, aggiungine una per la cosa nuova se si può provare. Se restano tutte uguali (un colore, una scritta) rispondi solo {"uguali":true}.`,
    messages: [{ role: "user", content: `Tipo: ${a.tipo}. Nome: ${a.nome}. Che cos'è: «${a.descrizione}»\nLe prove di adesso: ${JSON.stringify(prima)}\nCosa vuole cambiare: «${richiesta}»` }] }, 60_000, { modifica: true });
  const x = jsonDa(r.testo);
  if (!x || x.uguali === true) return { scheda: prima, costo: r.costo };
  const s = schedaValida(a.tipo, x);
  return { scheda: s.prove.length ? s : prima, costo: r.costo };
}
/// Quello che chi scrive il file deve sapere delle prove: i nomi degli elementi e cosa deve succedere, mai i valori.
function testoProve(tipo: string, s: Scheda | null | undefined): string {
  if (!s) return "";
  const cosa = (s.prove ?? []).map((t) => `- ${t.n}${t.cosa ? `: ${t.cosa}` : ""}`).join("\n");
  if (tipo === "PROGRAMMA") {
    const dove = [...new Set((s.prove ?? []).flatMap((t) => (t.attesi ?? []).flatMap((x: any) => [x.in ? `archivio/${x.in}` : "", x.file ? `archivio/${x.file}` : ""])).filter(Boolean))];
    return `\nPrima di consegnarlo un collaudatore lo fa girare su file finti, due volte di fila e anche con la cartella vuota (in quel caso finisce bene e lo scrive).${s.cartella ? ` La cartella è «${s.cartella}».` : ""}${dove.length ? ` I risultati li cerca qui: ${dove.join(", ")}.` : ""}${cosa ? `\nCosa prova:\n${cosa}` : ""}`;
  }
  const gruppi: [string, string[] | undefined][] = [["campi (sull'input, select o textarea)", s.campi], ["tasti (sul tasto)", s.tasti], ["numeri (sull'elemento che contiene solo quel numero)", s.numeri]];
  const nomi = gruppi.filter(([, v]) => v?.length).map(([k, v]) => `- ${k}: ${v!.join(", ")}`).join("\n");
  if (!nomi && !cosa) return "";
  return `\nPrima di consegnarla un collaudatore la prova sul telefono: trova gli elementi con l'attributo data-prova, scritto uguale.\n${nomi}${letturaDi(tipo) ? "" : `\n- ogni riga di una lista: data-prova="riga" sul suo contenitore; i tasti della riga stanno dentro.${s.liste?.length ? ` Le righe di un'altra lista hanno il suo nome: ${s.liste.map((x) => `data-prova="${x}"`).join(", ")}.` : ""}`}${cosa ? `\nCosa prova, sempre partendo da vuota:\n${cosa}` : ""}`;
}

// ── la corsa: una macchina di GitHub per tutti i giri di un progetto ──
/// Apre la corsa e chiama la macchina (in 10-20 secondi arriva). Null: il database non risponde; `fermo`: GitHub non l'ha presa.
async function apriCorsa(a: { id: string; nome: string; tipo: string }, lavoro: Lavoro, altro: Record<string, unknown> = {}): Promise<{ id: string; fermo: string } | null> {
  const token = nuovaChiave();
  const { data: c, error } = await db.from("jarvis_prove").insert({ app: a.id, lavoro, token, ...altro }).select("id").single();
  if (error || !c) { console.error("jarvis-app corsa", a.id, error?.message); return null; }
  const id = String((c as any).id);
  try {
    const w = await fetch(`https://api.github.com/repos/${PROGRAMMI}/dispatches`, { method: "POST", signal: AbortSignal.timeout(15_000),
      headers: { ...GH_H, "content-type": "application/json" }, body: JSON.stringify({ event_type: "prova", client_payload: { corsa: id, token, indirizzo: QUI, tipo: a.tipo } }) });
    await w.body?.cancel();
    if (w.ok) return { id, fermo: "" };
    console.error("jarvis-app corsa GitHub", a.id, w.status);
    return { id, fermo: w.status === 404 || w.status === 403 ? "la chiave di GitHub non vede jarvis-programmi" : `GitHub risponde ${w.status}` };
  } catch (e) { console.error("jarvis-app corsa GitHub", a.id, e); return { id, fermo: "GitHub non risponde" }; }
}
/// Un file da provare: la macchina lo prende entro un secondo.
async function consegna(corsa: string, giro: number, codice: string, altro: Record<string, unknown> = {}) {
  await db.from("jarvis_prove").update({ giro, codice, vista: adessoIso(), ...altro }).eq("id", corsa).eq("stato", "aperta");
}
/// Se la macchina non arriva entro `s` secondi (GitHub fermo, minuti finiti) la corsa si chiude così com'è.
async function aspettaMacchina(corsa: string, s: number) {
  for (const fine = Date.now() + s * 1000; Date.now() < fine;) {
    const { data: c } = await db.from("jarvis_prove").select("stato, arrivata").eq("id", corsa).maybeSingle();
    if (!c || (c as any).stato !== "aperta" || (c as any).arrivata) return;
    await pausa(1500);
  }
  await chiudiCorsa(corsa, "GitHub non è partito");
}
/// A che punto è: nella riga del progetto se si costruisce, in «lavora» se è una modifica o una riprova. `prove`: com'è andato il giro
/// appena fatto (mentre corregge si vede già cosa non passa).
async function segnaPasso(app: string, lavoro: Lavoro, corsa: string | null, fase: string, p: string, pct: number, prove?: unknown) {
  if (lavoro === "crea") await passo(app, p, pct, { fase, ...(prove ? { prove } : {}) });
  else await db.from("jarvis_app").update({ lavora: { cosa: lavoro, fase, passo: p, pct, corsa, dal: adessoIso(), ...(prove ? { prove } : {}) } }).eq("id", app);
  EdgeRuntime.waitUntil(isolaLavoro(app));
}

/// Le chiamate della macchina delle prove: con la chiave della sua corsa (niente parola d'ordine di JARVIS).
async function macchina(azione: string, corpo: any): Promise<Response> {
  const id = String(corpo?.corsa ?? "");
  if (!/^[0-9a-f-]{36}$/.test(id)) return json({ errore: "corsa non valida" }, 400);
  const { data: c0 } = await db.from("jarvis_prove").select("id, app, lavoro, token, stato, giro, provato").eq("id", id).maybeSingle();
  const c = c0 as any;
  if (!c || !uguali(String(corpo?.token ?? ""), String(c.token))) return json({ errore: "chiave errata" }, 401);
  if (c.stato !== "aperta") return json({ fine: true });
  if (azione === "prova_inizio") {
    await db.from("jarvis_prove").update({ arrivata: adessoIso(), vista: adessoIso() }).eq("id", id);
    return json({ ok: true });
  }
  if (azione === "prova_prossima") {
    // la risposta aspetta fino a 20 secondi che ci sia un file nuovo: la macchina lo prende appena è pronto, senza chiamate a vuoto
    const visto = Number(corpo?.visto ?? -1);
    await db.from("jarvis_prove").update({ vista: adessoIso() }).eq("id", id).eq("stato", "aperta");
    for (const fine = Date.now() + 20_000; ;) {
      const { data: x } = await db.from("jarvis_prove").select("stato, giro, provato, base").eq("id", id).maybeSingle();
      if (!x || (x as any).stato !== "aperta") return json({ fine: true });
      if (visto < 0 && c.lavoro === "modifica" && !(x as any).base) {
        const { data: f } = await db.from("jarvis_prove").select("base_codice, scheda").eq("id", id).maybeSingle();
        if ((f as any)?.base_codice) return json({ giro: 0, id: c.app, codice: (f as any).base_codice, scheda: (f as any).scheda ?? { prove: [] } });
      }
      if ((x as any).giro > visto && (x as any).giro > (x as any).provato) {
        const { data: f } = await db.from("jarvis_prove").select("giro, codice, scheda").eq("id", id).maybeSingle();
        if ((f as any)?.codice) return json({ giro: (f as any).giro, id: c.app, codice: (f as any).codice, scheda: (f as any).scheda ?? { prove: [] } });
      }
      if (Date.now() > fine) return json({ aspetta: true });
      await pausa(800);
    }
  }
  if (azione === "prova_esito") return json(await decidi(id, Number(corpo?.giro), corpo?.esito, c.lavoro));
  if (azione === "prova_guasto") { console.error("jarvis-app macchina", id, String(corpo?.motivo ?? "").slice(0, 200)); await chiudiCorsa(id, "la macchina delle prove si è fermata"); return json({ fine: true }); }
  return json({ errore: "azione sconosciuta" }, 400);
}

/// Gli esiti puliti (arrivano da fuori: misure e testi si tagliano).
function esitoValido(x: any): { elenco: Prova[]; ok: number; tot: number; s: number; dati: unknown } {
  const elenco: Prova[] = (Array.isArray(x?.elenco) ? x.elenco : []).slice(0, 24).map((e: any) => ({ n: String(e?.n ?? "").slice(0, 40), ok: e?.ok === true,
    ...(e?.detto ? { detto: String(e.detto).slice(0, 220) } : {}), ...(e?.tecnico ? { tecnico: String(e.tecnico).slice(0, 400) } : {}), ...(e?.parziale ? { parziale: String(e.parziale).slice(0, 120) } : {}),
    ...(e?.guasto ? { guasto: true } : {}), ...(Number.isInteger(e?.passo) ? { passo: e.passo } : {}), ...(e?.valori && typeof e.valori === "object" ? { valori: e.valori } : {}) })).filter((e: Prova) => e.n);
  const dati = x?.dati && typeof x.dati === "object" && !Array.isArray(x.dati) && JSON.stringify(x.dati).length < 20_000 ? x.dati : null;
  return { elenco, ok: elenco.filter((e) => e.ok).length, tot: elenco.length, s: Math.round((Number(x?.ms) || 0) / 100) / 10, dati };
}
/// Quello che non passa e che questo lavoro deve sistemare: in una modifica gli errori che c'erano già non contano.
function daSistemare(elenco: Prova[], base: any): Prova[] {
  const vecchi = new Set(((base?.elenco ?? []) as Prova[]).filter((e) => !e.ok).map((e) => e.n));
  return elenco.filter((e) => !e.ok && !vecchi.has(e.n));
}
const stampo = (e: Prova) => `${e.n}|${String(e.detto ?? "").replace(/-?\d[\d.,]*/g, "#")}`;

/// L'esito di un giro: tutto a posto, o si corregge, o ci si ferma. La stessa risposta mandata due volte non conta due volte.
async function decidi(id: string, giro: number, grezzo: any, lavoroDetto: Lavoro): Promise<Record<string, unknown>> {
  // MODIFICA: il giro 0 è la versione di adesso; quello che già non passava non conta, poi arriva quella cambiata
  if (lavoroDetto === "modifica" && giro === 0) {
    const b = esitoValido(grezzo);
    await db.from("jarvis_prove").update({ base: { elenco: b.elenco, ok: b.ok, tot: b.tot }, base_codice: null, vista: adessoIso() }).eq("id", id).eq("stato", "aperta");
    return { avanti: true };
  }
  const { data: presa } = await db.from("jarvis_prove").update({ provato: giro, vista: adessoIso() }).eq("id", id).eq("stato", "aperta").eq("giro", giro).lt("provato", giro).select("*");
  const c = (presa?.[0] ?? null) as any;
  if (!c) { const { data: x } = await db.from("jarvis_prove").select("stato").eq("id", id).maybeSingle(); return (x as any)?.stato === "aperta" ? { avanti: true } : { fine: true }; }
  const e = esitoValido(grezzo), prima = (c.giri as any[]).at(-1), lavoro = c.lavoro as Lavoro;
  const giri = [...(c.giri as any[]), { giro, ok: e.ok, tot: e.tot, s: e.s, elenco: e.elenco }];
  const migliore = (c.giri as any[]).find((g) => g.giro === c.migliore_giro);
  const meglio = !migliore || e.ok - e.tot >= migliore.ok - migliore.tot;
  const nuovo: any = { giri, ...(meglio ? { migliore: c.codice, migliore_giro: giro } : {}), ...(e.dati ? { dati: e.dati } : {}) };
  await db.from("jarvis_prove").update(nuovo).eq("id", id);
  Object.assign(c, nuovo);
  const no = daSistemare(e.elenco, c.base), lim = LIMITI[lavoro], fatte = giri.length - 1;
  if (!no.length) { await chiudiCorsa(id); return { fine: true }; }
  const ripetuti = prima ? no.filter((x) => daSistemare(prima.elenco, c.base).some((y) => stampo(y) === stampo(x))) : [];
  const { data: a } = await db.from("jarvis_app").select("id, inizio").eq("id", c.app).maybeSingle();
  const secondi = secondiDa(lavoro === "crea" ? (a as any)?.inizio ?? c.creata : c.creata), uscita = tokenPer(lim.costo - Number(c.costo), String(c.codice ?? "").length + 6000);
  const basta = fatte >= lim.correzioni ? (lim.correzioni ? `dopo ${lim.correzioni} correzioni` : "senza correzioni") : ripetuti.length ? "lo stesso errore è tornato"
    : uscita < 2500 ? "il costo massimo" : secondi > lim.secondi - 50 ? "il tempo massimo" : "";
  if (basta) { await chiudiCorsa(id, lavoro === "riprova" ? "" : basta); return { fine: true }; }
  await segnaPasso(c.app, lavoro, id, "correggo", `Correggo ${fatte + 1} di ${lim.correzioni}`, Math.min(98, 91 + 2 * (fatte + 1)), proveScritte(c, giri.at(-1), secondi, Number(c.costo)));
  EdgeRuntime.waitUntil((async () => { await andamento(c.app, `${proveSu(e)}: correggo ${no[0].n.toLowerCase()}`); await correggi(id, Math.min(110_000, (lim.secondi - secondi - 15) * 1000)); })());
  return { avanti: true };
}

/// I passi di una prova detti in parole (per chi corregge).
function passiInParole(t: any, valori: Record<string, unknown> | undefined, finoA: number | undefined): string {
  const v = (x: unknown) => String(x ?? "").replace(/\$([a-zA-Z_]\w*)/g, (_, k) => String((valori ?? {})[k] ?? `$${k}`));
  return ((t?.passi ?? []) as any[]).slice(0, finoA ?? 40).map((p) => p.fa === "scrivi" || p.fa === "scegli" ? `${p.fa} «${v(p.v)}» in ${p.in}` : p.fa === "tocca" ? `tocca ${p.su}${p.riga ? ` nella riga «${v(p.riga)}»${p.di ? ` di ${p.di}` : ""}` : ""}`
    : p.fa === "numero" ? `${p.in} deve dire ${v(p.v)}` : p.fa === "righe" ? `le righe${p.di ? ` di ${p.di}` : ""} devono essere ${v(p.n)}` : p.fa === "vedi" ? `si deve leggere «${v(p.testo)}»` : p.fa === "nonvedi" ? `non si deve leggere «${v(p.testo)}»`
    : p.fa === "chiamato" ? `deve partire ${p.cosa}` : p.fa).join(" → ");
}
function erroriInParole(no: Prova[], scheda: Scheda | null): string {
  return no.map((e, i) => {
    const t = (scheda?.prove ?? []).find((x) => x.n === e.n);
    return `${i + 1}. ${e.n}: ${e.detto ?? "non passa"}${t?.cosa ? `\n   deve succedere: ${t.cosa}` : ""}${t?.passi ? `\n   passi: ${passiInParole(t, e.valori, e.passo)}` : ""}${t?.attesi ? `\n   file finti: ${JSON.stringify(t.campioni ?? scheda?.campioni ?? []).slice(0, 400)}\n   controlla: ${JSON.stringify(t.attesi).slice(0, 400)}` : ""}${e.tecnico ? `\n   errore tecnico: ${e.tecnico}` : ""}`;
  }).join("\n");
}
const PEZZI = `Rispondi così, senza altro testo:
FATTO: cosa è cambiato, al massimo dieci parole (es. fondo chiaro, tasti rossi)
<<<<<<< TROVA
righe esatte del file
=======
righe nuove
>>>>>>> FINE
Un blocco per ogni pezzo da cambiare. TROVA è copiato carattere per carattere dal file, a righe intere, abbastanza lungo da comparire una volta sola; per aggiungere, ripeti la riga vicina anche nelle righe nuove.`;
/// «mail, telefono» → le cose che mancano, una per una (le virgole fra parentesi non dividono).
const mancaDa = (t: string) => t.split(/\s*[,;]\s*(?![^()]*\))/).map((x) => x.trim().toLowerCase().replace(/[.\s]+$/, "").slice(0, 60)).filter((x) => x && !/^(niente|nulla|nessun[oa]?|-)$/.test(x)).slice(0, 6);
/// La prima riga del file «<!-- MANCA: mail -->» (quello che serve e che lui non ha detto): si legge e si toglie dal file.
function togliManca(codice: string): { codice: string; manca: string[] } {
  const m = /<!--\s*MANCA:\s*([^<>]{0,240}?)\s*-->\s*/i.exec(codice.slice(0, 900));
  return m ? { codice: codice.replace(m[0], ""), manca: mancaDa(m[1]) } : { codice, manca: [] };
}
/// «FATTO: …» com'è detto a lui: la prima frase, virgolette nostre, e se è lunga si ferma a una parola intera.
function fattoDa(t: string): string {
  const x = t.trim().replace(/"([^"]*)"/g, "«$1»").split(/(?<=[^\d.][.!?])\s+(?=\p{Lu})/u)[0].replace(/[.!…\s]+$/u, "");
  return x.length <= 140 ? x : x.slice(0, 140).replace(/[\s,;:(«]+\S*$/u, "").replace(/\([^)]*$/, "").trim();
}
/// I blocchi TROVA / FINE di una risposta (riga per riga: dentro può esserci qualunque codice). `manca`: la riga MANCA, se c'è.
function pezziDa(testo: string): { fatto: string; manca: string[] | null; pezzi: { trova: string; sostituisci: string }[] } {
  const pezzi: { trova: string; sostituisci: string }[] = [];
  let dove = 0, a: string[] = [], b: string[] = [];
  for (const r of testo.split("\n")) {
    if (/^<{6,}\s*TROVA\s*$/.test(r)) { dove = 1; a = []; b = []; }
    else if (dove === 1 && /^={6,}\s*$/.test(r)) dove = 2;
    else if (dove === 2 && /^>{6,}\s*FINE\s*$/.test(r)) { pezzi.push({ trova: a.join("\n"), sostituisci: b.join("\n") }); dove = 0; }
    else if (dove === 1) a.push(r); else if (dove === 2) b.push(r);
  }
  const testa = testo.split(/^<{6,}/m)[0], m = /^\s*MANCA:\s*(.+)$/m.exec(testa)?.[1];
  return { fatto: fattoDa(/^\s*FATTO:\s*(.+)$/m.exec(testo)?.[1] ?? ""), manca: m === undefined ? null : mancaDa(m), pezzi };
}
/// Mette i pezzi nel file. Se un TROVA non è uguale uguale, si cerca riga per riga senza guardare gli spazi ai lati (una volta sola).
function applicaPezzi(codice: string, pezzi: { trova: string; sostituisci: string }[]): { codice: string; mancano: string[] } {
  let c = codice;
  const mancano: string[] = [];
  for (const { trova, sostituisci } of pezzi) {
    if (!trova.trim()) { mancano.push("(vuoto)"); continue; }
    const i = c.indexOf(trova);
    if (i >= 0 && c.indexOf(trova, i + 1) < 0) { c = c.slice(0, i) + sostituisci + c.slice(i + trova.length); continue; }
    const righe = c.split("\n"), cerca = trova.split("\n").map((x) => x.trim()), posti: number[] = [];
    while (cerca.length && !cerca[0]) cerca.shift();
    while (cerca.length && !cerca[cerca.length - 1]) cerca.pop();
    if (i < 0 && cerca.length) for (let k = 0; k + cerca.length <= righe.length; k++) if (cerca.every((x, j) => righe[k + j].trim() === x)) posti.push(k);
    if (posti.length !== 1) { mancano.push(trova.slice(0, 160)); continue; }
    righe.splice(posti[0], cerca.length, sostituisci); c = righe.join("\n");
  }
  return { codice: c, mancano };
}
/// Quanti token può ancora scrivere il modello con questi dollari, tolto quello che costa leggere la domanda.
const tokenPer = (dollari: number, lettere: number) => { const [pin, , pout] = prezzoDi(MODELLO); return Math.floor((dollari - lettere / 3 * pin / 1e6) * 1e6 / pout); };
/// Una richiesta di pezzi al modello, e una seconda se qualcuno non si trova o il file si rompe. `nuovo` vuoto: non ci è riuscito.
async function pezziNuovi(app: string, esito: string, tipo: string, sistema: string, domanda: string, codice: string, ms: number, resta: number, altro: Record<string, unknown> = {}): Promise<{ nuovo: string; fatto: string; manca: string[] | null; costo: number }> {
  const messaggi: any[] = [{ role: "user", content: domanda }], inizio = Date.now();
  let costo = 0, fatto = "", manca: string[] | null = null;
  for (let k = 0; k < 2; k++) {
    const uscita = tokenPer(resta - costo, sistema.length + messaggi.reduce((n, m) => n + m.content.length, 0)), tempo = ms - (Date.now() - inizio);
    if (k && (uscita < 1500 || tempo < 20_000)) break;                  // la seconda volta solo se ci sta, nel costo e nel tempo
    const r = await chiedi(app, esito, { model: MODELLO, max_tokens: Math.max(1500, Math.min(12_000, uscita)), output_config: { effort: "low" }, system: sistema, messages: messaggi }, tempo, altro);
    costo += r.costo;
    const { fatto: f, manca: m, pezzi } = pezziDa(r.testo);
    fatto = f || fatto; manca = m ?? manca;
    if (r.troncato) break;
    const p = applicaPezzi(codice, pezzi);
    if (pezzi.length && !p.mancano.length && p.codice !== codice && intero(tipo, p.codice)) { const t = togliManca(p.codice); return { nuovo: t.codice, fatto, manca: manca ?? (t.manca.length ? t.manca : null), costo }; }
    messaggi.push({ role: "assistant", content: r.testo || "(vuoto)" }, { role: "user", content: !pezzi.length ? "Rispondi solo coi blocchi TROVA e FINE, come detto."
      : p.mancano.length ? `Questi TROVA non sono nel file o ci sono più volte: ${JSON.stringify(p.mancano)}. Rimanda TUTTI i blocchi, coi TROVA copiati esatti e unici.`
      : "Così il file non cambia o si rompe a metà: rimanda TUTTI i blocchi, col file che resta intero." });
  }
  return { nuovo: "", fatto, manca, costo };
}
const intero = (tipo: string, codice: string) => tipo === "PROGRAMMA" ? /def\s+main\s*\(/.test(codice) : /<\/html>\s*$/i.test(codice);

/// Una correzione: il modello vede il file, cosa non passa e perché, e rimanda solo i pezzi. Poi la macchina riprova.
async function correggi(id: string, ms: number) {
  const { data } = await db.from("jarvis_prove").select("*").eq("id", id).maybeSingle();
  const c = data as any;
  if (!c || c.stato !== "aperta") return;
  try {
    const { data: a } = await db.from("jarvis_app").select("*").eq("id", c.app).maybeSingle();
    if (!a) return;
    const tipo = (a as any).tipo as Tipo, g = (c.giri as any[]).find((x) => x.giro === c.migliore_giro) ?? (c.giri as any[]).at(-1), codice = String(c.migliore ?? c.codice), scheda = c.scheda as Scheda | null;
    const cartelle = tipo === "PROGRAMMA" ? await cartelleArchivio() : [];
    const sistema = `Sei l'officina di JARVIS, l'assistente di Alessandro. Il collaudatore ha provato il file e alcune prove non passano: correggi quello che serve a farle passare, il resto resta identico (aspetto, testi, funzioni).
Cerca la causa: le prove si rifanno con numeri diversi, quindi il file deve funzionare davvero, per qualunque valore.
Le regole del file:
${regole(tipo, cartelle)}${testoProve(tipo, scheda)}
${PEZZI}`;
    const r = await pezziNuovi(c.app, "app_correzione", tipo, sistema, `Il file (${tipo}, «${(a as any).nome}»):\n${codice}\n\nNon passano:\n${erroriInParole(daSistemare(g.elenco, c.base), scheda)}`, codice, ms, LIMITI[c.lavoro as Lavoro].costo - Number(c.costo), c.lavoro === "crea" ? {} : { modifica: true });
    await db.from("jarvis_prove").update({ costo: Number(c.costo) + r.costo, ...(r.manca?.length ? { manca: [...new Set([...((c.manca ?? []) as string[]), ...r.manca])].slice(0, 6) } : {}) }).eq("id", id);
    if (!r.nuovo) return await chiudiCorsa(id, "non sono riuscito a correggerla");
    await segnaPasso(c.app, c.lavoro, id, "prova", "Prova", Math.min(98, 92 + 2 * (c.giri as any[]).length), proveScritte(c, (c.giri as any[]).at(-1), secondiDa((a as any).inizio ?? c.creata), Number(c.costo) + r.costo));
    await consegna(id, Number(c.giro) + 1, r.nuovo);
  } catch (e) {
    if (!(e instanceof Detto)) console.error("jarvis-app correggi", c.app, e);
    await chiudiCorsa(id, umano(e));
  }
}

/// Fine di una corsa (una volta sola): si tiene il giro migliore, si scrive com'è andata e lo si dice.
async function chiudiCorsa(id: string, motivo = "") {
  const { data: presa } = await db.from("jarvis_prove").update({ stato: "finita", fine: adessoIso(), motivo: motivo.slice(0, 200) }).eq("id", id).eq("stato", "aperta").select("*");
  const c = presa?.[0] as any;
  if (!c) return;
  // GitHub conta i minuti interi; una ventina di secondi vanno ad accendersi e spegnersi
  const minuti = c.arrivata ? Math.max(1, Math.ceil((secondiDa(c.arrivata) + 20) / 60)) : null;
  await db.from("jarvis_prove").update({ minuti, token: "", codice: null, migliore: null, base_codice: null }).eq("id", id);
  const { data: a } = await db.from("jarvis_app").select("*").eq("id", c.app).maybeSingle();
  if (!a) return;
  try { if (c.lavoro === "crea") await finisciCrea(a, c, motivo); else await finisciModifica(a, c, motivo); }
  catch (e) {
    console.error("jarvis-app chiudiCorsa", c.app, e);
    if (c.lavoro === "crea") await passo(c.app, umano(e).slice(0, 200), 0, { stato: "errore", fase: null });
    else await db.from("jarvis_app").update({ lavora: null }).eq("id", c.app);
    await db.from("jarvis_prove").update({ risposta: { errore: "il database non ha salvato la versione nuova", costo: Number(c.costo) } }).eq("id", id);
    EdgeRuntime.waitUntil(isolaLavoro(c.app, c.lavoro === "crea" ? {} : { lavoro: c.lavoro, resta: "non l'ho salvata" }));
  }
}
/// Per l'elenco, riletto ogni 2 secondi: solo i conti e quello che non passa (il resto lo danno «leggi» e «stato»).
const proveCorte = (p: any) => p && ({ ok: p.ok, tot: p.tot, giri: p.giri, secondi: p.secondi, costo: p.costo, ...(p.manca ? { manca: p.manca } : {}), ...(p.motivo ? { motivo: p.motivo } : {}),
  elenco: ((p.elenco ?? []) as Prova[]).filter((e) => !e.ok).slice(0, 4) });
/// L'esito come si legge nell'app e nelle versioni (senza i testi tecnici).
function proveScritte(c: any, g: any, secondi: number, costo: number) {
  return { ok: g?.ok ?? 0, tot: g?.tot ?? 0, giri: (c.giri as any[]).length, secondi: Math.round(secondi), costo: Math.round(costo * 1e4) / 1e4, quando: adessoIso(),
    ...(Array.isArray(c.manca) && c.manca.length ? { manca: c.manca } : {}), ...(c.motivo ? { motivo: c.motivo } : {}),
    elenco: ((g?.elenco ?? []) as Prova[]).map(({ n, ok, detto, parziale }) => ({ n, ok, ...(detto ? { detto } : {}), ...(parziale ? { parziale } : {}) })) };
}
const nonFinita = (p: any) => `Non finita · ${p.ok} su ${p.tot}`;
async function versioneNuova(app: string, codice: string, nota: string, costo: number, prove: unknown): Promise<number> {
  const { data: ult } = await db.from("jarvis_app_versioni").select("numero").eq("app", app).order("numero", { ascending: false }).limit(1);
  const numero = Number((ult as any)?.[0]?.numero ?? 0) + 1;
  const { error } = await db.from("jarvis_app_versioni").insert({ app, numero, codice, nota: nota.slice(0, 200), costo, prove });
  if (error) { console.error("jarvis-app versione", app, error.message); throw new Detto("il database non ha salvato il file"); }
  return numero;
}
async function finisciCrea(a: any, c: any, motivo: string) {
  const g = (c.giri as any[]).find((x) => x.giro === c.migliore_giro) ?? null, codice = String((g ? c.migliore : c.codice) ?? "");
  if (!codice) {                                                       // il file non c'è (la scrittura si è interrotta)
    if (a.stato === "costruzione") { await passo(a.id, "si è interrotta a metà", 0, { stato: "errore", fase: null }); await dilloFine(a, `Non sono riuscito a finire ${a.nome}, Sir. Tocchi Ora per riprovare.`); }
    return;
  }
  const costo = Number(c.costo), prove = proveScritte(c, g, secondiDa(a.inizio ?? c.creata), costo), tutte = !!g && g.ok === g.tot;
  const fase = !g ? "daprovare" : tutte ? "pronta" : "nonfinita";
  const versione = await versioneNuova(a.id, codice, "Prima versione", costo, prove);
  await passo(a.id, !g ? "Da provare" : tutte ? "Pronta" : nonFinita(prove), 100, { stato: tutte ? "pronta" : "parziale", fase, versione, prove, scheda: c.scheda, costo: Number(a.costo || 0) + costo,
    ...(c.dati ? { esempio: c.dati } : {}) });
  if (a.tipo === "PROGRAMMA" && !tutte) await fermaAutomazioni(a.id, `${a.nome} ${g ? "non passa tutte le prove" : "è da provare"}`);
  await dilloFine(a, fraseFine(a.nome, prove, fase, motivo));
}
/// « Quello che mi manca: mail e telefono. Me lo dica e lo metto.» (da cinque cose in su ne dice tre: l'elenco intero sta in PROVE).
function fraseManca(v: unknown): string {
  const m = (Array.isArray(v) ? v : []) as string[];
  return m.length ? ` Quello che mi manca: ${m.length > 4 ? `${m.slice(0, 3).join(", ")} e altre ${m.length - 3} cose` : elenca(m)}. Me lo dica e lo metto.` : "";
}
/// Com'è andata, detto da JARVIS (nella notifica e al telefono).
function fraseFine(nome: string, p: any, fase: string, motivo: string): string {
  const manca = fraseManca(p.manca);
  if (fase === "daprovare") return `${nome} è scritta ma non l'ho provata, Sir: ${motivo || "GitHub è fermo"}. Si apre lo stesso.`;
  if (fase === "pronta") return `Pronta: ${nome}. ${p.tot} prove su ${p.tot}.${manca || " La apro, Sir?"}`;
  const no = ((p.elenco ?? []) as Prova[]).filter((e) => !e.ok);
  return `Non finita: ${nome}. ${proveSu(p)}, non ${no.length === 1 ? "va" : "vanno"} ${no.length > 3 ? `«${no[0].n}», «${no[1].n}» e altre ${no.length - 2}` : elenca(no.map((e) => `«${e.n}»`))}. Si apre lo stesso, Sir.`;
}
const proveSu = (p: any) => `${p.ok} ${p.ok === 1 ? "prova" : "prove"} su ${p.tot}`;
const elenca = (v: string[]) => v.length < 2 ? v.join("") : `${v.slice(0, -1).join(", ")} e ${v[v.length - 1]}`;

async function finisciModifica(a: any, c: any, motivo: string) {
  const g = (c.giri as any[]).find((x) => x.giro === c.migliore_giro) ?? null, costo = Number(c.costo), dati = c.dati, lavoro = c.lavoro as Lavoro;
  const prove = proveScritte(c, g, secondiDa(c.creata), costo), no = g ? daSistemare(g.elenco, c.base) : [], tutte = !!g && g.ok === g.tot, codice = String((g ? c.migliore : c.codice) ?? "");
  const com = (p: any, ok: boolean) => ({ stato: ok ? "pronta" : "parziale", fase: ok ? "pronta" : "nonfinita", passo: ok ? "Pronta" : nonFinita(p), prove: p });
  const riga: any = { lavora: null, aggiornata: adessoIso(), costo: Number(a.costo || 0) + costo, ...(dati ? { esempio: dati } : {}) };
  let risposta: any, frase = "", fine: Fine = { lavoro };
  if (lavoro === "riprova" || (lavoro === "correggi" && g && (c.migliore_giro === 0 || !codice))) {
    if (!g) { risposta = { errore: motivo || "GitHub è fermo", costo }; frase = `Non ho potuto provare ${a.nome}, Sir: ${risposta.errore}.`; fine = { lavoro, resta: `non provata: ${risposta.errore}` }; }
    else {
      Object.assign(riga, com(prove, tutte));
      await db.from("jarvis_app_versioni").update({ prove }).eq("app", a.id).eq("numero", a.versione);
      risposta = { versione: a.versione, prove, fatto: tutte ? "tutte passate" : "", costo };
      frase = tutte ? `${a.nome}: ${prove.tot} prove su ${prove.tot}, Sir.` : fraseFine(a.nome, prove, "nonfinita", motivo);
    }
  } else if (!codice || c.giro < 1) { risposta = { errore: motivo || "il file resta com'era", costo }; frase = `${a.nome} resta com'era, Sir${risposta.errore === "il file resta com'era" ? "" : `: ${risposta.errore}`}.`; fine = { lavoro, resta: "resta com'era" }; }
  else if (lavoro === "correggi" || !no.length) {
    // passata (o migliorata): è la versione nuova. Se GitHub era fermo entra lo stesso, ma «da provare»
    const sistemate = lavoro === "correggi" && g ? (((c.giri as any[])[0]?.elenco ?? []) as Prova[]).filter((e) => !e.ok && (g.elenco as Prova[]).some((x) => x.n === e.n && x.ok)).map((e) => e.n) : [];
    const nota = lavoro === "correggi" ? `Corretta: ${sistemate.join(", ")}` : String(c.richiesta ?? "");
    const versione = await versioneNuova(a.id, codice, nota, costo, prove);
    Object.assign(riga, { versione, scheda: c.scheda }, g ? com(prove, tutte) : { stato: "parziale", fase: "daprovare", passo: "Da provare", prove });
    risposta = { versione, prove, fatto: String(lavoro === "correggi" ? `sistemato ${elenca(sistemate.map((x) => `«${x}»`))}` : c.fatto || "fatto"), costo };
    const nuove = lavoro === "correggi" ? ((prove.manca ?? []) as string[]).filter((x) => !((a.prove?.manca ?? []) as string[]).includes(x)) : [];   // un dato finto tolto: adesso serve quello vero
    frase = !g ? `${a.nome} è cambiata ma non l'ho provata, Sir: ${motivo || "GitHub è fermo"}.` : `${a.nome}: ${risposta.fatto}. ${proveSu(prove)}.${fraseManca(nuove) || " La apro, Sir?"}`;
  } else {
    // rompe qualcosa che prima andava: resta la versione di prima; quella nuova si tiene fra le VERSIONI, non in uso
    const numero = await versioneNuova(a.id, codice, String(c.richiesta ?? ""), costo, prove);
    risposta = { errore: `la modifica rompe ${elenca(no.slice(0, 2).map((e) => `«${e.n}»`))}: resta la versione di prima`, provata: numero, prove, costo };
    frase = `${a.nome}: ${risposta.errore}, Sir.`; fine = { lavoro, resta: "resta la versione di prima", prove };
  }
  const { error } = await db.from("jarvis_app").update(riga).eq("id", a.id);
  if (error) throw new Detto("il database non ha salvato la versione nuova");
  await db.from("jarvis_prove").update({ risposta: { ...risposta, ...(frase ? { frase } : {}) } }).eq("id", c.id);
  if (frase) await dilloFine(a, frase, { modifica: true, fine });
}
/// Un'app che non passa le prove non fa partire automazioni: si spengono e la riga dice perché.
async function fermaAutomazioni(app: string, perche: string) {
  const { data } = await db.from("jarvis_automazioni").select("id").contains("passi", [{ app }]).eq("accesa", true);
  for (const x of (data ?? []) as any[]) await db.from("jarvis_automazioni").update({ accesa: false, esito: `spenta: ${perche}`.slice(0, 300) }).eq("id", x.id);
}

// ── l'andamento detto a lui: una notifica sola che si aggiorna, e la telefonata a lavoro finito ──
/// Sta guardando il Workshop? (l'app rilegge l'elenco o lo stato mentre JARVIS lavora): allora vede da sé, niente notifiche né telefonate.
/// Lui sta guardando il lavoro (la sezione davanti si rilegge ogni 2 secondi); `su` falso: è uscito (azione «guarda»), da qui in poi JARVIS
/// chiama o avvisa.
async function segnaGuarda(su = true) { await db.from("jarvis_cache").upsert({ chiave: "workshop_visto", valore: { quando: su ? Date.now() : 0 }, aggiornato: adessoIso() }); }
async function staGuardando(): Promise<boolean> {
  const { data } = await db.from("jarvis_cache").select("valore").eq("chiave", "workshop_visto").maybeSingle();
  return Date.now() - Number((data as any)?.valore?.quando ?? 0) < 7000;
}
/// La notifica di un progetto: sempre la stessa (si aggiorna al suo posto). `fine`: suona e, toccata, apre il progetto.
async function notificaLavoro(id: string, testo: string, fine: boolean): Promise<number> {
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return 0;
  const { data } = await db.from("jarvis_dispositivi").select("token");
  const corpo = { aps: { alert: { title: "JARVIS", body: testo.slice(0, 1000) }, "thread-id": "workshop", ...(fine ? { sound: "default", "interruption-level": "active" } : { "interruption-level": "passive" }) },
    jarvis_azione: "app", jarvis_app: id, jarvis_testo: testo.slice(0, 1000) };
  const testa = { "apns-collapse-id": `ws-${id}`.slice(0, 64), ...(fine ? {} : { "apns-priority": "5" }) };
  let inviate = 0;
  for (const t of (data ?? []).map((d: any) => String(d.token))) {
    let e = await push("https://api.push.apple.com", jwt, t, corpo, testa);
    if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, t, corpo, testa);
    if (e.ok) inviate++;
  }
  return inviate;
}
/// Un passo avanti, in silenzio (se le notifiche sono accese e lui non sta guardando).
async function andamento(id: string, testo: string) {
  try {
    if (!(await vociCh()).workshop_avvisi || await staGuardando()) return;
    const { data: a } = await db.from("jarvis_app").select("nome, avvisa_alle, isola").eq("id", id).maybeSingle();
    if (!a || (a as any).avvisa_alle || (a as any).isola) return;       // quelle della notte si dicono alle 7; con l'isola accesa lo mostra lei
    await notificaLavoro(id, `${(a as any).nome} · ${testo}`, false);
  } catch (e) { console.error("jarvis-app andamento", id, e); }
}
// L'ISOLA (Dynamic Island e schermata bloccata): l'app la accende quando un lavoro parte dall'iPhone e manda qui il suo gettone (azione
// «isola»). Ogni passo la aggiorna, anche ad app chiusa; alla fine dice com'è andata e dopo una ventina di secondi sparisce.
const STRADE: Record<string, string[]> = { crea: ["capisco", "progetto", "codice", "prova", "pronta"], modifica: ["capisco", "codice", "prova", "pronta"], correggi: ["prova", "codice", "pronta"], riprova: ["prova", "pronta"] };
/// I passi di un lavoro, uguali ovunque (sezione, foglio, isola, orologio, mockup): fatto «ok», acceso «fa», con prove non passate «no».
/// «ferma»: il lavoro è finito senza cambiare niente (la modifica rompeva qualcosa, GitHub non è partito).
function passiLavoro(cosa: string, fase: string, passo: string, p: any): { t: string; s: string }[] {
  const strada = STRADE[cosa] ?? STRADE.crea, male = !!p?.tot && p.ok < p.tot, chiuso = ["nonfinita", "daprovare", "ferma"].includes(fase), prima = strada.indexOf("prova");
  const k = chiuso || fase === "pronta" ? -1 : strada.indexOf(fase === "correggo" ? "codice" : passo === "Progetto" ? "progetto" : fase);
  const fatto = (n: string, i: number) => fase === "pronta" || (chiuso ? i < prima || (n === "codice" && fase !== "ferma") : i < k || (n === "codice" && cosa === "correggi" && !!p?.tot));       // CORREGGI: prova, corregge, riprova
  return strada.map((n, i) => ({ t: n === "codice" && fase === "correggo" ? "CORREGGO" : n === "prova" && male ? `${p.ok} SU ${p.tot}` : n.toUpperCase(),
    s: i === k ? "fa" : n === "prova" && male ? "no" : fatto(n, i) ? "ok" : "" }));
}
/// Come finisce un lavoro: quale era e, se non ha cambiato niente, perché (`resta`, coi risultati del tentativo).
type Fine = { lavoro?: string; resta?: string; prove?: any };
function contenutoIsola(a: any, fine?: Fine): Record<string, unknown> {
  const l = fine ? null : a.lavora, cosa = String(fine?.lavoro ?? l?.cosa ?? "crea"), p = fine?.resta ? fine.prove : l ? l.prove : a.prove, male = !!p?.tot && p.ok < p.tot;
  const errore = a.stato === "errore", fase = fine?.resta ? "ferma" : String((l ?? a).fase ?? ""), passo = String((l ?? a).passo ?? ""), no = ((p?.elenco ?? []) as Prova[]).find((e) => !e.ok)?.n ?? "";
  const [parola, riga] = errore ? ["ERRORE", "non è riuscita"] : fase === "ferma" ? ["COM'ERA", fine?.resta ?? ""] : fase === "daprovare" ? ["DA PROVARE", "scritta, non provata"]
    : fase === "nonfinita" ? [`${p?.ok} SU ${p?.tot}`, "non finita, si apre lo stesso"] : fase === "pronta" ? ["PRONTA", p?.tot ? proveSu(p) : "pronta"]
    : fase === "correggo" ? ["CORREGGO", `${proveSu(p ?? {})}, sistemo «${no}»`] : fase === "prova" ? ["PROVA", male ? `${proveSu(p)}, la riprovo` : "la provo davvero"]
    : fase === "codice" ? ["CODICE", "scrivo il codice"] : passo === "Progetto" ? ["PROGETTO", "preparo le prove"] : ["CAPISCO", "leggo la richiesta"];
  return { tipo: "workshop", riga: `${a.nome} · ${riga}`.slice(0, 160), fase: parola, segno: a.tipo, male: errore || ["ferma", "nonfinita", "daprovare"].includes(fase), passi: errore ? [] : passiLavoro(cosa, fase, passo, p) };
}
const NASCOSTA = "nascosta";                                            // l'ha nascosta lui: niente isola né notifiche d'andamento, solo la fine
async function isolaLavoro(id: string, fine?: Fine) {
  try {
    const leggi = async () => (await db.from("jarvis_app").select("nome, tipo, stato, fase, passo, prove, lavora, isola").eq("id", id).maybeSingle()).data as any, a = await leggi();
    if (!a?.isola) return;
    const dimentica = () => db.from("jarvis_app").update({ isola: null }).eq("id", id).eq("isola", a.isola);
    if (a.isola === NASCOSTA) { if (fine) await dimentica(); return; }
    const jwt = await jwtApple(), bundle = Deno.env.get("JARVIS_BUNDLE_ID");
    if (!jwt || !bundle) return;
    const contenuto = contenutoIsola(a, fine), manda = async (evento: "update" | "end") => {
      const ora = Math.floor(Date.now() / 1000), corpo = { aps: { timestamp: ora, event: evento, "content-state": contenuto, ...(evento === "end" ? { "dismissal-date": ora + 60 } : { "stale-date": ora + 480 }) } };
      // i passi veloci dell'inizio con priorità bassa (non consumano il conto che iOS tiene); prove, correzioni e fine subito
      const testa = { "apns-topic": `${bundle}.push-type.liveactivity`, "apns-push-type": "liveactivity", "apns-priority": fine || /PROVA|CORREGGO/.test(String(contenuto.fase)) ? "10" : "5" };
      let e = await push("https://api.push.apple.com", jwt, a.isola, corpo, testa);
      if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, a.isola, corpo, testa);
      return e;
    };
    const e = await manda("update");
    if (!e.ok && /BadDeviceToken|Unregistered|ExpiredToken/.test(e.motivo)) { await dimentica(); return; }
    if (!fine) return;
    await pausa(20_000);
    const q = await leggi();                                             // nel frattempo l'ha rilanciata (CORREGGI, PROVA): l'isola serve ancora
    if (!q || q.isola !== a.isola || q.stato === "costruzione" || inLavoro(q)) return;
    await manda("end"); await dimentica();
  } catch (e) { console.error("jarvis-app isola", id, e); }
}
/// La stessa frase detta al telefono: «Sir» una volta sola, in cima.
function aVoce(testo: string, nome: string): string {
  const t = testo.replace(/ La apro, Sir\?$/, "").replace(/,? Sir\b/g, "").replace(/^Pronta: (.+?)\. /, "$1 è pronta: ").replace(/^Non finita: (.+?)\. /, "$1 non è finita: ");
  return `Sir, ${nome && t.startsWith(nome) ? t : t.charAt(0).toLowerCase() + t.slice(1)}`;
}
/// Finito: la telefonata (se accesa), se no la notifica; niente se sta guardando. A qualsiasi ora: il lavoro l'ha lanciato lui pochi minuti
/// prima. Solo le costruzioni della notte (STANOTTE) aspettano le 7.
async function dilloFine(a: any, testo: string, o: { modifica?: boolean; fine?: Fine } = {}) {
  EdgeRuntime.waitUntil(isolaLavoro(a.id, o.fine ?? {}));
  try {
    if (!o.modifica && a.avvisa_alle && Date.parse(a.avvisa_alle) > Date.now()) return;     // lo dice il giro delle 7
    if (!o.modifica && a.avvisa_alle) await db.from("jarvis_app").update({ avvisa_alle: null }).eq("id", a.id);
    if (await staGuardando()) return;
    const voci = await vociCh();
    if (voci.workshop) {
      const c = await chiamaCh("workshop", aVoce(testo, a.nome), { titolo: "JARVIS", testo, azione: "app", extra: { jarvis_app: a.id } });
      if (c.chiamate > 0) return;
    }
    if (voci.workshop_avvisi) await notificaLavoro(a.id, testo, true);
  } catch (e) { console.error("jarvis-app dilloFine", a.id, e); }
}

/// Il giro del minuto: le corse ferme e quello che ha finito di notte (alle 7, una notifica sola).
async function giroLaboratorio(adesso: Date) {
  const { data } = await db.from("jarvis_prove").select("id, app, lavoro, giro, provato, vista, creata").eq("stato", "aperta").lt("vista", new Date(adesso.getTime() - 80_000).toISOString()).limit(20);
  let chiuse = 0;
  for (const c of (data ?? []) as any[]) {
    const fermo = secondiDa(c.vista), limite = c.giro < 0 ? 420 : c.provato < c.giro ? 85 : 260;     // si scrive il file · si aspetta la macchina · si corregge
    if (fermo < limite) continue;
    await chiudiCorsa(c.id, c.giro < 0 ? "si è interrotta a metà" : c.provato < c.giro ? "GitHub non risponde" : "la correzione si è interrotta"); chiuse++;
  }
  await db.from("jarvis_app").update({ lavora: null }).lt("lavora->>dal", new Date(adesso.getTime() - 480_000).toISOString());   // una modifica rimasta a metà
  // un'isola rimasta accesa a lavoro finito (la funzione si è spenta prima di chiuderla): si chiude adesso
  const { data: isole } = await db.from("jarvis_app").select("id, stato, lavora").not("isola", "is", null).lt("aggiornata", new Date(adesso.getTime() - 75_000).toISOString()).limit(10);
  for (const x of (isole ?? []) as any[]) if (x.stato !== "costruzione" && !x.lavora) EdgeRuntime.waitUntil(isolaLavoro(x.id, {}));
  const { data: notte } = await db.from("jarvis_app").select("id, nome, stato, prove").lte("avvisa_alle", adesso.toISOString()).in("stato", ["pronta", "parziale", "errore"]).order("creata");
  const v = (notte ?? []) as any[];
  if (v.length) {
    await db.from("jarvis_app").update({ avvisa_alle: null }).in("id", v.map((x) => x.id));
    if (!(await vociCh()).workshop_avvisi) return { chiuse, notte: v.length };
    const com = (x: any) => x.stato === "errore" ? `${x.nome} (non riuscita)` : x.stato === "pronta" ? `${x.nome} (${x.prove?.tot ? `${x.prove.tot} prove su ${x.prove.tot}` : "pronta"})` : `${x.nome} (${x.prove?.tot ? `non finita, ${x.prove.ok} su ${x.prove.tot}` : "da provare"})`;
    const testo = `Il lavoro di stanotte, Sir: ${elenca(v.map(com))}.`;
    if (v.length === 1) await notificaLavoro(v[0].id, testo, true); else await avvisa(testo, "");
  }
  return { chiuse, notte: v.length };
}

/// Aspetta la fine di una corsa (la risposta di una modifica all'app che la chiede e aspetta).
async function aspettaCorsa(id: string, ms: number): Promise<any> {
  for (const fine = Date.now() + ms; Date.now() < fine;) {
    const { data: c } = await db.from("jarvis_prove").select("stato, risposta").eq("id", id).maybeSingle();
    if (!c) return null;
    if ((c as any).stato === "finita" && ((c as any).risposta?.versione || (c as any).risposta?.errore)) return (c as any).risposta;
    await pausa(1000);
  }
  return null;
}

// ── OBIETTIVI (21 dic, il signore: «mi piace come sezione, producila»; mockup MARK XV, sezione Obiettivi con l'icona in alto) ──
// Le ricerche che JARVIS porta avanti da solo nel tempo. Un obiettivo: cosa cercare, la regola (un numero sotto o sopra, in euro o
// in giorni, più le condizioni in parole) e l'orario (regolaDi, come le automazioni). Il giro: il modello veloce cerca sul web (al
// massimo 4 ricerche) e risponde con la lista di quello che ha trovato; qui si confronta coi giri prima (il link, se no nome e
// valore), si applica la regola e si avvisa SOLO se c'è una buona nuova. Circa 0,05 $ a giro. Tabella jarvis_obiettivi
// (supabase/sql/2026-12-21-obiettivi.sql); la sveglia è quella delle automazioni (giro).
//   { azione: "obi_elenco" } → { obiettivi, mese }                                        gratis
//   { azione: "obi_capisci", descrizione } → { proposta, detta, giro, mese, costo }       ~0,001 $ (il modello veloce capisce la frase)
//   { azione: "obi_crea", proposta } → { obiettivo }   e il primo giro subito, in sottofondo (~0,05 $)
//   { azione: "obi_cerca", id } → { obiettivo }        un giro adesso, in sottofondo (~0,05 $)
//   { azione: "obi_accendi", id, accesa } · { azione: "obi_elimina", id } · { azione: "obi_voce", id, indice, via?, vista? }   gratis
//   { azione: "obi_modifica", id, testo } → { obiettivo, fatto, costo }                   ~0,001 $
const GIRO_OBI = 0.05, RICERCHE_OBI = 4, PREZZO_RICERCA = 0.01, MAX_VOCI_OBI = 30, MAX_LOG_OBI = 30;
const euroObi = (v: number) => `${Math.round(v).toLocaleString("it-IT")} €`;
const numObi = (o: any, v: number) => o.unita === "€" ? euroObi(v) : o.unita === "giorni" ? `${v} ${v === 1 ? "giorno" : "giorni"}` : String(v);
const dentroSoglia = (o: any, v: any) => o.soglia == null || v.v == null || (o.meglio === "sopra" ? v.v >= Number(o.soglia) : v.v <= Number(o.soglia));
const buonaObi = (o: any, v: any) => !v.no && !v.via && dentroSoglia(o, v);
const lottiObi = (o: any) => /\blott/i.test(String(o.cerca));
const alMeseObi = (r: Regola) => Math.round(GIRO_OBI * volteAlMese(r) * 100) / 100;
const dollariObi = (v: number) => `${v.toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 })} $`;
/// La condizione detta da JARVIS («il prezzo è sotto 250 €», «mancano almeno 10 giorni»).
function condizioneObi(o: any): string {
  const altre = ((o.regole ?? []) as string[]).map((r) => r.toLowerCase());
  const s = o.soglia == null ? "" : o.unita === "€" ? `il prezzo è ${o.meglio === "sopra" ? "sopra" : "sotto"} ${euroObi(Number(o.soglia))}${lottiObi(o) ? " l'uno" : ""}`
    : o.unita === "giorni" ? `mancano almeno ${numObi(o, Number(o.soglia))}` : `il valore è ${o.meglio} ${o.soglia}`;
  const tutte = [s, ...altre].filter(Boolean);
  return tutte.length ? tutte.join(", ") : "trovo qualcosa di nuovo";
}
/// MODIFICA: la frase cambia l'orario solo se dopo «ogni», «tutti i», «tutte le» c'è un tempo (22 dic, debug: «cerca tutte le aste» e
/// «sotto 300 € ogni pezzo» lo riportavano a ogni giorno alle 9).
const cambiaOrarioObi = (t: string) => /\b(ogni|tutti\s+i|tutte\s+le)\s+(or[ae]\b|giorn|mattin|pomerigg|ser[ae]\b|nott|settiman|mes[ei]\b|luned|marted|mercoled|gioved|venerd|sabat|domenic)|\bdal?\s+(luned|marted|mercoled|gioved|venerd|sabat|domenic)|giorn[oi]\s+feriali|ogni\s+\d+\s+ore\b/i.test(t);
/// I campi di un obiettivo puliti (quello che arriva dal modello o dall'iPhone non si prende così com'è).
function puliziaObi(x: any) {
  const unita = x?.unita === "€" || x?.unita === "giorni" ? x.unita : "";
  const soglia = x?.soglia === null || x?.soglia === undefined || x?.soglia === "" || !Number.isFinite(Number(x?.soglia)) ? null : Math.abs(Number(x.soglia));
  return {
    nome: maiuscola(String(x?.nome ?? "").replace(/\s+/g, " ").trim().slice(0, 40)),
    cerca: String(x?.cerca ?? "").replace(/\s+/g, " ").trim().slice(0, 200),
    soglia: unita ? soglia : null,
    meglio: x?.meglio === "sopra" ? "sopra" : unita === "giorni" ? "sopra" : "sotto",
    unita,
    regole: (Array.isArray(x?.regole) ? x.regole : []).map((r: unknown) => maiuscola(String(r).trim().slice(0, 60))).filter(Boolean).slice(0, 5),
  };
}
const SISTEMA_CAPISCI_OBI = `Trasformi la frase di Alessandro in un obiettivo: una ricerca sul web che JARVIS ripete da solo nel tempo e che lo avvisa solo quando trova qualcosa di buono.
Rispondi SOLO con JSON: {"nome":"una o due parole chiare sul soggetto","cerca":"cosa cercare sul web, poche parole precise","soglia":numero o null,"meglio":"sotto" o "sopra","unita":"€" o "giorni" o "","regole":["altre condizioni brevi che ha detto, es. Da 5 pezzi"]}.
Un prezzo va con unita "€" (meglio "sotto" se vuole spendere meno di quella cifra, "sopra" se vuole vendere sopra); per i lotti il prezzo è al pezzo. I giorni prima di una scadenza vanno con unita "giorni" e meglio "sopra" (almeno N giorni). Senza un numero: soglia null e unita "".
Non mettere l'orario (lo legge il sistema) e non inventare condizioni che non ha detto.`;

async function capisciObi(descrizione: string): Promise<{ proposta: any; detta: string; giro: number; mese: number; costo: number } | { errore: string; stato: number; costo?: number }> {
  const no = nonSo(descrizione);
  if (no) return { errore: no, stato: 422 };
  const inizio = Date.now();
  const { d, testo } = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: 400, thinking: { type: "disabled" }, system: SISTEMA_CAPISCI_OBI,
    messages: [{ role: "user", content: descrizione }] }, 45_000);
  await segnaConsumo(MODELLO_RAPIDO, "obiettivo_capisci", d.usage, inizio, { descrizione: descrizione.slice(0, 200) });
  const costo = costoDi(d.usage, MODELLO_RAPIDO);
  let r: any = null;
  try { const a = testo.indexOf("{"), b = testo.lastIndexOf("}"); r = JSON.parse(testo.slice(a, b + 1)); } catch { /* sotto */ }
  const p = puliziaObi(r);
  if (!p.cerca) return { errore: "Non ho capito cosa cercare, Sir: me lo descriva con altre parole.", stato: 422, costo };
  if (!p.nome) p.nome = maiuscola(p.cerca.split(" ").slice(0, 2).join(" "));
  const o = regolaDi(descrizione), giro = GIRO_OBI, mese = alMeseObi(o.regola);
  const proposta = { ...p, descrizione: descrizione.slice(0, MAX_DESCRIZIONE), frase: o.detta, orario: o.orario, regola: o.regola };
  const detta = `Capito, Sir: ${o.detta} cerco ${p.cerca} e La avviso solo se ${condizioneObi(proposta)}. Circa ${dollariObi(giro)} a giro, ${dollariObi(mese)} al mese.`;
  return { proposta, detta, giro, mese, costo };
}

/// La notifica di una buona nuova: toccata, JARVIS la legge (le build nuove aprono anche la pagina dell'obiettivo: jarvis_obiettivo).
async function avvisaObi(testo: string, id: number) {
  // 16.0 (35): con «Buone nuove degli Obiettivi» accesa in Impostazioni › CHIAMATE, JARVIS chiama («Sir, Lotti Mac: …»); se non parte, la
  // notifica di sempre (qui sotto). Se squilla e non risponde, la notifica la mette l'iPhone (la stessa, con la pagina dell'obiettivo)
  const c = await chiamaCh("obiettivi", `Sir, ${testo.replace(/,?\s*Sir\.\s*$/, "")}.`,
    { titolo: "JARVIS", testo, azione: "leggi", extra: { jarvis_obiettivo: id } }).catch((e) => { console.error("jarvis-app chiamata obiettivo", e); return { chiamate: 0 }; });
  if (c.chiamate > 0) return c.chiamate;
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return 0;
  const { data } = await db.from("jarvis_dispositivi").select("token");
  const corpo = { aps: { alert: { title: "JARVIS", body: testo }, sound: "default" }, jarvis_azione: "leggi", jarvis_testo: testo, jarvis_obiettivo: id };
  let inviate = 0;
  for (const t of (data ?? []).map((d: any) => String(d.token))) {
    let e = await push("https://api.push.apple.com", jwt, t, corpo);
    if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, t, corpo);
    if (e.ok) inviate++;
  }
  return inviate;
}
/// Una voce trovata, pulita: n, v (numero o null), no (perché non va, o null), r (righe), url.
function vocePulita(x: any, o: any) {
  const v = x?.v === null || x?.v === undefined || x?.v === "" || !Number.isFinite(Number(x?.v)) ? null : Number(x.v);
  const r = (Array.isArray(x?.r) ? x.r : []).filter((q: unknown) => Array.isArray(q) && q.length >= 2).slice(0, 6)
    .map((q: unknown[]) => [String(q[0]).slice(0, 20), String(q[1]).slice(0, 60)]);
  const url = typeof x?.url === "string" && /^https?:\/\//.test(x.url) ? x.url.slice(0, 400) : "";
  const host = (() => { try { return url ? new URL(url).host.replace(/^www\./, "") : ""; } catch { return ""; } })();
  if (host && !r.some((q: string[]) => q[0] === "Fonte")) r.push(["Fonte", host]);
  return { n: String(x?.n ?? "").replace(/\s+/g, " ").trim().slice(0, 80), v: o.unita ? v : null, no: x?.no ? String(x.no).trim().slice(0, 60) : null, r, url };
}
const chiaveVoce = (v: any) => v.url ? v.url.replace(/[?#].*$/, "").replace(/\/+$/, "").toLowerCase() : `${String(v.n).toLowerCase()}|${v.v ?? ""}`;

/// Un giro di un obiettivo: la ricerca, il confronto, la regola, l'avviso. Scrive voci, registro, esito e costo nella riga.
async function giroObi(o: any): Promise<{ esito: string; costo: number }> {
  const inizio = Date.now(), adesso = new Date();
  const p = partiRoma(adesso), oggi = `${GIORNI_L[p.dow]} ${p.d} ${MESI_B[p.mo - 1]} ${p.y}`;
  const valore = o.unita === "€" ? `"v": il prezzo in euro, solo il numero${lottiObi(o) ? " (al pezzo: il totale diviso i pezzi)" : ""}`
    : o.unita === "giorni" ? `"v": i giorni che mancano alla scadenza (oggi è ${oggi}), solo il numero` : `"v": null`;
  const sistema = `Sei JARVIS e cerchi sul web per Alessandro. Obiettivo «${o.nome}»: ${o.cerca}. Le sue condizioni: ${condizioneObi(o)}. Oggi è ${oggi}.
Fai al massimo ${RICERCHE_OBI} ricerche mirate (in italiano e, se serve, in inglese) su siti che vendono o pubblicano davvero: aste, annunci, bandi, negozi.
Rispondi SOLO con un array JSON (al massimo 8 voci), una per ogni cosa trovata che corrisponde a «${o.cerca}», anche se non rispetta le condizioni:
[{"n":"nome breve con la quantità se c'è (es. 12 MacBook Air M2)",${valore},"no":"perché non va per le condizioni in parole (es. Intel, non chip M), se no null","r":[["Offerta","2.904 €"],["Scade","ven 26 dic"]],"url":"il link della pagina"}]
Solo cose viste nei risultati, coi numeri dei risultati: niente inventato. Se non trovi niente: [].`;
  const messaggi: any[] = [{ role: "user", content: `Cerca adesso: ${o.cerca}` }];
  const uso = { input_tokens: 0, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, output_tokens: 0 };
  let ricerche = 0, finale: any = null;
  for (let k = 0; k < 3; k++) {                        // «pause_turn»: le ricerche lunghe si riprendono (come il giro delle novità)
    const { d } = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: 3000, system: sistema, messages: messaggi,
      tools: [{ type: "web_search_20250305", name: "web_search", max_uses: RICERCHE_OBI,
        user_location: { type: "approximate", city: "Milano", country: "IT", timezone: "Europe/Rome" } }] }, 110_000);
    const u = d.usage ?? {};
    uso.input_tokens += u.input_tokens ?? 0; uso.cache_read_input_tokens += u.cache_read_input_tokens ?? 0;
    uso.cache_creation_input_tokens += u.cache_creation_input_tokens ?? 0; uso.output_tokens += u.output_tokens ?? 0;
    ricerche += u.server_tool_use?.web_search_requests ?? 0; finale = d;
    if (d.stop_reason !== "pause_turn" || ricerche >= RICERCHE_OBI) break;
    messaggi.push({ role: "assistant", content: d.content });
  }
  const costo = costoDi(uso, MODELLO_RAPIDO) + ricerche * PREZZO_RICERCA;
  await segnaConsumo(MODELLO_RAPIDO, "obiettivo_giro", uso, inizio, { obiettivo: o.id, nome: o.nome, ricerche });
  const out = ((finale?.content ?? []) as any[]).filter((b) => b.type === "text").map((b) => b.text).join("").trim();
  let trovate: any[] = [];
  const a = out.indexOf("["), b = out.lastIndexOf("]");
  if (a >= 0 && b > a) { try { const x = JSON.parse(out.slice(a, b + 1)); if (Array.isArray(x)) trovate = x; } catch { /* risposta non leggibile: niente */ } }
  trovate = trovate.slice(0, 8).map((x) => vocePulita(x, o)).filter((v) => v.n);
  // 22 dic (debug): il giro dura circa un minuto: la riga si rilegge adesso, così quello che lui ha scartato, visto o cambiato intanto
  // resta, e un obiettivo eliminato durante il giro non lo avvisa
  const { data: fresca, error: nonLetta } = await db.from("jarvis_obiettivi").select(COLONNE_OBI).eq("id", o.id).maybeSingle();
  if (!fresca && !nonLetta) return { esito: "eliminato", costo };
  if (fresca) o = fresca;
  // il confronto coi giri prima: «nuova» vale fino al giro dopo
  const prima = ((o.voci ?? []) as any[]).map((v) => ({ ...v, nuova: false }));
  const viste = new Set(prima.map(chiaveVoce)), q = adesso.toISOString();
  const nuove = trovate.filter((v) => !viste.has(chiaveVoce(v))).map((v) => ({ ...v, nuova: true, quando: q }));
  const voci = [...nuove, ...prima].slice(0, MAX_VOCI_OBI), buone = nuove.filter((v) => buonaObi(o, v));
  const log = [{ q, b: buone.length, t: trovate.length, c: Math.round(costo * 10000) / 10000 }, ...((o.log ?? []) as any[])].slice(0, MAX_LOG_OBI);
  const esito = buone.length ? `${buone.length} ${buone.length === 1 ? "buona nuova" : "buone nuove"}` : trovate.length ? "niente di buono" : "niente trovato";
  await db.from("jarvis_obiettivi").update({ voci, log, esito, gira: false, costo: Number(o.costo || 0) + costo }).eq("id", o.id);
  if (buone.length) {
    const x = buone[0], altre = buone.length - 1;
    await avvisaObi(`${o.nome}: ${x.n}${x.v != null && o.soglia != null ? `, ${numObi(o, x.v)}${lottiObi(o) ? " l'uno" : ""}` : ""}${altre ? ` (e ${altre} ${altre === 1 ? "altra" : "altre"})` : ""}, Sir.`, Number(o.id));
  }
  return { esito, costo };
}
/// Un giro in sottofondo (CERCA, il primo giro dopo AVVIA, la sveglia): «gira» acceso durante, spento anche se qualcosa va storto.
async function giroObiSicuro(o: any) {
  try { return await giroObi(o); } catch (x) {
    console.error("jarvis-app obiettivo", o.id, x);
    const u = umano(x, "la ricerca", "");
    await db.from("jarvis_obiettivi").update({ gira: false, esito: u ? `non è andato: ${u}` : "non è andato" }).eq("id", o.id);
    return { esito: "errore", costo: 0 };
  }
}
/// La sveglia: gli obiettivi arrivati all'ora (al massimo 2 per minuto, ognuno in sottofondo) e quelli fermi da 10 minuti.
async function giroObiettivi(adesso: Date) {
  await db.from("jarvis_obiettivi").update({ gira: false }).eq("gira", true).lt("ultima", new Date(adesso.getTime() - 10 * 60_000).toISOString());
  const { data } = await db.from("jarvis_obiettivi").select("*").eq("accesa", true).eq("gira", false).lte("prossima", adesso.toISOString()).order("prossima").limit(2);
  let fatti = 0;
  for (const o of (data ?? []) as any[]) {
    const r: Regola = o.regola ?? regolaDi(o.frase).regola;
    const { data: presa } = await db.from("jarvis_obiettivi").update({ prossima: prossimaDa(r, adesso).toISOString(), ultima: adesso.toISOString(),
      giri: Number(o.giri || 0) + 1, gira: true }).eq("id", o.id).eq("prossima", o.prossima).select("id");
    if (!presa?.length) continue;
    EdgeRuntime.waitUntil(giroObiSicuro(o)); fatti++;   // in sottofondo: la sveglia non aspetta la ricerca
  }
  return fatti;
}
const COLONNE_OBI = "id, nome, descrizione, cerca, soglia, meglio, unita, regole, frase, orario, regola, accesa, gira, prossima, ultima, giri, costo, voci, log, esito, creata";
/// L'obiettivo per l'iPhone: la riga con «quando» (la prossima detta) e «mese» (la stima al mese).
const perIPhoneObi = (o: any) => o && ({ ...o, quando: o.accesa && o.prossima ? quandoRoma(new Date(o.prossima), o.regola ?? regolaDi(o.frase).regola) : "",
  mese: alMeseObi(o.regola ?? regolaDi(o.frase).regola) });

async function serviObiettivi(azione: string, corpo: any): Promise<Response | null> {
  if (azione === "obi_elenco") {
    const { data, error } = await db.from("jarvis_obiettivi").select(COLONNE_OBI).order("creata", { ascending: false }).limit(100);
    if (error) { console.error("jarvis-app obi_elenco", error.message); return json({ errore: "il database non risponde" }, 500); }
    const mese = giornoRoma().slice(0, 7);
    const spesa = ((data ?? []) as any[]).reduce((s, o) => s + ((o.log ?? []) as any[]).filter((g) => giornoRoma(new Date(g.q)).slice(0, 7) === mese).reduce((t, g) => t + Number(g.c || 0), 0), 0);
    return json({ obiettivi: ((data ?? []) as any[]).map(perIPhoneObi), mese: Math.round(spesa * 100) / 100 });
  }
  if (azione === "obi_capisci") {
    const descrizione = String(corpo?.descrizione ?? "").trim().slice(0, MAX_DESCRIZIONE);
    if (!descrizione) return json({ errore: "manca la descrizione" }, 400);
    const r = await capisciObi(descrizione);
    if ("errore" in r) return json({ errore: r.errore, frase: r.errore, costo: r.costo ?? 0 }, r.stato);
    return json(r);
  }
  if (azione === "obi_crea") {
    const p = puliziaObi(corpo?.proposta), frase = String(corpo?.proposta?.frase ?? "ogni giorno alle 9").slice(0, 200);
    if (!p.cerca) return json({ errore: "manca cosa cercare" }, 400);
    const o = regolaDi(frase), adesso = new Date();
    const { data, error } = await db.from("jarvis_obiettivi").insert({ ...p, nome: p.nome || maiuscola(p.cerca.split(" ").slice(0, 2).join(" ")),
      descrizione: String(corpo?.proposta?.descrizione ?? "").slice(0, MAX_DESCRIZIONE), frase: o.detta, orario: o.orario, regola: o.regola,
      accesa: true, gira: true, prossima: prossimaDa(o.regola, adesso).toISOString(), ultima: adesso.toISOString(), giri: 1 }).select(COLONNE_OBI).single();
    if (error) { console.error("jarvis-app obi_crea", error.message); return json({ errore: "il database non ha salvato l'obiettivo" }, 500); }
    EdgeRuntime.waitUntil(giroObiSicuro(data));        // il primo giro subito (come il mockup: «Parto, Sir: il primo giro lo faccio adesso»)
    return json({ obiettivo: perIPhoneObi(data) });
  }
  if (azione === "obi_cerca") {
    const { data: o } = await db.from("jarvis_obiettivi").select(COLONNE_OBI).eq("id", Number(corpo?.id)).maybeSingle();
    if (!o) return json({ errore: "obiettivo non trovato" }, 404);
    if ((o as any).gira) return json({ obiettivo: perIPhoneObi(o) });   // già in giro: niente doppio costo
    const { data } = await db.from("jarvis_obiettivi").update({ gira: true, ultima: new Date().toISOString(), giri: Number((o as any).giri || 0) + 1 })
      .eq("id", (o as any).id).eq("gira", false).select(COLONNE_OBI).single();
    if (data) EdgeRuntime.waitUntil(giroObiSicuro(data));
    return json({ obiettivo: perIPhoneObi(data ?? o) });
  }
  if (azione === "obi_accendi") {
    const id = Number(corpo?.id), accesa = corpo?.accesa === true;
    const { data: o } = await db.from("jarvis_obiettivi").select("id, frase, regola").eq("id", id).maybeSingle();
    if (!o) return json({ errore: "obiettivo non trovato" }, 404);
    const r: Regola = (o as any).regola ?? regolaDi(String((o as any).frase)).regola;
    const { data, error } = await db.from("jarvis_obiettivi").update({ accesa, ...(accesa ? { prossima: prossimaDa(r).toISOString() } : {}) }).eq("id", id).select(COLONNE_OBI).single();
    if (error) { console.error("jarvis-app obi_accendi", error.message); return json({ errore: "il database non l'ha cambiato" }, 500); }
    return json({ obiettivo: perIPhoneObi(data) });
  }
  if (azione === "obi_elimina") {
    const { data, error } = await db.from("jarvis_obiettivi").delete().eq("id", Number(corpo?.id)).select("id");
    if (error) { console.error("jarvis-app obi_elimina", error.message); return json({ errore: "il database non l'ha eliminato" }, 500); }
    if (!data?.length) return json({ errore: "obiettivo non trovato" }, 404);
    return json({ ok: true });
  }
  if (azione === "obi_voce") {
    // TIENI / SCARTA di una voce (via), e le nuove già viste all'uscita dalla pagina (vista): gratis
    const { data: o } = await db.from("jarvis_obiettivi").select("id, voci").eq("id", Number(corpo?.id)).maybeSingle();
    if (!o) return json({ errore: "obiettivo non trovato" }, 404);
    const voci = ((o as any).voci ?? []) as any[];
    let k = Number(corpo?.indice);
    // 22 dic (debug): col nome della voce: se intanto un giro ne ha messe altre in cima, il posto è cambiato e si ritrova dal nome
    if (typeof corpo?.n === "string" && String(voci[k]?.n ?? "") !== corpo.n) k = voci.findIndex((v) => String(v.n) === corpo.n);
    if (corpo?.tutte_viste === true) voci.forEach((v) => { if (v.nuova) v.vista = true; });
    else if (Number.isInteger(k) && voci[k]) { if (typeof corpo?.via === "boolean") { voci[k].via = corpo.via; if (corpo.via) voci[k].nuova = false; } if (corpo?.vista === true) voci[k].vista = true; }
    else return json({ errore: "voce non trovata" }, 404);
    const { data, error } = await db.from("jarvis_obiettivi").update({ voci }).eq("id", (o as any).id).select(COLONNE_OBI).single();
    if (error) return json({ errore: "il database non l'ha cambiata" }, 500);
    return json({ obiettivo: perIPhoneObi(data) });
  }
  if (azione === "obi_modifica") {
    // MODIFICA: il modello veloce cambia solo quello che il signore dice (regola, cosa cercare, condizioni); l'orario dal codice
    const testo = String(corpo?.testo ?? "").trim().slice(0, 500);
    const { data: o } = await db.from("jarvis_obiettivi").select(COLONNE_OBI).eq("id", Number(corpo?.id)).maybeSingle();
    if (!o || !testo) return json({ errore: o ? "manca cosa cambiare" : "obiettivo non trovato" }, o ? 400 : 404);
    const no = nonSo(testo);
    if (no) return json({ errore: no, frase: no, costo: 0 }, 422);
    const x = o as any, inizio = Date.now();
    const ora = { nome: x.nome, cerca: x.cerca, soglia: x.soglia, meglio: x.meglio, unita: x.unita, regole: x.regole };
    const { d, testo: t } = await chiamaModello({ model: MODELLO_RAPIDO, max_tokens: 400, thinking: { type: "disabled" }, system: SISTEMA_CAPISCI_OBI
      + `\nQui l'obiettivo c'è già: cambi SOLO quello che il signore dice e rimandi l'oggetto intero.`,
      messages: [{ role: "user", content: `L'obiettivo adesso: ${JSON.stringify(ora)}\nCosa cambiare: ${testo}` }] }, 45_000);
    await segnaConsumo(MODELLO_RAPIDO, "obiettivo_modifica", d.usage, inizio, { obiettivo: x.id });
    const costo = costoDi(d.usage, MODELLO_RAPIDO);
    let r: any = null;
    try { const a = t.indexOf("{"), b = t.lastIndexOf("}"); r = JSON.parse(t.slice(a, b + 1)); } catch { /* sotto */ }
    const p = r ? puliziaObi({ ...ora, ...r }) : null, fatto: string[] = [], nuovo: Record<string, unknown> = {};
    if (p && p.cerca) {
      if (p.cerca !== x.cerca) { nuovo.cerca = p.cerca; fatto.push(`cerco ${p.cerca}`); }
      if (p.soglia !== (x.soglia == null ? null : Number(x.soglia)) || p.unita !== x.unita || p.meglio !== x.meglio) { Object.assign(nuovo, { soglia: p.soglia, unita: p.unita, meglio: p.meglio }); fatto.push(condizioneObi({ ...x, ...p, regole: [] })); }
      if (JSON.stringify(p.regole) !== JSON.stringify(x.regole ?? [])) { nuovo.regole = p.regole; if (p.regole.length) fatto.push(p.regole.join(", ").toLowerCase()); else fatto.push("tolte le altre condizioni"); }
      if (p.nome && p.nome !== x.nome) nuovo.nome = p.nome;
    }
    if (cambiaOrarioObi(testo)) { const o2 = regolaDi(testo); Object.assign(nuovo, { frase: o2.detta, orario: o2.orario, regola: o2.regola, ...(x.accesa ? { prossima: prossimaDa(o2.regola).toISOString() } : {}) }); fatto.push(o2.detta); }
    nuovo.costo = Number(x.costo || 0) + costo;
    const { data, error } = await db.from("jarvis_obiettivi").update(nuovo).eq("id", x.id).select(COLONNE_OBI).single();
    if (error) { console.error("jarvis-app obi_modifica", error.message); return json({ errore: "il database non l'ha cambiato" }, 500); }
    return json({ obiettivo: perIPhoneObi(data), fatto, costo });
  }
  return null;
}


// ── 21 dic 2026 · 16.0 (35) MARK XVI: JARVIS CHE CHIAMA AL TELEFONO (il signore: «aggiungiamo Jarvis che chiama al telefono»; mockup
//    MARK XVI approvato: «ok confermo»). Tabelle jarvis_voip, jarvis_chiamate_voci, jarvis_chiamate (supabase/sql/2026-12-21-chiamata.sql).
//   { azione: "ch_registra", token, dispositivo } → { ok }        il gettone VoIP dell'iPhone (PushKit), dalla 35 in su
//   { azione: "ch_voci" } → { voci, programmate }                 Impostazioni › CHIAMATE: le quattro voci e le chiamate in programma
//   { azione: "ch_voce", voce, accesa } → { voci }                un interruttore delle voci
//   { azione: "ch_programma", quando, motivo, regola? } → { chiamata, prima?, programmate }   «Jarvis, chiamami alle 8 per la riunione», «ogni mattina alle 8» (regola);
//     `prima`: i giorni che aveva la fissa di quell'ora, se li ha cambiati («dal lunedì al venerdì alle 8»)
//   { azione: "ch_programma", adesso: true, motivo } → { ok, iphone }                 «chiamami adesso»: squilla fra 3 secondi (iphone 0: non parte)
//   { azione: "ch_annulla", id } | { ids, salta? } | { ora, minuti? } | { tutte: true } → { annullate, saltate, programmate }   «Annulla» o a voce; `salta`: di una
//     fissa solo quei giorni («domani non chiamarmi»)
//   { azione: "ch_sposta", id, quando, giorni? | salta? } → { chiamata, fissa?, programmate }   «sposta la chiamata alle 9»; `salta`: di una fissa solo quella volta
//   { azione: "ch_prova" } → { ok, iphone }                       «Prova la chiamata»: squilla fra 5 secondi (iphone 0: non parte)
//   { azione: "ch_chiama", tipo, detto, notifica: { titolo, testo, azione, jarvis_testo?, extra? }, notifica_gia? } → { chiamate, id }
//     da jarvis-briefing (briefing, pioggia) e jarvis-bea-sos. 0 = non è partita (voce spenta, nessun iPhone con la 35, Apple non
//     l'ha presa): chi chiama manda la notifica di sempre, come prima. Partita ma l'iPhone non dice «squilla» entro 25 secondi
//     (spento, senza rete): la notifica di sempre parte da qui (per Bea no: la sua è già partita).
//   { azione: "ch_stato", id, stato: "squilla" | "risposta" | "persa" } → { ok }   l'iPhone, durante la chiamata
// Le chiamate in programma partono col giro di ogni minuto (sveglia_jarvis_auto). Tutto gratis: niente modelli, Apple non fa pagare.
const VOCI_CH = ["briefing", "bea", "obiettivi", "pioggia", "workshop", "workshop_avvisi"];      // 30 dic: «workshop» la telefonata a lavoro finito, «workshop_avvisi» la notifica con l'andamento
const oraCh = (d: Date) => { const p = partiRoma(d); return `${p.h}:${String(p.mi).padStart(2, "0")}`; };
const alleCh = (ora: string) => ora === "0:00" ? "a mezzanotte" : ora.startsWith("1:") ? `all'${ora}` : `alle ${ora}`;          // 25 dic: l'una di notte, come l'app
const sonoLeCh = (ora: string) => ora.startsWith("1:") ? `è l'${ora}` : `sono le ${ora}`;

async function vociCh(): Promise<Record<string, boolean>> {
  const v: Record<string, boolean> = Object.fromEntries(VOCI_CH.map((k) => [k, true]));
  const { data } = await db.from("jarvis_chiamate_voci").select("voce, accesa");
  for (const r of (data ?? []) as any[]) if (VOCI_CH.includes(r.voce)) v[r.voce] = !!r.accesa;
  return v;
}
async function programmateCh() {
  const { data } = await db.from("jarvis_chiamate").select("id, quando, motivo, regola").eq("stato", "attesa").order("quando").limit(20);
  return ((data ?? []) as any[]).map(perIPhoneCh);
}
const perIPhoneCh = (c: any) => ({ id: Number(c.id), quando: c.quando, motivo: String(c.motivo ?? ""), regola: regolaCh(c.regola) });

/// 26 dic 2026 (il signore: «ogni mattina alle 8, una data come il 28, sposta la chiamata: falle tutte»): le chiamate fisse. La regola sta nella riga
/// (colonna `regola`, supabase/sql/2026-12-26-chiamate-fisse.sql): i giorni della settimana (0 = domenica), l'ora di Roma, l'ultimo giorno compreso e
/// i giorni da saltare. `quando` è sempre la prossima volta; la riga resta in attesa finché non la annulla.
type RegolaCh = { giorni: number[]; h: number; m: number; fino?: string; salta?: string[] };
const GIORNO_CH = /^\d{4}-\d{2}-\d{2}$/;
function regolaCh(x: any): RegolaCh | null {
  if (!x || typeof x !== "object" || !Array.isArray(x.giorni)) return null;
  const giorni = [...new Set((x.giorni as any[]).map(Number))].filter((g) => Number.isInteger(g) && g >= 0 && g <= 6).sort();
  const h = Number(x.h), m = Number(x.m);
  if (!giorni.length || !Number.isInteger(h) || h < 0 || h > 23 || !Number.isInteger(m) || m < 0 || m > 59) return null;
  const salta = (Array.isArray(x.salta) ? x.salta : []).filter((g: any) => typeof g === "string" && GIORNO_CH.test(g)).slice(0, 120);
  return { giorni, h, m, ...(typeof x.fino === "string" && GIORNO_CH.test(x.fino) ? { fino: x.fino } : {}), ...(salta.length ? { salta } : {}) };
}
const giornoCh = (d: Date) => { const p = partiRoma(d); return `${p.y}-${String(p.mo).padStart(2, "0")}-${String(p.d).padStart(2, "0")}`; };
/// La prossima volta di una chiamata fissa dopo `dopo` (null: è finita).
function prossimaCh(r: RegolaCh, dopo: Date): Date | null {
  const a = partiRoma(dopo);
  for (let k = 0; k < 400; k++) {
    const g = new Date(Date.UTC(a.y, a.mo - 1, a.d + k)), scritto = g.toISOString().slice(0, 10);
    if (r.fino && scritto > r.fino) return null;
    if (!r.giorni.includes(g.getUTCDay()) || r.salta?.includes(scritto)) continue;
    const n = istanteRoma(g.getUTCFullYear(), g.getUTCMonth() + 1, g.getUTCDate(), r.h, r.m);
    if (n > dopo) return n;
  }
  return null;
}
/// Di una fissa non chiama in quei giorni: la regola nuova e la prossima volta, mai prima di quella che c'era (`quando`: può cominciare più avanti,
/// «dal 7 gennaio»). I giorni saltati già passati si dimenticano.
function saltaCh(r: RegolaCh, giorni: string[], quando: string, adesso: Date): { regola: RegolaCh; quando: Date | null } {
  const oggi = giornoCh(adesso), salta = [...new Set([...(r.salta ?? []), ...giorni])].filter((g) => GIORNO_CH.test(g) && g >= oggi).sort();
  const regola = { ...r, ...(salta.length ? { salta } : {}) };
  if (!salta.length) delete regola.salta;
  return { regola, quando: prossimaCh(regola, new Date(Math.max(adesso.getTime(), new Date(quando).getTime() - 60_000))) };
}
/// Fino a un anno e una settimana avanti («il 28», «il 3 gennaio»); prima erano otto giorni.
const quandoCh = (x: any, adesso: number): Date | null => {
  const q = new Date(String(x ?? ""));
  return Number.isNaN(q.getTime()) || q.getTime() < adesso - 60_000 || q.getTime() > adesso + 373 * 86_400_000 ? null : q;
};

/// La spinta VoIP: l'iPhone la riceve anche con JARVIS chiuso e la fa squillare (CallKit). Scade dopo 20 secondi: una chiamata
/// arrivata tardi non serve (a 25 secondi parte la notifica).
async function pushVoip(host: string, jwt: string, token: string, corpo: unknown): Promise<{ ok: boolean; stato: number; motivo: string }> {
  let r: Response;
  try { r = await fetch(`${host}/3/device/${token}`, {
    method: "POST",
    headers: { authorization: `bearer ${jwt}`, "apns-topic": `${Deno.env.get("JARVIS_BUNDLE_ID") ?? ""}.voip`, "apns-push-type": "voip",
      "apns-priority": "10", "apns-expiration": String(Math.floor(Date.now() / 1000) + 20), "content-type": "application/json" },
    body: JSON.stringify(corpo),
  }); } catch (e) {     // Apple non raggiunta: non è partita (chi chiama manda la notifica di sempre), il giro va avanti
    return { ok: false, stato: 0, motivo: (e as Error).message.slice(0, 80) };
  }
  let motivo = "";
  if (!r.ok) { try { motivo = (await r.json()).reason ?? ""; } catch { /* vuoto */ } }
  return { ok: r.ok, stato: r.status, motivo };
}

/// La notifica di sempre, quando la chiamata non squilla: titolo, testo, l'azione del tocco (leggi, briefing, radar…) e il resto.
async function notificaCh(n: any) {
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return 0;
  const { data } = await db.from("jarvis_dispositivi").select("token");
  const testo = String(n?.testo ?? "").slice(0, 1500);
  const corpo = { aps: { alert: { title: String(n?.titolo || "JARVIS").slice(0, 120), body: testo }, sound: "default", "interruption-level": "active" },
    ...(n?.extra && typeof n.extra === "object" ? n.extra : {}),
    jarvis_azione: String(n?.azione || "leggi"), jarvis_testo: String(n?.jarvis_testo || testo).slice(0, 3000) };
  let inviate = 0;
  for (const t of (data ?? []).map((d: any) => String(d.token))) {
    let e = await push("https://api.push.apple.com", jwt, t, corpo);
    if (!e.ok && e.motivo === "BadDeviceToken") e = await push("https://api.sandbox.push.apple.com", jwt, t, corpo);
    if (e.ok) inviate++;
  }
  return inviate;
}

/// Fa squillare gli iPhone. `riga`: la chiamata in programma già presa dal giro (se no se ne scrive una nuova, per il registro).
/// `ripiego`: se non parte, la notifica la manda questa funzione (chiamate chieste a voce e la prova; gli altri la mandano da sé).
async function chiamaCh(tipo: string, detto: string, notifica: any, o: { notificaGia?: boolean; riga?: number; ripiego?: boolean; motivo?: string } = {}) {
  const ripiega = async (motivo: string, id?: number) => {
    if (id) await db.from("jarvis_chiamate").update({ stato: "notifica", esito: motivo.slice(0, 200) }).eq("id", id);
    const inviate = o.ripiego && !o.notificaGia ? await notificaCh(notifica) : 0;
    return { chiamate: 0, motivo, ...(o.ripiego ? { notifiche: inviate } : {}) };
  };
  if (VOCI_CH.includes(tipo) && !(await vociCh())[tipo]) return await ripiega("voce spenta in Impostazioni", o.riga);
  const { data: tk } = await db.from("jarvis_voip").select("token");
  const tokens = ((tk ?? []) as any[]).map((d) => String(d.token));
  if (!tokens.length) return await ripiega("nessun iPhone con la 16.0 (35)", o.riga);
  const jwt = await jwtApple();
  if (!jwt || !Deno.env.get("JARVIS_BUNDLE_ID")) return await ripiega("chiavi Apple mancanti", o.riga);
  let id = o.riga ?? 0;
  if (id) await db.from("jarvis_chiamate").update({ stato: "partita", detto: detto.slice(0, 3000) }).eq("id", id);
  else {
    const { data: r, error } = await db.from("jarvis_chiamate").insert({ tipo, detto: detto.slice(0, 3000), motivo: (o.motivo ?? "").slice(0, 200), stato: "partita" })
      .select("id").single();
    if (error || !r) return await ripiega("il database non l'ha scritta");
    id = Number((r as any).id);
  }
  // la spinta VoIP sta sotto i 5 KB: la frase e il testo della notifica si accorciano se serve
  const extra = notifica?.extra && typeof notifica.extra === "object" ? notifica.extra : {};
  let d = detto, t = String(notifica?.testo ?? "");
  const corpo = () => ({ jarvis_chiamata: { id, tipo, detto: d, titolo: String(notifica?.titolo || "JARVIS").slice(0, 120), testo: t,
    azione: String(notifica?.azione || "leggi"), notifica_gia: !!o.notificaGia, extra } });
  while (new TextEncoder().encode(JSON.stringify(corpo())).length > 4600 && (d.length > 200 || t.length > 200)) {
    d = d.slice(0, Math.floor(d.length * 0.8)); t = t.slice(0, Math.floor(t.length * 0.8));
  }
  let inviate = 0; const errori: string[] = [];
  for (const k of tokens) {
    let e = await pushVoip("https://api.push.apple.com", jwt, k, corpo());
    if (!e.ok && e.motivo === "BadDeviceToken") e = await pushVoip("https://api.sandbox.push.apple.com", jwt, k, corpo());   // build da Xcode
    if (!e.ok && (e.stato === 410 || e.motivo === "BadDeviceToken" || e.motivo === "Unregistered")) await db.from("jarvis_voip").delete().eq("token", k);
    if (e.ok) inviate++; else errori.push(`${e.stato} ${e.motivo}`.trim());
  }
  if (!inviate) return await ripiega(`Apple: ${errori.join(", ") || "nessuna risposta"}`, id);
  // l'iPhone dice «squilla» appena la riceve: se entro 25 secondi non lo dice (spento, senza rete), la notifica di sempre
  EdgeRuntime.waitUntil((async () => {
    await new Promise((r) => setTimeout(r, 25_000));
    const { data: c } = await db.from("jarvis_chiamate").select("stato").eq("id", id).maybeSingle();
    if ((c as any)?.stato !== "partita") return;
    const n = o.notificaGia ? 0 : await notificaCh(notifica);
    await db.from("jarvis_chiamate").update({ stato: "notifica", esito: o.notificaGia ? "non squillata" : `non squillata: notifica (${n})` }).eq("id", id);
  })());
  return { chiamate: inviate, id, ...(errori.length ? { errori } : {}) };
}

/// Quello che JARVIS dice rispondendo a una chiamata chiesta a voce. Una fissa saluta e basta: «mi aveva chiesto di chiamarla» ogni mattina è da macchina.
function dettoCh(q: Date, motivi: string[], fissa: boolean): string {
  const p = partiRoma(q), ora = oraCh(q), per = motivi.length ? ` per ${motivi.join(" e per ")}` : "";
  const mezzanotte = p.h === 0 && p.mi === 0, sono = mezzanotte ? "è mezzanotte" : sonoLeCh(ora);
  if (mezzanotte && p.d === 1 && p.mo === 1) return `Buon anno, Sir. È mezzanotte${per ? `: mi aveva chiesto di chiamarla${per}` : ""}.`;
  if (!fissa) return `Sir, ${sono}: mi aveva chiesto di chiamarla${per}.`;
  const saluto = p.h >= 5 && p.h < 13 ? "Buongiorno, Sir." : p.h >= 13 && p.h < 18 ? "Buon pomeriggio, Sir." : p.h >= 18 ? "Buonasera, Sir." : "Sir,";
  const frase = `${saluto} ${saluto.endsWith(",") ? sono : maiuscola(sono)}`;
  return per ? `${frase}: mi aveva chiesto di chiamarla${per}.` : `${frase}.`;
}

/// Il giro di ogni minuto: le chiamate chieste a voce arrivate all'ora (quelle rimaste indietro più di 10 minuti diventano notifica).
async function chiamateInProgramma(adesso: Date) {
  const { data } = await db.from("jarvis_chiamate").select("id, quando, motivo, regola").eq("stato", "attesa")
    .lte("quando", new Date(adesso.getTime() + 5000).toISOString()).order("quando").limit(5);
  // 26 dic: due chiamate allo stesso minuto («ogni mattina alle 8» e «domani alle 8 per la visita») sono una telefonata sola, coi due motivi
  const insieme = new Map<string, { q: Date; motivi: string[]; fissa: boolean; riga?: number }>();
  for (const c of (data ?? []) as any[]) {
    const q = new Date(c.quando), regola = regolaCh(c.regola), poi = regola && prossimaCh(regola, new Date(Math.max(adesso.getTime(), q.getTime())));
    // una fissa va alla volta dopo e resta in attesa; l'ultima e quelle di una volta sola partono con la loro riga
    const { data: presa } = await db.from("jarvis_chiamate").update(poi ? { quando: poi.toISOString() } : { stato: "partita" })
      .eq("id", c.id).eq("stato", "attesa").eq("quando", c.quando).select("id");
    if (!presa?.length) continue;                  // un altro giro l'ha già presa, o l'ha appena spostata
    const k = String(Math.floor(q.getTime() / 60_000)), x = insieme.get(k) ?? { q, motivi: [], fissa: !!regola };
    if (c.motivo && !x.motivi.includes(c.motivo)) x.motivi.push(c.motivo);
    x.fissa = x.fissa && !!regola;
    if (!poi) { if (x.riga) await db.from("jarvis_chiamate").update({ stato: "notifica", esito: `insieme alla ${x.riga}` }).eq("id", c.id); else x.riga = Number(c.id); }
    insieme.set(k, x);
  }
  let fatte = 0;
  for (const { q, motivi, fissa, riga } of insieme.values()) {
    const per = motivi.length ? ` per ${motivi.join(" e per ")}` : "";
    const notifica = { titolo: "JARVIS", testo: `Mi aveva chiesto di chiamarla ${alleCh(oraCh(q))}${per}, Sir.`, azione: "leggi" };
    if (adesso.getTime() - q.getTime() > 10 * 60_000) {
      const n = await notificaCh(notifica);
      const esito = { stato: "notifica", esito: `in ritardo: notifica (${n})` };
      if (riga) await db.from("jarvis_chiamate").update(esito).eq("id", riga);
      else await db.from("jarvis_chiamate").insert({ tipo: "richiesta", quando: q.toISOString(), motivo: motivi.join(" e per ").slice(0, 200), ...esito });
    } else {
      await chiamaCh("richiesta", dettoCh(q, motivi, fissa), notifica, { riga, ripiego: true, motivo: motivi.join(" e per ") });
    }
    fatte++;
  }
  return fatte;
}

async function serviChiamate(azione: string, corpo: any): Promise<Response | null> {
  if (azione === "ch_registra") {
    const t = String(corpo?.token ?? "").replace(/[^0-9a-f]/gi, "").slice(0, 400);
    if (t.length < 32) return json({ errore: "gettone vuoto" }, 400);
    const { error } = await db.from("jarvis_voip").upsert({ token: t, dispositivo: String(corpo?.dispositivo ?? "").slice(0, 80), aggiornato: new Date().toISOString() });
    if (error) { console.error("jarvis-app ch_registra", error.message); return json({ errore: "il database non l'ha scritto" }, 500); }   // l'app riprova
    return json({ ok: true });
  }
  if (azione === "ch_voci") return json({ voci: await vociCh(), programmate: await programmateCh() });
  if (azione === "ch_voce") {
    const v = String(corpo?.voce ?? "");
    if (!VOCI_CH.includes(v)) return json({ errore: "voce sconosciuta" }, 400);
    await db.from("jarvis_chiamate_voci").upsert({ voce: v, accesa: corpo?.accesa === true, aggiornato: new Date().toISOString() });
    return json({ voci: await vociCh() });
  }
  if (azione === "ch_programma") {
    const adesso = Date.now(), motivo = String(corpo?.motivo ?? "").replace(/\s+/g, " ").trim().slice(0, 120);
    if (corpo?.adesso === true) {
      // «chiamami adesso»: il tempo di dire «La chiamo subito, Sir.», poi squilla. Senza il gettone di un iPhone non parte, e l'app lo dice
      const { data: gt } = await db.from("jarvis_voip").select("token");
      if (!(gt ?? []).length) return json({ ok: false, iphone: 0 });
      EdgeRuntime.waitUntil((async () => {
        await new Promise((r) => setTimeout(r, 3000));
        await chiamaCh("richiesta", motivo ? `Eccomi, Sir, per ${motivo}. Mi dica.` : "Eccomi, Sir. Mi dica.",
          { titolo: "JARVIS", testo: `L'ho chiamata${motivo ? ` per ${motivo}` : ""}, Sir: non ha risposto.`, azione: "leggi" }, { ripiego: true, motivo });
      })());
      return json({ ok: true, iphone: (gt ?? []).length });
    }
    const q = quandoCh(corpo?.quando, adesso), regola = corpo?.regola ? regolaCh(corpo.regola) : null;
    if (!q || (corpo?.regola && !regola)) return json({ errore: "orario non valido" }, 400);
    // la stessa, chiesta due volte, è una sola (col motivo, se la seconda volta l'ha detto)
    const { data } = await db.from("jarvis_chiamate").select("id, quando, motivo, regola").eq("stato", "attesa").eq("tipo", "richiesta").limit(50);
    const gia = ((data ?? []) as any[]).map((c) => ({ ...c, r: regolaCh(c.regola) }));
    const stessa = gia.find((c) => regola && c.r ? c.r.h === regola.h && c.r.m === regola.m && c.r.giorni.join() === regola.giorni.join() : !regola && !c.r && new Date(c.quando).getTime() === q.getTime());
    // «dal lunedì al venerdì alle 8» quando c'è «ogni mattina alle 8»: è quella, coi giorni nuovi. Con un altro motivo, o solo per qualche giorno («fino a mercoledì»), sono due
    const altra = !stessa && regola && !regola.fino ? gia.find((c) => c.r && c.r.h === regola.h && c.r.m === regola.m && (!motivo || motivo === c.motivo) && c.r.giorni.some((g: number) => regola.giorni.includes(g))) : undefined;
    const uguale = stessa ?? altra;
    const campi = { quando: q.toISOString(), motivo: motivo || String(uguale?.motivo ?? ""), regola };
    const { data: nuova, error } = uguale
      ? await db.from("jarvis_chiamate").update(campi).eq("id", uguale.id).eq("stato", "attesa").select("id, quando, motivo, regola").single()
      : await db.from("jarvis_chiamate").insert({ tipo: "richiesta", stato: "attesa", ...campi }).select("id, quando, motivo, regola").single();
    if (error) { console.error("jarvis-app ch_programma", error.message); return json({ errore: "il database non l'ha scritta" }, 500); }
    return json({ chiamata: perIPhoneCh(nuova), ...(altra ? { prima: altra.r.giorni } : {}), programmate: await programmateCh() });
  }
  if (azione === "ch_annulla") {
    const tutte = await programmateCh(), adesso = new Date();
    let via: typeof tutte = [];
    if (corpo?.tutte === true) via = tutte;                // «annulla tutte le chiamate»
    else if (Array.isArray(corpo?.ids)) via = tutte.filter((c) => (corpo.ids as any[]).map(Number).includes(c.id));
    else if (corpo?.id != null) via = tutte.filter((c) => c.id === Number(corpo.id));
    else if (corpo?.ora != null) {
      const h = Number(corpo.ora), m = corpo?.minuti == null ? null : Number(corpo.minuti);
      via = tutte.filter((c) => { const p = partiRoma(new Date(c.quando)); return (p.h === h || (h > 0 && p.h === h + 12)) && (m === null || p.mi === m); });      // 26 dic: «di mezzanotte» non è anche mezzogiorno
    } else if (tutte.length === 1) via = tutte;
    // di una fissa, coi giorni detti, si saltano quelli e basta («domani non chiamarmi»)
    const salta = (Array.isArray(corpo?.salta) ? corpo.salta as any[] : []).map(String).filter((g) => GIORNO_CH.test(g));
    const saltate: any[] = [], annullate: typeof tutte = [];
    for (const c of via) {
      const n = salta.length && c.regola ? saltaCh(c.regola, salta, c.quando, adesso) : null;
      if (n?.quando) {
        const { data } = await db.from("jarvis_chiamate").update({ quando: n.quando.toISOString(), regola: n.regola }).eq("id", c.id).eq("stato", "attesa").select("id, quando, motivo, regola");
        if (data?.length) saltate.push(perIPhoneCh(data[0]));
      } else annullate.push(c);
    }
    if (annullate.length) await db.from("jarvis_chiamate").update({ stato: "annullata" }).in("id", annullate.map((c) => c.id)).eq("stato", "attesa");
    return json({ annullate, saltate, programmate: await programmateCh() });
  }
  if (azione === "ch_sposta") {
    const adesso = new Date(), q = quandoCh(corpo?.quando, adesso.getTime()), c = (await programmateCh()).find((x) => x.id === Number(corpo?.id));
    if (!q) return json({ errore: "orario non valido" }, 400);
    if (!c) return json({ errore: "la chiamata non c'è più" }, 404);
    const p = partiRoma(q);
    if (c.regola && GIORNO_CH.test(String(corpo?.salta ?? ""))) {
      // «domani chiamami alle 9 invece che alle 8»: quella fissa salta domani, e domani c'è una chiamata sola alle 9
      const { data: nuova, error } = await db.from("jarvis_chiamate").insert({ tipo: "richiesta", stato: "attesa", quando: q.toISOString(), motivo: c.motivo })
        .select("id, quando, motivo, regola").single();
      if (error) { console.error("jarvis-app ch_sposta", error.message); return json({ errore: "il database non l'ha scritta" }, 500); }
      const n = saltaCh(c.regola, [String(corpo.salta)], c.quando, adesso);
      const { data: fissa } = await db.from("jarvis_chiamate").update(n.quando ? { quando: n.quando.toISOString(), regola: n.regola } : { stato: "annullata" })
        .eq("id", c.id).eq("stato", "attesa").select("id, quando, motivo, regola");
      return json({ chiamata: perIPhoneCh(nuova), ...(n.quando && fissa?.length ? { fissa: perIPhoneCh(fissa[0]) } : {}), programmate: await programmateCh() });
    }
    const giorni = Array.isArray(corpo?.giorni) ? corpo.giorni : c.regola?.giorni, regola = c.regola && regolaCh({ ...c.regola, giorni, h: p.h, m: p.mi });
    const { data, error } = await db.from("jarvis_chiamate").update({ quando: q.toISOString(), ...(regola ? { regola } : {}) }).eq("id", c.id).eq("stato", "attesa").select("id, quando, motivo, regola");
    if (error) { console.error("jarvis-app ch_sposta", error.message); return json({ errore: "il database non l'ha spostata" }, 500); }
    if (!data?.length) return json({ errore: "la chiamata non c'è più" }, 404);
    return json({ chiamata: perIPhoneCh(data[0]), programmate: await programmateCh() });
  }
  if (azione === "ch_prova") {
    // 16.0 (35) (debug): senza il gettone di un iPhone la prova non parte (sarebbe arrivata la notifica «non ha risposto»): l'app
    // rimanda il gettone e riprova, o dice che l'iPhone non è registrato
    const { data: gt } = await db.from("jarvis_voip").select("token");
    if (!(gt ?? []).length) return json({ ok: false, iphone: 0 });
    // l'app chiede e basta: la chiamata parte fra 5 secondi, il tempo di bloccare l'iPhone
    EdgeRuntime.waitUntil((async () => {
      await new Promise((r) => setTimeout(r, 5000));
      await chiamaCh("prova", "Sir, è una prova: la chiamata funziona.",
        { titolo: "JARVIS", testo: "Prova della chiamata: non ha risposto, Sir.", azione: "leggi" }, { ripiego: true });
    })());
    return json({ ok: true, iphone: (gt ?? []).length });
  }
  if (azione === "ch_chiama") {
    const tipo = String(corpo?.tipo ?? "");
    if (!VOCI_CH.includes(tipo)) return json({ errore: "tipo sconosciuto" }, 400);
    const detto = String(corpo?.detto ?? "").trim();
    if (!detto) return json({ errore: "manca cosa dire" }, 400);
    return json(await chiamaCh(tipo, detto, corpo?.notifica ?? {}, { notificaGia: corpo?.notifica_gia === true }));
  }
  if (azione === "ch_stato") {
    const s = String(corpo?.stato ?? "");
    if (!["squilla", "risposta", "persa"].includes(s)) return json({ errore: "stato sconosciuto" }, 400);
    // «squilla» solo da partita (la notifica dei 25 secondi non parte più); risposta e persa dopo
    let q = db.from("jarvis_chiamate").update({ stato: s }).eq("id", Number(corpo?.id));
    q = s === "squilla" ? q.eq("stato", "partita") : q.in("stato", ["partita", "squilla", "notifica"]);
    await q;
    return json({ ok: true });
  }
  return null;
}
