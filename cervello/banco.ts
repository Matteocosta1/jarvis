// ═══════════════ ORGANO 1 · IL BANCO v11 (memoria di lavoro) ═══════════════
// v8 (8 dic) ha perso la prova alla cieca 7 a 2 (3 pari): troppo stretto, lasciava fuori i ricordi piccoli, di poco sotto la soglia di
// 0,69. v9 richiama come la memoria umana, in due tempi:
// 1. ATTIVAZIONE da più indizi insieme (ACT-R: attivazione = base, cioè recenza e uso, + contesto): il significato della frase
//    (e dell'ultimo scambio, se è di pochi minuti fa), le PAROLE e i NOMI della frase («caffè», «Fede»: il significato da solo
//    li perde, la ricerca per parole li trova, come in Contextual Retrieval di Anthropic), il TEMPO quando la frase lo nomina
//    («oggi», «ieri», «stamattina»: il contesto temporale riattiva gli episodi di quel momento, Temporal Context Model) e la
//    CONTIGUITÀ (i fatti nati nello stesso momento di un ricordo forte tornano con lui: l'opinione di JARVIS sul treno torna
//    insieme al treno).
// 2. SELEZIONE a capacità limitata: entra chi supera la soglia, dal più attivo, finché c'è posto (tetto in caratteri, non in
//    numero di ricordi). Le cose dette nelle ultime 3 ore ci sono sempre. Le opinioni di JARVIS solo se richiamate forte o
//    legate a un ricordo forte. Se niente è richiamato forte, la riga «non so» manda agli strumenti invece di inventare.
// Con «quando» (prove) il banco vede solo la memoria che c'era in quel momento (episodi già finiti, fatti già salvati).
// v10 (25 dic, dopo il primo voto dell'esame: 68 contro i 71 di JARVIS su 80): MAI MENO DI JARVIS.
// · i ricordi che JARVIS avrebbe trovato da solo ci sono sempre, con le sue stesse regole (i 12 fatti più vicini da 0,65 in su; le due
//   conversazioni più vicine da 0,64 in su, a inizio discorso o se si parla del passato): la soglia di 0,70 lasciava fuori quello
//   giusto per un soffio (0,653, 0,661, 0,683). Restano fuori solo le opinioni di JARVIS su sé stesso (soglia loro, più alta);
// · delle conversazioni la più richiamata entra intera, delle altre le frasi che c'entrano con la domanda (prima i primi 500 caratteri:
//   68 su 100 sono più lunghe, e il taglio cadeva anche a metà della risposta);
// · l'indizio della FONTE: «cosa mi avevi consigliato», «ti avevo detto» chiedono una conversazione, non un fatto (specificità della
//   codifica, Tulving e Thomson 1973): una conversazione che ha le parole della frase entra anche se è un po' meno vicina.
const bancoSql = tecaSql;   // solo lettura, sulla copia (vedi la teca)
const BANCO_CATEGORIE_NUCLEO = ["profilo", "persone", "casa", "lessico"];
const BANCO_DIM = 768;
const BANCO_NUCLEO = 1000;           // lo stesso tetto di memoriaNucleo() nel clone (25 dic, il signore: 1000, prima 400)
const BANCO_PAVIMENTO = 0.58;        // sotto, nemmeno candidato
const BANCO_SOGLIA = 0.70;           // attivazione minima per entrare
const BANCO_SOGLIA_OPINIONI = 0.74;  // le opinioni di JARVIS su sé stesso e sulle cose: solo se richiamate forte
const BANCO_SO = 0.66;               // organo 3: il ricordo più vicino sotto questa somiglianza vuol dire «probabilmente non lo so»
const BANCO_FORTE = 0.72;            // sotto, «nessun ricordo forte»
const BANCO_PESO_PAROLE = 0.05, BANCO_PESO_RECENZA = 0.04, BANCO_PESO_USO = 0.01, BANCO_PESO_TEMPO = 0.08;
const BANCO_ORE_RECENTI = 48, BANCO_ORE_SEMPRE = 3, BANCO_CONTESTO_MIN = 10;
const BANCO_CAR_FATTI = 3600, BANCO_MAX_FATTI = 14, BANCO_CAR_EPISODI = 1500, BANCO_MAX_EPISODI = 3;
const BANCO_CAR_RICORDO = 400, BANCO_CAR_EPISODIO = 500;
const BANCO_REGOLE = "11";           // le prove possono chiedere le regole di prima («9.4», «10»), per confrontare
const BANCO_SEM_JARVIS = 0.65, BANCO_FATTI_JARVIS = 12, BANCO_SEM_JARVIS_EPISODI = 0.64, BANCO_EPISODI_JARVIS = 2;   // le soglie di JARVIS (taratura del 20 nov)
const BANCO_CAR_EPISODIO_PRIMO = 900, BANCO_CAR_EPISODI_10 = 2000;
const BANCO_SEM_FONTE = 0.62;
const BANCO_FONTE = /(?<!\p{L})(?:(?:mi|ci) (?:avevi|hai) (?:già |anche )?(?:consigliat|suggerit|propost|dett|raccontat|spiegat|chiest|rispost)[oaie]|(?:ti|te l['’]?|te lo|te ne) ?(?:avevo|ho) (?:già |anche )?(?:dett|chiest|raccontat|mostrat|parlat|spiegat)[oaie]|(?:abbiamo|avevamo) (?:già )?(?:parlat|dett|decis)[oaie]|(?:mi|ti) (?:dicevi|dicevo|consigliavi))(?!\p{L})/iu;
/// v9.4 · Pezzo 2 dell'organo 1: venire in mente non vuol dire dirlo. Una riga in testa ai ricordi richiamati (Shi e altri, ICML 2023:
/// dire al modello di lasciar perdere il contesto che non serve riduce gli errori da distrazione). Le prove la spengono con
/// «banco_cornice»: false, per confrontare.
const BANCO_CORNICE = "(ricordi che questa frase ha richiamato, insieme alle conversazioni precedenti qui sotto: non tutti servono. " +
  "Usane uno solo se serve davvero a quello che il signore dice o fa adesso; se non serve, lascialo dov'è)";
const BANCO_VUOTE = new Set(("il lo la i gli le un uno una di a da in con su per tra fra e o ma se che chi cosa come quando dove perché perche " +
  "quale quali quanto quanti quanta quante non più piu anche ancora già gia poi allora quindi sono sei è era ho hai ha abbiamo avete hanno " +
  "mi ti si ci vi me te lui lei noi voi loro mio mia miei mie tuo tua tuoi tue suo sua suoi sue nostro nostra questo questa questi queste " +
  "quello quella quelli quelle del dello della dei degli delle al allo alla ai agli alle dal dallo dalla dai dagli dalle nel nello nella " +
  "nei negli nelle sul sullo sulla sui sugli sulle col coi sir ok sì no dai dimmi dici fammi senti ascolta secondo pensi ricordi ricordati " +
  "ricordami ricordo sai sapere fare fatto faccio fai fa sto stai sta essere avere molto poco tutto tutti tutta tutte niente nulla qualcosa " +
  "ora adesso domani dopo sempre mai solito solita volte volta cioè cioe tipo bene vero devo deve devi puoi può posso vuoi voglio " +
  "piace piacciono piaciuto prendo prendi prende preso comprato comprare compro compra vado vai andato andata andare detto dire dico dice " +
  "messo mettere metto visto vedere vedo sentito pensato pensare penso avevo avevi aveva " +
  "dell nell sull dall all quest qual com cos però pero anzi pare cui dovrei parliamo spieghi spiegami parlavi cerca cercale cercami " +
  "rispondi dimmelo raccontami tre quattro " +
  // v9.3: verbi di tutti i giorni che nella memoria sono rari ma nella lingua no (non sono indizi specifici)
  "tornato tornata tornati tornare torno torna uscito uscita uscire esco esce arrivato arrivata arrivare arrivo arriva partito partita " +
  "entrato entrata rimasto rimasta restare resto resta stato stata stati andando venuto venuta venire vieni viene finito finita").split(" "));
/// Le parole troppo comuni nella memoria (in più di 25 fatti, come «JARVIS») non distinguono niente: si lasciano al significato.
const BANCO_DF_MAX = 25;
/// v9.3 · Un indizio di parola o di tempo aiuta solo un ricordo già vicino per significato (in ACT-R la spinta va ai ricordi associati,
/// non a tutti quelli che contengono la parola); i ricordi freschi (ultime 3 ore) entrano solo se c'entrano almeno un po'.
const BANCO_SEM_AIUTO = 0.65, BANCO_SEM_AIUTO_RARA = 0.60, BANCO_SEM_FRESCO = 0.62;
const bancoTaglia = (t: string, n: number) => { const s = String(t ?? "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1).trimEnd() + "…" : s; };
/// Una conversazione mai riassunta: le sue frasi in fila, separate da « · ». Parla come parla lui, perciò somiglia a tutto quello che dice: su 320 frasi vere quella del 10 novembre tornava 34 volte e non è servita mai.
/// Da sola non torna più; se la cerca, si trova
const BANCO_GREZZA = /(?: · [^·]{2,}){4,}/;
const bancoGiorno = (d: Date) => d.toLocaleString("it-IT", { timeZone: "Europe/Rome", day: "numeric", month: "short" });
const bancoQuando = (d: Date) => d.toLocaleString("it-IT", { timeZone: "Europe/Rome", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

/// v10 · Di una conversazione lunga, le frasi che c'entrano con la domanda (nell'ordine in cui sono scritte); se nessuna ha le sue parole, l'inizio.
/// Con l'indice acceso si sa anche quali frasi sono vicine per significato («vicine», dalla più vicina): passano davanti a quelle con le stesse parole.
function bancoEstratto(testo: string, parole: string[], peso: Map<string, number>, n: number, vicine: string[] = []): string {
  const s = String(testo ?? "").replace(/\s+/g, " ").trim();
  if (s.length <= n) return s;
  const frasi = s.split(/(?<=[.!?;])\s+(?=[\p{Lu}\p{N}«"(])/u);
  const radici = parole.map((w) => ({ r: w.length > 5 ? w.slice(0, 5) : w, p: 0.2 + (peso.get(w) ?? 0.5) }));
  const voti = frasi.map((f, i) => { const inizi = f.toLowerCase().normalize("NFC").split(/[^\p{L}\p{N}]+/u);
    const k = f.length >= 12 ? vicine.findIndex((z) => z.includes(f)) : -1;
    return { i, f, v: (k >= 0 ? 20 - k : 0) + radici.reduce((t, { r, p }) => t + (inizi.some((w) => w.startsWith(r)) ? p : 0), 0) }; });
  if (!voti.some((x) => x.v > 0)) return bancoTaglia(s, n);
  const presi = new Set<number>(); let car = 0;
  for (const x of [...voti].sort((a, b) => b.v - a.v || a.i - b.i)) {
    if (car + x.f.length + 2 > n) { if (!presi.size) return bancoTaglia(x.f, n); continue; }
    presi.add(x.i); car += x.f.length + 2;
  }
  let fuori = "", prima = -1;
  for (const i of [...presi].sort((a, b) => a - b)) { fuori += (i > prima + 1 ? (fuori ? " … " : "… ") : (fuori ? " " : "")) + frasi[i]; prima = i; }
  return prima < frasi.length - 1 ? `${fuori} …` : fuori;
}

/// Le parole che portano il significato (niente parole vuote; «Jarvis» solo se non è il richiamo all'inizio).
function bancoParole(frase: string): string[] {
  const senzaRichiamo = frase.replace(/^\s*(jarvis|j|jay)\s*[,.!]?\s*/i, "");
  return [...new Set(senzaRichiamo.toLowerCase().normalize("NFC").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ")
    .split(/\s+/).filter((w) => w.length >= 3 && !BANCO_VUOTE.has(w) && /^[\p{L}\p{N}]+$/u.test(w)))].slice(0, 8);
}

/// Mezzanotte di Roma del giorno di `q` (anche nel passato, per le prove).
function bancoMezzanotte(q: Date, giorniPrima = 0): Date {
  const p = Object.fromEntries(new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/Rome", year: "numeric", month: "2-digit", day: "2-digit",
    hour: "2-digit", hourCycle: "h23", timeZoneName: "shortOffset" }).formatToParts(q).map((x) => [x.type, x.value]));
  const off = String(p.timeZoneName || "GMT+1").replace("GMT", "") || "+0";
  const [hh, mm = "00"] = off.slice(1).split(":");
  const iso = `${p.year}-${p.month}-${p.day}T00:00:00${off[0] === "-" ? "-" : "+"}${(hh || "0").padStart(2, "0")}:${mm.padStart(2, "0")}`;
  return new Date(new Date(iso).getTime() - giorniPrima * 86_400_000);
}

/// Il tempo nominato nella frase: la finestra da riattivare (Temporal Context Model).
function bancoFinestra(frase: string, q: Date): { da: Date; a: Date } | null {
  const f = frase.toLowerCase();
  const m0 = bancoMezzanotte(q), ore = (h: number, base = m0) => new Date(base.getTime() + h * 3_600_000);
  if (/l'?altro ieri|altroieri/.test(f)) return { da: bancoMezzanotte(q, 2), a: bancoMezzanotte(q, 1) };
  if (/\bieri sera\b/.test(f)) return { da: ore(17, bancoMezzanotte(q, 1)), a: m0 };
  if (/\bieri\b/.test(f)) return { da: bancoMezzanotte(q, 1), a: m0 };
  if (/\bstanotte\b/.test(f)) return { da: ore(21, bancoMezzanotte(q, 1)), a: ore(7) };
  if (/\bstamattina|stamani\b/.test(f)) return { da: ore(5), a: ore(13) };
  if (/\bstasera\b/.test(f)) return { da: ore(17), a: q };
  if (/\boggi|stamane|in giornata\b/.test(f)) return { da: m0, a: q };
  // v9.3 · un giorno della settimana: l'ultimo passato («cosa è successo domenica»)
  const parole = f.normalize("NFC").split(/[^\p{L}]+/u);
  const GIORNI = ["domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato"];
  const oggiN = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(new Intl.DateTimeFormat("en-US", { timeZone: "Europe/Rome", weekday: "short" }).format(q));
  for (let d = 0; d < 7 && oggiN >= 0; d++) {
    if (!parole.includes(GIORNI[d]) && !parole.includes(GIORNI[d].replace("ì", "i"))) continue;
    const indietro = ((oggiN - d + 7) % 7) || 7;
    return { da: bancoMezzanotte(q, indietro), a: bancoMezzanotte(q, indietro - 1) };
  }
  if (/\bpoco fa\b|\bappena (detto|fatto)\b|\b(detto|fatto|parlato|chiesto|visto|dicevi|dicevo|dicevamo|parlavi|parlavo|parlavamo|mostrato|spiegato) (poco )?prima\b|\bprima (mi )?(hai|ho|abbiamo) (detto|fatto|parlato|chiesto|visto)\b/.test(f))
    return { da: new Date(q.getTime() - 3 * 3_600_000), a: q };
  return null;
}

/// v9.2 (solo per le prove di confronto): ogni «oggi» e ogni «prima» aprivano la finestra.
function bancoFinestraV92(frase: string, q: Date): { da: Date; a: Date } | null {
  const f = frase.toLowerCase();
  if (/\bpoco fa|prima\b|appena (detto|fatto)/.test(f)) return bancoFinestra(frase, q) ?? { da: new Date(q.getTime() - 3 * 3_600_000), a: q };
  return bancoFinestra(frase, q);
}

/// v9.3 · Il momento nominato fa da richiamo solo quando la frase cerca nel passato (una domanda o un fatto già successo):
/// «cosa ho fatto oggi», «com'è andata ieri», «stamattina ho preso…» sì; «oggi resto a casa», «stasera vado» no (è un programma).
function bancoCercaPassato(frase: string): boolean {
  if (frase.includes("?")) return true;
  const w = frase.toLowerCase().normalize("NFC").replace(/[’']/g, "' ").split(/[^\p{L}']+/u).filter(Boolean);
  // una domanda: la parola interrogativa sta all'inizio («com'è andata oggi», «cosa ho fatto ieri»), non in mezzo («oggi devo fare una cosa»)
  const DOMANDA = new Set(["cosa", "cos'", "com'", "come", "chi", "dove", "quando", "quanto", "quanti", "quanta", "quante", "quale", "quali", "perché", "perche"]);
  if (w.slice(0, 4).some((x) => DOMANDA.has(x))) return true;
  const RICHIAMO = new Set(["ricordi", "ricordami", "raccontami", "ricordo", "parlavi", "parlavamo", "dicevi", "dicevamo", "accennavi", "nominavi", "dicesti"]);
  if (w.some((x) => RICHIAMO.has(x))) return true;
  // un fatto già successo: ausiliare + participio («ho preso», «sono andato», «è successo»), anche con una parola in mezzo
  const AUS = new Set(["ho", "hai", "ha", "abbiamo", "avete", "hanno", "sono", "sei", "è", "siamo", "siete", "era", "ero", "eri", "eravamo",
    "avevo", "avevi", "aveva", "avevamo"]);
  const PART = /^(\p{L}{2,}(ato|ata|ati|ate|uto|uta|uti|ute|ito|ita|iti|ite)|(fatt|dett|pres|mess|vist|scritt|lett|chiest|rimast|success|stat|venut|mort|nat|piaciut)[oaie])$/u;
  // in mezzo solo un avverbio o un pronome («ho già fatto», «mi è piaciuto»): «è una giornata» non è un passato
  const IN_MEZZO = new Set(["già", "gia", "mai", "appena", "ancora", "anche", "poi", "sempre", "ci", "ne", "lo", "la", "li", "le", "gli", "mi", "ti", "si", "vi", "l'"]);
  for (let k = 0; k < w.length; k++) {
    if (!AUS.has(w[k])) continue;
    if (PART.test(w[k + 1] ?? "") || (IN_MEZZO.has(w[k + 1] ?? "") && PART.test(w[k + 2] ?? ""))) return true;
  }
  return false;
}

async function bancoVettore(testo: string): Promise<string | null> { return (await bancoVettori([testo]))[0]; }
/// v9.3 · Tutti gli indizi in una chiamata (batchEmbedContents): metà delle richieste a Google e un'attesa sola.
/// Se Google rifiuta (troppe richieste, errore suo) o la rete cade, riprova una volta dopo 300 ms.
async function bancoVettori(testi: string[]): Promise<(string | null)[]> {
  const chiave = Deno.env.get("GEMINI_API_KEY") ?? "";
  if (!chiave || !testi.length) return testi.map(() => null);
  const corpoRichiesta = JSON.stringify({ requests: testi.map((t) => ({ model: "models/gemini-embedding-001",
    content: { parts: [{ text: t.replace(/\s+/g, " ").trim().slice(0, 6000) }] }, taskType: "RETRIEVAL_QUERY", outputDimensionality: BANCO_DIM })) });
  for (let tentativo = 0; tentativo < 2; tentativo++) {
    try {
      const r = await fetch("https://generativelanguage.googleapis.com/v1beta/models/gemini-embedding-001:batchEmbedContents", {
        method: "POST", signal: AbortSignal.timeout(tentativo ? 3000 : 4000),
        headers: { "content-type": "application/json", "x-goog-api-key": chiave }, body: corpoRichiesta });
      if (!r.ok) {
        console.log(`banco: vettori ${r.status}${tentativo ? " (secondo tentativo)" : ""}`);
        if (r.status === 429 || r.status >= 500) { await new Promise((ok) => setTimeout(ok, 300)); continue; }
        return testi.map(() => null);
      }
      const e: any[] = (await r.json())?.embeddings ?? [];
      return testi.map((_, k) => {
        const v: number[] = (e[k]?.values ?? []).map(Number);
        if (v.length !== BANCO_DIM || !v.every(Number.isFinite)) return null;
        const n = Math.sqrt(v.reduce((a, x) => a + x * x, 0));
        return n > 0 ? `[${v.map((x) => x / n).join(",")}]` : null;
      });
    } catch (err) {
      console.log(`banco: vettori, rete (${(err as Error).name})${tentativo ? " (secondo tentativo)" : ""}`);
      if (!tentativo) await new Promise((ok) => setTimeout(ok, 300));
    }
  }
  return testi.map(() => null);
}

/// Le radici di un ricordo si calcolano una volta sola (il nucleo è lo stesso a ogni frase).
const _bancoRadici = new Map<string, Set<string>>();
function bancoRadiciDi(t: string): Set<string> {
  let r = _bancoRadici.get(t); if (!r) { if (_bancoRadici.size > 4000) _bancoRadici.clear(); r = sonnoRadici(t); _bancoRadici.set(t, r); }
  return r;
}

type BancoTurno = { righe: string[]; episodi: string; conti: Record<string, number>; candidati?: any[]; lista?: { testo: string; riga: string; quando: string; riservato: string | null }[]; davanti?: { testo: string; passa: boolean; vicine: string[] }[]; giudicate?: boolean };
/// Continuità · Le conversazioni di JARVIS (le due delle ultime 48 ore, la parte privata col suo permesso, «prima della pausa», «ne abbiamo già parlato») restano
/// tutte, come le ha volute il signore; dopo vengono quelle richiamate dalla frase, senza ripetizioni e con la stessa regola per la parte privata.
function bancoUnisci(diJarvis: string, b: BancoTurno, permesso: boolean): string {
  const gia = diJarvis.replace(/\s+/g, " "), nuove = (b.lista ?? []).filter((e) => !gia.includes(e.testo.replace(/\s+/g, " ").trim().slice(0, 120)));
  const riservati = permesso ? nuove.filter((e) => e.riservato) : [];
  return diJarvis + (nuove.length ? `\n[Conversazioni precedenti: ${nuove.map((e) => e.riga).join(" · ")}]` : "")
    + (riservati.length ? `\n[Riservato, solo tra voi due (lo usi se ne parla lui o se serve a capirlo; non lo tiri fuori tu): ${riservati.map((e) => `(${e.quando}) ${String(e.riservato).replace(/\s+/g, " ")}`).join(" · ")}]` : "");
}
type BancoPrima = { signore: string; jarvis: string; distanza: number };

/// L'ultimo scambio prima della frase di adesso, con la distanza nel tempo delle battute (l'ultima battuta di `scelti` è la frase).
function bancoPrima(scelti: { m: any }[]): BancoPrima | null {
  const prec = scelti.slice(0, -1).map(({ m }) => m);
  const j = [...prec].reverse().find((m) => m?.role === "assistant");
  const s = [...prec].reverse().find((m) => m?.role === "user");
  if (!j && !s) return null;
  const testo = (m: any) => typeof m?.content === "string" ? senzaAllegato(m.content) : "";
  const qa = quandoBattuta(scelti.at(-1)?.m), qp = quandoBattuta(j ?? s);
  // le note che l'app mette davanti alle sue frasi («(ti ho interrotto mentre rispondevi a…») e i toni della voce («[slightly warm]») non sono parole da cercare: riempivano da sole i 200 caratteri dell'indizio
  return { signore: senzaNoteApp(testo(s)), jarvis: menteUdita(testo(j)).replace(/\[[a-z][a-z \-]{0,23}\]\s*/gi, "").trim(), distanza: qa !== null && qp !== null ? qa - qp : Date.now() - (qp ?? 0) };
}

/// ORGANO 6 · LA SEPARAZIONE (25 dic, sera). Sulle 45 frasi vere il banco mostrava 396 righe di ricordi e ne servivano 88: quasi tutti i ricordi somigliano un po' a tutto
/// («Alessandro vuole che JARVIS…» sta vicino a ogni frase dove c'è JARVIS), e un ricordo che non c'entra finisce nella risposta. Nella mente lo evita il giro dentato: allontana
/// i ricordi simili prima di richiamarli (pattern separation; Yassa e Stark 2011). Qui si toglie quello che è comune a tutto: (frase − frase media) · (ricordo − ricordo medio).
/// Per TROVARE il ricordo giusto non serve (la classifica resta quella di prima), per capire se C'ENTRA sì: separa i 252 fatti etichettati 0,81 invece di 0,67, i 114 appunti 0,88 invece di 0,79.
type BancoCentri = { frasi: number[]; fatti: number[]; appunti: number[]; episodi: number[]; testo: string; norma: number };
let _bancoCentri: { c: BancoCentri | null; letti: number } | null = null;
async function bancoCentri(): Promise<BancoCentri | null> {
  if (_bancoCentri && _DateVera.now() - _bancoCentri.letti < 30 * 60_000) return _bancoCentri.c;
  const r: any[] = await bancoSql`select nome, vettore::text as v from clone_centri`.catch((e: Error) => { console.log(`banco: centri ${e.message}`); return []; });
  const di = (n: string): number[] => { const x = r.find((y) => y.nome === n); return x ? JSON.parse(String(x.v)) : []; };
  const c = { frasi: di("frasi"), fatti: di("fatti"), appunti: di("appunti"), episodi: di("episodi") };
  const buoni = [c.frasi, c.fatti, c.episodi].every((x) => x.length === BANCO_DIM);
  _bancoCentri = { c: buoni ? { ...c, testo: `[${c.frasi.join(",")}]`, norma: Math.sqrt(bancoScalare(c.frasi, c.frasi)) } : null, letti: _DateVera.now() };
  return _bancoCentri.c;
}
const bancoScalare = (a: number[], b: number[]) => { let s = 0; for (let k = 0; k < Math.min(a.length, b.length); k++) s += a[k] * b[k]; return s; };
/// Il MODO RICORDO (retrieval mode, Tulving 1983): la mente cerca nel passato quando glielo si chiede; se no torna su da solo soltanto quello che è legato stretto a ciò che si sta
/// dicendo. «Come prendo il caffè?» chiede; «adesso mi faccio un caffè» no. Dalla voce il punto di domanda quasi non arriva mai: si riconosce dalle parole.
const BANCO_RIEMPITIVI = new Set("e ma allora senti scusa scusami jarvis j ok sì si no quindi poi dai ehi oh ah beh boh concordo però pero va bene perfetto ascolta sir ora ti te".split(" "));
const BANCO_INTERROGATIVE = new Set("cosa cos com come chi dove dov quando quand quanto quanti quanta quante quale quali qual perché perche".split(" "));
const BANCO_PREPOSIZIONI = new Set("a al ad di da dal in con per su fra tra fino verso il la i le lo gli e".split(" "));
/// «Sono stanco morto» non parla di nessuno che è morto (28 dic, rivivendo 295 frasi vere: tornava su un lutto). Quando «morto» e «morire» sono solo un modo di dire, i lutti
/// restano fra le cose che JARVIS sa, ma il banco non glieli rimette davanti per una parola. Se nella frase c'è anche un discorso vero su chi non c'è più, tornano come sempre.
const BANCO_PER_DIRE = /(?<!\p{L})(?:(?:stanc|sfinit|mezz|cott|strac)[oaie] mort[oaie]|mort[oaie] (?:e sepolt[oaie] dal sonno|stanc[oaie]|di (?:sonno|fame|sete|freddo|caldo|stanchezza|noia|paura|fatica|vergogna|curiosità|invidia|dolore|ridere)|dal (?:sonno|freddo|caldo|ridere)|dalla (?:fame|noia|stanchezza|paura|fatica|curiosità))|(?:da|sto|stavo|fai|fa|fate|fanno|fatto) (?:morire|morendo)(?: (?:di|dal|dalla|dal gran) \p{L}+)?|muoio (?:di|dal|dalla) \p{L}+|(?:punto|tempo|binario|angolo|peso) morto|(?:lingua|natura|stagione) morta|(?:ore|settimane|giornate) morte|tempi morti)(?!\p{L})/giu;
const BANCO_LUTTO = /(?<!\p{L})(?:mort[oaie]|morire|mor[iì]|mancat[oaie](?! (?:di|un|una|il|lo|la|i|gli|le|per|poco)(?!\p{L}))|scompars[oaie]|venut[oaie] a mancare|orfan[oaie]|funeral[ei]|lutto|cimitero|tomba|ricorrenza)(?!\p{L})/iu;
const BANCO_PERSO = /(?<!\p{L})(?:mort\p{L}*|morì|mancat[oaie]|scompars[oaie]|lutto|funeral\p{L}*|cimitero|tomba|orfan\p{L}*|mamma|madre|babbo|padre|papà|nonn[oaie]|genitori)(?!\p{L})/iu;
const bancoLutto = (t: string): boolean => BANCO_LUTTO.test(t.normalize("NFC").replace(BANCO_PER_DIRE, " "));   // «ha detto di essere stanco morto» non è un lutto nemmeno nei riassunti
const BANCO_FAMIGLIA = /(?<!\p{L})(?:(?:ti|mi) ricord\p{L}*|ricord(?:o|i) (?:di|di quando|quando)|(?:ti|mi) (?:ho |avevo |hai )?raccont\p{L}*|(?:ne |ti |mi )?(?:ho|abbiamo|avevo|avevamo|hai) (?:già )?(?:parlat|raccontat)\p{L}*|famigli\p{L}*|figli\p{L}*|zi[aio]|sorell\p{L}*|fratelli|parent[ei]|compleann\p{L}*|anniversari\p{L}*|infanzia|bambin\p{L}*|da piccol[oa]|(?:mi |ti )manca(?:no)?|perdita|chi era(?:no)?)(?!\p{L})/iu;
const bancoDiLutto = (t: string): boolean => { const x = t.normalize("NFC").replace(BANCO_PER_DIRE, " ").replace(/^\W*mort[oa] sono(?!\p{L})/iu, " "), p = amPulita(x); return !!p && (BANCO_LUTTO.test(x) || BANCO_PERSO.test(x) || BANCO_FAMIGLIA.test(x) || SENTE_GIU.test(p) || SENTE_LITE.test(p) || modoDi(t).includes("racconta")); };
/// La frase fa un nome che sta in quel ricordo
const bancoNomina = (frase: string, testo: string): boolean => { const w = new Set(amPulita(frase).split(" ").filter((x) => x.length >= 4)); return amNomi(testo).some((n) => w.has(n)); };
function bancoPerDire(frase: string): boolean { const t = frase.normalize("NFC"), senza = t.replace(BANCO_PER_DIRE, " "); return senza !== t && !BANCO_PERSO.test(senza.replace(/^\W*mort[oa] sono(?!\p{L})/iu, " ")); }   // «Morto… sono stanco morto»: la voce ricomincia la frase
function bancoChiede(frase: string): boolean {
  if (frase.includes("?")) return true;
  const f = frase.toLowerCase().normalize("NFC").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ").replace(/\s+/g, " ").trim(), w = f.split(" ").filter(Boolean);
  if (/(?<!\p{L})(?:secondo te|ti ricordi|ti ricorda|ricordami|indovina|dimmi|dimmelo|raccontami|spiegami|fammi (?:capire|vedere|sapere|un)|consigliami|consigliarmi|(?:qualche|un) consiglio (?:su|per|a riguardo)|(?:cosa|che) ne (?:pensi|dici)|riassumi(?:mi)?|(?:me lo |me la )?riassuma|elencami|leggimi|cercami|trovami|sai (?:dirmi|se|chi|cosa|dove|quando|quanto|come))(?!\p{L})/u.test(f)) return true;
  let k = 0; while (k < w.length && BANCO_RIEMPITIVI.has(w[k])) k++;
  const r = w.slice(k);
  if (["ricordi", "hai", "avevi", "sei", "riesci", "puoi", "potresti", "vuoi", "conosci", "sapevi"].includes(r[0] ?? "") && !/^\p{L}{2,}(?:at|ut|it)[oaie]$/u.test(r[1] ?? "")) return true;   // «hai delle proposte»; «hai spaccato» no
  if (r[0] === "che" && r[1] !== "bello" && r[1] !== "bella" && r[1] !== "figata") return true;      // «che giorno è»
  if (r.some((x, n) => x === "che" && n > 0 && n <= 4 && ["a", "ad", "di", "da", "in", "con", "per", "fino"].includes(r[n - 1]))) return true;   // «a che ora», «con che mezzo», «a che punto»
  if (r.some((x) => x === "avevi" || x === "avevamo" || x === "avevo")) return true;   // «poi l'avevamo risolto», «me l'avevi riassunta», «avevo già deciso»: parla di una cosa passata
  // la parola che chiede: in testa, dopo una preposizione («fra quanti giorni», «con chi», «di cosa»), o dopo una pausa breve («il 23, cosa facciamo»). «Una cosa», «esatto, infatti quando si attacca» no
  for (let n = 0; n < Math.min(r.length, 6); n++) {
    if (!BANCO_INTERROGATIVE.has(r[n])) continue;
    if (n === 0 || (n <= 2 && BANCO_PREPOSIZIONI.has(r[n - 1]) && !(r[n] === "cosa" && ["la", "le", "e"].includes(r[n - 1])))) return true;
    if (r[n] === "cosa" && !/^(?:un|una|la|qualche|ogni|stessa|altra|questa|quella|sta|qualsiasi|bella|brutta|nessuna|unica|prima|seconda)$/.test(r[n - 1])) return true;
    if (["quale", "quali", "quanto", "quanti", "quanta", "quante", "dove", "chi"].includes(r[n]) && n <= 4) return true;   // «dei miei, quale ti piace», «ma il drone quanto costava»
  }
  return false;
}
/// La frase parla di lui, dei suoi o di quello che si sono detti? «Cos'è l'inflazione» no: lì «nessun ricordo forte, se non c'è dillo» era un avviso sbagliato (10 volte su 20), e poteva
/// mandare Claude a cercare nella memoria una cosa che sa già.
const bancoPersonale = (frase: string) => /(?<!\p{L})(?:mi[oae]|miei|nostr[oaie]|(?:mi|ti|me|te|ce|ci|io|noi|ti ricordi|ricordi|ricordami)|ho|abbiamo|avevo|avevamo|ero|eravamo|sono|siamo|so|sto|vado|porto|devo|dovevo|volevo|voglio|\p{L}{3,}(?:avo|evo|ivo|avamo|evamo|ivamo|iamo))(?!\p{L})/u.test(frase.toLowerCase().normalize("NFC").replace(/[’']/g, " "));
/// Le regole su come parlargli («Alessandro non vuole che JARVIS…») non sono ricordi da richiamare per argomento: vedi l'organo 7.
const bancoRegola = (categoria: string | null, testo: string) => categoria === "preferenze" && /JARVIS|^Alessandro:/.test(testo);

type BancoCand = { tipo: string; id: number; testo: string; categoria: string | null; data: Date; sem: number; lex: number; tempo: boolean;
  usi: number; att: number; via: string; pesoParole?: number; sem0: number; sep?: number };

/// v11 (25 dic, prova di crescita: dieci volte i ricordi, circa un anno o due) · Il banco si allarga con la memoria. Con 14 posti le domande
/// con la risposta in più ricordi crollavano: il secondo e il terzo pezzo finivano al posto 15–40. Ora, oltre ai 12 di JARVIS, entrano fino
/// a 30 fatti quasi alla pari col migliore (scarto 0,06): tanti solo se la domanda è larga. «Parola comune» è una quota della memoria (non
/// più 25 fatti fissi), le distanze sono esatte (l'indice veloce ne perdeva 3 su 100) e il nucleo oltre il suo tetto si può richiamare.
/// v12 (25 dic, col sonno acceso) · Gli APPUNTI DELLA NOTTE: frasi ricavate dalle conversazioni (vedi l'organo 4). Entrano in due modi:
/// · da soli, come i fatti ma con posti loro (al massimo 6, da 0,66 in su e a 0,04 dal migliore: allargare di più non trovava altro), col giorno della conversazione;
/// · come CHIAVE della loro conversazione: l'ippocampo tiene l'indice dell'episodio, e un dettaglio basta a richiamarlo intero. Una conversazione vale
///   il migliore fra il suo voto e quello del suo appunto più vicino (meno 0,02): può prendere il terzo posto, i due di JARVIS restano.
/// Stima solo sui ricordi veri, con dieci volte la memoria: la risposta arriva davanti in 23 domande dell'esame su 39 invece di 12.
type BancoManopole = { candFatti: number; candEpisodi: number; candRicordi: number; maxFatti: number; carFatti: number; perJarvis: number; larghi: number; scarto: number; dfQuota: number; esatto: boolean;
  appunti: number; carAppunti: number; semAppunti: number; semMostra: number; semPeriodo: number; scartoAppunti: number; legame: number;
  seguiti: number; carSeguiti: number; seguitoVale: number; seguitoSem: number; seguitoDa: number; semIndice: number;
  sepDice: number; sepChiede: number; sepRegola: number; sepEpDice: number; sepEpChiede: number; sepAppDice: number; sepAppChiede: number; sepPrimi: number; sepOpinioni: number; sepPrimoEp: number; sepLegate: number; sepTempo: number; sepRegolaDice: number; legataDice: number; maxDice: number; maxChiede: number; primi: number; appuntiDice: number };
/// (25 dic, dopo aver letto uno per uno i 114 appunti usciti sulle 45 frasi vere: solo 39 c'entravano) Per farsi VEDERE un appunto deve arrivare a 0,70, la stessa
/// soglia dei fatti; per fare da chiave alla sua conversazione basta 0,66. Così i rumori scendono da 75 a 30 e le prove perdono una risposta sola su 487.
const BANCO_APPUNTI = { appunti: 6, carAppunti: 800, semAppunti: 0.66, semMostra: BANCO_SOGLIA, semPeriodo: 0.60, scartoAppunti: 0.04, legame: 0.02,
  seguiti: 3, carSeguiti: 450, seguitoVale: 0.87, seguitoSem: BANCO_PAVIMENTO, seguitoDa: BANCO_FORTE, semIndice: 0.68,
  sepDice: 0.055, sepChiede: 0.06, sepRegola: 0.085, sepEpDice: 0.05, sepEpChiede: 0.045, sepAppDice: 0.07, sepAppChiede: 0.06, sepPrimi: 0.045, sepOpinioni: 0.10, sepPrimoEp: -1, sepLegate: -1, sepTempo: 0.02, sepRegolaDice: 0.12, legataDice: 0.74, maxDice: 5, maxChiede: 30, primi: 6, appuntiDice: 3 };
const BANCO_MANOPOLE: BancoManopole = { candFatti: 60, candEpisodi: 15, candRicordi: 15, maxFatti: 30, carFatti: 6000, perJarvis: BANCO_FATTI_JARVIS, larghi: 30, scarto: 0.06, dfQuota: 0.06, esatto: true, ...BANCO_APPUNTI };
const BANCO_MANOPOLE_10: BancoManopole = { candFatti: 25, candEpisodi: 15, candRicordi: 15, maxFatti: BANCO_MAX_FATTI, carFatti: BANCO_CAR_FATTI, perJarvis: BANCO_FATTI_JARVIS, larghi: 0, scarto: 0, dfQuota: 0, esatto: false, ...BANCO_APPUNTI };

/// 28 dic · Un saluto non richiama niente. «Buongiorno Jarvis» somiglia a tutto quello che parla di lui e di buongiorni: undici ricordi accanto alla prima parola della giornata, e una ricerca in più prima di rispondere.
/// Vale solo se la frase è fatta soltanto di parole da saluto (o da «come stai»): basta una parola in più e il banco lavora come sempre.
const BANCO_SALUTI = new Set(("buongiorno buonasera buonanotte buonpomeriggio buon buona giorno sera pomeriggio notte mattina ciao ehi ehilà hey ei salve eccomi rieccomi eccoci qua qui ci sei siamo sono tornato rientrato jarvis j jay sir fratello " +
  "bro amico mio caro a domani dopo presto tra poco vado letto dormire nanna sentiamo vediamo aggiorniamo sveglio sveglia già senti sento mi come stai va te tu e tutto bene ok allora dai oggi stasera ora adesso ben trovato svegliato").split(" "));
const BANCO_SALUTO = /(?<!\p{L})(?:buongiorno|buonasera|buonanotte|buon (?:giorno|pomeriggio)|buona (?:sera|notte|giornata|serata)|ciao|ehi|ehilà|hey|salve|eccomi|rieccomi|sono tornato|a (?:domani|dopo|presto)|ci (?:sentiamo|vediamo|aggiorniamo)|vado a (?:letto|dormire|nanna)|notte|ci sei|mi senti|come (?:stai|va)|tutto bene)(?!\p{L})/u;
function bancoSaluto(frase: string): boolean {
  const w = frase.toLowerCase().normalize("NFC").replace(/[^\p{L} ]+/gu, " ").split(/\s+/).filter(Boolean);
  return !/\d/.test(frase) && w.length > 0 && w.length <= 9 && w.every((x) => BANCO_SALUTI.has(x)) && BANCO_SALUTO.test(w.join(" "));
}
async function bancoDelTurno(frase: string, prima: BancoPrima | null, quando: Date = new Date(), diagnosi = false, regole: string = BANCO_REGOLE,
  prova: Partial<BancoManopole> = {}, organi: { notte?: string | null; tempo?: boolean; sapere?: boolean; continuita?: boolean; seguito?: boolean; indice?: boolean; cancello?: boolean; modo?: boolean; insula?: boolean } = {}): Promise<BancoTurno> {
  const notte = organi.notte ?? null, conTempo = organi.tempo === true;
  // continuità: le conversazioni con una parte privata si richiamano come fa JARVIS, dal riassunto che si può dire (la parte privata la aggiunge bancoUnisci, col suo permesso)
  const conPrivate = organi.continuita === true, pubbliche = conPrivate ? bancoSql`true` : bancoSql`e.riservato is null`;
  const P = { ...(regole === "11" ? BANCO_MANOPOLE : BANCO_MANOPOLE_10), ...prova };
  // sempre e solo la copia; con la macchina del tempo, com'era a quell'ora
  const T = (nome: "memoria" | "episodi" | "ricordi" | "memoria_uso"): any => !_al ? bancoSql(`clone_${nome}`)
    : nome === "memoria" ? bancoSql`clone_memoria_al(${_al}::timestamptz)` : nome === "episodi" ? bancoSql`clone_episodi_al(${_al}::timestamptz)`
    : nome === "ricordi" ? bancoSql`clone_ricordi_al(${_al}::timestamptz)` : bancoSql`clone_memoria_uso_al(${_al}::timestamptz)`;
  const nuove = regole !== "9.2";   // le prove gratis confrontano le regole vecchie e nuove sulle stesse frasi
  const undici = regole === "11", dieci = undici || regole === "10";
  if (organi.cancello === true && undici && !diagnosi && bancoSaluto(frase)) return { righe: [], episodi: "", ...(conPrivate ? { lista: [] } : {}), conti: { banco_saluto: 1, banco_fatti: 0, banco_episodi: 0, banco_ms: 0 } } as BancoTurno;
  const fonte = dieci && BANCO_FONTE.test(frase);
  const t0 = Date.now();
  const oggi = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(quando);   // AAAA-MM-GG
  const mezzanotte = bancoMezzanotte(quando);
  const q = quando.toISOString();
  // il nucleo di JARVIS (stessa regola di memoriaNucleo): quei fatti sono già in testa, qui non si ripetono
  const nucleoP = bancoSql`select id, fatto from ${T("memoria")}
    where categoria in ${bancoSql(BANCO_CATEGORIE_NUCLEO)} and scade is null and creata < ${mezzanotte.toISOString()}
    order by id limit ${undici ? BANCO_NUCLEO : 1000000}`;   // v11: in testa ce ne stanno BANCO_NUCLEO, i più vecchi: gli altri il banco li può richiamare
  const conPrima = !!prima && prima.distanza < BANCO_CONTESTO_MIN * 60_000 && !!(prima.signore || prima.jarvis);
  const indizi = conPrima ? [frase, `${frase}\n(prima: ${bancoTaglia(prima!.signore, 200)} / ${bancoTaglia(prima!.jarvis, 200)})`] : [frase];
  const proprie = bancoParole(frase);
  const parole = proprie.length < 2 && conPrima ? bancoParole(`${frase} ${prima!.signore}`) : proprie;
  // un lutto torna solo se se ne sta parlando: di chi non c'è più, della famiglia, di ricordi, o di qualcosa che pesa. Prima bastava una parola in comune con quel giorno (28 dic: 6 frasi su 1.069, una era un complimento allegro)
  const lecito = !(organi.cancello === true && undici) || [frase, conPrima ? prima!.signore : ""].some((t) => bancoDiLutto(t));
  const perDire = organi.cancello === true && undici && bancoPerDire(frase), senzaLutti = (l: any[]) => perDire ? l.filter((r: any) => !bancoLutto(String(r.testo ?? ""))) : l;
  const chiedeFrase = organi.cancello === true && undici ? bancoChiede(frase) : true;   // organo 6: «ti ho fatto un pezzo stanotte» racconta, non chiede cos'è successo stanotte
  const finestra: { da: Date; a: Date; larga?: boolean } | null = nuove ? (chiedeFrase && bancoCercaPassato(frase) ? (conTempo ? tempoFinestra(frase, quando) : bancoFinestra(frase, quando)) : null) : bancoFinestraV92(frase, quando);
  const nelTempo = conTempo && !!finestra, generica = nelTempo && !tempoArgomento(proprie).length;   // organo 2: «cosa abbiamo fatto il 3 dicembre?» non ha un argomento, solo un momento
  // fase 1, tutto insieme: il nucleo, i vettori degli indizi e quanto sono rare le parole nella memoria
  let msVettori = 0;
  const centriP = organi.cancello === true && undici ? bancoCentri() : Promise.resolve(null);
  const [nucleo, vettoriTutti, df] = await Promise.all([nucleoP, bancoVettori(indizi).then((v) => { msVettori = Date.now() - t0; return v; }),
    parole.length ? bancoSql`select w, (select count(*) from ${T("memoria")} m
      where to_tsvector('italian', m.fatto) @@ to_tsquery('italian', w))::int as df,
      (select count(*) from ${T("memoria")})::int as n, ${organi.cancello === true ? bancoSql`exists (select 1 from ${T("memoria")} m where m.fatto ~ ('[^.!?:«(] ' || initcap(w) || '\\M'))` : bancoSql`false`} as nome
      from unnest(${parole}::text[]) as w` : Promise.resolve([] as any[])]);
  const t1 = Date.now();
  const idNucleo = new Set<number>(nucleo.map((r: any) => Number(r.id)));
  const vettori = vettoriTutti.filter((v): v is string => !!v);
  const v0 = vettori[0] ?? null;
  const centri = v0 ? await centriP : null, chiede = !centri || chiedeFrase, conModo = organi.modo === true;   // senza i centri il cancello resta aperto
  const simDi = (col: any) => v0 ? bancoSql`1 - (${col} <=> ${v0}::extensions.vector)` : bancoSql`0::float8`;

  // ATTIVAZIONE · 1) significato
  const piu0 = dieci && P.esatto ? bancoSql`+ 0` : bancoSql``;   // «+ 0»: conto esatto, senza l'indice approssimato
  const perSignificato = (v: string) => bancoSql`
    (select 'fatto' as tipo, m.id, m.fatto as testo, m.categoria, m.creata as data, 1 - (m.vettore_g <=> ${v}::extensions.vector) as sem
       from ${T("memoria")} m
      where m.vettore_g is not null and m.creata < ${q} and (m.scade is null or m.scade >= ${oggi}::date)
      order by (m.vettore_g <=> ${v}::extensions.vector) ${piu0} limit ${dieci ? P.candFatti : 25})
    union all
    (select 'episodio', e.id, e.riassunto, null, e.fine, 1 - (e.vettore_g <=> ${v}::extensions.vector)
       from ${T("episodi")} e
      where e.vettore_g is not null and ${pubbliche} and coalesce(e.banale, false) = false and e.fine < ${q}
      order by (e.vettore_g <=> ${v}::extensions.vector) ${piu0} limit ${dieci ? P.candEpisodi : 15})
    union all
    (select 'ricordo', r.id, r.testo, r.tipo, coalesce(r.quando, r.creato), 1 - (r.vettore_g <=> ${v}::extensions.vector)
       from ${T("ricordi")} r
      where r.vettore_g is not null and r.creato < ${q}
      order by (r.vettore_g <=> ${v}::extensions.vector) ${piu0} limit ${dieci ? P.candRicordi : 15})`;
  // 2) parole e nomi (ricerca per parole, italiano): solo le parole rare nella memoria, come fa l'IDF della ricerca classica
  const dfMax = undici ? Math.max(BANCO_DF_MAX, Math.ceil(P.dfQuota * (Number(df[0]?.n) || 0))) : BANCO_DF_MAX;   // v11: «comune» è una quota della memoria
  const paroleBuone = df.filter((r: any) => Number(r.df) <= dfMax).map((r: any) => String(r.w));
  const tsq = paroleBuone.join(" | ");
  // EFFETTO VENTAGLIO (fan effect, Anderson 1974; ACT-R: S = S_max − ln fan): una parola che sta in tanti ricordi spinge poco ciascuno.
  // Peso da 0 a 1: ln(N/df) / ln(N) («Dondi», in 1 fatto, pesa 1; «casa», in 20, circa la metà).
  const pesoParola = new Map<string, number>(df.map((r: any) => {
    const n = Math.max(2, Number(r.n) || 2), d = Math.min(n, Math.max(1, Number(r.df) || 1));
    return [String(r.w), Math.log(n / d) / Math.log(n)];
  }));
  // 10 dic: niente più pareggi decisi dal caso (prima decideva l'ordine in cui il database restituiva le righe: la stessa frase poteva
  // dare ricordi diversi su JARVIS e sulla copia). Fra i fatti con le stesse parole, la spinta delle parole va al significato più
  // vicino; fra conversazioni e ricordi pari, al più vecchio (come l'ordine di prima, quasi sempre quello d'inserimento).
  const quali = (col: any) => bancoSql`(select array(select w from unnest(${paroleBuone}::text[]) as w where t.v @@ to_tsquery('italian', w)) from (select to_tsvector('italian', ${col}) as v offset 0) t)`;   // il testo si scompone una volta sola, non una per parola
  const perParole = tsq ? bancoSql`
    with p as (select to_tsquery('italian', ${tsq}) as tq)
    (select 'fatto' as tipo, m.id, m.fatto as testo, m.categoria, m.creata as data, ${simDi(bancoSql`m.vettore_g`)} as sem,
            ts_rank(to_tsvector('italian', m.fatto), p.tq) as lex, ${quali(bancoSql`m.fatto`)} as quali
       from ${T("memoria")} m, p
      where to_tsvector('italian', m.fatto) @@ p.tq and m.creata < ${q} and (m.scade is null or m.scade >= ${oggi}::date)
      order by lex desc, sem desc, m.id desc limit 15)
    union all
    (select 'episodio', e.id, e.riassunto, null, e.fine, ${simDi(bancoSql`e.vettore_g`)}, ts_rank(to_tsvector('italian', e.riassunto), p.tq),
            ${quali(bancoSql`e.riassunto`)}
       from ${T("episodi")} e, p
      where to_tsvector('italian', e.riassunto) @@ p.tq and ${pubbliche} and coalesce(e.banale, false) = false and e.fine < ${q}
      order by 7 desc, e.id limit 8)
    union all
    (select 'ricordo', r.id, r.testo, r.tipo, coalesce(r.quando, r.creato), ${simDi(bancoSql`r.vettore_g`)}, ts_rank(to_tsvector('italian', r.testo), p.tq),
            ${quali(bancoSql`r.testo`)}
       from ${T("ricordi")} r, p
      where to_tsvector('italian', r.testo) @@ p.tq and r.creato < ${q}
      order by 7 desc, r.id limit 8)` : Promise.resolve([] as any[]);
  // 3) recenza: i fatti degli ultimi due giorni (come la memoria recente di JARVIS) e 4) il tempo nominato dalla frase
  const perRecenza = bancoSql`
    select 'fatto' as tipo, m.id, m.fatto as testo, m.categoria, m.creata as data, ${simDi(bancoSql`m.vettore_g`)} as sem
      from ${T("memoria")} m
     where m.creata < ${q} and m.creata > ${new Date(quando.getTime() - BANCO_ORE_RECENTI * 3_600_000).toISOString()}
       and m.categoria <> 'jarvis' and (m.scade is null or m.scade >= ${oggi}::date)
     order by m.creata desc limit 60`;
  const perTempo = finestra ? bancoSql`
    (select 'episodio' as tipo, e.id, e.riassunto as testo, null as categoria, e.fine as data, ${simDi(bancoSql`e.vettore_g`)} as sem
       from ${T("episodi")} e
      where e.fine >= ${finestra.da.toISOString()} and e.inizio < ${finestra.a.toISOString()} and e.fine < ${q}
        and ${pubbliche} and coalesce(e.banale, false) = false
      order by e.fine desc limit ${nelTempo ? 40 : 4})
    union all
    (select 'fatto', m.id, m.fatto, m.categoria, m.creata, ${simDi(bancoSql`m.vettore_g`)}
       from ${T("memoria")} m
      where m.creata >= ${finestra.da.toISOString()} and m.creata < ${finestra.a.toISOString()} and m.creata < ${q}
        and m.categoria <> 'jarvis' and (m.scade is null or m.scade >= ${oggi}::date)
      order by m.creata desc limit ${nelTempo ? 20 : 10})` : Promise.resolve([] as any[]);
  // v10 · le conversazioni che JARVIS avrebbe trovato: le due più vicine fra TUTTE (se sono banali o riservate non le sostituisce un'altra)
  const perJarvis = dieci && v0 && (!conPrima || bancoCercaPassato(frase)) ? bancoSql`
    select e.id, 1 - (e.vettore_g <=> ${v0}::extensions.vector) as sem from ${T("episodi")} e
     where e.vettore_g is not null and e.fine < ${q} order by (e.vettore_g <=> ${v0}::extensions.vector) ${piu0} limit ${BANCO_EPISODI_JARVIS}` : Promise.resolve([] as any[]);
  // v12 · gli appunti della notte: significato (il migliore fra gli indizi) e parole rare, in una lettura sola e col conto esatto
  const v1 = vettori[1] ?? v0;
  // (prima si guarda chi è vicino, poi solo per quei pochi si controlla che la conversazione d'origine ci sia ancora, uguale e non privata. 28 dic, col cronometro sulle frasi vere: ogni distanza e ogni impronta si calcola
  // una volta sola, 13 millesimi → 5 con le stesse righe)
  const perAppunti = notte && undici && v0 ? bancoSql`
    with c as materialized (
      select d.* from (select n.id, n.episodio, n.testo, n.chi, n.quando, n.impronta, 1 - (v.vettore <=> ${v0}::extensions.vector) as sem, 1 - (v.vettore <=> ${v1}::extensions.vector) as sem2,
             ${centri ? bancoSql`(1 - (v.vettore <=> ${centri.testo}::extensions.vector)) * ${centri.norma}::float8` : bancoSql`0::float8`} as comune
        from clone_notte n join clone_vettori v on v.impronta = n.impronta_riga
       where n.giro = ${notte} and n.creata <= ${q} and n.quando < ${q} and n.stato <> 'scartato' and (n.ritirata is null or n.ritirata > ${q}) offset 0) d
       order by greatest(d.sem, d.sem2) desc, d.id limit 60),
    i as materialized (select e.id, clone_impronta_testo(e.riassunto) as impronta from clone_episodi e
       where e.id in (select c.episodio from c where greatest(c.sem, c.sem2) >= ${BANCO_PAVIMENTO}) and e.riservato is null and not coalesce(e.banale, false))
    select c.id, c.episodio, c.testo, c.chi, c.quando as data, c.sem, c.sem2, c.comune, ${tsq ? quali(bancoSql`c.testo`) : bancoSql`'{}'::text[]`} as quali,
           ${finestra ? bancoSql`(c.quando >= ${finestra.da.toISOString()} and c.quando < ${finestra.a.toISOString()})` : bancoSql`false`} as tempo
      from c join i on i.id = c.episodio and i.impronta = c.impronta
     where greatest(c.sem, c.sem2) >= ${BANCO_PAVIMENTO} order by greatest(c.sem, c.sem2) desc, c.id` : Promise.resolve([] as any[]);
  // organo 4, la parte gratis · L'INDICE: ogni coppia di frasi del riassunto è una maniglia che richiama la conversazione intera. L'ippocampo fa così: non tiene il ricordo,
  // tiene l'indice, e un pezzo basta a riaverlo tutto (Teyler e DiScenna 1986). Qui le frasi fanno SOLO da chiave: come righe portavano rumore (77 righe inutili su 45
  // frasi vere, contro 31 degli appunti). Niente modello; vale finché quella frase è ancora nel riassunto. Il vettore si trova per testo e non per impronta: calcolare 342 impronte a ogni frase costava 23 millesimi, ora 4
  const perIndice = organi.indice === true && undici && v0 ? bancoSql`
    with p as materialized (
      select p.id_episodio, p.testo, 1 - (v.vettore <=> ${v0}::extensions.vector) as sem from clone_pezzi p join clone_vettori v on v.testo = p.testo and v.tipo = 'RETRIEVAL_DOCUMENT'
       order by v.vettore <=> ${v0}::extensions.vector, p.id_episodio, p.n limit 40)
    select e.id as episodio, p.testo, p.sem from p join ${T("episodi")} e on e.id = p.id_episodio and ${pubbliche} and not coalesce(e.banale, false)
       and e.fine < ${q} and clone_notte_dopo(e.fine) <= ${q} and position(p.testo in btrim(regexp_replace(e.riassunto, '\\s+', ' ', 'g'))) > 0
     where p.sem >= ${BANCO_PAVIMENTO} order by p.sem desc, 1 limit 40` : Promise.resolve([] as any[]);
  // organo 2 · gli appunti di quel periodo, con quanto ognuno rappresenta la sua conversazione
  const perPeriodo = notte && undici && nelTempo ? bancoSql`
    select n.id, n.episodio, n.testo, n.quando as data, ${v0 ? bancoSql`1 - (v.vettore <=> ${v0}::extensions.vector)` : bancoSql`0::float8`} as sem, 1 - (v.vettore <=> e.vettore_g) as centro,
           ${tsq ? quali(bancoSql`n.testo`) : bancoSql`'{}'::text[]`} as quali
      from clone_notte n join clone_vettori v on v.impronta = n.impronta_riga join clone_episodi e on e.id = n.episodio and e.riservato is null and not coalesce(e.banale, false)
     where n.giro = ${notte} and n.creata <= ${q} and n.quando >= ${finestra!.da.toISOString()} and n.quando < ${new Date(finestra!.a.getTime() + 3 * 3_600_000).toISOString()} and e.inizio < ${finestra!.a.toISOString()} and n.quando < ${q}
       and n.stato <> 'scartato' and (n.ritirata is null or n.ritirata > ${q}) and clone_impronta_testo(e.riassunto) = n.impronta order by n.quando, n.id limit 400` : Promise.resolve([] as any[]);
  // … e, se la domanda non ha un argomento, tutte le conversazioni del periodo: il diario ha una riga anche per quelle senza appunti
  const perDiario = generica ? bancoSql`select e.id, e.inizio, e.fine, e.riassunto from ${T("episodi")} e
     where ${pubbliche} and not coalesce(e.banale, false) and e.fine >= ${finestra!.da.toISOString()} and e.inizio < ${finestra!.a.toISOString()} and e.fine < ${q} order by e.inizio limit 400` : Promise.resolve([] as any[]);
  // continuità: le due conversazioni delle ultime 48 ore le mette JARVIS (stessa regola di episodiPerContesto): non devono occupare i posti del banco, né prendersi il testo lungo
  const perGiaDavanti = conPrivate ? bancoSql`select e.id from (select e.id, e.banale from ${T("episodi")} e where e.fine >= ${new Date(quando.getTime() - 48 * 3_600_000).toISOString()} and e.fine < ${q}
     order by e.fine desc limit 4) e where not coalesce(e.banale, false) limit 2` : Promise.resolve([] as any[]);
  const [semPerIndizio, lexRighe, recRighe, tempoRighe, jarvisRighe, appuntiRighe, periodoRighe, diarioRighe, indiceRighe, giaDavanti] = await Promise.all([
    Promise.all(vettori.map((v) => perSignificato(v))), perParole, perRecenza, perTempo, perJarvis, perAppunti.then(senzaLutti), perPeriodo.then(senzaLutti), perDiario, perIndice.then(senzaLutti), perGiaDavanti]);

  const t2 = Date.now();
  // le attivazioni si sommano per ricordo (vale il significato migliore fra gli indizi)
  const cand = new Map<string, BancoCand>();
  const prendi = (r: any, via: string, daSola = true) => {
    const k = `${r.tipo}:${r.id}`;
    const c = cand.get(k) ?? { tipo: String(r.tipo), id: Number(r.id), testo: String(r.testo ?? ""), categoria: r.categoria ? String(r.categoria) : null,
      data: new Date(r.data), sem: 0, lex: 0, tempo: false, usi: 0, att: 0, via: "", sem0: 0 };
    c.sem = Math.max(c.sem, Number(r.sem) || 0);
    if (daSola) c.sem0 = Math.max(c.sem0, Number(r.sem) || 0);
    if (r.lex !== undefined) c.lex = Math.max(c.lex, Number(r.lex) || 0);
    if (Array.isArray(r.quali)) c.pesoParole = Math.max(c.pesoParole ?? 0, ...r.quali.map((w: string) => pesoParola.get(String(w)) ?? 0));
    if (via === "tempo") c.tempo = true;
    if (!c.via.includes(via)) c.via = c.via ? `${c.via}+${via}` : via;
    cand.set(k, c);
  };
  semPerIndizio.forEach((l, k) => { for (const r of l) if (Number(r.sem) >= BANCO_PAVIMENTO) prendi(r, "significato", k === 0); });
  for (const r of lexRighe) prendi(r, "parole");
  for (const r of recRighe) prendi(r, "recente");
  for (const r of tempoRighe) prendi(r, "tempo");
  // v12 · l'appunto (e la frase dell'indice) come chiave: la sua conversazione vale almeno quanto lui (meno un soffio), anche se da sola sarebbe rimasta indietro
  const chiave = new Map<number, number>();
  for (const a of [...appuntiRighe, ...indiceRighe.filter((r: any) => Number(r.sem) >= P.semIndice)]) { const e = Number(a.episodio), x = Number(a.sem) - P.legame; if (x >= P.semAppunti && x > (chiave.get(e) ?? 0)) chiave.set(e, x); }
  const legate = [...chiave].sort((a, b) => b[1] - a[1]).slice(0, 5);
  if (legate.length) {
    const fuori = legate.map(([e]) => e).filter((e) => !cand.has(`episodio:${e}`));
    if (fuori.length) for (const r of await bancoSql`select 'episodio' as tipo, e.id, e.riassunto as testo, null as categoria, e.fine as data, ${simDi(bancoSql`e.vettore_g`)} as sem
        from ${T("episodi")} e where e.id = any(${fuori}::bigint[]) and ${pubbliche} and coalesce(e.banale, false) = false and e.fine < ${q}`) prendi(r, "appunto");
  }
  // organo 6 · quanto ogni ricordo c'entra con QUESTA frase, tolto quello che è comune a tutto. Se la frase non chiede niente vale solo la frase, non il discorso di prima
  const q0 = centri ? JSON.parse(v0!) as number[] : [], q1 = centri && chiede && v1 && v1 !== v0 ? JSON.parse(v1) as number[] : null;
  const fermo = (q: number[], m: number[]) => bancoScalare(centri!.frasi, m) - bancoScalare(q, m);
  const separa = async (righe: { c: { sep?: number }; id: number }[], da: any, media: number[]) => {
    if (!centri || !righe.length) return;
    const col = bancoSql`x.vettore_g`, k0 = fermo(q0, media), k1 = q1 ? fermo(q1, media) : 0;
    const r = await bancoSql`select x.id, 1 - (${col} <=> ${v0}::extensions.vector) as s0, ${q1 ? bancoSql`1 - (${col} <=> ${v1}::extensions.vector)` : bancoSql`0::float8`} as s1,
      (1 - (${col} <=> ${centri.testo}::extensions.vector)) * ${centri.norma}::float8 as comune from ${da} x where x.id = any(${righe.map((y) => y.id)}::bigint[]) and x.vettore_g is not null`;
    const per = new Map<number, number>(r.map((y: any) => [Number(y.id), Math.max(Number(y.s0) - Number(y.comune) + k0, q1 ? Number(y.s1) - Number(y.comune) + k1 : -1)]));
    for (const y of righe) y.c.sep = per.get(y.id) ?? 0;
  };
  const diTipo = (t: string) => [...cand.values()].filter((c) => c.tipo === t).map((c) => ({ c, id: c.id }));
  const separatiP = Promise.all([separa(diTipo("fatto"), T("memoria"), centri?.fatti ?? []), separa(diTipo("ricordo"), T("ricordi"), centri?.fatti ?? []), separa(diTipo("episodio"), T("episodi"), centri?.episodi ?? [])]);
  // l'uso (quante volte sono serviti) per la parte «base» dell'attivazione
  const idFatti = [...cand.values()].filter((c) => c.tipo === "fatto").map((c) => c.id);
  if (idFatti.length) {
    const usi = await bancoSql`select id_fatto, coalesce(usi_lui, 0) * 2 + coalesce(usi_jarvis, 0) as usi from ${T("memoria_uso")} where id_fatto = any(${idFatti}::bigint[])`;
    for (const u of usi) { const c = cand.get(`fatto:${u.id_fatto}`); if (c) c.usi = Number(u.usi) || 0; }
  }
  await separatiP;
  const t3 = Date.now();
  const maxUsi = Math.max(1, ...[...cand.values()].map((c) => c.usi));
  const tempoMs = quando.getTime();
  for (const c of cand.values()) {
    const ore = Math.max(0, (tempoMs - c.data.getTime()) / 3_600_000);
    // v9.3: la spinta va da metà (parola in tanti ricordi) a piena (parola in uno o due ricordi, come un nome: «meringhe»);
    // serve un significato vicino, un po' meno vicino se la parola è rarissima (indizio specifico, come nella mente)
    // spinta da 0,02 + 0,06·w² (parola comune ≈ 0,04; parola in un solo ricordo, come un nome, 0,08) e soglia di significato
    // che scende con continuità da 0,65 a 0,60 per le parole rarissime (w da 0,7 a 1)
    const w = c.pesoParole ?? (c.lex > 0 ? 1 : 0);
    const sogliaAiuto = BANCO_SEM_AIUTO - (BANCO_SEM_AIUTO - BANCO_SEM_AIUTO_RARA) * Math.min(1, Math.max(0, (w - 0.7) / 0.3));
    const spintaParole = !nuove ? (c.lex > 0 ? BANCO_PESO_PAROLE : 0)
      : c.lex > 0 && c.sem >= sogliaAiuto ? 0.02 + 0.06 * w * w : 0;
    c.att = c.sem + spintaParole + BANCO_PESO_RECENZA * Math.exp(-ore / BANCO_ORE_RECENTI)
      + BANCO_PESO_USO * Math.log1p(c.usi) / Math.log1p(maxUsi) + (c.tempo ? BANCO_PESO_TEMPO : 0);
    // organo 2 · se la frase nomina un momento preciso, le conversazioni di quel momento passano davanti alle altre (il significato le mette in ordine)
    if (nelTempo && c.tempo && c.tipo === "episodio") c.att = Math.max(c.att, BANCO_FORTE) + 0.15;
  }

  // SELEZIONE a capacità limitata
  const tutti = [...cand.values()].filter((c) => !(c.tipo === "fatto" && idNucleo.has(c.id))).sort((a, b) => b.att - a.att);
  const dentro = new Set<string>(), davanti = new Set<number>(giaDavanti.map((r: any) => Number(r.id)));
  const fatti: BancoCand[] = [], episodi: BancoCand[] = [];
  let carFatti = 0, carEpisodi = 0, pochi = false;
  const comeSta = organi.insula === true ? insulaChiede(frase, conPrima ? prima!.jarvis : "") : "";   // gli chiede come sta: la risposta è nella riga dell'insula, non nei ricordi su di lui
  // il cancello: chi non c'entra abbastanza resta fuori, anche se somiglia. Passano comunque il periodo chiesto e, se la frase chiede qualcosa, i primi della classifica
  const primi = new Set<string>(!centri || !chiede ? [] : tutti.filter((c) => c.tipo !== "episodio").slice(0, P.primi).map((c) => `${c.tipo}:${c.id}`));
  const primoEp = !centri || !chiede ? undefined : tutti.filter((c) => c.tipo === "episodio").slice(0, 3).sort((a, b) => (b.sep ?? 0) - (a.sep ?? 0))[0];   // fra le tre più richiamate, quella che c'entra di più
  const passa = (c: BancoCand): boolean => {
    if (organi.cancello === true && c.tipo === "episodio" && BANCO_GREZZA.test(c.testo)) return false;
    if (bancoLutto(c.testo) && (perDire || (!lecito && c.tipo !== "episodio" && !bancoNomina(frase, c.testo)))) return false;   // «stanco morto»: un modo di dire non riporta su un lutto; e un «bravo» detto ridendo nemmeno
    if (!centri || (nelTempo && c.tempo && generica)) return true;
    const sep = c.sep ?? 0;
    if (nelTempo && c.tempo) return sep >= P.sepTempo;   // chiede una cosa precisa di quel momento
    if (conModo && c.tipo === "fatto" && bancoRegola(c.categoria, c.testo)) return sep >= (chiede ? P.sepRegola : P.sepRegolaDice) || (chiede && sep >= P.sepPrimi && primi.has(`fatto:${c.id}`));   // una regola su come parlargli torna solo se si parla proprio di quella
    if (c.tipo === "episodio") return sep >= (fonte ? P.sepTempo : chiede ? P.sepEpChiede : P.sepEpDice) || (c === primoEp && sep >= P.sepPrimoEp) || (chiave.has(c.id) && sep >= P.sepLegate && (chiede || chiave.get(c.id)! + P.legame >= P.legataDice));   // richiamata da un suo appunto o da una sua frase: c'entra per quella
    if (c.categoria === "jarvis") return sep >= P.sepOpinioni || c.via === "contiguità";
    return sep >= (chiede ? P.sepChiede : P.sepDice) || (sep >= P.sepPrimi && primi.has(`${c.tipo}:${c.id}`));
  };
  const entra = (c: BancoCand) => {
    const k = `${c.tipo}:${c.id}`;
    if (dentro.has(k) || !passa(c)) return;
    if (c.tipo === "episodio") {
      if (davanti.has(c.id)) return;   // c'è già, la mette JARVIS
      const n = Math.min(c.testo.length, dieci && !episodi.length ? BANCO_CAR_EPISODIO_PRIMO : BANCO_CAR_EPISODIO);
      if (episodi.length >= BANCO_MAX_EPISODI || carEpisodi + n > (dieci ? BANCO_CAR_EPISODI_10 : BANCO_CAR_EPISODI)) return;
      episodi.push(c); carEpisodi += n;
    } else {
      const n = Math.min(c.testo.length, BANCO_CAR_RICORDO);
      if ((centri || pochi) && fatti.length >= (chiede && !pochi ? P.maxChiede : P.maxDice)) return;
      if (fatti.length >= (dieci ? P.maxFatti : BANCO_MAX_FATTI) || carFatti + n > (dieci ? P.carFatti : BANCO_CAR_FATTI)) return;
      fatti.push(c); carFatti += n;
    }
    dentro.add(k);
  };
  // RISERVA (v9.3): senza vettori (Google non risponde) il significato non si misura. Il banco allora fa come la memoria di JARVIS
  // di sempre: prima i ricordi con le parole rare della frase, poi i fatti più recenti (48 ore), finché c'è posto. Mai vuoto.
  const riserva = nuove && vettori.length === 0;
  // 28 dic · Il cancello vale anche qui. Senza vettori non si misura che cosa c'entra, ma si sa se la frase chiede qualcosa: se racconta, o se chiede a JARVIS come sta (organo 17), pochi fatti e nessuno pesante
  // che lei non ha nominato. Trovato accendendo tutto insieme: accanto a un «tutto bene?» finivano trenta fatti, anche pesanti, ogni volta che Google non rispondeva.
  if (riserva) {
    pochi = organi.cancello === true && undici && (!chiedeFrase || comeSta === "come");
    const pesa = (t: string) => bancoLutto(t) || AM_PESA.test(amPulita(t)) || INSULA_INTIMO.test(t);
    const conParole = tutti.filter((c) => c.lex > 0 && (c.pesoParole ?? 1) >= 0.5)
      .sort((a, b) => (b.pesoParole ?? 0) - (a.pesoParole ?? 0) || b.lex - a.lex);
    const recenti = tutti.filter((c) => c.tipo === "fatto" && c.via.includes("recente") && c.categoria !== "jarvis")
      .sort((a, b) => b.data.getTime() - a.data.getTime());
    // le regole su come parlargli non sono ricordi (organo 7): senza significato da misurare, una frase triste dopo una battuta sbagliata richiamava una regola sulle battute
    for (const c of [...conParole, ...recenti]) if (!pochi || ((c.lex > 0 || !pesa(c.testo)) && !(conModo && c.tipo === "fatto" && bancoRegola(c.categoria, c.testo)))) entra(c);
  }
  // le cose dette nelle ultime 3 ore ci sono sempre (la memoria a breve)
  let sempre = 0;
  for (const c of riserva ? [] : tutti) {
    if (sempre >= 6 || c.tipo !== "fatto" || c.categoria === "jarvis" || tempoMs - c.data.getTime() >= BANCO_ORE_SEMPRE * 3_600_000) continue;
    if (nuove && c.sem < BANCO_SEM_FRESCO) continue;   // v9.3: fresco non vuol dire pertinente
    const n = fatti.length; entra(c); if (fatti.length > n) sempre++;
  }
  // v10 · quello che JARVIS avrebbe trovato da solo con questa frase (il primo indizio), senza le opinioni su sé stesso
  const comeJarvis = new Set<string>(!dieci || !v0 ? [] : [
    ...jarvisRighe.filter((r: any) => Number(r.sem) >= BANCO_SEM_JARVIS_EPISODI).map((r: any) => `episodio:${r.id}`),
    ...(semPerIndizio[0] ?? []).filter((r: any) => r.tipo === "fatto").sort((a: any, b: any) => Number(b.sem) - Number(a.sem)).slice(0, Math.max(P.perJarvis, P.larghi))
      .filter((r: any, k: number, tutti: any[]) => k < P.perJarvis || Number(r.sem) >= Number(tutti[0].sem) - P.scarto)   // domanda larga: tanti quasi alla pari
      .filter((r: any) => Number(r.sem) >= BANCO_SEM_JARVIS && r.categoria !== "jarvis").map((r: any) => `fatto:${r.id}`)]);
  const soloPeriodo = generica && diarioRighe.length > 0;   // «cosa abbiamo fatto il 3 dicembre?»: le conversazioni di altri giorni confondono
  // continuità: le due conversazioni che JARVIS avrebbe trovato hanno il posto riservato (prima due più forti per il banco potevano lasciarne fuori una)
  if (conPrivate && !riserva && !soloPeriodo) for (const c of tutti) if (c.tipo === "episodio" && comeJarvis.has(`episodio:${c.id}`) && (!nelTempo || c.tempo)) entra(c);   // se la frase nomina un periodo, prima quelle del periodo
  for (const c of riserva ? [] : tutti) {
    if (soloPeriodo && c.tipo === "episodio" && !c.tempo) continue;
    if (comeJarvis.has(`${c.tipo}:${c.id}`)) { entra(c); continue; }
    if (fonte && c.tipo === "episodio" && c.lex > 0 && c.sem >= BANCO_SEM_FONTE && c.att >= BANCO_SOGLIA) { entra(c); continue; }
    if (c.att < (c.categoria === "jarvis" ? BANCO_SOGLIA_OPINIONI : BANCO_SOGLIA)) continue;
    // gli episodi sono lunghi: entrano solo se il significato c'è davvero (come la normalizzazione per lunghezza di BM25),
    // tranne quando la frase nomina il loro momento («oggi», «ieri»…)
    if (c.tipo === "episodio" && !c.tempo && (c.att < BANCO_FORTE || c.sem < 0.66)) continue;
    entra(c);
  }
  // v12 · la conversazione richiamata dal suo appunto prende il posto rimasto (i due di JARVIS ci sono già), solo quando JARVIS le cercherebbe
  let richiamate = 0;
  if (legate.length && !riserva && !soloPeriodo && (!conPrima || bancoCercaPassato(frase))) for (const [e] of legate) {
    const c = cand.get(`episodio:${e}`); if (!c || dentro.has(`episodio:${e}`)) continue;
    const n = episodi.length; entra(c); if (episodi.length > n) richiamate++;
    break;
  }
  // gli appunti: come i fatti (stessa soglia di JARVIS, vicini al migliore), con posti loro; mai quello che un ricordo già davanti dice già
  const appunti: { testo: string; data: Date; episodio: number; sem: number; id: number }[] = [];
  if (generica && diarioRighe.length) {
    // organo 2 · IL DIARIO del periodo: una riga per conversazione, la più rappresentativa (o la prima frase, se la notte non ne ha ricavato niente). Se non ci stanno
    // tutte: prima la conversazione più ricca di ogni giorno, così il periodo è coperto da cima a fondo; poi le altre; poi le seconde righe. In ordine di tempo.
    const per = new Map<number, { testo: string; id: number; v: number }[]>(); for (const a of periodoRighe) { const e = Number(a.episodio); if (!per.has(e)) per.set(e, []); per.get(e)!.push({ testo: String(a.testo), id: Number(a.id), v: Number(a.centro) || 0 }); }
    const conv = diarioRighe.filter((e: any) => !sonnoGrezza(String(e.riassunto))).map((e: any) => { const l = (per.get(Number(e.id)) ?? []).sort((x, y) => y.v - x.v || x.id - y.id), prima = sonnoFrasi(String(e.riassunto)).find((f) => f.length >= 40) ?? String(e.riassunto);
      return { e: Number(e.id), data: new Date(e.fine), giorno: new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(new Date(e.inizio)), ricca: l.length * 200 + String(e.riassunto).length, righe: l.length ? l : [{ testo: bancoTaglia(prima, 200), id: 0, v: 0 }] }; });
    const giorni = new Map<string, typeof conv>(); for (const c of [...conv].sort((x, y) => y.ricca - x.ricca || x.e - y.e)) { if (!giorni.has(c.giorno)) giorni.set(c.giorno, []); giorni.get(c.giorno)!.push(c); }
    const fila = Array.from({ length: Math.max(0, ...[...giorni.values()].map((l) => l.length)) }, (_, k) => [...giorni.values()].map((l) => l[k]).filter(Boolean).sort((x, y) => y.ricca - x.ricca)).flat();
    let car = 0;
    for (let k = 0; k < SONNO_MAX && appunti.length < TEMPO_RIGHE; k++) for (const c of fila) { const r = c.righe[k]; if (!r) continue;
      const testo = bancoTaglia(r.testo, 240); if (appunti.length >= TEMPO_RIGHE || car + testo.length > TEMPO_CAR) break;
      appunti.push({ testo, data: c.data, episodio: c.e, sem: BANCO_FORTE, id: r.id }); car += testo.length; }
    appunti.sort((x, y) => x.data.getTime() - y.data.getTime() || x.id - y.id);
  } else if (periodoRighe.length) {   // con un argomento: gli appunti di quel periodo che c'entrano di più
    const voto = (a: any) => { const w = Math.max(0, ...((a.quali ?? []) as string[]).map((x) => pesoParola.get(String(x)) ?? 0)); return (Number(a.sem) || 0) + (w > 0 ? 0.02 + 0.06 * w * w : 0); };
    let car = 0;
    for (const { a, v } of periodoRighe.map((a: any) => ({ a, v: voto(a) })).sort((x: any, y: any) => y.v - x.v || Number(x.a.id) - Number(y.a.id)).slice(0, 8)) { const testo = bancoTaglia(String(a.testo), 240); if (v < P.semPeriodo || car + testo.length > P.carAppunti) break;
      appunti.push({ testo, data: new Date(a.data), episodio: Number(a.episodio), sem: v, id: Number(a.id) }); car += testo.length; }
  } else if (appuntiRighe.length && !riserva) {
    const voto = (a: any) => { const w = Math.max(0, ...((a.quali ?? []) as string[]).map((x) => pesoParola.get(String(x)) ?? 0)), sem = Math.max(Number(a.sem), Number(a.sem2));
      return sem + (w > 0 && sem >= BANCO_SEM_AIUTO_RARA ? 0.02 + 0.06 * w * w : 0) + (a.tempo ? BANCO_PESO_TEMPO : 0); };
    const ord = appuntiRighe.map((a: any) => ({ a, v: voto(a) })).sort((x: any, y: any) => y.v - x.v || Number(x.a.id) - Number(y.a.id));
    const gia = [...fatti.map((c) => c.testo), ...nucleo.map((r: any) => String(r.fatto ?? ""))].map((t) => ({ r: bancoRadiciDi(t) }));
    let car = 0;
    const k0 = centri?.appunti.length ? fermo(q0, centri.appunti) : 0, k1 = centri?.appunti.length && q1 ? fermo(q1, centri.appunti) : 0;
    const sepApp = (a: any) => Math.max(Number(a.sem) - Number(a.comune) + k0, q1 ? Number(a.sem2) - Number(a.comune) + k1 : -1);
    for (const { a, v } of ord) {
      if (appunti.length >= (chiede ? P.appunti : P.appuntiDice) || v < ord[0].v - P.scartoAppunti) break;
      const testo = bancoTaglia(String(a.testo), 240);
      if ((centri?.appunti.length ? v < P.semAppunti || sepApp(a) < (chiede ? P.sepAppChiede : P.sepAppDice) : v < P.semMostra) || car + testo.length > P.carAppunti) continue;
      if (gia.some((g) => { const c = sonnoContenuto(testo, g.r); return c.quota >= SONNO_DOPPIONE && !c.manca.some((x) => /\d/.test(x)); })) continue;
      appunti.push({ testo, data: new Date(a.data), episodio: Number(a.episodio), sem: v, id: Number(a.id) }); car += testo.length;
    }
  }
  // organo 5 · IL SEGUITO: di quello che sta per tornare in mente, che cosa è stato detto DOPO sulla stessa cosa. I legami li prepara la notte (clone_seguiti_fai).
  // Senza, chi chiede «quanto c'è nel fondo cassa?» ritrova il saldo del 7 dicembre e non quello del 9, detto con altre parole. Chi ricorda anche il cambiamento non
  // confonde le due versioni (Wahlheim e Jacoby 2013): il vecchio resta, col nuovo subito dopo, in ordine di tempo.
  const seguiti: { testo: string; data: Date; tipo: string; id: number; categoria: string | null; vale: number; sem: number }[] = [];
  if (organi.seguito === true && notte && undici && v0 && !riserva && !finestra) {
    const da = appunti.filter((a) => a.sem >= P.seguitoDa).sort((x, y) => y.sem - x.sem), idDa = da.map((a) => a.id);
    const vicino = (col: any) => bancoSql`greatest(1 - (${col} <=> ${v0}::extensions.vector), 1 - (${col} <=> ${v1}::extensions.vector))`;
    const trovati = da.length ? await bancoSql`
      select s.da, 'appunto' as tipo, n.id, n.testo, null as categoria, s.quando as data, s.vale, ${vicino(bancoSql`v.vettore`)} as sem
        from clone_seguiti s join clone_notte n on s.a_tipo = 'appunto' and n.id = s.a join clone_vettori v on v.impronta = n.impronta_riga
        join clone_episodi e on e.id = n.episodio and e.riservato is null and not coalesce(e.banale, false) and clone_impronta_testo(e.riassunto) = n.impronta
       where s.da = any(${idDa}::bigint[]) and s.quando < ${q} and n.creata <= ${q} and n.stato <> 'scartato' and (n.ritirata is null or n.ritirata > ${q})
      union all
      select s.da, 'fatto', m.id, m.fatto, m.categoria, s.quando, s.vale, ${vicino(bancoSql`m.vettore_g`)}
        from clone_seguiti s join ${T("memoria")} m on s.a_tipo = 'fatto' and m.id = s.a and clone_impronta_riga(m.fatto) = s.a_impronta
       where s.da = any(${idDa}::bigint[]) and s.quando < ${q} and m.categoria <> 'jarvis' and m.vettore_g is not null and (m.scade is null or m.scade >= ${oggi}::date)` : [];
    const per = new Map<number, any[]>();
    for (const r of senzaLutti(trovati)) { if (Number(r.vale) < P.seguitoVale || Number(r.sem) < P.seguitoSem) continue; const e = Number(r.da); if (!per.has(e)) per.set(e, []); per.get(e)!.push(r); }
    for (const l of per.values()) l.sort((x, y) => new Date(y.data).getTime() - new Date(x.data).getTime() || Number(y.vale) - Number(x.vale) || Number(x.id) - Number(y.id));
    const visti = new Set<string>([...appunti.map((a) => `appunto:${a.id}`), ...dentro]), detti = [...fatti.map((c) => c.testo), ...appunti.map((a) => a.testo)].map((t) => bancoRadiciDi(t));
    let car = 0;
    for (let k = 0; k < 2; k++) for (const d of da) {   // prima l'ultima parola su ogni cosa, poi la penultima
      const r = (per.get(d.id) ?? []).filter((x) => !visti.has(`${x.tipo}:${x.id}`))[0]; if (!r || seguiti.length >= P.seguiti) continue;
      visti.add(`${r.tipo}:${r.id}`); const testo = bancoTaglia(String(r.testo), 240); if (car + testo.length > P.carSeguiti) continue;
      if (detti.some((g) => { const c = sonnoContenuto(testo, g); return c.quota >= SONNO_DOPPIONE && !c.manca.some((x) => /\d/.test(x)); })) continue;
      seguiti.push({ testo, data: new Date(r.data), tipo: String(r.tipo), id: Number(r.id), categoria: r.categoria ? String(r.categoria) : null, vale: Number(r.vale), sem: Number(r.sem) }); car += testo.length; detti.push(bancoRadiciDi(testo));
    }
  }
  if (conPrivate) episodi.sort((x, y) => y.att - x.att);   // il testo lungo va alla più forte, non alla prima entrata
  // CONTIGUITÀ: i fatti nati insieme a un ricordo forte (stessi 3 minuti, stesso argomento) tornano con lui
  const ancore = fatti.filter((c) => c.tipo === "fatto" && c.categoria !== "jarvis" && c.att >= BANCO_FORTE).sort((a, b) => b.att - a.att).slice(0, 3);
  let legati = 0;
  if (ancore.length && chiede) {
    const vicini = await bancoSql`
      select m2.id, m2.fatto as testo, m2.categoria, m2.creata as data, a.id as ancora, 1 - (m2.vettore_g <=> a.vettore_g) as sem
        from ${T("memoria")} a join ${T("memoria")} m2
          on m2.id <> a.id and abs(extract(epoch from (m2.creata - a.creata))) <= 180
       where a.id = any(${ancore.map((c) => c.id)}::bigint[]) and m2.creata < ${q} and (m2.scade is null or m2.scade >= ${oggi}::date)
         and m2.vettore_g is not null and a.vettore_g is not null and 1 - (m2.vettore_g <=> a.vettore_g) >= 0.72
       order by sem desc, m2.id desc limit 6`;
    for (const v of vicini) {
      if (idNucleo.has(Number(v.id)) || dentro.has(`fatto:${v.id}`)) continue;
      const anc = ancore.find((a) => a.id === Number(v.ancora));
      const c: BancoCand = { tipo: "fatto", id: Number(v.id), testo: String(v.testo ?? ""), categoria: v.categoria ? String(v.categoria) : null,
        data: new Date(v.data), sem: Number(v.sem) || 0, lex: 0, tempo: false, usi: 0, att: (anc?.att ?? BANCO_FORTE) - 0.03, via: "contiguità", sem0: 0 };
      if (centri) await separa([{ c, id: c.id }], T("memoria"), centri.fatti);
      const prima0 = fatti.length; entra(c); if (fatti.length > prima0) legati++;
    }
  }
  const t4 = Date.now();
  // un ricordo forte c'è? (il «so di sapere»: se no, la riga manda agli strumenti invece di inventare)
  const forteV11 = [...fatti, ...episodi].some((c) => c.att >= BANCO_FORTE && c.via !== "recente") || appunti.some((a) => a.sem >= BANCO_FORTE)
    || [...cand.values()].some((c) => c.tipo === "fatto" && idNucleo.has(c.id) && (c.att >= BANCO_FORTE || c.lex > 0));
  // organo 3 · IL SENSO DI SAPERE: prima ancora di trovare la risposta si sente se c'è (feeling of knowing, Hart 1965). La regola di prima diceva «c'è» in 17
  // domande mai dette su 20. Esperimento di lesione (25 dic: 165 domande, con e senza il ricordo giusto): il segnale migliore è il più semplice, quanto è vicino il
  // ricordo più vicino. Sotto 0,66: 9 mai dette su 20 riconosciute, e avvisi a torto 1 su 100. L'avviso esce solo se la frase chiede qualcosa del passato.
  const piuVicino = Math.max(0, ...(semPerIndizio[0] ?? []).filter((r: any) => r.categoria !== "jarvis").map((r: any) => Number(r.sem) || 0), ...appuntiRighe.map((r: any) => Number(r.sem) || 0));
  const conSapere = organi.sapere === true && !riserva && !!v0;
  const forte = conSapere ? piuVicino >= BANCO_SO || (nelTempo && (tempoRighe.length > 0 || diarioRighe.length > 0)) || !bancoCercaPassato(frase) || (!!centri && !bancoPersonale(frase) && !df.some((r: any) => r.nome === true)) : forteV11;   // o c'è il nome di qualcuno o di qualcosa che conoscono

  const righe = fatti.map((c) => c.tipo === "ricordo"
    ? `(ricordo${c.categoria ? ` · ${c.categoria}` : ""}, ${bancoQuando(c.data)}) ${bancoTaglia(c.testo, BANCO_CAR_RICORDO)}`
    : `(${c.categoria}) ${bancoTaglia(c.testo, BANCO_CAR_RICORDO)}`);
  if (soloPeriodo && appunti.length) righe.push(`(il periodo chiesto: ${diarioRighe.length} conversazion${diarioRighe.length === 1 ? "e" : "i"}${new Set(appunti.map((a) => a.episodio)).size < diarioRighe.length ? ", qui le più ricche di ogni giorno" : ""}, in ordine di tempo)`);
  if (organi.seguito === true && !soloPeriodo) {   // in ordine di tempo, così il cambiamento si legge: prima com'era, poi com'è diventato
    for (const a of [...appunti.map((x) => ({ data: x.data, id: x.id, riga: `(dalla conversazione del ${bancoGiorno(x.data)}) ${x.testo}` })),
      ...seguiti.map((x) => ({ data: x.data, id: 1e9 + x.id, riga: `(poi, il ${bancoGiorno(x.data)}) ${x.testo}` }))].sort((x, y) => x.data.getTime() - y.data.getTime() || x.id - y.id)) righe.push(a.riga);
  } else for (const a of appunti) righe.push(`(dalla conversazione del ${bancoGiorno(a.data)}) ${a.testo}`);
  if (!forte && !comeSta && (organi.cancello !== true || !undici || chiedeFrase)) righe.push("(nessun ricordo forte su questa frase: se serve, cercalo con conversazioni_cerca o ricordi_cerca; se non c'è, dillo invece di inventare)");
  const vicine = (e: number) => indiceRighe.filter((r: any) => Number(r.episodio) === e).map((r: any) => String(r.testo));   // le sue frasi più vicine alla domanda (con l'indice)
  const rigaEpisodio = (c: BancoCand, k: number) => `(${bancoQuando(c.data)}) ${!dieci ? bancoTaglia(c.testo, BANCO_CAR_EPISODIO)
      : k === 0 && !vicine(c.id).length ? bancoTaglia(c.testo, BANCO_CAR_EPISODIO_PRIMO) : bancoEstratto(c.testo, proprie, pesoParola, k === 0 ? BANCO_CAR_EPISODIO_PRIMO : BANCO_CAR_EPISODIO, vicine(c.id))}`;
  const testoEpisodi = episodi.length ? `\n[Conversazioni precedenti: ${episodi.map(rigaEpisodio).join(" · ")}]` : "";
  const parti = new Map<number, string>(conPrivate && episodi.length ? (await bancoSql`select e.id, e.riservato from ${T("episodi")} e where e.id = any(${episodi.map((c) => c.id)}::bigint[]) and e.riservato is not null`).map((r: any) => [Number(r.id), String(r.riservato)]) : []);
  return {
    righe,
    episodi: testoEpisodi,
    // per il talamo (organo 18): le due conversazioni delle ultime 48 ore le mette JARVIS; qui si dice quali c'entrano con questa frase, con lo stesso cancello di tutte le altre
    ...(conPrivate ? { giudicate: !!centri, davanti: [...davanti].map((id) => cand.get(`episodio:${id}`)).filter((c): c is BancoCand => !!c).map((c) => ({ testo: c.testo, vicine: vicine(c.id), passa: !!centri && passa(c) })) } : {}),
    ...(conPrivate ? { lista: episodi.map((c, k) => ({ testo: c.testo, riga: rigaEpisodio(c, k), quando: bancoQuando(c.data), riservato: parti.get(c.id) ?? null })) } : {}),
    conti: { banco_fatti: fatti.length, banco_episodi: episodi.length, banco_legati: legati, ...(notte ? { banco_appunti: appunti.length, banco_richiamate: richiamate } : {}), ...(organi.seguito === true ? { banco_seguiti: seguiti.length } : {}), banco_parole: paroleBuone.length,
      banco_tempo: finestra ? 1 : 0, banco_forte: forte ? 1 : 0, ...(conSapere ? { banco_vicino: +piuVicino.toFixed(3) } : {}), banco_indizi: vettori.length, banco_riserva: riserva ? 1 : 0, banco_ms: Date.now() - t0,
      banco_ms_vettori: msVettori, banco_ms_fase1: t1 - t0, banco_ms_cerca: t2 - t1, banco_ms_uso: t3 - t2, banco_ms_legati: t4 - t3 },
    ...(diagnosi ? { regole, candidati: tutti.slice(0, 60).map((c) => ({ tipo: c.tipo, id: c.id, cat: c.categoria, via: c.via,
      sem: +c.sem.toFixed(3), sem0: +c.sem0.toFixed(3), sep: c.sep === undefined ? null : +c.sep.toFixed(3), att: +c.att.toFixed(3), peso_parole: c.pesoParole === undefined ? null : +c.pesoParole.toFixed(2),
      ore: +((tempoMs - c.data.getTime()) / 3_600_000).toFixed(1), dentro: dentro.has(`${c.tipo}:${c.id}`), testo: bancoTaglia(c.testo, 70) })),
      ...(notte ? { appunti: appunti.map((a) => ({ id: a.id, episodio: a.episodio, voto: +a.sem.toFixed(3), testo: bancoTaglia(a.testo, 70) })), legate: legate.map(([e, x]) => ({ episodio: e, voto: +x.toFixed(3), dentro: dentro.has(`episodio:${e}`) })) } : {}),
      ...(organi.seguito === true ? { seguiti: seguiti.map((x) => ({ tipo: x.tipo, id: x.id, vale: +x.vale.toFixed(3), sem: +x.sem.toFixed(3), testo: bancoTaglia(x.testo, 160) })) } : {}),
      chiede, parole: paroleBuone, finestra: finestra ? [finestra.da.toISOString(), finestra.a.toISOString()] : null } : {}),
  } as BancoTurno;
}
// ═══════════════ fine dell'organo 1 ═══════════════
