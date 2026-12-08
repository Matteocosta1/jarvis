// jarvis-sonno — ORGANO 4 del cervello digitale: il sonno. PRIMA VERSIONE (8 dic 2026, il signore: «Sonno, solo proposte»).
// Come l'ippocampo nel sonno, ripassa i ricordi nati in una finestra (di base le 24 ore prima di adesso: fatti e ricordi) e per ognuno:
//   1) FONTE: un fatto del signore si confronta con la conversazione da cui è nato (jarvis_giornata, da 10 minuti prima a 1 dopo;
//      le frasi restano 3 giorni): la dice giusta? Le opinioni di JARVIS (categoria jarvis) non hanno una fonte da controllare.
//   2) UNA ENTRA, UNA ESCE: i ricordi più vecchi che gli somigliano (somiglianza ≥ 0,80, al massimo 5, nati prima di lui, ancora
//      validi quella notte, stessa voce: le opinioni di JARVIS solo con le sue, come vuole l'archivista dal 30 nov) li giudica Haiku:
//      uguale / aggiorna / contraddice / diverso. Nel dubbio «diverso»: «Simone è un amico» e «Bruno è un amico» stanno a 0,91.
//   3) LEGAMI: i fatti nati insieme (entro 3 minuti) che parlano della stessa cosa (≥ 0,72), senza modello.
// Scrive SOLO in jarvis_sonno (le proposte, col testo dei due ricordi com'era quella notte): non tocca mai jarvis_memoria,
// jarvis_ricordi né JARVIS. Cosa farebbe ogni proposta, applicata solo col sì del signore (più avanti, non qui):
//   uguale        stessa tabella: resta il vecchio (con la sua storia d'uso) e prende un uso in più, si ritira il nuovo;
//                 un fatto e un ricordo: resta il ricordo (ha il posto, la foto o la data), si ritira il fatto
//   aggiorna      stessa tabella: resta il nuovo, il vecchio si ritira con data e motivo (lo storico lo tiene: jarvis_memoria_storia)
//   contraddice   resta il nuovo, il vecchio si ritira in attesa e il briefing chiede al signore quale vale
//   (tra un fatto e un ricordo, aggiorna e contraddice si chiedono sempre al signore)
// Giudice: Claude Haiku 5.5 (0,10 $ / 0,50 $ per milione di token), una richiesta piccola per ricordo e nessuna se non c'è niente da
// controllare; tetto di 50 ricordi a giro: oltre, prima quelli col vicino più simile (dove riordinare rende di più: Mattar e Daw).
// SECONDO CONTROLLO (8 dic, il signore: «ok»): le poche proposte che cambierebbero la memoria o farebbero una domanda al signore,
// dopo i controlli del codice, le riguarda Claude Sonnet 5.5 (2 $ / 10 $ per milione di token), una alla volta e con la regola
// «nel dubbio è sbagliata». Serve dove le parole non bastano: «ha creato JARVIS» non è dentro «ha creato la voce di JARVIS».
// Costi in jarvis_consumi come le altre chiamate (servizio claude: entrano nella sezione Costi) ma col modello
// «claude-haiku-5-5 (sonno)» o «claude-sonnet-5-5 (sonno)»: prezzo giusto, riga a parte, nessuna confusione col riscaldo di JARVIS.
// Chiamata: POST con x-chiave-interna. Corpo: { da?, a? (ISO; di base le 24 ore prima di adesso), max? (≤ 200), prova? }.
// Con prova: true non scrive nemmeno le proposte: le restituisce. Con { verifica: true, notte? } fa solo il secondo controllo sulle
// proposte già scritte e non ancora controllate. Tabella: migrazione «jarvis_sonno» dell'8 dic.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import postgres from "https://deno.land/x/postgresjs@v3.4.5/mod.js";

const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, { prepare: false, max: 4 });
const MODELLO = "claude-haiku-5-5", ETICHETTA = `${MODELLO} (sonno)`;
const PREZZO_IN = 0.10, PREZZO_OUT = 0.50;   // $ per milione di token, sotto i 100.000 per richiesta
const SOGLIA_VICINO = 0.80, SOGLIA_LEGAME = 0.72, MAX_VICINI = 5, MAX_BATTUTE = 8, IN_PARALLELO = 4;
const RELAZIONI = new Set(["uguale", "aggiorna", "contraddice", "diverso"]);
const TIPI = ["fonte_ok", "fonte_corregge", "fonte_non_detto", "fonte_dubbio", "uguale", "aggiorna", "contraddice", "legame"];
const CONTENUTO_MIN = 0.8;   // per ritirare un ricordo, almeno l'80% delle sue parole piene (e tutti i numeri) deve stare in quello che resta
const VERIFICATORE = "claude-sonnet-5-5", ETICHETTA_V = `${VERIFICATORE} (sonno)`;
const PREZZO_V_IN = 2, PREZZO_V_OUT = 10;   // $ per milione di token
const AZIONI = ["uguale", "aggiorna", "contraddice", "fonte_corregge", "fonte_non_detto"];   // le proposte che passano dal secondo controllo

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
const taglia = (t: unknown, n: number) => { const s = String(t ?? "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; };
const oraRoma = (d: Date) => new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }).format(d);
const giornoRoma = (d: Date) => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(d);

type Tab = "fatto" | "ricordo";
// nato: quando il ricordo è nato; scritto: quando ha preso il testo di adesso (un fatto riscritto dall'archivista o corretto dal
// signore tiene la data di nascita, ma la sua fonte è la conversazione della riscrittura: jarvis_memoria_storia, «modificato»)
type Voce = { tabella: Tab; id: number; testo: string; categoria: string; nato: Date; scritto: Date; sim: number };
type Relazione = { id?: unknown; tabella?: unknown; tipo?: unknown; si_perde?: unknown; aggiunge?: unknown; motivo?: unknown };
type Giudizio = { fonte?: unknown; citazione?: unknown; correzione?: unknown; dettaglio?: unknown; relazioni?: unknown };
type Proposta = { tipo: string; tabella: Tab; elemento: number; testo: string; altro_tabella?: Tab; altro?: number; altro_testo?: string;
  somiglianza?: number; motivo?: string; proposta?: Record<string, unknown>; stato?: "proposta" | "scartata"; nota?: string };

// 8 dic, terza versione. Sulla prima notte di prova il giudice univa e «correggeva» troppo: 2 proposte giuste su 7 tra doppioni e
// aggiornamenti, 1 su 6 tra le correzioni (riscriveva fatti giusti, o tornava indietro su correzioni del signore). Chiedergli cosa si
// perde non è bastato (3 ritiri sbagliati su 7 con «si perde: niente»). Ora ogni sua proposta passa un controllo fatto dal codice,
// che non si fida della sua parola: si ritira un ricordo solo se le sue parole piene e i suoi numeri stanno in quello che resta;
// si corregge solo con le parole vere del signore e togliendo qualcosa, mai aggiungendo; un dettaglio «mai detto» deve stare nel
// ricordo e mancare nella conversazione. Lo stesso principio di LightMem e dello studio Microsoft: togliere solo i doppioni veri.
const SISTEMA = `Sei l'ippocampo di JARVIS durante il sonno: ripassi un ricordo nuovo. Ricevi il ricordo, a volte le frasi della conversazione da cui è nato, e i ricordi vecchi che gli somigliano. Sei prudente: togliere o cambiare un ricordo giusto è molto peggio che lasciare un doppione. Rispondi SOLO con un oggetto JSON, senza altro testo.

1) Solo se c'è la conversazione (altrimenti "fonte": ""):
- "fonte": "ok" se il signore ha detto quello che il ricordo dice, o se la conversazione non lo smentisce; "corregge" solo se le parole del signore dicono chiaramente un'altra cosa sullo stesso punto; "non_detto" se il ricordo contiene un dettaglio preciso (un numero, un nome, una data, un posto) che nella conversazione nessuno ha detto; "dubbio" se non si capisce. Riformulare, riassumere o aggiungere cose non è correggere.
- "citazione": se "corregge", le parole esatte del signore, copiate dalla conversazione, che lo mostrano.
- "correzione": se "corregge", il ricordo giusto: togli o sistema solo la parte sbagliata, senza aggiungere niente.
- "dettaglio": se "non_detto", il dettaglio, copiato dal ricordo.

2) "relazioni": un elemento per ogni ricordo vecchio, con il suo id e la sua tabella:
- "si_perde": cosa dice il vecchio che il nuovo non dice (un nome, un numero, un modo di fare, un esempio, un perché); "" se niente.
- "aggiunge": cosa dice il nuovo che il vecchio non dice; "" se niente.
- "tipo": "uguale" se dicono la stessa cosa; "aggiorna" se è la stessa cosa ma il nuovo la cambia o la completa e del vecchio non si perde niente; "contraddice" se dicono cose opposte sullo stesso punto preciso; "diverso" in tutti gli altri casi, anche quando parlano dello stesso argomento ma di aspetti diversi. Nel dubbio: "diverso".
- "motivo": poche parole.

Formato esatto: {"fonte":"","citazione":"","correzione":"","dettaglio":"","relazioni":[{"id":123,"tabella":"fatto","si_perde":"","aggiunge":"","tipo":"diverso","motivo":"poche parole"}]}`;

/// Per confrontare una citazione con la conversazione: minuscole, senza accenti né punteggiatura.
const norma = (t: string) => t.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, " ").trim();

/// Le parole piene di un testo, ridotte alla radice (senza le vocali finali, al massimo 6 lettere: «gatto» e «gatta» → «gatt»);
/// i numeri restano interi. Servono ai controlli del codice, che non si fida della parola del giudice.
const VUOTE = new Set(["della", "delle", "dello", "degli", "nella", "nelle", "nello", "negli", "sulla", "sulle", "sullo", "sugli", "alla",
  "alle", "allo", "agli", "dalla", "dalle", "dallo", "dagli", "come", "anche", "quando", "sono", "essere", "questo", "questa", "quello",
  "quella", "molto", "sempre", "ogni", "solo", "cosa", "cose", "perche", "dove", "mentre", "oppure", "ancora", "prima", "dopo", "loro",
  "suoi", "alessandro", "signore", "invece", "tutto", "tutti", "tutte", "proprio", "quindi", "allora", "sulle", "hanno", "aveva"]);
const radici = (t: string) => new Set(norma(t).split(" ").filter((w) => /^\d+$/.test(w) || (w.length > 3 && !VUOTE.has(w)))
  .map((w) => (/^\d+$/.test(w) ? w : w.replace(/[aeiou]+$/, "").slice(0, 6))));
/// Quanto del testo a sta nel testo b (0-1), e i numeri di a che in b non ci sono.
function contenuto(a: string, b: string) {
  const ra = radici(a), rb = radici(b);
  const manca = [...ra].filter((r) => !rb.has(r));
  return { quota: ra.size ? 1 - manca.length / ra.size : 1, manca, numeri: manca.filter((r) => /^\d+$/.test(r)) };
}

/// Fa lavorare f su tutti gli elementi, al massimo n alla volta, e tiene l'ordine.
async function aGruppi<T, R>(xs: T[], n: number, f: (x: T) => Promise<R>): Promise<R[]> {
  const out: R[] = new Array(xs.length);
  let i = 0;
  await Promise.all(Array.from({ length: Math.min(n, xs.length) }, async () => {
    while (i < xs.length) { const k = i++; out[k] = await f(xs[k]); }
  }));
  return out;
}

/// Una richiesta a Haiku. I modelli 5.5 ragionano da soli prima di scrivere (l'aveva già visto JARVIS, testoBreve): la prima notte di
/// prova il ragionamento si è mangiato i 600 token d'uscita in 14 giudizi su 21 e il JSON non arrivava. Qui il ragionamento è spento
/// (thinking «disabled», come JARVIS fa con Haiku); se il modello non lo accettasse, si riprova con lo sforzo «low» e più spazio.
/// Un altro tentativo solo se Anthropic è occupato o la rete cade (quelle risposte non si pagano).
let senzaSpegnere = false;
async function giudica(testo: string): Promise<{ g: Giudizio | null; tin: number; tout: number; errore?: string }> {
  const chiave = Deno.env.get("ANTHROPIC_API_KEY") ?? "";
  if (!chiave) return { g: null, tin: 0, tout: 0, errore: "manca ANTHROPIC_API_KEY" };
  const messages = [{ role: "user", content: testo }];
  for (let tentativo = 0; tentativo < 3; tentativo++) {
    try {
      const corpo = senzaSpegnere
        ? { model: MODELLO, max_tokens: 2000, system: SISTEMA, messages, output_config: { effort: "low" } }
        : { model: MODELLO, max_tokens: 800, system: SISTEMA, messages, thinking: { type: "disabled" } };
      const r = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST", signal: AbortSignal.timeout(30_000),
        headers: { "content-type": "application/json", "x-api-key": chiave, "anthropic-version": "2023-06-01" },
        body: JSON.stringify(corpo),
      });
      const d: any = await r.json().catch(() => null);
      if (r.status === 400 && !senzaSpegnere && /thinking/i.test(JSON.stringify(d))) { senzaSpegnere = true; continue; }
      if ((r.status === 429 || r.status >= 500) && tentativo < 2) { await new Promise((ok) => setTimeout(ok, 1500)); continue; }
      if (!r.ok) return { g: null, tin: 0, tout: 0, errore: `haiku ${r.status} ${taglia(JSON.stringify(d), 200)}` };
      const tin = Number(d?.usage?.input_tokens) || 0, tout = Number(d?.usage?.output_tokens) || 0;
      const t = String(d?.content?.find((b: any) => b?.type === "text")?.text ?? "");
      const i = t.indexOf("{"), j = t.lastIndexOf("}");
      if (i < 0 || j <= i) return { g: null, tin, tout, errore: d?.stop_reason === "max_tokens" ? "risposta tagliata" : "risposta senza JSON" };
      try { return { g: JSON.parse(t.slice(i, j + 1)) as Giudizio, tin, tout }; } catch { return { g: null, tin, tout, errore: "JSON non valido" }; }
    } catch (e) {
      if (tentativo < 2) continue;
      return { g: null, tin: 0, tout: 0, errore: (e as Error).message };
    }
  }
  return { g: null, tin: 0, tout: 0, errore: "nessuna risposta" };
}

/// I ricordi più vecchi che somigliano a v (fatti e ricordi), dal più simile.
async function vicini(v: Voce, notte: string): Promise<Voce[]> {
  const jarvis = v.categoria === "jarvis";
  const righe = await sql`
    with q as (select vettore_g as e from public.jarvis_memoria where ${v.tabella} = 'fatto' and id = ${v.id}
               union all select vettore_g from public.jarvis_ricordi where ${v.tabella} = 'ricordo' and id = ${v.id})
    (select 'fatto' as tabella, m.id, m.fatto as testo, coalesce(m.categoria, '') as categoria, m.creata as nato, 1 - (m.vettore_g <=> q.e) as sim
       from public.jarvis_memoria m, q
      where m.vettore_g is not null and m.creata < ${v.nato} and (m.scade is null or m.scade >= ${notte}::date)
        and (coalesce(m.categoria, '') = 'jarvis') = ${jarvis}
      order by m.vettore_g <=> q.e limit ${MAX_VICINI})
    union all
    (select 'ricordo', r.id, r.testo, 'ricordo ' || coalesce(r.tipo, ''), r.creato, 1 - (r.vettore_g <=> q.e)
       from public.jarvis_ricordi r, q
      where r.vettore_g is not null and r.creato < ${v.nato} and not ${jarvis}
      order by r.vettore_g <=> q.e limit ${MAX_VICINI})`;
  return righe.map((r: any): Voce => ({ tabella: r.tabella === "ricordo" ? "ricordo" : "fatto", id: Number(r.id), testo: String(r.testo ?? ""),
      categoria: String(r.categoria ?? ""), nato: new Date(r.nato), scritto: new Date(r.nato), sim: Number(r.sim) }))
    .filter((r: Voce) => r.sim >= SOGLIA_VICINO).sort((a: Voce, b: Voce) => b.sim - a.sim).slice(0, MAX_VICINI);
}

/// Le frasi da cui viene il testo di adesso di un fatto del signore (quelle della nascita, o della riscrittura se è stato riscritto);
/// le opinioni di JARVIS e i ricordi non si controllano con la fonte.
async function conversazione(v: Voce): Promise<string[]> {
  if (v.tabella !== "fatto" || v.categoria === "jarvis") return [];
  const battute = await sql`select signore, jarvis, jarvis_fuori from public.jarvis_giornata
    where creato >= ${new Date(v.scritto.getTime() - 10 * 60_000)} and creato <= ${new Date(v.scritto.getTime() + 60_000)}
    order by creato desc limit ${MAX_BATTUTE}`;
  return [...battute].reverse().flatMap((b: any) => [
    b.signore ? `- Signore: ${taglia(b.signore, 300)}` : "",
    b.jarvis ? `- JARVIS: ${taglia(b.jarvis, 300)}` : b.jarvis_fuori ? `- JARVIS (interrotto, il signore non l'ha sentito): ${taglia(b.jarvis_fuori, 200)}` : "",
  ].filter(Boolean));
}

// ───────────────────────── Secondo controllo (Sonnet) ─────────────────────────
const SECONDO = `Sei il secondo controllo del sonno di JARVIS: un primo giudice, più veloce, propone di cambiare la memoria del signore e tu verifichi se ha ragione. Togliere o cambiare un ricordo giusto è molto peggio che lasciare tutto com'è: nel dubbio la proposta è sbagliata. Rispondi SOLO con un oggetto JSON: {"giusta": true oppure false, "motivo": "poche parole"}.
La proposta è giusta solo se:
- RITIRARE un ricordo: tutto quello che dice, con lo stesso senso, sta già nel ricordo che resta (stesse persone, stesse cose, stessi numeri, stesso periodo). Non bastano le stesse parole: «ha creato JARVIS» non è dentro «ha creato la voce di JARVIS».
- CONTRADDIZIONE: i due ricordi non possono essere veri insieme, perché dicono cose opposte sullo stesso punto preciso. Due cose diverse che possono essere vere tutte e due non sono una contraddizione.
- DOMANDA AL SIGNORE su due ricordi: parlano davvero della stessa cosa, e uno ripete o cambia l'altro.
- CORREZIONE: le parole del signore nella conversazione mostrano che il ricordo è sbagliato, e la correzione toglie solo l'errore senza perdere niente di vero.
- DETTAGLIO MAI DETTO: qui la proposta è solo chiedere al signore se il dettaglio è vero. È giusta se nella conversazione nessuno l'ha detto e il controllo del codice non lo trova nelle frasi del signore né nei riassunti.`;

/// La proposta raccontata al secondo controllo, con i testi che servono per giudicarla.
function descrivi(p: Proposta, frasi: string[]): string {
  const conv = frasi.length ? `\n\nCONVERSAZIONE (dalla frase più vecchia):\n${frasi.join("\n")}` : "\n\nCONVERSAZIONE: non c'è più";
  const q: any = p.proposta ?? {};
  if (p.tipo === "fonte_corregge")
    return `PROPOSTA: CORREZIONE del ${p.tabella} ${p.elemento}\nRICORDO: ${p.testo}\nCORREZIONE PROPOSTA: ${q.correzione ?? ""}\nPAROLE DEL SIGNORE CITATE: ${q.citazione ?? ""}${conv}`;
  if (p.tipo === "fonte_non_detto")
    return `PROPOSTA: DETTAGLIO MAI DETTO nel ${p.tabella} ${p.elemento}: «${q.dettaglio ?? ""}»\nRICORDO: ${p.testo}${conv}`;
  const coppia = `RICORDO NUOVO (${p.tabella} ${p.elemento}): ${p.testo}\nRICORDO VECCHIO (${p.altro_tabella} ${p.altro}): ${p.altro_testo ?? ""}`;
  if (p.tipo === "contraddice" && q.ritira)
    return `PROPOSTA: CONTRADDIZIONE. Si terrebbe il nuovo, il vecchio aspetterebbe la risposta del signore.\n${coppia}`;
  if (q.ritira && q.tieni)
    return `PROPOSTA: RITIRARE il ${q.ritira.tabella} ${q.ritira.id}, perché tutto quello che dice sta già nel ${q.tieni.tabella} ${q.tieni.id}, che resta.\n${coppia}`;
  return `PROPOSTA: DOMANDA AL SIGNORE quale dei due tenere (il primo giudice dice: ${p.tipo === "contraddice" ? "si contraddicono" : "il nuovo cambia o ripete il vecchio"}).\n${coppia}`;
}

/// Una richiesta a Sonnet: ragionamento con sforzo «low» (se il modello non lo accetta, si riprova senza); un altro tentativo solo se
/// Anthropic è occupato o la rete cade. Risponde giusta true/false, oppure null se non è riuscito a giudicare.
let senzaSforzoV = false;
async function verifica(testo: string): Promise<{ giusta: boolean | null; motivo: string; tin: number; tout: number }> {
  const chiave = Deno.env.get("ANTHROPIC_API_KEY") ?? "";
  if (!chiave) return { giusta: null, motivo: "manca ANTHROPIC_API_KEY", tin: 0, tout: 0 };
  const messages = [{ role: "user", content: testo }];
  for (let tentativo = 0; tentativo < 3; tentativo++) {
    try {
      const corpo = { model: VERIFICATORE, max_tokens: 1500, system: SECONDO, messages, ...(senzaSforzoV ? {} : { output_config: { effort: "low" } }) };
      const r = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST", signal: AbortSignal.timeout(60_000),
        headers: { "content-type": "application/json", "x-api-key": chiave, "anthropic-version": "2023-06-01" },
        body: JSON.stringify(corpo),
      });
      const d: any = await r.json().catch(() => null);
      if (r.status === 400 && !senzaSforzoV && /effort|output_config/i.test(JSON.stringify(d))) { senzaSforzoV = true; continue; }
      if ((r.status === 429 || r.status >= 500) && tentativo < 2) { await new Promise((ok) => setTimeout(ok, 2000)); continue; }
      if (!r.ok) return { giusta: null, motivo: `sonnet ${r.status} ${taglia(JSON.stringify(d), 160)}`, tin: 0, tout: 0 };
      const tin = Number(d?.usage?.input_tokens) || 0, tout = Number(d?.usage?.output_tokens) || 0;
      const t = String(d?.content?.find((b: any) => b?.type === "text")?.text ?? "");
      const i = t.indexOf("{"), j = t.lastIndexOf("}");
      if (i < 0 || j <= i) return { giusta: null, motivo: d?.stop_reason === "max_tokens" ? "risposta tagliata" : "risposta senza JSON", tin, tout };
      try {
        const o = JSON.parse(t.slice(i, j + 1));
        return { giusta: o?.giusta === true ? true : o?.giusta === false ? false : null, motivo: taglia(o?.motivo, 200), tin, tout };
      } catch { return { giusta: null, motivo: "JSON non valido", tin, tout }; }
    } catch (e) {
      if (tentativo < 2) continue;
      return { giusta: null, motivo: (e as Error).message, tin: 0, tout: 0 };
    }
  }
  return { giusta: null, motivo: "nessuna risposta", tin: 0, tout: 0 };
}

/// Per un dettaglio «mai detto», la prova che il secondo controllo da solo non può vedere: in quante frasi salvate (gli ultimi 3 giorni,
/// tutti i dispositivi) e in quanti riassunti di conversazioni (tutti) compare. Prima prova (8 dic): Sonnet ha scartato «porta il 44
/// di scarpe» perché «potrebbe venire da prima»; il 44 non c'è in nessuna frase né in nessun riassunto.
async function provaDettaglio(dettaglio: string): Promise<string> {
  const d = dettaglio.trim();
  if (norma(d).length < 2) return "";
  const re = `\\m${d.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\M`;
  const [r] = await sql`select
      (select count(*) from public.jarvis_giornata where signore ~* ${re}) as dal_signore,
      (select count(*) from public.jarvis_giornata where jarvis ~* ${re} or jarvis_fuori ~* ${re}) as da_jarvis,
      (select count(*) from public.jarvis_episodi where riassunto ~* ${re}) as riassunti,
      (select min(creato) from public.jarvis_giornata) as dal`;
  return `\n\nCONTROLLO DEL CODICE su «${d}»: detto dal signore in ${r.dal_signore} frasi salvate (tutte le conversazioni dal ${oraRoma(new Date(r.dal))}), ` +
    `da JARVIS in ${r.da_jarvis}, presente in ${r.riassunti} riassunti di conversazioni (tutti, dal 12 novembre).`;
}

/// Passa le proposte dal secondo controllo e le segna: sbagliata → scartata; giusta → verificata; non riuscito → resta da controllare.
async function secondoControllo(lista: { p: Proposta; frasi: string[] }[], chiamate: { tin: number; tout: number; ms: number }[]) {
  await aGruppi(lista, IN_PARALLELO, async ({ p, frasi }) => {
    const t1 = Date.now();
    const extra = p.tipo === "fonte_non_detto" ? await provaDettaglio(String((p.proposta as any)?.dettaglio ?? "")).catch(() => "") : "";
    const v = await verifica(descrivi(p, frasi) + extra);
    if (v.tin || v.tout) chiamate.push({ tin: v.tin, tout: v.tout, ms: Date.now() - t1 });
    if (v.giusta === false) { p.stato = "scartata"; p.nota = `secondo controllo: ${v.motivo}`; }
    p.proposta = { ...(p.proposta ?? {}), verificata: v.giusta, ...(v.giusta === null ? { verifica_non_riuscita: v.motivo } : { secondo_controllo: v.motivo }) };
  });
}

/// I costi, una riga per chiamata come le altre (servizio claude: entrano nella sezione Costi).
async function segnaCosti(chiamate: { tin: number; tout: number; ms: number }[], etichetta: string, app: Record<string, unknown>) {
  if (!chiamate.length) return;
  await sql`insert into public.jarvis_consumi ${sql(chiamate.map((c) => ({
    servizio: "claude", modello: etichetta, token_in: c.tin, token_out: c.tout, ms_totale: c.ms, esito: "sonno",
    app: sql.json({ organo: "sonno", ...app } as any) })))}`;
}

/// Solo il secondo controllo, sulle proposte già scritte e non ancora controllate (al massimo 100 a giro). Una proposta su un ricordo
/// che nel frattempo è cambiato non vale più: si scarta senza chiedere niente a nessuno.
async function verificaScritte(notte: string | null, t0: number) {
  const righe: any[] = await sql`
    select s.id, s.tipo, s.tabella, s.elemento, s.testo, s.altro_tabella, s.altro, s.altro_testo, s.proposta,
      case s.tabella when 'fatto' then (select fatto from public.jarvis_memoria where id = s.elemento)
                     else (select testo from public.jarvis_ricordi where id = s.elemento) end as testo_ora,
      case s.altro_tabella when 'fatto' then (select fatto from public.jarvis_memoria where id = s.altro)
                           when 'ricordo' then (select testo from public.jarvis_ricordi where id = s.altro) end as altro_ora,
      m.categoria, m.creata as nato,
      greatest(m.creata, coalesce((select max(h.quando) from public.jarvis_memoria_storia h
                                    where h.memoria_id = m.id and h.motivo = 'modificato'), m.creata)) as scritto
      from public.jarvis_sonno s left join public.jarvis_memoria m on s.tabella = 'fatto' and m.id = s.elemento
     where s.stato = 'proposta' and s.tipo = any(${AZIONI}::text[]) and (s.proposta->>'verificata') is null
       and (${notte}::date is null or s.notte = ${notte}::date)
     order by s.id limit 100`;
  const lista: { p: Proposta; frasi: string[]; id: number }[] = [];
  const cambiati: number[] = [];
  for (const r of righe) {
    const p: Proposta = { tipo: String(r.tipo), tabella: r.tabella === "ricordo" ? "ricordo" : "fatto", elemento: Number(r.elemento),
      testo: String(r.testo ?? ""), ...(r.altro_tabella ? { altro_tabella: r.altro_tabella === "ricordo" ? "ricordo" : "fatto", altro: Number(r.altro),
      altro_testo: String(r.altro_testo ?? "") } : {}), proposta: r.proposta ?? {} };
    const cambiato = r.testo_ora == null || taglia(r.testo_ora, 1000) !== p.testo
      || (p.altro_tabella && (r.altro_ora == null || taglia(r.altro_ora, 1000) !== p.altro_testo));
    if (cambiato) { cambiati.push(Number(r.id)); continue; }
    const frasi = p.tipo.startsWith("fonte_") && p.tabella === "fatto" && r.nato
      ? await conversazione({ tabella: "fatto", id: p.elemento, testo: p.testo, categoria: String(r.categoria ?? ""), nato: new Date(r.nato),
          scritto: new Date(r.scritto), sim: 1 })
      : [];
    lista.push({ p, frasi, id: Number(r.id) });
  }
  const chiamateV: { tin: number; tout: number; ms: number }[] = [];
  await secondoControllo(lista, chiamateV);
  for (const { p, id } of lista)
    await sql`update public.jarvis_sonno set stato = ${p.stato ?? "proposta"}, nota = ${p.nota ?? null}, proposta = ${sql.json(p.proposta as any)} where id = ${id}`;
  if (cambiati.length)
    await sql`update public.jarvis_sonno set stato = 'scartata', nota = 'il ricordo è cambiato dopo quella notte' where id = any(${cambiati}::bigint[])`;
  await segnaCosti(chiamateV, ETICHETTA_V, { secondo_controllo: true, solo_verifica: true });
  const vin = chiamateV.reduce((s, c) => s + c.tin, 0), vout = chiamateV.reduce((s, c) => s + c.tout, 0);
  const esito = (x: boolean | null) => lista.filter(({ p }) => (p.proposta as any)?.verificata === x).length;
  return { verificate: lista.length, giuste: esito(true), sbagliate: esito(false), non_riuscite: esito(null), cambiate_nel_frattempo: cambiati.length,
    token_in: vin, token_out: vout, dollari: +((vin * PREZZO_V_IN + vout * PREZZO_V_OUT) / 1e6).toFixed(4), ms: Date.now() - t0,
    dettaglio: lista.map(({ p, id }) => ({ id, tipo: p.tipo, elemento: `${p.tabella} ${p.elemento}`, altro: p.altro ? `${p.altro_tabella} ${p.altro}` : null,
      giusta: (p.proposta as any)?.verificata ?? null, motivo: (p.proposta as any)?.secondo_controllo ?? (p.proposta as any)?.verifica_non_riuscita ?? null })) };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ errore: "solo POST" }, 405);
  const interna = req.headers.get("x-chiave-interna") ?? "";
  let autorizzato = false;
  if (interna) { try { const [r] = await sql`select public.verifica_chiave_interna(${interna}) as ok`; autorizzato = r?.ok === true; } catch { /* resta no */ } }
  if (!autorizzato) return json({ errore: "parola d'ordine errata" }, 401);
  const corpo: any = await req.json().catch(() => ({}));
  const t0 = Date.now();
  if (corpo?.verifica === true) {
    try { return json(await verificaScritte(typeof corpo.notte === "string" ? corpo.notte : null, t0)); }
    catch (e) { return json({ errore: (e as Error).message }, 500); }
  }
  const a = corpo?.a ? new Date(corpo.a) : new Date();
  const da = corpo?.da ? new Date(corpo.da) : new Date(a.getTime() - 24 * 3_600_000);
  if (isNaN(a.getTime()) || isNaN(da.getTime()) || !(da < a)) return json({ errore: "intervallo non valido" }, 400);
  const max = Math.min(200, Math.max(1, Number(corpo?.max) || 50));
  const prova = corpo?.prova === true;
  const giro = crypto.randomUUID(), notte = giornoRoma(a);

  try {
    // 1. RIPASSO: i ricordi nati o riscritti nella finestra, con i vicini vecchi e le frasi d'origine (solo SQL, gratis)
    const voci: Voce[] = (await sql`
      select 'fatto' as tabella, m.id, m.fatto as testo, coalesce(m.categoria, '') as categoria, m.creata as nato,
             greatest(m.creata, coalesce((select max(s.quando) from public.jarvis_memoria_storia s
                                           where s.memoria_id = m.id and s.motivo = 'modificato'), m.creata)) as scritto
        from public.jarvis_memoria m
       where m.vettore_g is not null and ((m.creata >= ${da} and m.creata < ${a})
          or exists (select 1 from public.jarvis_memoria_storia s where s.memoria_id = m.id and s.motivo = 'modificato'
                       and s.quando >= ${da} and s.quando < ${a}))
      union all
      select 'ricordo', r.id, r.testo, 'ricordo ' || coalesce(r.tipo, ''), r.creato, r.creato from public.jarvis_ricordi r
       where r.creato >= ${da} and r.creato < ${a} and r.vettore_g is not null
      order by 6`).map((r: any): Voce => ({ tabella: r.tabella === "ricordo" ? "ricordo" : "fatto", id: Number(r.id), testo: String(r.testo ?? ""),
        categoria: String(r.categoria ?? ""), nato: new Date(r.nato), scritto: new Date(r.scritto), sim: 1 }));
    const preparati = await aGruppi(voci, IN_PARALLELO, async (v) => ({ v, simili: await vicini(v, notte), frasi: await conversazione(v) }));
    const scelti = preparati.length > max
      ? [...preparati].sort((x, y) => (y.simili[0]?.sim ?? 0) - (x.simili[0]?.sim ?? 0)).slice(0, max)
      : preparati;
    const daGiudicare = scelti.filter((p) => p.simili.length > 0 || p.frasi.length > 0);   // niente da controllare: niente chiamata

    // 2. FONTE e UNA ENTRA, UNA ESCE: un giudizio di Haiku per ricordo
    const proposte: Proposta[] = [];
    const chiamate: { tin: number; tout: number; ms: number }[] = [];
    const falliti: string[] = [];
    const frasiDi = new Map<string, string[]>();
    let conFonte = 0;
    await aGruppi(daGiudicare, IN_PARALLELO, async ({ v, simili, frasi }) => {
      frasiDi.set(`${v.tabella} ${v.id}`, frasi);
      const quando = v.scritto.getTime() > v.nato.getTime() + 60_000 ? `nato ${oraRoma(v.nato)}, riscritto ${oraRoma(v.scritto)}` : `nato ${oraRoma(v.nato)}`;
      const testo = `RICORDO NUOVO (${v.tabella} ${v.id}, ${v.categoria || "senza categoria"}, ${quando}):\n${taglia(v.testo, 500)}\n\n` +
        (frasi.length ? `CONVERSAZIONE DA CUI È NATO (dalla frase più vecchia):\n${frasi.join("\n")}\n\n` : "") +
        `RICORDI VECCHI SIMILI:\n${simili.length
          ? simili.map((s) => `- ${s.tabella} ${s.id} (${s.categoria || "senza categoria"}, ${oraRoma(s.nato)}, somiglianza ${s.sim.toFixed(2)}): ${taglia(s.testo, 400)}`).join("\n")
          : "(nessuno)"}`;
      const t1 = Date.now();
      const { g, tin, tout, errore } = await giudica(testo);
      if (tin || tout) chiamate.push({ tin, tout, ms: Date.now() - t1 });
      if (!g) { falliti.push(`${v.tabella} ${v.id}: ${errore ?? "?"}`); return; }
      const base = { tabella: v.tabella, elemento: v.id, testo: taglia(v.testo, 1000) };
      if (frasi.length) {
        conFonte++;
        const f = g.fonte === "ok" ? "fonte_ok" : g.fonte === "corregge" ? "fonte_corregge" : g.fonte === "non_detto" ? "fonte_non_detto" : "fonte_dubbio";
        const signore = frasi.filter((l) => l.startsWith("- Signore:")).map((l) => l.slice(10)).join(" | ");
        if (f === "fonte_corregge") {
          // vale solo con le parole vere del signore, se toglie o cambia qualcosa e se quello che mette di nuovo viene da lui
          const citazione = norma(String(g.citazione ?? "")), correzione = taglia(g.correzione, 500);
          const tolto = contenuto(v.testo, correzione).manca, nuovo = contenuto(correzione, v.testo).manca;
          const daLui = radici(signore), estranee = nuovo.filter((r) => !daLui.has(r));
          const nota = citazione.length < 3 || !norma(signore).includes(citazione) ? "la citazione non è nelle parole del signore"
            : !correzione || !tolto.length ? "non toglie né cambia niente: aggiunge e basta"
            : estranee.length ? `aggiunge parole che il signore non ha detto: ${estranee.join(", ")}` : "";
          proposte.push({ ...base, tipo: f, proposta: { correzione, citazione: taglia(g.citazione, 300), tolto },
            ...(nota ? { stato: "scartata" as const, nota } : {}) });
        } else if (f === "fonte_non_detto") {
          // il dettaglio deve stare nel ricordo e mancare in tutta la conversazione (anche nelle risposte di JARVIS)
          const dettaglio = taglia(g.dettaglio, 120), d = norma(dettaglio);
          const nota = d.length < 2 || !norma(v.testo).includes(d) ? "il dettaglio non è nel ricordo"
            : norma(frasi.join(" | ")).includes(d) ? "il dettaglio è nella conversazione" : "";
          proposte.push({ ...base, tipo: f, proposta: { dettaglio, chiedi_al_signore: true }, ...(nota ? { stato: "scartata" as const, nota } : {}) });
        } else {
          proposte.push({ ...base, tipo: f });
        }
      }
      const visti = new Set<string>();
      for (const rel of (Array.isArray(g.relazioni) ? g.relazioni : []) as Relazione[]) {
        const tab: Tab = rel?.tabella === "ricordo" ? "ricordo" : "fatto";
        const s = simili.find((x) => x.id === Number(rel?.id) && x.tabella === tab);
        const tipo = String(rel?.tipo ?? "");
        if (!s || !RELAZIONI.has(tipo) || tipo === "diverso" || visti.has(`${tab} ${s.id}`)) continue;   // solo i ricordi mostrati, una volta
        visti.add(`${tab} ${s.id}`);
        const siPerde = taglia(rel?.si_perde, 200), aggiunge = taglia(rel?.aggiunge, 200);
        const nuovo = { tabella: v.tabella, id: v.id }, vecchio = { tabella: s.tabella, id: s.id };
        const stessa = s.tabella === v.tabella;
        // chi si ritirerebbe: con «uguale» il nuovo (o, fra un fatto e un ricordo, il fatto); con «aggiorna» il vecchio.
        // Il codice controlla che di lui non si perda niente: le sue parole piene e i suoi numeri devono stare in quello che resta.
        const ritiraNuovo = tipo === "uguale" && (stessa || v.tabella === "fatto");
        const ritiraVecchio = (tipo === "uguale" && !stessa && v.tabella === "ricordo") || (tipo === "aggiorna" && stessa);
        let nota = "";
        if (ritiraNuovo || ritiraVecchio) {
          const c = ritiraNuovo ? contenuto(v.testo, s.testo) : contenuto(s.testo, v.testo);
          if (c.quota < CONTENUTO_MIN || c.numeri.length) nota = `si perderebbe: ${c.manca.join(", ")} (resta il ${Math.round(c.quota * 100)}%)`;
        }
        const proposta: Record<string, unknown> = !stessa
          ? tipo === "uguale"
            ? { tieni: v.tabella === "ricordo" ? nuovo : vecchio, ritira: v.tabella === "ricordo" ? vecchio : nuovo, perche: "stesso ricordo in due tabelle: resta quello col posto, la foto o la data" }
            : { chiedi_al_signore: true }
          : tipo === "uguale" ? { tieni: vecchio, ritira: nuovo, rinforza: vecchio }
          : tipo === "aggiorna" ? { tieni: nuovo, ritira: vecchio, perche: "superato" }
          : { tieni: nuovo, ritira: vecchio, in_attesa: true, chiedi_al_signore: true };
        proposte.push({ ...base, tipo, altro_tabella: s.tabella, altro: s.id, altro_testo: taglia(s.testo, 1000), somiglianza: +s.sim.toFixed(3),
          motivo: taglia(rel?.motivo, 200), proposta: { ...proposta, ...(siPerde ? { si_perde: siPerde } : {}), ...(aggiunge ? { aggiunge } : {}) },
          ...(nota ? { stato: "scartata" as const, nota } : {}) });
      }
    });

    // 3. LEGAMI: i fatti nati insieme che parlano della stessa cosa (solo SQL)
    const idFatti = voci.filter((v) => v.tabella === "fatto" && v.nato >= da && v.nato < a).map((v) => v.id);   // solo i nati nella finestra
    const legami: any[] = idFatti.length ? await sql`
      select a.id as a, b.id as b, a.fatto as ta, b.fatto as tb, 1 - (a.vettore_g <=> b.vettore_g) as sim
        from public.jarvis_memoria a join public.jarvis_memoria b
          on b.id <> a.id and b.creata between a.creata - interval '3 minutes' and a.creata + interval '3 minutes'
       where a.id = any(${idFatti}::bigint[]) and (a.id < b.id or not (b.id = any(${idFatti}::bigint[])))
         and a.vettore_g is not null and b.vettore_g is not null and 1 - (a.vettore_g <=> b.vettore_g) >= ${SOGLIA_LEGAME}` : [];
    for (const l of legami) proposte.push({ tipo: "legame", tabella: "fatto", elemento: Number(l.a), testo: taglia(l.ta, 1000),
      altro_tabella: "fatto", altro: Number(l.b), altro_testo: taglia(l.tb, 1000), somiglianza: +Number(l.sim).toFixed(3), motivo: "nati insieme",
      proposta: { lega: [Number(l.a), Number(l.b)] } });

    // 4. SECONDO CONTROLLO: Sonnet sulle poche proposte che cambierebbero la memoria o farebbero una domanda al signore
    const chiamateV: { tin: number; tout: number; ms: number }[] = [];
    const daVerificare = proposte.filter((p) => p.stato !== "scartata" && AZIONI.includes(p.tipo))
      .map((p) => ({ p, frasi: p.tipo.startsWith("fonte_") ? frasiDi.get(`${p.tabella} ${p.elemento}`) ?? [] : [] }));
    if (corpo?.secondo_controllo !== false) await secondoControllo(daVerificare, chiamateV);

    // le proposte (mai la memoria) e i costi, una riga per chiamata come le altre
    if (!prova && proposte.length) {
      await sql`insert into public.jarvis_sonno ${sql(proposte.map((p) => ({
        notte, giro, tipo: p.tipo, tabella: p.tabella, elemento: p.elemento, testo: p.testo,
        altro_tabella: p.altro_tabella ?? null, altro: p.altro ?? null, altro_testo: p.altro_testo ?? null,
        somiglianza: p.somiglianza ?? null, motivo: p.motivo || null, proposta: p.proposta ? sql.json(p.proposta as any) : null,
        stato: p.stato ?? "proposta", nota: p.nota ?? null })))}`;
    }
    await segnaCosti(chiamate, ETICHETTA, { giro, notte, prova });
    await segnaCosti(chiamateV, ETICHETTA_V, { giro, notte, prova, secondo_controllo: true });
    const tin = chiamate.reduce((s, c) => s + c.tin, 0), tout = chiamate.reduce((s, c) => s + c.tout, 0);
    const vin = chiamateV.reduce((s, c) => s + c.tin, 0), vout = chiamateV.reduce((s, c) => s + c.tout, 0);
    const scartate = proposte.filter((p) => p.stato === "scartata");
    return json({ giro, notte, da: da.toISOString(), a: a.toISOString(), ricordi: voci.length, scelti: scelti.length,
      giudicati: daGiudicare.length, con_fonte: conFonte, chiamate: chiamate.length, errori: falliti.length, falliti: falliti.slice(0, 10),
      verificate: daVerificare.length, scartate: scartate.length,
      perche_scartate: scartate.map((p) => `${p.tipo} ${p.tabella} ${p.elemento}${p.altro ? ` ~ ${p.altro_tabella} ${p.altro}` : ""}: ${p.nota}`).slice(0, 20),
      token_in: tin, token_out: tout, token_in_sonnet: vin, token_out_sonnet: vout,
      dollari: +((tin * PREZZO_IN + tout * PREZZO_OUT + vin * PREZZO_V_IN + vout * PREZZO_V_OUT) / 1e6).toFixed(4), ms: Date.now() - t0,
      conti: Object.fromEntries(TIPI.map((t) => [t, proposte.filter((p) => p.tipo === t && p.stato !== "scartata").length])),
      ...(prova ? { proposte } : {}) });
  } catch (e) {
    return json({ errore: (e as Error).message, giro }, 500);
  }
});
