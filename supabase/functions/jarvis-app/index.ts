// JARVIS — APP (12 dic 2026, sezione App, pezzo 1: crea e legge; il signore, 12:02: «sì»). Funzione a parte: il cervello di
// JARVIS non cambia. Tabelle jarvis_app, jarvis_app_versioni, jarvis_app_dati, jarvis_automazioni (supabase/sql/2026-12-12-app.sql).
// POST, header x-jarvis-token (l'app) o x-chiave-interna (le prove dal database).
//   { azione: "elenco" } → { app: [...], automazioni: [...] }                     (senza il codice)
//   { azione: "leggi", id } → { app, codice, dati }                                (la versione in uso e i dati salvati)
//   { azione: "crea", descrizione, tipo?, nome?, stanotte? } → { app }            subito; la costruzione continua in sottofondo:
//     stato «costruzione» con percentuale e passo (Capisco · Codice · Prova · Pronta), poi «pronta» con la v1.
//     «stanotte»: resta «notte» (la costruisce il giro della notte, pezzo successivo). Le automazioni arrivano in un pezzo loro.
// Costo: una chiamata al modello per app creata (circa 0,05–0,15 $), scritta in jarvis_consumi (servizio «app») e nel progetto.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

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

function costoDi(u: any): number {
  const k = MODELLO.includes("opus") ? "opus" : MODELLO.includes("haiku") ? "haiku" : "sonnet";
  const [pin, pcache, pout] = PREZZI[k];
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
  } catch (e) {
    await passo(id, (e as Error).message.slice(0, 200), 0, { stato: "errore" });
  }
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
    return json({ app: a.data ?? [], automazioni: b.data ?? [] });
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

  return json({ errore: "azione non valida" }, 400);
});
