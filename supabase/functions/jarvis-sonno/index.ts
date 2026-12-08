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
// Costi in jarvis_consumi come le altre chiamate (servizio claude: entrano nella sezione Costi) ma col modello
// «claude-haiku-5-5 (sonno)»: prezzo di Haiku, riga a parte, nessuna confusione col riscaldo della cache di JARVIS.
// Chiamata: POST con x-chiave-interna. Corpo: { da?, a? (ISO; di base le 24 ore prima di adesso), max? (≤ 200), prova? }.
// Con prova: true non scrive nemmeno le proposte: le restituisce. Tabella: migrazione «jarvis_sonno» dell'8 dic.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import postgres from "https://deno.land/x/postgresjs@v3.4.5/mod.js";

const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, { prepare: false, max: 4 });
const MODELLO = "claude-haiku-5-5", ETICHETTA = `${MODELLO} (sonno)`;
const PREZZO_IN = 0.10, PREZZO_OUT = 0.50;   // $ per milione di token, sotto i 100.000 per richiesta
const SOGLIA_VICINO = 0.80, SOGLIA_LEGAME = 0.72, MAX_VICINI = 5, MAX_BATTUTE = 8, IN_PARALLELO = 4;
const RELAZIONI = new Set(["uguale", "aggiorna", "contraddice", "diverso"]);
const TIPI = ["fonte_ok", "fonte_corregge", "fonte_non_detto", "fonte_dubbio", "uguale", "aggiorna", "contraddice", "legame"];
const CONTENUTO_MIN = 0.8;   // per ritirare un ricordo, almeno l'80% delle sue parole piene (e tutti i numeri) deve stare in quello che resta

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

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ errore: "solo POST" }, 405);
  const interna = req.headers.get("x-chiave-interna") ?? "";
  let autorizzato = false;
  if (interna) { try { const [r] = await sql`select public.verifica_chiave_interna(${interna}) as ok`; autorizzato = r?.ok === true; } catch { /* resta no */ } }
  if (!autorizzato) return json({ errore: "parola d'ordine errata" }, 401);
  const corpo: any = await req.json().catch(() => ({}));
  const t0 = Date.now();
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
    let conFonte = 0;
    await aGruppi(daGiudicare, IN_PARALLELO, async ({ v, simili, frasi }) => {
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

    // le proposte (mai la memoria) e i costi, una riga per chiamata come le altre
    if (!prova && proposte.length) {
      await sql`insert into public.jarvis_sonno ${sql(proposte.map((p) => ({
        notte, giro, tipo: p.tipo, tabella: p.tabella, elemento: p.elemento, testo: p.testo,
        altro_tabella: p.altro_tabella ?? null, altro: p.altro ?? null, altro_testo: p.altro_testo ?? null,
        somiglianza: p.somiglianza ?? null, motivo: p.motivo || null, proposta: p.proposta ? sql.json(p.proposta as any) : null,
        stato: p.stato ?? "proposta", nota: p.nota ?? null })))}`;
    }
    if (chiamate.length) {
      await sql`insert into public.jarvis_consumi ${sql(chiamate.map((c) => ({
        servizio: "claude", modello: ETICHETTA, token_in: c.tin, token_out: c.tout, ms_totale: c.ms, esito: "sonno",
        app: sql.json({ organo: "sonno", giro, notte, prova } as any) })))}`;
    }
    const tin = chiamate.reduce((s, c) => s + c.tin, 0), tout = chiamate.reduce((s, c) => s + c.tout, 0);
    const scartate = proposte.filter((p) => p.stato === "scartata");
    return json({ giro, notte, da: da.toISOString(), a: a.toISOString(), ricordi: voci.length, scelti: scelti.length,
      giudicati: daGiudicare.length, con_fonte: conFonte, chiamate: chiamate.length, errori: falliti.length, falliti: falliti.slice(0, 10),
      scartate: scartate.length, perche_scartate: scartate.map((p) => `${p.tipo} ${p.tabella} ${p.elemento}${p.altro ? ` ~ ${p.altro_tabella} ${p.altro}` : ""}: ${p.nota}`).slice(0, 20),
      token_in: tin, token_out: tout, dollari: +((tin * PREZZO_IN + tout * PREZZO_OUT) / 1e6).toFixed(4), ms: Date.now() - t0,
      conti: Object.fromEntries(TIPI.map((t) => [t, proposte.filter((p) => p.tipo === t && p.stato !== "scartata").length])),
      ...(prova ? { proposte } : {}) });
  } catch (e) {
    return json({ errore: (e as Error).message, giro }, 500);
  }
});
