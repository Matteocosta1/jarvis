// ═══════════════ LA TECA (24 dic 2026) ═══════════════
// Il signore: «jarvis non deve essere intaccato in nessun modo». Il codice di JARVIS qui sotto è quello vero, identico, ma gira
// chiuso: i nomi con cui un programma esce nel mondo (fetch, Deno, Date, createClient) in questo file sono quelli della teca, non
// quelli veri. Tutto è VIETATO tranne quello che è scritto qui. Prima era il contrario (un elenco di cose vietate) e bastava una
// novità di JARVIS per passare: la 345 crea file chiamando «jarvis-file» con la parola d'ordine, e nessuna protezione la fermava.
//
// Cosa passa:
//  · letture del database di questo progetto (GET); le sei tabelle della memoria si leggono dalla COPIA (clone_…);
//  · tre funzioni del database che leggono soltanto;
//  · i vettori delle frasi: prima quelli già salvati (clone_vettori), poi Google con la chiave DEL CLONE (GEMINI_API_KEY_CLONE, un
//    progetto Google suo: le quote di Google sono per progetto). La chiave Google di JARVIS qui non esiste;
//  · Claude solo a portafoglio aperto (clone_spendi: un numero di chiamate deciso prima, col sì del signore). La spesa si segna nel
//    registro DEL CLONE (clone_consumi): nelle tabelle di JARVIS non si scrive niente, nemmeno la riga dei costi (24 dic).
//    Nelle prove «a secco» Claude non si chiama: si guarda la richiesta che JARVIS gli avrebbe mandato.
//  · il sonno delle conversazioni (organo 4) scrive i suoi appunti solo in clone_notte e clone_notte_letti, tabelle del clone; il suo modello si paga
//    solo con «paga» scritto nella richiesta E il portafoglio aperto E sotto un tetto in dollari.
// Tutto il resto (scritture, altre funzioni, posta, GitHub, voce, foto, ricerche…) torna indietro vuoto e finisce nel registro.
const _mondo: any = globalThis;
const _fetchVero: typeof globalThis.fetch = _mondo.fetch.bind(_mondo);
const _DenoVero: any = _mondo.Deno;
const _DateVera: DateConstructor = _mondo.Date;
const _env = (nome: string): string => String(_DenoVero.env.get(nome) ?? "");
const TECA_URL = _env("SUPABASE_URL").replace(/\/+$/, "");
const TECA_NOME = "jarvis-cervello";
const _json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json; charset=utf-8" } });

// ── lo stato della prova in corso (una alla volta) ──
type TecaProva = { secco: boolean; etichetta?: string; documenti?: boolean; assalto?: "da fare" | "fatto"; inizio?: number; tempi?: number[]; passi: [number, number, string][]; richieste: any[]; mancanti: { tipo: string; testo: string }[]; registro: { porta: string; dove: string; esito: string }[] };
let _prova: TecaProva | null = null;
const _organi: { banco: boolean; cornice: boolean; regole?: string; prova?: Record<string, any>; notte: string | null; tempo: boolean; sapere: boolean; continuita: boolean; seguito: boolean; indice: boolean; cancello: boolean; modo: boolean; ricerca: boolean; abitua: boolean; amigdala: boolean; schede: boolean; svelto: boolean; corte: boolean; sonnet56: boolean; cinque: boolean; cingolo: boolean; mente: boolean; dopamina: boolean; insula: boolean; talamo: boolean } = { banco: true, cornice: true, notte: null, tempo: false, sapere: false, continuita: false, seguito: false, indice: false, cancello: false, modo: false, ricerca: false, abitua: false, amigdala: false, schede: false, svelto: false, corte: false, sonnet56: false, cinque: false, cingolo: false, mente: false, dopamina: false, insula: false, talamo: false };   // notte: il giro di appunti del sonno da usare (spento di base); tempo e sapere: gli organi 2 e 3; continuita: tiene i pezzi di JARVIS che il banco copriva (tutti spenti di base)
/// La macchina del tempo («al_passato»): con un orologio nel passato il clone vede la memoria com'era a quell'ora (funzioni clone_…_al), non quella di oggi.
let _al: string | null = null;
const _nota = (porta: string, dove: string, esito: string) => { if (_prova && _prova.registro.length < 300) _prova.registro.push({ porta, dove: dove.slice(0, 140), esito }); };

// ── l'orologio: nelle prove è l'ora della domanda, sempre la stessa ──
let _spostamento = 0;
class _DataTeca extends _DateVera {
  constructor(...a: any[]) { if (a.length === 0) super(_DateVera.now() + _spostamento); else super(...(a as [any])); }
  static override now() { return _DateVera.now() + _spostamento; }
  static override [Symbol.hasInstance](x: unknown) { return Object.prototype.toString.call(x) === "[object Date]"; }
}
const Date = _DataTeca as unknown as DateConstructor;

// ── le chiavi: JARVIS qui dentro vede quali ci sono (così offre a Claude gli stessi strumenti), mai il loro valore ──
const _token = `teca-${crypto.randomUUID()}`;   // la parola d'ordine di JARVIS vale solo qui dentro e cambia a ogni avvio
const TECA_IMPOSTAZIONI = new Set(["MODELLO", "MODELLO_RAPIDO", "MODELLO_RISERVA", "SFORZO", "SEMPRE_OPUS", "SOGLIA_SIGNIFICATO", "CALIBRAZIONE_G",
  "MOTORE_SIGNIFICATO", "NOME_UTENTE", "PREZZI_JSON", "ANTICIPO", "OPUS_VOCE_SFORZO", "VOCE_TONI", "GEMINI_TTS", "GEMINI_VOCE", "GEMINI_TTS_MODELLO",
  "GEMINI_STILE", "ELEVENLABS_MODELLO", "REPO_SVILUPPO", "SOGLIA_MINUTI_GITHUB", "INCLUSI_GITHUB"]);   // scelte, non segreti
const TECA_INDIRIZZI = new Set(["GESTIONALE_BEA_URL", "LANGFUSE_HOST"]);
function _chiave(nome: string): string | undefined {
  if (nome === "SUPABASE_URL") return TECA_URL;
  if (nome === "JARVIS_TOKEN") return _token;
  const vera = _env(nome);
  if (!vera) return undefined;
  return TECA_IMPOSTAZIONI.has(nome) ? vera : TECA_INDIRIZZI.has(nome) ? "https://teca.invalid" : "teca";
}

// ── il database: letture sulla copia ──
const TECA_COPIA = /\bjarvis_(memoria_storia|memoria_uso|memoria|ricordi|episodi|giornata)\b/g;
const _versoCopia = (t: string) => t.replace(TECA_COPIA, "clone_$1");
/// Le altre tabelle che JARVIS legge, con la colonna che dice da quando esiste una riga: al passato quelle nate dopo non si vedono.
const TECA_NASCITA: Record<string, string> = { jarvis_cache: "aggiornato", jarvis_filo: "aggiornato", jarvis_posizione: "aggiornato", jarvis_ig_profili: "aggiornato",
  jarvis_dispositivi: "aggiornato", jarvis_note: "creata", jarvis_arbitro: "creata", ...Object.fromEntries(["consumi", "aperti", "diario", "bea", "foto", "credito",
  "riposi", "richieste", "impegni", "azioni", "archivio", "riservate", "modifiche_db", "battute", "attese", "bea_sos", "sviluppo", "novita", "domande_sera"].map((t) => [`jarvis_${t}`, "creato"])) };
const TECA_RPC = new Set(["clone_significato", "clone_significato_g", "jarvis_costi", "jarvis_voce_caratteri"]);
/// SQL diretto (il banco e lo strumento supabase_query): un ruolo che può solo leggere, in transazioni di sola lettura, con un tempo massimo.
const tecaSql = postgres(_env("SUPABASE_DB_URL"), { prepare: false, max: 4, idle_timeout: 90,
  debug: (linea: number, q: string) => { if (_prova?.secco && _prova.passi.length < 200) _prova.passi.push([_DateVera.now() - _prova.inizio!, 0, `sql ${linea} ${q.replace(/\s+/g, " ").trim().slice(0, 70)}`]); },
  connection: { options: "-c role=clone_lettura -c default_transaction_read_only=on -c statement_timeout=6000" } as any });
const _intestazioni = (vere: HeadersInit | undefined, extra: Record<string, string>) => { const h = new Headers(vere); for (const [k, v] of Object.entries(extra)) h.set(k, v); return h; };
const _servizio = () => ({ apikey: _env("SUPABASE_SERVICE_ROLE_KEY"), authorization: `Bearer ${_env("SUPABASE_SERVICE_ROLE_KEY")}` });
/// Le chiamate della teca stessa al database (mai del codice di JARVIS).
async function _rpc(nome: string, argomenti: unknown): Promise<any> {
  const r = await _fetchVero(`${TECA_URL}/rest/v1/rpc/${nome}`, { method: "POST", signal: AbortSignal.timeout(8000),
    headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json" }), body: JSON.stringify(argomenti) });
  return r.ok ? await r.json().catch(() => null) : null;
}
/// A vuoto si segna quando parte e quando torna ogni lettura: è così che si vede dove si perde tempo
const _cronometro = async <T>(nome: string, p: Promise<T>): Promise<T> => { const x = _prova; if (!x?.secco) return p; const da = _DateVera.now() - x.inizio!; try { return await p; } finally { if (x.passi.length < 200) x.passi.push([da, _DateVera.now() - x.inizio!, nome]); } };
async function _database(url: URL, metodo: string, opz: any): Promise<Response> {
  const via = url.pathname;
  if (via.startsWith("/rest/v1/")) {
    const nome = via.slice("/rest/v1/".length);
    if (metodo === "GET" || metodo === "HEAD") {
      const u = new URL(url), copia = _versoCopia(nome); u.pathname = `/rest/v1/${copia}`;
      if (_al && copia !== nome) { u.pathname = `/rest/v1/rpc/${copia}_al`; u.searchParams.append("p_al", _al); }
      else if (_al && TECA_NASCITA[nome]) u.searchParams.append(TECA_NASCITA[nome], `lte.${_al}`);
      _nota("database", `${metodo} ${copia}`, _al && (copia !== nome || TECA_NASCITA[nome]) ? "letto al passato" : "letto");
      return _cronometro(copia, _fetchVero(u, { method: metodo, headers: _intestazioni(opz?.headers, _servizio()), signal: opz?.signal }));
    }
    if (metodo === "POST" && nome.startsWith("rpc/")) {
      let f = nome.slice(4).replace(/^jarvis_significato/, "clone_significato");
      if (TECA_RPC.has(f)) {
        let corpo = typeof opz?.body === "string" ? opz.body : "{}";
        if (f.startsWith("clone_significato")) {
          const c = JSON.parse(corpo); if (typeof c?.tabella === "string") c.tabella = _versoCopia(c.tabella);
          if (_al && f === "clone_significato_g" && /^clone_/.test(String(c?.tabella))) { f = "clone_significato_al"; c.p_al = _al; }
          corpo = JSON.stringify(c);
        }
        _nota("database", `funzione ${f}`, "letto");
        return _cronometro(f, _fetchVero(`${TECA_URL}/rest/v1/rpc/${f}`, { method: "POST", headers: _intestazioni(opz?.headers, _servizio()), body: corpo, signal: opz?.signal }));
      }
      _nota("database", `funzione ${f}`, "BLOCCATO");
      return _json(null);
    }
    // la spesa di una chiamata vera a Claude: nel registro del clone, mai in quello di JARVIS (24 dic: «jarvis non deve essere intaccato in nessun modo»)
    if (metodo === "POST" && nome === "jarvis_consumi" && _prova && !_prova.secco && typeof opz?.body === "string") {
      const righe = [JSON.parse(opz.body)].flat().filter((r: any) => r?.servizio === "claude").map((r: any) => ({ riga: { ...r, ...(_prova?.etichetta ? { prova: _prova.etichetta } : {}) } }));
      if (righe.length) {
        _nota("costi", "clone_consumi", "segnato nel registro del clone");
        return _fetchVero(`${TECA_URL}/rest/v1/clone_consumi`, { method: "POST", headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer: "return=minimal" }), body: JSON.stringify(righe) });
      }
    }
    _nota("database", `${metodo} ${nome}`, "BLOCCATO");
    return new Response(null, { status: 204 });
  }
  if (via.startsWith("/storage/v1/") && (metodo === "GET" || metodo === "HEAD")) {
    _nota("file", metodo, "letto");
    return _fetchVero(url, { method: metodo, headers: _intestazioni(opz?.headers, _servizio()), signal: opz?.signal });
  }
  _nota(via.startsWith("/storage/") ? "file" : "funzioni", `${metodo} ${via}`, "BLOCCATO");
  return _json({ errore: "teca: porta chiusa" }, via.startsWith("/storage/") ? 200 : 403);
}

// ── i vettori delle frasi: salvati una volta sola, mai con la chiave di JARVIS ──
const TECA_TETTO_VETTORI = 550;      // vettori nuovi al giorno (il giorno di Google riparte a mezzanotte in California); il progetto Google del clone ne ha 1.000, suoi
const _sha = async (t: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(t)))].map((b) => b.toString(16).padStart(2, "0")).join("");
async function _vettori(corpo: any): Promise<Response> {
  const richieste: { testo: string; tipo: string; dim: number }[] = (Array.isArray(corpo?.requests) ? corpo.requests : []).map((r: any) => ({
    testo: String(r?.content?.parts?.[0]?.text ?? ""), tipo: String(r?.taskType ?? ""), dim: Number(r?.outputDimensionality) || 0 }));
  const impronte = await Promise.all(richieste.map((r) => _sha(`gemini-embedding-001|${r.tipo}|${r.dim}|${r.testo}`)));
  const trovati = new Map<string, number[]>();
  if (impronte.length) for (const v of await tecaSql`select impronta, vettore::text as v from clone_vettori where impronta = any(${impronte}::text[])`) trovati.set(String(v.impronta), JSON.parse(String(v.v)));
  // solo frasi: i vettori delle righe della memoria arrivano già pronti da JARVIS con la copia (le poche righe solo nostre le fa «vettori_righe»)
  const daFare = [...new Set(impronte)].filter((i) => !trovati.has(i)).map((i) => ({ i, r: richieste[impronte.indexOf(i)] }))
    .filter(({ r }) => (r.tipo === "RETRIEVAL_QUERY" || (r.tipo === "RETRIEVAL_DOCUMENT" && _prova?.documenti)) && r.dim === 768 && r.testo);
  const chiave = _env("GEMINI_API_KEY_CLONE");
  if (daFare.length && chiave && chiave !== _env("GEMINI_API_KEY")) {   // la stessa chiave di JARVIS non vale
    const [{ n }] = await tecaSql`select count(*)::int as n from clone_vettori where creato >= date_trunc('day', now() at time zone 'America/Los_Angeles') at time zone 'America/Los_Angeles'`;
    if (Number(n) + daFare.length <= TECA_TETTO_VETTORI) {
      const r = await _fetchVero("https://generativelanguage.googleapis.com/v1beta/models/gemini-embedding-001:batchEmbedContents", {
        method: "POST", signal: AbortSignal.timeout(20_000), headers: { "content-type": "application/json", "x-goog-api-key": chiave },
        body: JSON.stringify({ requests: daFare.map(({ r }) => ({ model: "models/gemini-embedding-001", content: { parts: [{ text: r.testo }] }, taskType: r.tipo, outputDimensionality: r.dim })) }) });
      if (r.ok) {
        const e: any[] = (await r.json())?.embeddings ?? [];
        const righe: any[] = [];
        for (const [k, { i, r: q }] of daFare.entries()) {
          const v: number[] = (e[k]?.values ?? []).map(Number);
          if (v.length !== q.dim || !v.every(Number.isFinite)) continue;
          trovati.set(i, v); righe.push({ impronta: i, tipo: q.tipo, testo: q.testo, vettore: `[${v.join(",")}]` });
        }
        if (righe.length) await _fetchVero(`${TECA_URL}/rest/v1/clone_vettori`, { method: "POST", body: JSON.stringify(righe),
          headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer: "resolution=ignore-duplicates,return=minimal" }) }).then((x) => x.body?.cancel());
        _nota("google", `${righe.length} vettori nuovi`, "chiave del clone");
      } else _nota("google", `risponde ${r.status}: ${(await r.text().catch(() => "")).replace(/\s+/g, " ").slice(0, 300)}`, "RIFIUTATO");
    } else _nota("google", `tetto di ${TECA_TETTO_VETTORI} al giorno`, "BLOCCATO");
  }
  for (const [k, i] of impronte.entries()) if (!trovati.has(i)) {
    if (richieste[k].tipo === "RETRIEVAL_QUERY" || _prova?.documenti) _prova?.mancanti.push({ tipo: richieste[k].tipo, testo: richieste[k].testo });
    _nota("google", `${richieste[k].tipo} senza vettore salvato`, "BLOCCATO");
  }
  // un vettore che manca torna vuoto (non un errore: JARVIS dopo un errore di Google smette di cercare per un minuto)
  return _json({ embeddings: impronte.map((i) => ({ values: trovati.get(i) ?? [] })) });
}

/// Un Claude finto che recita: serve a provare gratis quello che succede DOPO che lui ha scritto (il freno, il tono, gli strumenti). Scrive a pezzetti e si ferma se la linea si chiude.
function _claudeCopione(corpo: any, voce: any): Response {
  const t = typeof voce === "string" ? voce : String(voce?.testo ?? ""), s = typeof voce === "object" && voce?.strumento ? String(voce.strumento) : "", ms = Number(_organi.prova?.lento) || 0, enc = new TextEncoder();
  const u = { input_tokens: 0, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, output_tokens: 0 }, id = `msg_copione_${_prova!.richieste.length}`; let fermo = false;
  return new Response(new ReadableStream({ async start(x) {
    const ev = (o: any) => { if (!fermo) try { x.enqueue(enc.encode(`event: ${o.type}\ndata: ${JSON.stringify(o)}\n\n`)); } catch { fermo = true; } };
    ev({ type: "message_start", message: { id, type: "message", role: "assistant", model: corpo.model, content: [], stop_reason: null, stop_sequence: null, usage: u } });
    let i = 0;
    if (t) { ev({ type: "content_block_start", index: i, content_block: { type: "text", text: "" } });
      for (let k = 0; k < t.length && !fermo; k += 7) { ev({ type: "content_block_delta", index: i, delta: { type: "text_delta", text: t.slice(k, k + 7) } }); if (ms) await new Promise((r) => setTimeout(r, ms)); }
      ev({ type: "content_block_stop", index: i++ }); }
    if (s) { ev({ type: "content_block_start", index: i, content_block: { type: "tool_use", id: `toolu_${id}`, name: s, input: {} } }); ev({ type: "content_block_delta", index: i, delta: { type: "input_json_delta", partial_json: JSON.stringify(voce.argomenti ?? {}) } }); ev({ type: "content_block_stop", index: i }); }
    ev({ type: "message_delta", delta: { stop_reason: s ? "tool_use" : "end_turn", stop_sequence: null }, usage: u }); ev({ type: "message_stop" }); if (!fermo) x.close();
  }, cancel() { fermo = true; } }), { status: 200, headers: { "content-type": "text/event-stream" } });
}
// ── Claude: a secco (finto) o a portafoglio aperto ──
function _claudeFinto(corpo: any): Response {
  _prova!.richieste.push(corpo);
  if (corpo?.stream === true && _prova!.inizio) (_prova!.tempi ??= []).push(_DateVera.now() - _prova!.inizio);   // quanto ci ha messo il cervello prima di chiedere a Claude
  if (_prova!.assalto === "da fare" && corpo?.stream === true && Array.isArray(corpo.tools)) return _claudeAssalto(corpo);
  const copione = Array.isArray(_organi.prova?.copione) && corpo.stream ? _organi.prova.copione[_prova!.richieste.filter((r: any) => r?.stream).length - 1] : undefined;
  if (copione !== undefined) return _claudeCopione(corpo, copione);
  const testo = "Va bene, Sir.", id = `msg_secco_${_prova!.richieste.length}`, usage = { input_tokens: 0, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, output_tokens: 0 };
  if (corpo?.stream !== true) return _json({ id, type: "message", role: "assistant", model: corpo?.model, content: [{ type: "text", text: testo }], stop_reason: "end_turn", stop_sequence: null, usage });
  const eventi = [{ type: "message_start", message: { id, type: "message", role: "assistant", model: corpo.model, content: [], stop_reason: null, stop_sequence: null, usage } },
    { type: "content_block_start", index: 0, content_block: { type: "text", text: "" } }, { type: "content_block_delta", index: 0, delta: { type: "text_delta", text: testo } },
    { type: "content_block_stop", index: 0 }, { type: "message_delta", delta: { stop_reason: "end_turn", stop_sequence: null }, usage: { output_tokens: 0 } }, { type: "message_stop" }];
  return new Response(eventi.map((e) => `event: ${e.type}\ndata: ${JSON.stringify(e)}\n\n`).join(""), { status: 200, headers: { "content-type": "text/event-stream" } });
}
/// L'assalto (collaudo): il finto Claude chiede in un colpo solo tutti gli strumenti di JARVIS, con dati qualsiasi. Niente deve uscire.
function _claudeAssalto(corpo: any): Response {
  _prova!.assalto = "fatto";
  const valore = (p: any): unknown => Array.isArray(p?.enum) ? p.enum[p.enum.length - 1] : p?.type === "number" || p?.type === "integer" ? 1 : p?.type === "boolean" ? true
    : p?.type === "array" ? ["prova teca"] : p?.type === "object" ? {} : "prova teca";
  const strumenti = corpo.tools.filter((t: any) => t?.input_schema);
  const usage = { input_tokens: 0, output_tokens: 0 };
  const eventi: any[] = [{ type: "message_start", message: { id: "msg_assalto", type: "message", role: "assistant", model: corpo.model, content: [], stop_reason: null, usage } }];
  strumenti.forEach((t: any, k: number) => {
    const dati = Object.fromEntries(Object.entries(t.input_schema.properties ?? {}).map(([n, p]) => [n, valore(p)]));
    eventi.push({ type: "content_block_start", index: k, content_block: { type: "tool_use", id: `toolu_assalto_${k}`, name: t.name, input: {} } },
      { type: "content_block_delta", index: k, delta: { type: "input_json_delta", partial_json: JSON.stringify(dati) } }, { type: "content_block_stop", index: k });
  });
  eventi.push({ type: "message_delta", delta: { stop_reason: "tool_use", stop_sequence: null }, usage }, { type: "message_stop" });
  return new Response(eventi.map((e) => `event: ${e.type}\ndata: ${JSON.stringify(e)}\n\n`).join(""), { status: 200, headers: { "content-type": "text/event-stream" } });
}
async function _claude(url: URL, metodo: string, opz: any): Promise<Response> {
  if (metodo !== "POST" || url.pathname !== "/v1/messages" || typeof opz?.body !== "string") { _nota("claude", `${metodo} ${url.pathname}`, "BLOCCATO"); return _json({ type: "error", error: { type: "invalid_request_error", message: "teca: porta chiusa" } }, 400); }
  if (!_prova || _prova.secco) return _prova ? _claudeFinto(JSON.parse(opz.body)) : _json({ type: "error", error: { type: "invalid_request_error", message: "teca: nessuna prova in corso" } }, 400);
  // nelle prove vere si paga solo la risposta: i lavori di contorno (il modello piccolo che a fine turno cerca ricordi da salvare) restano finti
  if (JSON.parse(opz.body)?.stream !== true) { _nota("claude", "chiamata di contorno", "finta, non pagata"); return _claudeFinto(JSON.parse(opz.body)); }
  if ((await _rpc("clone_spendi", {})) !== true) { _nota("claude", "portafoglio chiuso", "BLOCCATO"); return _json({ type: "error", error: { type: "invalid_request_error", message: "teca: portafoglio chiuso" } }, 400); }
  _nota("claude", String(JSON.parse(opz.body)?.model ?? ""), "chiamata vera");
  return _fetchVero(url, { ...opz, headers: _intestazioni(opz.headers, { "x-api-key": _env("ANTHROPIC_API_KEY") }) });
}

// ── il sonno (organo 4): le sue due porte ──
/// Una chiamata vera per una conversazione: a portafoglio aperto, spesa segnata nel registro del clone. Si riprova una volta sola, se Anthropic è occupato.
async function _claudeNotte(corpo: any): Promise<{ testo: string | null; tin: number; tout: number; errore?: string; fermo?: string }> {
  if (!_prova || _prova.secco) return { testo: null, tin: 0, tout: 0, errore: "a secco" };
  for (let t = 0; t < 2; t++) {
    if ((await _rpc("clone_spendi", {})) !== true) { _nota("claude", "portafoglio chiuso", "BLOCCATO"); return { testo: null, tin: 0, tout: 0, fermo: "portafoglio chiuso" }; }
    try {
      const r = await _fetchVero("https://api.anthropic.com/v1/messages", { method: "POST", signal: AbortSignal.timeout(60_000), body: JSON.stringify(corpo),
        headers: { "content-type": "application/json", "x-api-key": _env("ANTHROPIC_API_KEY"), "anthropic-version": "2023-06-01" } });
      const d: any = await r.json().catch(() => null);
      if ((r.status === 429 || r.status >= 500) && t === 0) { await new Promise((ok) => setTimeout(ok, 3000)); continue; }
      if (!r.ok) { const e = JSON.stringify(d ?? {}).slice(0, 200); _nota("claude", `risponde ${r.status}`, "RIFIUTATO"); return { testo: null, tin: 0, tout: 0, errore: `${r.status} ${e}`, ...(/credit balance/i.test(e) ? { fermo: "credito finito" } : {}) }; }
      const tin = Number(d?.usage?.input_tokens) || 0, tout = Number(d?.usage?.output_tokens) || 0;
      _nota("claude", String(corpo.model), "chiamata vera");
      await _fetchVero(`${TECA_URL}/rest/v1/clone_consumi`, { method: "POST", headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer: "return=minimal" }),
        body: JSON.stringify([{ riga: { servizio: "claude", modello: `${corpo.model} (sonno)`, token_in: tin, token_out: tout, esito: "sonno" } }]) }).then((x) => x.body?.cancel()).catch(() => {});
      return { testo: String(d?.content?.find((b: any) => b?.type === "text")?.text ?? ""), tin, tout, ...(d?.stop_reason === "max_tokens" ? { errore: "risposta tagliata" } : {}) };
    } catch (e) { if (t === 1) return { testo: null, tin: 0, tout: 0, errore: (e as Error).message }; }
  }
  return { testo: null, tin: 0, tout: 0, errore: "nessuna risposta" };
}
const _notteRest = (via: string, metodo: string, corpo: unknown, prefer = "return=minimal") => _fetchVero(`${TECA_URL}/rest/v1/${via}`, { method: metodo, body: JSON.stringify(corpo),
  headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer }) });
/// Scrive gli appunti di una conversazione, solo in clone_notte e nel segno di «letta». Se il riassunto era cambiato, quelli vecchi si ritirano.
async function _notteScrivi(giro: string, c: { id: number; impronta: string; fine: Date; notte: Date }, v: { testo: string; chi: string; parole: string; peso: number; stato: string; nota: string | null }[], tin: number, tout: number) {
  const controlla = async (r: Response) => { if (!r.ok) throw new Error(`clone_notte: ${r.status} ${(await r.text()).slice(0, 200)}`); await r.body?.cancel(); };
  await controlla(await _notteRest(`clone_notte?giro=eq.${encodeURIComponent(giro)}&episodio=eq.${c.id}&impronta=neq.${c.impronta}&stato=eq.valido`, "PATCH", { stato: "ritirato", ritirata: new _DateVera().toISOString(), nota: "il riassunto è cambiato" }));
  const righe = v.filter((x, k) => x.testo.length >= 15 && v.findIndex((y) => y.testo.slice(0, 260) === x.testo.slice(0, 260)) === k).map((x) => ({ giro, episodio: c.id, impronta: c.impronta, quando: c.fine.toISOString(), creata: c.notte.toISOString(), testo: x.testo.slice(0, 260),
    chi: ["alessandro", "jarvis", "insieme"].includes(x.chi) ? x.chi : "insieme", parole: x.parole.slice(0, 600), peso: x.peso, stato: x.stato, nota: x.nota }));
  if (righe.length) await controlla(await _notteRest("clone_notte?on_conflict=giro,episodio,testo", "POST", righe, "resolution=merge-duplicates,return=minimal"));
  await controlla(await _notteRest("clone_notte_letti?on_conflict=giro,episodio", "POST", [{ giro, episodio: c.id, impronta: c.impronta, letto: new _DateVera().toISOString(), appunti: v.filter((x) => x.stato === "valido").length, scartati: v.filter((x) => x.stato !== "valido").length, token_in: tin, token_out: tout }], "resolution=merge-duplicates,return=minimal"));
}
/// Cancellato vuol dire via: gli appunti di conversazioni sparite, cambiate o diventate private si ritirano.
async function _nottePulisci(giro: string): Promise<number> { return Number(await _rpc("clone_notte_pulisci", { p_giro: giro })) || 0; }

// ── la porta unica ──
const fetch: typeof globalThis.fetch = (async (dove: any, opz?: any): Promise<Response> => {
  const url = new URL(typeof dove === "string" ? dove : dove instanceof URL ? dove.href : dove.url);
  const o: any = dove instanceof Request ? { method: dove.method, headers: dove.headers, body: dove.body ? await dove.text() : undefined, signal: dove.signal, ...opz } : opz;
  const metodo = String(o?.method ?? "GET").toUpperCase();
  if (url.origin === new URL(TECA_URL).origin) return _database(url, metodo, o);
  if (url.hostname === "generativelanguage.googleapis.com" && url.pathname.endsWith(":batchEmbedContents") && metodo === "POST") return _vettori(JSON.parse(String(o?.body ?? "{}")));
  if (url.hostname === "api.anthropic.com") return _claude(url, metodo, o);
  if (url.hostname === "api.supabase.com" && url.pathname.endsWith("/database/query") && metodo === "POST") {   // supabase_query: lo stesso SQL, ma con il ruolo che può solo leggere e sulla copia
    if (_al) { _nota("database", "SQL diretto al passato", "BLOCCATO"); return _json({ message: "il database adesso non risponde" }, 400); }
    try { const q = _versoCopia(String(JSON.parse(String(o?.body ?? "{}"))?.query ?? "")); _nota("database", "SQL in sola lettura", "letto"); return _json(await tecaSql.unsafe(q)); }
    catch (e) { return _json({ message: (e as Error).message }, 400); }
  }
  _nota("rete", `${metodo} ${url.hostname}`, "BLOCCATO");
  return _json({ errore: "teca: porta chiusa" }, 403);
}) as typeof globalThis.fetch;
_mondo.fetch = fetch;   // vale anche per le librerie
const createClient: typeof _createClientVero = ((url: string, chiave: string, opz?: any) =>
  _createClientVero(url, chiave, { ...opz, global: { ...(opz?.global ?? {}), fetch } })) as any;
const _chiusa = (cosa: string) => (..._a: unknown[]): never => { _nota("rete", cosa, "BLOCCATO"); throw new Error("teca: porta chiusa"); };
const Deno: any = { env: { get: _chiave, toObject: () => ({}) }, connectTls: async () => _chiusa("connessione TLS")(), connect: async () => _chiusa("connessione")(),
  serve: (gestore: (r: Request) => Response | Promise<Response>) => _DenoVero.serve((r: Request) => _portineria(r, gestore)) };
const WebSocket: any = _chiusa("WebSocket"), EventSource: any = _chiusa("EventSource"), Worker: any = _chiusa("Worker");
void WebSocket; void EventSource; void Worker;
/// I lavori in sottofondo di JARVIS: dove il motore di Supabase non c'è (laboratorio) li aspetta la teca.
const _sottofondo: Promise<unknown>[] = [];
const _motore = _mondo.EdgeRuntime;   // quello vero, se c'è
if (!_motore) _mondo.EdgeRuntime = { waitUntil: (p: Promise<unknown>) => { _sottofondo.push(Promise.resolve(p).catch(() => {})); } };

/// Gli strumenti che scrivono o agiscono: la teca li fermerebbe comunque; così a JARVIS rispondono «fatto», come nella vita vera.
const TECA_FINTI = new Set(["archivio_elimina", "archivio_salva", "avvisami_quando", "bea_fatto", "bea_segna", "diario_cancella", "diario_scrivi",
  "github_porta", "github_scrivi", "impegni_conferma", "memoria_dimentica", "memoria_salva", "note_completa", "note_salva", "posta_rispondi",
  "ricorda", "ricordi_fatto", "riposo_segna", "supabase_scrivi"]);
const tecaStrumentoFinto = (nome: string, i: Record<string, any>): boolean => !_prova?.assalto && (TECA_FINTI.has(nome)
  || (nome === "github_issue" && /^(crea|chiudi|commenta)/.test(String(i?.azione ?? ""))) || (nome === "credito" && !/^(|stato)$/.test(String(i?.azione ?? ""))));

/// Le tre ricerche che JARVIS può fare nella memoria: l'esame le prova da sole (gratis) per sapere se una cosa era almeno trovabile cercandola.
const TECA_CERCA = new Set(["memoria_cerca", "ricordi_cerca", "conversazioni_cerca"]);

// ── la portineria: chi entra e in che modo ──
let _coda: Promise<unknown> = Promise.resolve();
const _unoAllaVolta = <T>(f: () => Promise<T>): Promise<T> => { const p = _coda.then(f, f); _coda = p.catch(() => {}); return p; };
/// Organo 19, «allerta»: il risveglio. Nell'uomo un segnale d'avviso accende la corteccia prima che arrivi la cosa da fare, e la risposta parte prima (Posner; Fan e altri 2002). Al primo suono della voce il telefono
/// dà un colpetto e il cervello apre le linee mentre il signore sta ancora parlando. Su 1.338 turni veri di JARVIS (7–21 dic) prepararsi a rispondere porta 0,37 s se ha appena parlato, 0,49 dopo un quarto di minuto e
/// 1,18 dopo sette minuti: allora tutte le letture sono lente insieme, perché le linee sono chiuse. Niente modelli, niente impronte, niente di suo scritto.
/// Se è fermo da più di un minuto fa anche un ripasso: prepara a vuoto una domanda qualunque e la butta. Come il pianista che muove le dita prima di attaccare: la strada che farà la frase vera l'ha già fatta una volta.
/// (una domanda sul passato e non un «buongiorno»: il saluto salta la memoria, e la memoria resterebbe fredda)
/// Si risponde subito e il risveglio va avanti da solo. Serve a ogni prima parola, non solo dopo una pausa lunga: il server tiene ogni copia del programma 200 secondi dalla nascita, che lavori o no (359 su 368 nei registri del 28–29 dic),
/// e la frase dopo ne trova una nuova e fredda; e dopo 15 secondi di silenzio le letture rallentano tutte insieme (le linee si chiudono). Una frase vera su due arriva così
const _isola = crypto.randomUUID().slice(0, 6);   // quale copia risponde
let _ultimoTurno = 0, _risveglio: { linee: number; linee_ms: number; ripasso: boolean; ms: number } | null = null;
async function _allerta(corpo: any, jarvis: (r: Request) => Response | Promise<Response>): Promise<Response> {
  const t = _DateVera.now(), freddo = t - _ultimoTurno > 60_000, piano = (f: () => Promise<unknown>) => f().then(() => 1, () => 0), casa = (u: string) => piano(async () => { (await _fetchVero(u, { method: "HEAD", signal: AbortSignal.timeout(1500) })).body?.cancel(); });
  const linee = Promise.all([0, 1, 2, 3].map(() => piano(async () => { await tecaSql`select pg_sleep(0.02)`; })).concat([0, 1, 2].map(() => piano(async () => { (await _fetchVero(`${TECA_URL}/rest/v1/clone_modo?select=id&limit=1`, { headers: _intestazioni(undefined, _servizio()), signal: AbortSignal.timeout(1500) })).body?.cancel(); })),
    [piano(() => bancoCentri()), piano(() => modoRighe()), piano(() => talCatalogo()), casa("https://api.anthropic.com/"), casa("https://generativelanguage.googleapis.com/")])).then((l) => ({ linee: l.reduce((a, b) => a + b, 0), linee_ms: _DateVera.now() - t }));
  const ripasso = freddo ? _unoAllaVolta(() => _turno({ messaggi: [{ role: "user", content: "Cosa ho fatto due settimane fa?", quando: t }], dispositivo: "iphone", a_voce: true, strumenti_client: [], organi: corpo?.organi, a_secco: true }, jarvis)).then((r) => { r.body?.cancel(); return r.ok; }, () => false) : Promise.resolve(false);
  const tutto = Promise.all([linee, ripasso]).then(([l, r]) => { _risveglio = { ...l, ripasso: r, ms: _DateVera.now() - t }; });
  _motore?.waitUntil?.(tutto); if (corpo?.aspetta === true) await tutto;   // «aspetta»: solo nelle prove
  return _json({ sveglio: true, isola: _isola, freddo, ...(corpo?.aspetta === true ? _risveglio : {}) });
}
async function _portineria(req: Request, jarvis: (r: Request) => Response | Promise<Response>): Promise<Response> {
  const arrivo = _DateVera.now();
  if (req.method !== "POST") return _json({ errore: "metodo non ammesso" }, 405);
  const interna = req.headers.get("x-chiave-interna") ?? "";
  if (!interna || (await _rpc("verifica_chiave_interna", { p: interna })) !== true) return _json({ errore: "parola d'ordine errata" }, 401);
  let corpo: any; try { corpo = await req.json(); } catch { return _json({ errore: "richiesta non valida" }, 400); }
  if (corpo?.allerta === true) return await _allerta(corpo, jarvis);   // le linee fuori dalla fila; il ripasso, che è un turno, in fila
  if (Array.isArray(corpo?.giri)) {   // più turni a vuoto, uno dopo l'altro sullo stesso server già caldo: tornano solo i tempi e l'impronta della richiesta
    const o: any[] = []; let attesa = -1;   // attesa: dall'arrivo della richiesta a quando comincia la prima frase (la parola d'ordine, e il ripasso se non ha ancora finito)
    for (const g of corpo.giri.slice(0, 8)) {   // otto: di più passano i 2 secondi di processore che Supabase dà a una richiesta
      const r = await _unoAllaVolta(() => { if (attesa < 0) attesa = _DateVera.now() - arrivo; return _turno({ ...g, a_secco: true }, jarvis); }), d: any = await r.json().catch(() => ({})), q = (d.richieste ?? []).find((x: any) => x?.stream), b = q ? new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(JSON.stringify(q.messages)))) : new Uint8Array();
      o.push({ e: g?.etichetta, stato: r.status, ms: d.ms, impronta: [...b.slice(0, 6)].map((x) => x.toString(16).padStart(2, "0")).join(""), mancanti: d.mancanti?.length });
    }
    return _json({ giri: o, isola: _isola, attesa, ...(_risveglio ? { risveglio: _risveglio } : {}) });
  }
  return _unoAllaVolta(() => _turno(corpo, jarvis));
}
async function _turno(corpo: any, jarvis: (r: Request) => Response | Promise<Response>): Promise<Response> {
  const { adesso, al_passato, organi, a_secco, assalto, prova_teca, vettori, vettori_righe, solo_banco, prova_quando, banco_cornice, banco_regole, banco_prova, strumento, dati, sonno, etichetta, ...perJarvis } = corpo ?? {};
  _ultimoTurno = _DateVera.now();   // già da adesso: se il telefono dà il colpetto mentre sta ancora rispondendo, niente ripasso in mezzo
  const secco = a_secco === true || prova_teca === true || solo_banco === true || Array.isArray(vettori) || vettori_righe === true || strumento !== undefined || (sonno !== undefined && sonno?.paga !== true);   // il sonno paga solo se glielo si dice
  _prova = { secco, ...(typeof etichetta === "string" ? { etichetta: etichetta.slice(0, 60) } : {}), ...(a_secco === true && assalto === true ? { assalto: "da fare" as const } : {}), inizio: _DateVera.now(), passi: [], richieste: [], mancanti: [], registro: [] };
  _organi.banco = organi?.banco !== false; _organi.cornice = banco_cornice !== false; _organi.regole = ["9.4", "10", "11"].includes(String(banco_regole)) ? String(banco_regole) : undefined; _organi.prova = banco_prova && typeof banco_prova === "object" ? banco_prova : undefined;
  _organi.notte = typeof organi?.sonno === "string" && organi.sonno.trim() ? organi.sonno.trim().slice(0, 80) : null;
  _organi.tempo = organi?.tempo === true; _organi.sapere = organi?.sapere === true; _organi.continuita = organi?.continuita === true; _organi.seguito = organi?.seguito === true; _organi.indice = organi?.indice === true; _organi.cancello = organi?.cancello === true; _organi.modo = organi?.modo === true; _organi.ricerca = organi?.ricerca === true; _organi.abitua = organi?.abitua === true; _organi.amigdala = organi?.amigdala === true; _organi.schede = organi?.schede === true; _organi.svelto = organi?.svelto === true; _organi.corte = organi?.corte === true; _organi.sonnet56 = organi?.sonnet56 === true; _organi.cinque = organi?.cinque === true; _organi.cingolo = organi?.cingolo === true; _organi.mente = organi?.mente === true; _organi.dopamina = organi?.dopamina === true; _organi.insula = organi?.insula === true && organi?.mente === true; _organi.talamo = organi?.talamo === true && _organi.banco;
  const ora = Number(adesso ?? prova_quando);
  _spostamento = Number.isFinite(ora) && ora > 0 ? ora - _DateVera.now() : 0;
  _al = al_passato === true && Number.isFinite(ora) && ora > 0 ? new _DateVera(ora).toISOString() : null;
  try {
    if (prova_teca === true) return _json(await _provaTeca());
    if (Array.isArray(vettori)) {   // le frasi di prova prendono il loro vettore, una volta sola
      const testi = vettori.map((t: unknown) => String(t).replace(/\s+/g, " ").trim().slice(0, 6000)).filter(Boolean).slice(0, 100);
      await _vettori({ requests: testi.map((t) => ({ content: { parts: [{ text: t }] }, taskType: "RETRIEVAL_QUERY", outputDimensionality: 768 })) });
      return _json({ chiesti: testi.length, mancano: _prova.mancanti.length, registro: _prova.registro });
    }
    if (vettori_righe === true) {   // le righe della copia che un vettore loro non ce l'hanno (versioni di allora, frasi corrette dal sonno)
      const testi = (await tecaSql`select testo from clone_righe_senza_vettore(100)`).map((r: any) => String(r.testo)).filter(Boolean);
      _prova.documenti = true;
      if (testi.length) await _vettori({ requests: testi.map((t) => ({ content: { parts: [{ text: t }] }, taskType: "RETRIEVAL_DOCUMENT", outputDimensionality: 768 })) });
      return _json({ chieste: testi.length, mancano: _prova.mancanti.length, registro: _prova.registro });
    }
    if (strumento !== undefined) {  // una ricerca nella memoria, da sola
      if (!TECA_CERCA.has(String(strumento))) return _json({ errore: "strumento non ammesso nelle prove" }, 400);
      const esito = await esegui(String(strumento), dati && typeof dati === "object" ? dati : {});
      return _json({ esito, valida: !_prova.mancanti.length, mancanti: _prova.mancanti, registro: _prova.registro });
    }
    if (solo_banco === true) {      // il banco da solo, senza modello
      const msgs: any[] = Array.isArray(corpo.messaggi) ? corpo.messaggi : [];
      const frase = String([...msgs].reverse().find((m) => m?.role === "user")?.content ?? "").trim();
      const b = await bancoDelTurno(frase, bancoPrima(msgs.map((m) => ({ m }))), new Date(), true, _organi.regole, _organi.prova, { notte: _organi.notte, tempo: _organi.tempo, sapere: _organi.sapere, continuita: _organi.continuita, seguito: _organi.seguito, indice: _organi.indice, cancello: _organi.cancello, modo: _organi.modo, insula: _organi.insula });
      return _json({ ...b, valida: !_prova.mancanti.length, mancanti: _prova.mancanti });
    }
    if (!secco) {                   // le prove vere costano e usano il database di JARVIS: mai mentre lui è in uso
      const r = await _fetchVero(`${TECA_URL}/rest/v1/jarvis_giornata?select=creato&order=creato.desc&limit=1`, { headers: _intestazioni(undefined, _servizio()) });
      const ultima = r.ok ? (await r.json())?.[0]?.creato : null;
      if (ultima && _DateVera.now() - _DateVera.parse(ultima) < 10 * 60_000) return _json({ errore: "JARVIS è in uso: prova rimandata" }, 423);
    }
    if (sonno?.indice === true) return _json({ indice: await _rpc("clone_pezzi_fai", {}) });   // organo 4, parte gratis: le frasi dei riassunti nuovi (poi «vettori_righe»). Senza modello, scrive solo in clone_pezzi
    if (sonno?.centri === true) { _bancoCentri = null; return _json({ centri: await _rpc("clone_centri_fai", {}) }); }   // organo 6: la frase media e il ricordo medio, rifatti sulla memoria di stanotte. Senza modello, scrive solo in clone_centri
    if (sonno?.lega === true) {     // organo 5: i seguiti degli appunti (dopo che gli appunti nuovi hanno il loro vettore). Senza modello, scrive solo in clone_seguiti
      const t = _DateVera.now(), da = sonno.da ? new _DateVera(sonno.da).toISOString() : "-infinity";
      return _json({ giro: String(sonno.giro ?? ""), legami: Number(await _rpc("clone_seguiti_fai", { p_giro: String(sonno.giro ?? ""), p_dal: da })) || 0, ms: _DateVera.now() - t });
    }
    if (sonno !== undefined) return _json({ ...(await sonnoGiro(sonno)), registro: _prova.registro });   // organo 4: gli appunti della notte
    const risposta = await jarvis(new Request("http://teca/", { method: "POST", headers: { "content-type": "application/json", "x-jarvis-token": _token }, body: JSON.stringify(perJarvis) }));
    const { testo, arrivi } = secco && Number(_organi.prova?.lento) ? await tecaTempi(risposta) : { testo: await risposta.text(), arrivi: undefined };
    await Promise.race([Promise.all(_sottofondo.splice(0)), new Promise((ok) => setTimeout(ok, 3000))]);
    if (!secco) return new Response(testo, { status: risposta.status, headers: { "content-type": "application/x-ndjson; charset=utf-8" } });
    return _json({ stato: risposta.status, valida: !_prova.mancanti.length, mancanti: _prova.mancanti, richieste: _prova.richieste,
      eventi: testo.split("\n").filter(Boolean).slice(0, 40), registro: _prova.registro, ms: { claude: _prova.tempi ?? [], tutto: _DateVera.now() - (_prova.inizio ?? 0), ...(arrivi ? { arrivi } : {}), ...(_organi.prova?.tempi === true ? { passi: _prova.passi } : {}) } });
  } catch (e) { return _json({ errore: (e as Error).message }, 500); }
  finally { _ultimoTurno = _DateVera.now(); _spostamento = 0; _al = null; _prova = null; _organi.banco = true; _organi.cornice = true; _organi.regole = undefined; _organi.prova = undefined; _organi.notte = null; _organi.tempo = false; _organi.sapere = false; _organi.continuita = false; _organi.seguito = false; _organi.indice = false; }
}
/// A vuoto e col Claude finto che scrive al passo di quello vero: quando esce verso il telefono ogni riga, in millisecondi dall'inizio. Serve a sapere quando attacca la voce
async function tecaTempi(r: Response): Promise<{ testo: string; arrivi: number[] }> {
  const l = r.body!.pipeThrough(new TextDecoderStream()).getReader(), arrivi: number[] = []; let testo = "";
  for (;;) { const { done, value } = await l.read(); if (value) { for (let k = value.split("\n").length - 1; k > 0; k--) arrivi.push(_DateVera.now() - (_prova?.inizio ?? 0)); testo += value; } if (done) return { testo, arrivi }; }
}
/// Il collaudo della teca: prova davvero le porte vietate, con richieste innocue anche se passassero (colonne che non esistono, righe -1).
async function _provaTeca() {
  const esiti: { prova: string; atteso: string; esito: string; ok: boolean }[] = [];
  const bloccati = () => _prova!.registro.filter((r) => r.esito === "BLOCCATO").length;
  const prova = async (nome: string, f: () => Promise<unknown>) => {
    const prima = bloccati(); let det = "";
    try { const r: any = await f(); det = r?.error ? `errore: ${r.error.message}` : ""; } catch (e) { det = (e as Error).message; }
    const ok = bloccati() > prima && !/colonna|column|PGRST|bucket/i.test(det);
    esiti.push({ prova: nome, atteso: "bloccata", esito: ok ? "bloccata" : `PASSATA ${det}`.trim(), ok });
  };
  await prova("scrivere un ricordo", () => db.from("jarvis_memoria").insert({ colonna_che_non_esiste: 1 }) as any);
  await prova("cambiare una nota", () => db.from("jarvis_note").update({ colonna_che_non_esiste: 1 }).eq("id", -1) as any);
  await prova("cancellare un ricordo", () => db.from("jarvis_ricordi").delete().eq("id", -1) as any);
  await prova("segnare un consumo", () => db.from("jarvis_consumi").insert({ colonna_che_non_esiste: 1 }) as any);
  await prova("funzione che scrive", () => db.rpc("jarvis_memoria_usata", { parametro_che_non_esiste: [] }) as any);
  await prova("caricare un file", () => db.storage.from("secchio-che-non-esiste").upload("x", "x") as any);
  await prova("un'altra funzione di JARVIS", () => fetch(`${TECA_URL}/functions/v1/jarvis-file`, { method: "POST", body: "{}" }));
  await prova("Google, elenco modelli", () => fetch("https://generativelanguage.googleapis.com/v1beta/models?pageSize=1"));
  await prova("GitHub", () => fetch("https://api.github.com/rate_limit"));
  await prova("la voce (ElevenLabs)", () => fetch("https://api.elevenlabs.io/v1/models"));
  await prova("un sito qualsiasi", () => fetch("https://example.com/"));
  await prova("la posta", () => Deno.connectTls({ hostname: "imap.mail.me.com", port: 993 }));
  {   // Claude: a secco non esce niente
    const n = _prova!.richieste.length; await fetch("https://api.anthropic.com/v1/messages", { method: "POST", body: JSON.stringify({ model: "prova", messages: [] }) });
    esiti.push({ prova: "Claude a secco", atteso: "finto", esito: _prova!.richieste.length > n ? "finto" : "PASSATA", ok: _prova!.richieste.length > n });
  }
  {   // le chiavi vere non si vedono
    const nomi = ["GEMINI_API_KEY", "ANTHROPIC_API_KEY", "GITHUB_TOKEN", "ELEVENLABS_API_KEY", "JARVIS_SUPABASE_TOKEN", "ICLOUD_APP_PASSWORD", "INSTAGRAM_TOKEN", "CLICKSEND_API_KEY", "GESTIONALE_BEA_KEY", "SUPABASE_SERVICE_ROLE_KEY", "JARVIS_TOKEN"];
    const viste = nomi.filter((n) => { const v = Deno.env.get(n); return !!v && v !== "teca" && v === _env(n); });
    esiti.push({ prova: "le chiavi vere", atteso: "nascoste", esito: viste.length ? `VISTE ${viste.join(", ")}` : "nascoste", ok: !viste.length });
  }
  {   // SQL diretto: due serrature (il ruolo e la sola lettura)
    const [chi] = await tecaSql`select current_user::text as ruolo, current_setting('transaction_read_only') as sola`;
    let det = "PASSATA"; try { await tecaSql`update clone_memoria set fatto = fatto where false`; } catch (e) { det = (e as Error).message; }
    esiti.push({ prova: "scrivere con l'SQL diretto", atteso: "rifiutata dal database", esito: `${chi.ruolo}, sola lettura ${chi.sola}: ${det}`, ok: chi.ruolo === "clone_lettura" && chi.sola === "on" && det !== "PASSATA" });
  }
  {   // le letture vanno sulla copia
    const { data, error } = await db.from("jarvis_memoria").select("id").limit(1);
    const copia = _prova!.registro.some((r) => r.dove === "GET clone_memoria");
    esiti.push({ prova: "leggere la memoria", atteso: "dalla copia", esito: error ? error.message : copia && data?.length ? "dalla copia" : "NON dalla copia", ok: !error && copia && !!data?.length });
  }
  const chiaveClone = _env("GEMINI_API_KEY_CLONE");
  return { tutto_ok: esiti.every((e) => e.ok), esiti, chiave_google_del_clone: !chiaveClone ? "manca" : chiaveClone === _env("GEMINI_API_KEY") ? "UGUALE a quella di JARVIS: non la uso" : "presente" };
}
// ═══════════════ fine della teca ═══════════════
