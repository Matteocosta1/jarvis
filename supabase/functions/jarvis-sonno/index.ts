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
const TIPI = ["fonte_ok", "fonte_corregge", "fonte_dubbio", "uguale", "aggiorna", "contraddice", "legame"];

const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
const taglia = (t: unknown, n: number) => { const s = String(t ?? "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; };
const oraRoma = (d: Date) => new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }).format(d);
const giornoRoma = (d: Date) => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(d);

type Tab = "fatto" | "ricordo";
type Voce = { tabella: Tab; id: number; testo: string; categoria: string; nato: Date; sim: number };
type Relazione = { id?: unknown; tabella?: unknown; tipo?: unknown; motivo?: unknown };
type Giudizio = { fonte?: unknown; correzione?: unknown; relazioni?: unknown };
type Proposta = { tipo: string; tabella: Tab; elemento: number; testo: string; altro_tabella?: Tab; altro?: number; altro_testo?: string;
  somiglianza?: number; motivo?: string; proposta?: Record<string, unknown> };

const SISTEMA = `Sei l'ippocampo di JARVIS durante il sonno: ripassi un ricordo nuovo. Ricevi il ricordo, a volte le frasi della conversazione da cui è nato, e i ricordi vecchi che gli somigliano. Rispondi SOLO con un oggetto JSON, senza altro testo.
1) "fonte", solo se c'è la conversazione (altrimenti ""): "ok" se il ricordo dice quello che il signore ha detto davvero; "corregge" se lo dice in modo sbagliato, e allora in "correzione" scrivi il ricordo giusto, con le stesse parole il più possibile; "dubbio" se dalla conversazione non si capisce.
2) "relazioni": un elemento per ogni ricordo vecchio, con il suo id, la sua tabella e "tipo":
- "uguale": dicono la stessa cosa e il nuovo non aggiunge niente di vero;
- "aggiorna": è la stessa cosa ma cambiata, oppure il nuovo la dice in modo più completo o più preciso: il nuovo prende il posto del vecchio;
- "contraddice": dicono cose opposte sulla stessa cosa e non si capisce quale valga;
- "diverso": parlano di cose diverse anche se si somigliano (due persone, due posti, due momenti, due argomenti).
Nel dubbio: "diverso". "motivo": poche parole.
Formato esatto: {"fonte":"ok","correzione":"","relazioni":[{"id":123,"tabella":"fatto","tipo":"diverso","motivo":"poche parole"}]}`;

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
      categoria: String(r.categoria ?? ""), nato: new Date(r.nato), sim: Number(r.sim) }))
    .filter((r: Voce) => r.sim >= SOGLIA_VICINO).sort((a: Voce, b: Voce) => b.sim - a.sim).slice(0, MAX_VICINI);
}

/// Le frasi da cui è nato un fatto del signore (le opinioni di JARVIS e i ricordi non si controllano con la fonte).
async function conversazione(v: Voce): Promise<string[]> {
  if (v.tabella !== "fatto" || v.categoria === "jarvis") return [];
  const battute = await sql`select signore, jarvis, jarvis_fuori from public.jarvis_giornata
    where creato >= ${new Date(v.nato.getTime() - 10 * 60_000)} and creato <= ${new Date(v.nato.getTime() + 60_000)}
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
    // 1. RIPASSO: i ricordi nati nella finestra, con i vicini vecchi e le frasi d'origine (solo SQL, gratis)
    const voci: Voce[] = (await sql`
      select 'fatto' as tabella, id, fatto as testo, coalesce(categoria, '') as categoria, creata as nato from public.jarvis_memoria
       where creata >= ${da} and creata < ${a} and vettore_g is not null
      union all
      select 'ricordo', id, testo, 'ricordo ' || coalesce(tipo, ''), creato from public.jarvis_ricordi
       where creato >= ${da} and creato < ${a} and vettore_g is not null
      order by 5`).map((r: any): Voce => ({ tabella: r.tabella === "ricordo" ? "ricordo" : "fatto", id: Number(r.id), testo: String(r.testo ?? ""),
        categoria: String(r.categoria ?? ""), nato: new Date(r.nato), sim: 1 }));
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
      const testo = `RICORDO NUOVO (${v.tabella} ${v.id}, ${v.categoria || "senza categoria"}, nato ${oraRoma(v.nato)}):\n${taglia(v.testo, 500)}\n\n` +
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
        const f = g.fonte === "ok" ? "fonte_ok" : g.fonte === "corregge" ? "fonte_corregge" : "fonte_dubbio";
        proposte.push({ ...base, tipo: f, ...(f === "fonte_corregge" && g.correzione ? { proposta: { correzione: taglia(g.correzione, 500) } } : {}) });
      }
      const visti = new Set<string>();
      for (const rel of (Array.isArray(g.relazioni) ? g.relazioni : []) as Relazione[]) {
        const tab: Tab = rel?.tabella === "ricordo" ? "ricordo" : "fatto";
        const s = simili.find((x) => x.id === Number(rel?.id) && x.tabella === tab);
        const tipo = String(rel?.tipo ?? "");
        if (!s || !RELAZIONI.has(tipo) || tipo === "diverso" || visti.has(`${tab} ${s.id}`)) continue;   // solo i ricordi mostrati, una volta
        visti.add(`${tab} ${s.id}`);
        const nuovo = { tabella: v.tabella, id: v.id }, vecchio = { tabella: s.tabella, id: s.id };
        const proposta: Record<string, unknown> = s.tabella !== v.tabella
          ? tipo === "uguale"
            ? { tieni: v.tabella === "ricordo" ? nuovo : vecchio, ritira: v.tabella === "ricordo" ? vecchio : nuovo, perche: "stesso ricordo in due tabelle: resta quello col posto, la foto o la data" }
            : { chiedi_al_signore: true }
          : tipo === "uguale" ? { tieni: vecchio, ritira: nuovo, rinforza: vecchio }
          : tipo === "aggiorna" ? { tieni: nuovo, ritira: vecchio, perche: "superato" }
          : { tieni: nuovo, ritira: vecchio, in_attesa: true, chiedi_al_signore: true };
        proposte.push({ ...base, tipo, altro_tabella: s.tabella, altro: s.id, altro_testo: taglia(s.testo, 1000), somiglianza: +s.sim.toFixed(3),
          motivo: taglia(rel?.motivo, 200), proposta });
      }
    });

    // 3. LEGAMI: i fatti nati insieme che parlano della stessa cosa (solo SQL)
    const idFatti = voci.filter((v) => v.tabella === "fatto").map((v) => v.id);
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
        somiglianza: p.somiglianza ?? null, motivo: p.motivo || null, proposta: p.proposta ? sql.json(p.proposta as any) : null })))}`;
    }
    if (chiamate.length) {
      await sql`insert into public.jarvis_consumi ${sql(chiamate.map((c) => ({
        servizio: "claude", modello: ETICHETTA, token_in: c.tin, token_out: c.tout, ms_totale: c.ms, esito: "sonno",
        app: sql.json({ organo: "sonno", giro, notte, prova } as any) })))}`;
    }
    const tin = chiamate.reduce((s, c) => s + c.tin, 0), tout = chiamate.reduce((s, c) => s + c.tout, 0);
    return json({ giro, notte, da: da.toISOString(), a: a.toISOString(), ricordi: voci.length, scelti: scelti.length,
      giudicati: daGiudicare.length, con_fonte: conFonte, chiamate: chiamate.length, errori: falliti.length, falliti: falliti.slice(0, 10),
      token_in: tin, token_out: tout, dollari: +((tin * PREZZO_IN + tout * PREZZO_OUT) / 1e6).toFixed(4), ms: Date.now() - t0,
      conti: Object.fromEntries(TIPI.map((t) => [t, proposte.filter((p) => p.tipo === t).length])),
      ...(prova ? { proposte } : {}) });
  } catch (e) {
    return json({ errore: (e as Error).message, giro }, 500);
  }
});
