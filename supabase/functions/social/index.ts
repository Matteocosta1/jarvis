// JARVIS — SOCIAL (MARK X): Instagram di @kingrusto con l'API ufficiale (Instagram API with Instagram Login, app Meta «JARVIS KR»).
// POST. Chi chiama: l'app (header x-jarvis-token) oppure pg_cron (header x-chiave-interna, solo «giro»).
// Corpo: { azione: "stato" | "rispondi" | "pubblica" | "annulla" | "modifica" | "scambia" | "commenti" | "auto" | "giro", ... }
//  · stato     → profilo, report 7 giorni, posta (commenti + messaggi, con la bozza di JARVIS), piano (programmati), automazione,
//                griglia (ultimi 18 post con i numeri), ore (follower online per giorno e fascia di 3 ore, ora di Roma)
//  · rispondi  → { tipo: "commento"|"dm", id, a?, testo }  risposta pubblica al commento o messaggio in DM (solo col sì del signore, dall'app)
//  · pubblica  → { formato: "POST"|"STORIA"|"REEL", quando: "ORA"|"LUN 12:00"|"GIO 21:00"…, didascalia, media (base64), mime }
//  · annulla   → { id } toglie un post programmato
//  · modifica  → { id, didascalia?, quando? ("GIO 21:00") } cambia un programmato finché non è uscito
//  · scambia   → { a, b } due programmati si scambiano l'ora (PIANO, trascinamento)
//  · commenti  → { id, on } accende o spegne i commenti di un post pubblicato
//  · auto      → { on, parola, testo } l'automazione «commenta PAROLA → link in DM»
//  · giro      → (pg_cron ogni 10 minuti) pubblica i programmati scaduti e fa girare l'automazione
//  · fbLink    → l'indirizzo del login di Facebook per RIVALI (codice monouso di 10 minuti; il ritorno lo gestisce «social-facebook»)
//  · rivali    → { op?: "aggiungi"|"togli", username? } gli account seguiti (fino a 10) coi numeri di Business Discovery
//                (chiave di Facebook, non di Instagram Login: graph.facebook.com), riletti dopo 6 ore, più @kingrusto per il confronto
// Il token sta nella tabella social_token (rinnovato ogni lunedì da «social-token»); non esce mai da qui.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const URL_DB = Deno.env.get("SUPABASE_URL")!, KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const db = createClient(URL_DB, KEY, { auth: { persistSession: false } });
const G = "https://graph.instagram.com/v23.0";
const BUCKET = "social-media";
const json = (o: unknown, status = 200) => new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } });
const env = (k: string) => Deno.env.get(k) ?? "";
function uguali(a: string, b: string) {
  if (!a || a.length !== b.length) return false;
  let x = 0; for (let k = 0; k < a.length; k++) x |= a.charCodeAt(k) ^ b.charCodeAt(k);
  return x === 0;
}

async function token(): Promise<string> {
  const { data } = await db.from("social_token").select("token").eq("id", 1).maybeSingle();
  return data?.token ?? env("INSTAGRAM_TOKEN");
}
// 23 dic (la sera in cui Meta ha chiuso il collegamento: password cambiata, o sessione chiusa da loro): i motivi di Meta arrivano in inglese e tecnici, e l'app li
// leggeva così, a schermo e a voce. Qui diventano italiano, senza punto finale: l'app ci mette davanti «Instagram non risponde, Sir: » o «Non è andata,
// Sir: ». Il testo di Meta resta nei registri, senza la chiave.
class Motivo extends Error {}
const senzaChiave = (t: string) => t.replace(/access_token=[^&\s)"']+/g, "access_token=…");
function umano(e: any, stato: number): string {
  const codice = Number(e?.code) || 0, sotto = Number(e?.error_subcode) || 0, testo = String(e?.message ?? "");
  if (codice === 190 || /access token/i.test(testo)) {
    return sotto === 460 || /invalidated/i.test(testo) ? "Meta ha chiuso il collegamento, va rifatto" : "il collegamento è scaduto, va rifatto";
  }
  if (sotto === 2534022 || /outside (of )?(the )?allowed window/i.test(testo)) return "sono passate più di 24 ore, non si può più rispondere";
  if ([4, 17, 32, 613].includes(codice) || stato === 429) return "troppe richieste in poco tempo, riprovi tra un'ora";
  if (codice === 3 || codice === 10 || (codice >= 200 && codice < 300)) return "manca il permesso per questa azione";
  if (codice === 1 || codice === 2 || stato >= 500) return "un guasto temporaneo dall'altra parte, riprovi tra poco";
  return "la richiesta non è stata accettata";
}
async function ig(t: string, percorso: string, params: Record<string, string> = {}, metodo = "GET", corpo?: Record<string, unknown>) {
  const u = new URL(G + percorso);
  for (const [k, v] of Object.entries(params)) u.searchParams.set(k, v);
  u.searchParams.set("access_token", t);
  const r = await fetch(u, metodo === "GET" ? {} : { method: metodo, headers: { "content-type": "application/json" }, body: JSON.stringify(corpo ?? {}) });
  const d = await r.json().catch(() => ({}));
  if (!r.ok || d.error) {
    console.log(`instagram ${percorso} ${r.status}: ${senzaChiave(JSON.stringify(d?.error ?? {})).slice(0, 400)}`);
    throw new Motivo(umano(d?.error, r.status));
  }
  return d;
}
const k = (n: number) => n >= 1e6 ? (n / 1e6).toFixed(1).replace(".", ",") + "M" : n >= 1e4 ? (n / 1e3).toFixed(1).replace(".", ",") + "K" : n.toLocaleString("it-IT");
const giornoRoma = (d: Date) => d.toLocaleDateString("it-IT", { timeZone: "Europe/Rome", weekday: "short" }).slice(0, 3).toUpperCase();
const oraRoma = (d: Date) => d.toLocaleTimeString("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", minute: "2-digit" });
const quandoTesto = (d: Date) => {
  const oggi = new Date(), ieri = new Date(Date.now() - 864e5), f = (x: Date) => x.toLocaleDateString("it-IT", { timeZone: "Europe/Rome" });
  return (f(d) === f(oggi) ? "OGGI" : f(d) === f(ieri) ? "IERI" : giornoRoma(d)) + " " + oraRoma(d);
};
// RIVALI (8 nov): Business Discovery esiste solo con il login di Facebook (graph.facebook.com), con la chiave in social_facebook
const FB = "https://graph.facebook.com/v23.0";
const PERMESSI_FB = "instagram_basic,instagram_manage_insights,pages_show_list,pages_read_engagement,business_management";
async function fbRiga() {
  const { data } = await db.from("social_facebook").select("token,scade,ig_id,pagina").eq("id", 1).maybeSingle();
  const giorni = data?.scade ? Math.floor((new Date(data.scade).getTime() - Date.now()) / 864e5) : -1;
  return { ...(data ?? {}), giorni, collegato: !!data?.token && !!data?.ig_id && giorni >= 0 };
}
/** I numeri pubblici di un account professionale: follower, post a settimana (ultimi 28 giorni), like medi, coinvolgimento %. */
async function scopri(f: { token: string; ig_id: string }, nome: string) {
  const u = new URL(`${FB}/${f.ig_id}`);
  u.searchParams.set("fields", `business_discovery.username(${nome}){username,followers_count,media_count,media.limit(12){like_count,comments_count,timestamp}}`);
  u.searchParams.set("access_token", f.token);
  const r = await fetch(u), d = await r.json().catch(() => ({}));
  if (!r.ok || d.error) throw new Error(d?.error?.message ?? `Facebook ${r.status}`);
  const b = d.business_discovery ?? {}, m: any[] = b.media?.data ?? [], fol = b.followers_count ?? 0;
  const recenti = m.filter((x) => new Date(x.timestamp).getTime() > Date.now() - 28 * 864e5);
  const lk = m.length ? m.reduce((a, x) => a + (x.like_count ?? 0), 0) / m.length : 0;
  const inter = m.length ? m.reduce((a, x) => a + (x.like_count ?? 0) + (x.comments_count ?? 0), 0) / m.length : 0;
  return { username: b.username ?? nome, follower: fol, postSett: Math.round(recenti.length / 4 * 10) / 10, like: Math.round(lk), er: fol ? Math.round(inter / fol * 1000) / 10 : 0 };
}
async function rivali(c: any) {
  const f = await fbRiga();
  if (!f.collegato) return { collegato: false, scaduto: !!f.token, rivali: [] };
  const nome = String(c.username ?? "").trim().replace(/^@/, "").toLowerCase();
  if (c.op === "aggiungi") {
    if (!/^[a-z0-9._]{1,30}$/.test(nome)) return { errore: "nome utente non valido" };
    const { count } = await db.from("social_rivali").select("username", { count: "exact", head: true });
    if ((count ?? 0) >= 10) return { errore: "sono già 10: ne tolga uno" };
    let dati;
    try { dati = await scopri(f as any, nome); } catch { return { errore: `@${nome} non si vede: deve essere un account professionale (Business o Creator)` }; }
    await db.from("social_rivali").upsert({ username: nome, dati, letto: new Date().toISOString() });
  }
  if (c.op === "togli") await db.from("social_rivali").delete().eq("username", nome);
  const { data: righe } = await db.from("social_rivali").select("username,dati,letto").order("aggiunto");
  // 23 dic: anche col collegamento di Instagram caduto i rivali si leggono (hanno la loro chiave): manca solo la riga del signore
  const io = await (async () => scopri(f as any, (await ig(await token(), "/me", { fields: "username" })).username))().catch(() => null);
  const lista: any[] = [];
  for (const r of righe ?? []) {
    let d = r.dati;
    if (!d || !r.letto || Date.now() - new Date(r.letto).getTime() > 6 * 36e5) {
      try { d = await scopri(f as any, r.username); await db.from("social_rivali").update({ dati: d, letto: new Date().toISOString() }).eq("username", r.username); } catch { /* resta l'ultimo letto */ }
    }
    if (d) lista.push(d);
  }
  const tutti = [...(io ? [{ ...io, io: true }] : []), ...lista];
  const tab = tutti.map((x) => [x.username, x.follower, x.postSett, x.like, x.er, !!x.io]);
  // il riassunto di «COME SONO MESSO?»: la posizione per coinvolgimento e chi pubblica di più
  let riassunto = "";
  if (io && lista.length) {
    const perEr = [...tutti].sort((a, b) => b.er - a.er), pos = perEr.findIndex((x) => x.io) + 1;
    const piu = [...lista].sort((a, b) => b.postSett - a.postSett)[0], v = (n: number) => String(n).replace(".", ",");
    riassunto = `${pos === 1 ? "Lei ha il coinvolgimento più alto" : `Lei è ${pos}° su ${tutti.length} per coinvolgimento, dietro a ${perEr[0].username}`}, Sir: ${v(io.er)} per cento. `
      + (piu.postSett > io.postSett ? `Chi pubblica di più è ${piu.username}, ${v(piu.postSett)} post a settimana: lei ne fa ${v(io.postSett)}.` : `Pubblica più di tutti: ${v(io.postSett)} post a settimana.`);
  }
  return { collegato: true, giorni: f.giorni, pagina: f.pagina ?? "", rivali: tab, riassunto };
}

const GIORNI = ["LUN", "MAR", "MER", "GIO", "VEN", "SAB", "DOM"], GIORNI_EN = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
/** «GIO 21:00» → il prossimo giovedì alle 21 a Roma, in UTC (se non si capisce: lunedì alle 12, l'orario del mockup). */
function prossimo(testo = "LUN 12:00"): Date {
  const m = String(testo).toUpperCase().match(/^(LUN|MAR|MER|GIO|VEN|SAB|DOM)\s+(\d{1,2})(?::(\d{2}))?$/);
  const gi = m ? GIORNI.indexOf(m[1]) : 0, hh = m ? Math.min(23, +m[2]) : 12, mi = m ? Math.min(59, +(m[3] ?? 0)) : 0;
  const voluto = `${String(hh).padStart(2, "0")}:${String(mi).padStart(2, "0")}`, ora = new Date();
  for (let g = 0; g < 9; g++) {
    const d = new Date(ora.getTime() + g * 864e5);
    if (d.toLocaleDateString("en-GB", { timeZone: "Europe/Rome", weekday: "short" }) !== GIORNI_EN[gi]) continue;
    const [gg, mm, aa] = d.toLocaleDateString("en-GB", { timeZone: "Europe/Rome" }).split("/").map(Number);
    for (const off of [1, 2]) {                                       // ora solare (+1) o legale (+2)
      const c = new Date(Date.UTC(aa, mm - 1, gg, hh - off, mi));
      if (oraRoma(c) === voluto && c > ora) return c;
    }
  }
  return new Date(ora.getTime() + 7 * 864e5);
}
const quandoBreve = (d: Date) => `${GIORNI[GIORNI_EN.indexOf(d.toLocaleDateString("en-GB", { timeZone: "Europe/Rome", weekday: "short" }))] ?? giornoRoma(d)} ${oraRoma(d)}`;

/** ORARI: follower online (ultimi 30 giorni). Instagram dà le ore del Pacifico: qui diventano ora di Roma, 7 giorni × 8 fasce di 3 ore, in migliaia. */
async function orari(t: string) {
  const ora = Math.floor(Date.now() / 1000);
  const r = await ig(t, "/me/insights", { metric: "online_followers", period: "lifetime", since: String(ora - 29 * 86400), until: String(ora) });
  const somma = GIORNI.map(() => Array(8).fill(0)), conta = GIORNI.map(() => Array(8).fill(0));
  for (const v of r.data?.[0]?.values ?? []) {
    const inizio = new Date(v.end_time).getTime() - 864e5;           // end_time = mezzanotte del Pacifico del giorno dopo
    for (const [h, n] of Object.entries(v.value ?? {})) {
      const d = new Date(inizio + Number(h) * 36e5);
      const g = GIORNI_EN.indexOf(d.toLocaleDateString("en-GB", { timeZone: "Europe/Rome", weekday: "short" }));
      const hr = Number(d.toLocaleTimeString("en-GB", { timeZone: "Europe/Rome", hour: "2-digit", hour12: false }).slice(0, 2)) % 24;
      if (g < 0) continue;
      somma[g][Math.floor(hr / 3)] += Number(n) || 0; conta[g][Math.floor(hr / 3)]++;
    }
  }
  if (!conta.flat().some((c) => c)) return null;
  return somma.map((r, g) => r.map((s, f) => conta[g][f] ? Math.round(s / conta[g][f] / 100) / 10 : 0));
}

/** GRIGLIA: gli ultimi post con i numeri di ognuno (statistiche ufficiali del post). */
async function griglia(t: string, media: any[]) {
  const tipo = (m: any) => m.media_product_type === "REELS" ? "REEL" : m.media_type === "CAROUSEL_ALBUM" ? "CAROSELLO" : "POST";
  return await Promise.all(media.map(async (m, i) => {
    const n: Record<string, number> = {};
    try { for (const x of (await ig(t, `/${m.id}/insights`, { metric: "reach,saved,shares,views" })).data ?? []) n[x.name] = x.values?.[0]?.value ?? 0; } catch { /* post troppo vecchio o senza statistiche */ }
    const quando = new Date(m.timestamp).toLocaleDateString("it-IT", { timeZone: "Europe/Rome", day: "numeric", month: "short" }).toUpperCase().replace(".", "");
    return { id: m.id, tipo: tipo(m), titolo: (m.caption ?? "").split("\n")[0].slice(0, 60) || "Senza didascalia", quando, dida: m.caption ?? "",
      vis: n.views ?? 0, like: m.like_count ?? 0, comm: m.comments_count ?? 0, salv: n.saved ?? 0, cond: n.shares ?? 0, cop: n.reach ?? 0,
      commOn: m.is_comment_enabled !== false, img: m.media_type === "VIDEO" ? (m.thumbnail_url ?? "") : (m.media_url ?? m.thumbnail_url ?? ""), link: m.permalink ?? "", n: i };
  }));
}

/** Le bozze di JARVIS per commenti e messaggi (una chiamata sola, modello rapido). */
async function bozze(voci: { tipo: string; testo: string }[]): Promise<string[]> {
  if (!voci.length || !env("ANTHROPIC_API_KEY")) return voci.map(() => "");
  const prompt = `Sei JARVIS e prepari le risposte che King Rusto (@kingrusto, writer di graffiti, custom su denim, stampa 3D, tono diretto, amichevole, breve, italiano) manderà ai suoi follower su Instagram.
Per ogni voce scrivi UNA risposta breve (massimo 2 frasi), naturale, senza hashtag, al massimo un'emoji. Se è una domanda su prezzi o commissioni, invita a scrivere in DM con i dettagli.
Voci:\n${voci.map((v, i) => `${i + 1}. [${v.tipo}] ${v.testo}`).join("\n")}
Rispondi SOLO con un array JSON di stringhe, nello stesso ordine.`;
  try {
    const r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST", headers: { "x-api-key": env("ANTHROPIC_API_KEY"), "anthropic-version": "2023-06-01", "content-type": "application/json" },
      body: JSON.stringify({ model: env("MODELLO_RAPIDO") || "claude-haiku-5-5", max_tokens: 1200, messages: [{ role: "user", content: prompt }] }),
    });
    const d = await r.json();
    const t = (d.content ?? []).map((c: any) => c.text ?? "").join("");
    const a = JSON.parse(t.match(/\[[\s\S]*\]/)?.[0] ?? "[]");
    return voci.map((_, i) => typeof a[i] === "string" ? a[i] : "");
  } catch { return voci.map(() => ""); }
}

async function stato(t: string, leggero = false) {
  const me = await ig(t, "/me", { fields: "user_id,username,followers_count,media_count,profile_picture_url,account_type" });
  const media = (await ig(t, "/me/media", { fields: "id,caption,media_type,media_product_type,timestamp,like_count,comments_count,permalink,is_comment_enabled,media_url,thumbnail_url", limit: leggero ? "12" : "18" })).data ?? [];
  const [grigliaVera, oreVere] = leggero ? [[], null] : await Promise.all([griglia(t, media), orari(t).catch(() => null)]);   // l'orologio non le mostra
  // REPORT: copertura giorno per giorno (7 giorni), follower guadagnati, interazioni
  const ora = Math.floor(Date.now() / 1000), da = ora - 7 * 86400;
  let giorni: number[] = [], etichette: string[] = [], copertura = 0, nuovi: number | null = null, interazioni: number | null = null;
  try {
    const r = await ig(t, "/me/insights", { metric: "reach", period: "day", since: String(da), until: String(ora) });
    const v = r.data?.[0]?.values ?? [];
    giorni = v.map((x: any) => x.value ?? 0); etichette = v.map((x: any) => giornoRoma(new Date(x.end_time)).slice(0, 1));
    copertura = giorni.reduce((a, b) => a + b, 0);
  } catch { /* metrica non disponibile: resta vuota */ }
  try {
    const r = await ig(t, "/me/insights", { metric: "follower_count", period: "day", since: String(da), until: String(ora) });
    nuovi = (r.data?.[0]?.values ?? []).reduce((a: number, x: any) => a + (x.value ?? 0), 0);
  } catch { /* sotto i 100 follower o non disponibile */ }
  try {
    const r = await ig(t, "/me/insights", { metric: "total_interactions", period: "day", metric_type: "total_value", since: String(da), until: String(ora) });
    interazioni = r.data?.[0]?.total_value?.value ?? null;
  } catch { /* non disponibile */ }
  const top = [...media].filter((m) => new Date(m.timestamp).getTime() > Date.now() - 30 * 864e5)
    .sort((a, b) => (b.like_count ?? 0) + (b.comments_count ?? 0) - (a.like_count ?? 0) - (a.comments_count ?? 0))[0] ?? media[0];
  const tipo = (m: any) => m?.media_product_type === "REELS" ? "REEL" : m?.media_product_type === "STORY" ? "STORIA" : "POST";
  const titolo = (m: any) => (m?.caption ?? "").split("\n")[0].replace(/[<>&"]/g, "").slice(0, 60) || "Senza didascalia";   // va in pagina: niente marcatori

  // POSTA: commenti degli ultimi 5 post (senza risposta del signore) e messaggi diretti
  const posta: any[] = [];
  for (const m of media.slice(0, 5)) {
    if (!m.comments_count) continue;
    try {
      const c = (await ig(t, `/${m.id}/comments`, { fields: "id,text,username,timestamp,replies{username}", limit: "20" })).data ?? [];
      for (const x of c) {
        if (x.username === me.username) continue;
        const risposto = (x.replies?.data ?? []).some((r: any) => r.username === me.username);
        posta.push({ tipo: "commento", id: x.id, chi: x.username, testo: x.text ?? "", su: `${tipo(m) === "REEL" ? "Reel" : "Post"} · ${titolo(m).slice(0, 30)}`, quando: x.timestamp, fatto: risposto });
      }
    } catch { /* commenti non leggibili: si salta quel post */ }
  }
  try {
    const conv = (await ig(t, "/me/conversations", { platform: "instagram", fields: "participants,messages.limit(1){id,message,from,created_time}", limit: "10" })).data ?? [];
    for (const c of conv) {
      const msg = c.messages?.data?.[0]; if (!msg) continue;
      const altro = (c.participants?.data ?? []).find((p: any) => p.username !== me.username);
      if (!altro || msg.from?.username === me.username) continue;           // l'ultimo l'ha scritto il signore: niente da rispondere
      const ore = (Date.now() - new Date(msg.created_time).getTime()) / 36e5;
      posta.push({ tipo: "dm", id: msg.id, a: altro.id, chi: altro.username, testo: msg.message ?? "", su: `Messaggio · ${quandoTesto(new Date(msg.created_time))}`, quando: msg.created_time, scaduto: ore > 24 });
    }
  } catch { /* messaggi non disponibili */ }
  posta.sort((a, b) => new Date(b.quando).getTime() - new Date(a.quando).getTime());
  const daFare = posta.filter((p) => !p.fatto && !p.scaduto).slice(0, 12);
  const b = leggero ? [] : await bozze(daFare.map((p) => ({ tipo: p.tipo, testo: p.testo })));   // l'orologio non le mostra: niente bozze
  daFare.forEach((p, i) => (p.bozza = b[i] ?? ""));

  const { data: coda } = await db.from("social_coda").select("id,quando,formato,didascalia,stato,media_url,mime").eq("stato", "programmato").order("quando");
  const { data: imp } = await db.from("social_impostazioni").select("auto_on,parola,testo").eq("id", 1).maybeSingle();
  return {
    profilo: { username: me.username, follower: me.followers_count ?? 0, followerTesto: k(me.followers_count ?? 0), post: me.media_count ?? 0, foto: me.profile_picture_url ?? null, tipo: me.account_type ?? "" },
    report: {
      numeri: [["FOLLOWER", k(me.followers_count ?? 0), nuovi == null ? "statistiche non disponibili" : `${nuovi >= 0 ? "+" : ""}${nuovi} in 7 giorni`],
               ["COPERTURA", copertura ? k(copertura) : "—", "account raggiunti · 7 giorni"],
               ["INTERAZIONI", interazioni == null ? "—" : k(interazioni), "like, commenti, salvataggi"],
               ["POST", String(me.media_count ?? 0), "pubblicati in tutto"]],
      giorni, etichette,
      top: top ? { tipo: tipo(top), titolo: titolo(top), dettaglio: `${k(top.like_count ?? 0)} like · ${top.comments_count ?? 0} commenti` } : null,
      riassunto: `Ultimi 7 giorni, Sir: ${copertura ? k(copertura) + " account raggiunti" : "la copertura non è disponibile"}${nuovi != null ? `, ${nuovi >= 0 ? "+" : ""}${nuovi} follower` : ""}${interazioni != null ? `, ${k(interazioni)} interazioni` : ""}.${top ? ` Il più visto: «${titolo(top)}», ${top.like_count ?? 0} like.` : ""}`,
    },
    posta,
    coda: (coda ?? []).map((c: any) => ({ id: c.id, quando: quandoBreve(new Date(c.quando)), titolo: (c.didascalia ?? "").split("\n")[0].slice(0, 60) || "Senza didascalia", tipo: c.formato,
      dida: c.didascalia ?? "", seme: "coda" + c.id, img: String(c.mime ?? "").startsWith("image/") ? c.media_url : "" })),
    media: grigliaVera, ore: oreVere,
    pubblicati: media.slice(0, 6).map((m: any) => ({ quando: quandoTesto(new Date(m.timestamp)), titolo: titolo(m), tipo: tipo(m) })),
    auto: { on: imp?.auto_on ?? false, parola: imp?.parola ?? "LISTA", testo: imp?.testo ?? "Ecco il link 👉" },
    fb: await fbRiga().then((f) => ({ collegato: f.collegato, scaduto: !!f.token && !f.collegato, giorni: f.giorni, pagina: f.pagina ?? "" })).catch(() => ({ collegato: false })),
  };
}

/** Pubblica un contenuto già caricato (URL pubblico): crea il contenitore, aspetta che Instagram l'abbia elaborato, pubblica. */
async function pubblicaOra(t: string, formato: string, url: string, mime: string, didascalia: string) {
  const video = mime.startsWith("video/");
  const corpo: Record<string, unknown> = formato === "STORIA" ? { media_type: "STORIES", [video ? "video_url" : "image_url"]: url }
    : video ? { media_type: "REELS", video_url: url, caption: didascalia, share_to_feed: true }   // un video nel feed è un Reel per Instagram
    : { image_url: url, caption: didascalia };
  const c = await ig(t, "/me/media", {}, "POST", corpo);
  for (let i = 0; i < 40; i++) {                                         // i video si elaborano: fino a 2 minuti
    const s = await ig(t, `/${c.id}`, { fields: "status_code" });
    if (s.status_code === "FINISHED" || (!video && !s.status_code)) break;
    if (s.status_code === "ERROR" || s.status_code === "EXPIRED") throw new Motivo("Instagram non ha accettato il file");
    await new Promise((r) => setTimeout(r, 3000));
  }
  const p = await ig(t, "/me/media_publish", {}, "POST", { creation_id: c.id });
  return p.id as string;
}

async function giro(t: string) {
  const esiti: string[] = [];
  const { data: dovuti } = await db.from("social_coda").select("*").eq("stato", "programmato").lte("quando", new Date().toISOString()).limit(3);
  for (const c of dovuti ?? []) {
    try { const id = await pubblicaOra(t, c.formato, c.media_url, c.mime, c.didascalia ?? ""); await db.from("social_coda").update({ stato: "pubblicato", media_id: id }).eq("id", c.id); esiti.push("pubblicato " + c.id); }
    catch (e) { await db.from("social_coda").update({ stato: "errore", errore: senzaChiave(e instanceof Error ? e.message : String(e)) }).eq("id", c.id); esiti.push("errore " + c.id); }
  }
  const { data: imp } = await db.from("social_impostazioni").select("*").eq("id", 1).maybeSingle();
  if (imp?.auto_on && imp.parola) {
    const media = (await ig(t, "/me/media", { fields: "id,timestamp", limit: "5" })).data ?? [];
    for (const m of media) {
      const c = (await ig(t, `/${m.id}/comments`, { fields: "id,text,username", limit: "50" }).catch(() => ({ data: [] }))).data ?? [];
      for (const x of c) {
        if (!new RegExp(`\\b${imp.parola.replace(/[^\p{L}\p{N}]/gu, "")}\\b`, "iu").test(x.text ?? "")) continue;
        const { data: gia } = await db.from("social_auto_fatti").select("comment_id").eq("comment_id", x.id).maybeSingle();
        if (gia) continue;
        try { await ig(t, "/me/messages", {}, "POST", { recipient: { comment_id: x.id }, message: { text: imp.testo } }); esiti.push("dm a " + x.username); }
        catch (e) { esiti.push("dm non riuscito: " + senzaChiave(e instanceof Error ? e.message : String(e))); }
        await db.from("social_auto_fatti").insert({ comment_id: x.id });
      }
    }
  }
  return esiti;
}

Deno.serve(async (req) => {
  const segreto = env("JARVIS_TOKEN");
  const daApp = !!segreto && uguali(req.headers.get("x-jarvis-token") ?? "", segreto);
  let daCron = false;
  if (!daApp) {
    const interna = req.headers.get("x-chiave-interna") ?? "";
    const { data } = interna ? await db.rpc("verifica_chiave_interna", { p: interna }) : { data: false };
    daCron = data === true;
  }
  if (!daApp && !daCron) return json({ errore: "non autorizzato" }, 401);
  const c: any = await req.json().catch(() => ({}));
  const t = await token();
  if (!t) return json({ errore: "Instagram non è collegato: manca il token" }, 500);
  try {
    if (c.azione === "giro") return json({ ok: true, esiti: await giro(t) });
    if (c.azione === "stato" && (daApp || daCron)) return json(await stato(t, !!c.leggero));
    if (!daApp) return json({ errore: "non autorizzato" }, 401);
    if (c.azione === "rispondi") {
      const testo = String(c.testo ?? "").trim().slice(0, 1000);
      if (!testo) return json({ errore: "la risposta è vuota" }, 400);
      if (c.tipo === "commento") await ig(t, `/${c.id}/replies`, {}, "POST", { message: testo });
      else await ig(t, "/me/messages", {}, "POST", { recipient: { id: c.a }, message: { text: testo } });
      return json({ ok: true });
    }
    if (c.azione === "pubblica") {
      const formato = ["POST", "STORIA", "REEL"].includes(c.formato) ? c.formato : "POST";
      const mime = String(c.mime ?? "image/jpeg"), est = mime.includes("mp4") ? "mp4" : mime.includes("quicktime") ? "mov" : mime.includes("png") ? "png" : "jpg";
      const byte = Uint8Array.from(atob(String(c.media ?? "")), (x) => x.charCodeAt(0));
      if (!byte.length) return json({ errore: "manca il contenuto" }, 400);
      const nome = `${Date.now()}-${crypto.randomUUID().slice(0, 8)}.${est}`;
      const up = await fetch(`${URL_DB}/storage/v1/object/${BUCKET}/${nome}`, { method: "POST", headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, "content-type": mime }, body: byte });
      if (!up.ok) return json({ errore: "caricamento non riuscito" }, 502);
      const url = `${URL_DB}/storage/v1/object/public/${BUCKET}/${nome}`;
      const didascalia = String(c.didascalia ?? "").slice(0, 2200);
      if (c.quando && c.quando !== "ORA") {
        const quando = prossimo(String(c.quando));
        await db.from("social_coda").insert({ quando: quando.toISOString(), formato, didascalia, media_url: url, mime, stato: "programmato" });
        return json({ ok: true, programmato: quandoBreve(quando) });
      }
      const id = await pubblicaOra(t, formato, url, mime, didascalia);
      return json({ ok: true, pubblicato: id });
    }
    if (c.azione === "modifica") {
      const { data: v } = await db.from("social_coda").select("id,stato").eq("id", c.id).maybeSingle();
      if (!v || v.stato !== "programmato") return json({ errore: "è già uscito o non c'è più" }, 409);
      const cambio: Record<string, unknown> = {};
      if (typeof c.didascalia === "string") cambio.didascalia = c.didascalia.slice(0, 2200);
      if (c.quando) cambio.quando = prossimo(String(c.quando)).toISOString();
      await db.from("social_coda").update(cambio).eq("id", c.id);
      return json({ ok: true, quando: cambio.quando ? quandoBreve(new Date(cambio.quando as string)) : null });
    }
    if (c.azione === "scambia") {
      const { data: due } = await db.from("social_coda").select("id,quando,stato").in("id", [c.a, c.b]);
      if ((due ?? []).length !== 2 || due!.some((x: any) => x.stato !== "programmato")) return json({ errore: "uno dei due è già uscito" }, 409);
      await db.from("social_coda").update({ quando: due![1].quando }).eq("id", due![0].id);
      await db.from("social_coda").update({ quando: due![0].quando }).eq("id", due![1].id);
      return json({ ok: true });
    }
    if (c.azione === "commenti") {
      await ig(t, `/${String(c.id).replace(/\D/g, "")}`, { comment_enabled: String(!!c.on) }, "POST");
      return json({ ok: true });
    }
    if (c.azione === "fbLink") {
      const id = (env("FACEBOOK_APP_ID") || "1670395291165844");
      if (!id) return json({ errore: "mancano le chiavi dell'app Facebook nel cervello" }, 500);
      const attesa = crypto.randomUUID().replace(/-/g, "") + crypto.randomUUID().replace(/-/g, "");
      await db.from("social_facebook").upsert({ id: 1, attesa, attesa_fino: new Date(Date.now() + 10 * 6e4).toISOString() });
      const u = new URL("https://www.facebook.com/v23.0/dialog/oauth");
      u.searchParams.set("client_id", id); u.searchParams.set("redirect_uri", `${URL_DB}/functions/v1/social-facebook`);
      u.searchParams.set("state", attesa); u.searchParams.set("response_type", "code");
      // Facebook Login for Business: i permessi stanno nella «configurazione» dell'app (config_id); senza, si chiedono uno per uno
      // «JARVIS Rivali» (8 nov): token utente, i sei permessi di PERMESSI_FB. L'ID non è segreto; un segreto FACEBOOK_CONFIG_ID lo sostituisce
      u.searchParams.set("config_id", env("FACEBOOK_CONFIG_ID") || "3814041238743533");
      return json({ url: u.toString() });
    }
    if (c.azione === "rivali") return json(await rivali(c));
    if (c.azione === "annulla") { await db.from("social_coda").update({ stato: "annullato" }).eq("id", c.id); return json({ ok: true }); }
    if (c.azione === "auto") {
      await db.from("social_impostazioni").upsert({ id: 1, auto_on: !!c.on, parola: String(c.parola ?? "LISTA").toUpperCase().slice(0, 20), testo: String(c.testo ?? "").slice(0, 900) });
      return json({ ok: true });
    }
    return json({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    if (e instanceof Motivo) return json({ errore: e.message }, 502);
    console.log(`social ${String(c.azione ?? "")}: ${senzaChiave(String(e instanceof Error ? e.message : e)).slice(0, 400)}`);
    return json({ errore: "un guasto temporaneo, riprovi tra poco" }, 502);
  }
});
