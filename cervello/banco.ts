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
const BANCO_ZERO = `[${Array(768).fill(0).join(",")}]`;   // vettore + zero = lo stesso vettore, già fuori dal magazzino: chi lo usa tre volte lo tira fuori una sola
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

/// I riempitivi del parlato. Nella memoria, che è scritta, sono rari: per questo sembravano indizi preziosi, e «comunque» pesava quanto un nome
const BANCO_PARLATO = new Set(("boh beh mah comunque praticamente vabbè vabbe davvero veramente magari probabilmente spero guarda siamo stavo stavi stavamo volevo vorrei insomma tanto abbastanza proprio altro altra altri altre intanto " +
  "ultimamente jay scusa scusami grazie ciao paio botto sacco almeno invece fondamentalmente esattamente esatto certo ovviamente semplicemente tranquillo tranquilla così capisci capito capiamo vediamo riesco riesci credo sembra " +
  "pensando parlando facendo guardando dicevo figurati cazzo minchia").split(" "));
/// Le parole che portano il significato (niente parole vuote; «Jarvis» solo se non è il richiamo all'inizio).
function bancoParole(frase: string, quante = 8): string[] {
  const senzaRichiamo = frase.replace(/^\s*(jarvis|j|jay)\s*[,.!]?\s*/i, "");
  return [...new Set(senzaRichiamo.toLowerCase().normalize("NFC").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ")
    .split(/\s+/).filter((w) => w.length >= 3 && !BANCO_VUOTE.has(w) && !BANCO_PARLATO.has(w) && /^[\p{L}\p{N}]+$/u.test(w)))].slice(0, quante);
}
/// 1° gennaio · A voce una frase tocca spesso più argomenti («vado al bar, e poi devo sistemare una cosa con…»). Il significato di tutta la frase sta dalla parte di uno solo: nella prova dal vivo del
/// 29 dicembre tornavano undici righe sul primo argomento e niente sul secondo. Qui la frase si divide dove cambia discorso (un punto, «e poi», «comunque», «vabbè»); i pezzi con meno di due parole piene restano attaccati al vicino.
const BANCO_STACCO = /(?<=[.!?;…])\s+|,?\s+(?=(?:e |ma |però )?(?:poi|comunque|e niente|vabbè|vabbe|a proposito|tra l['’]altro|tornando a|cambiando (?:discorso|argomento)|che ti volevo dire|invece|anche perché)(?!\p{L}))/iu;
function bancoArgomenti(frase: string): { testo: string; n: number }[] {
  const o: { testo: string; n: number }[] = [];
  for (const p of frase.replace(/\s+/g, " ").trim().split(BANCO_STACCO).map((x) => x.replace(/^[\s,;.]+/, "").trim()).filter(Boolean)) {
    const n = bancoParole(p, 24).length, u = o.at(-1);
    if (u && (n < 2 || u.n < 2)) { u.testo += ` ${p}`; u.n = bancoParole(u.testo, 24).length; } else o.push({ testo: p, n });
  }
  return o;
}
/// Gli argomenti che la frase intera lascia indietro, da cercare a parte: prima quello che pesa di più (un momento storto), poi quello su cui fa una domanda, poi il più ricco dopo il principale. Uno se ne tocca due, due se ne
/// tocca di più. Prendono il posto del discorso di prima fra gli indizi: a Google si chiedono due vettori come sempre, tre solo nelle frasi con tre argomenti (due su cento)
const bancoNudo = (t: string) => t.replace(/^(?:(?:e|ma|però|poi|vabbè|vabbe|boh|comunque|sì|cioè|anche perché)(?!\p{L})[\s,]*)+/iu, "").replace(/[\s,]+(?:e|ma|però|che|boh)\s*$/iu, "").trim();
const BANCO_RETORICA = /(?<!\p{L})(?:che (?:ti |le )?(?:volevo|stavo) (?:dire|dirti|dirle|dicendo)(?!\p{L})\s*\??|(?:come (?:si dice|dire)|capisci|hai capito|no)\s*\?)/giu;
function bancoAltri(frase: string): string[] {
  if (frase.split(/\s+/).length < 18) return [];   // «…poi l'avevamo trovata?»: in una frase corta «poi» non cambia discorso
  const a = bancoArgomenti(frase); if (a.length < 2 || a.reduce((t, x) => t + x.n, 0) < 7) return [];
  const pesa = (x: string) => SENTE_GIU.test(amPulita(x)), primo = a.reduce((m, x) => x.n > m.n ? x : m), lite = (x: string) => BANCO_LITE.js.test(x) || SENTE_LITE.test(amPulita(x));   // un litigio lo trova bancoConto, parola per parola
  const voto = (x: { testo: string; n: number }) => (pesa(x.testo) ? 200 : 0) + (x !== primo && bancoChiede(x.testo.replace(BANCO_RETORICA, " ")) ? 100 : 0) + x.n;
  return a.filter((x) => !lite(x.testo) && (x !== primo || pesa(x.testo))).reverse().sort((x, y) => voto(y) - voto(x)).slice(0, a.length > 2 ? 2 : 1).map((x) => bancoNudo(x.testo)).filter((t) => t.length > 8);   // il più lungo lo rappresenta già la frase intera; a parità, l'ultima cosa detta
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

/// Chiamarlo per nome non è parlare di lui. Metà dei ricordi dicono «JARVIS»: bastava un «Jarvis» detto per chiamarlo e tutti quei 215 salivano di 0,11, il doppio della soglia per tornare in mente
/// (1° gennaio, misurato su 303 frasi vere: 35 lo chiamano). «Che ne pensi, Jarvis?» portava cinque sue opinioni a caso. Il nome resta quando è l'argomento: «la voce di Jarvis», «come Jarvis».
const BANCO_NOME = /(?<!(?<!\p{L})(?:di|a|da|in|con|su|per|tra|fra|come|il|del|al|dal|sul|nel|un|quel|è|dice|essere|chiama|chiamo|chiamato|amico|fratello|deposito|repository|progetto|cartella|app|build)\s)(?<![-\p{L}])(?:jarvis|jay|j)(?![-'’\p{L}])[ ,]*/giu;
const bancoSenzaNome = (t: string): string => {
  const r = t.replace(BANCO_NOME, " "); if (r === t) return t;
  const p = r.replace(/\s+([,.!?;:])/g, "$1").replace(/ {2,}/g, " ").replace(/^[\s,]+|[\s,]+$/g, "").replace(/,+(?=[.!?])/g, ""); return /\p{L}{2,}/u.test(p) ? p : t; };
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

// ── quante volte ──
// Chi chiede «quante volte ho litigato in quei mesi?» non cerca il ricordo più vicino: li vuole tutti, e contati. La classifica ne porta tre; qui si passano tutte le conversazioni del periodo, frase per
// frase (1° gennaio: nella prova dal vivo davanti ce n'era una su cinque). Lo stesso sguardo serve quando racconta l'ennesima: tornano le ultime due volte, non un ricordo qualunque della stessa persona.
type BancoVoce = { data: Date; giorno: string; frase: string; riservata: boolean };
type BancoConto = { quante: boolean; voci: BancoVoce[]; da: Date; inizio: Date | null };
const BANCO_LITE = { sql: "\\mlitig|\\mlit[ei]\\M|\\mscontr|\\mbisticci|bloccat[oa] (?:su|ovunque|dappertutto|di nuovo)|l'ha bloccat", js: /(?<!\p{L})(?:litig\p{L}*|lit[ei]|scontr[oi]|bisticci\p{L}*)(?!\p{L})|bloccat[oa] (?:su|ovunque|dappertutto|di nuovo)|l['’]ha bloccat/iu };
/// «Quante volte te lo devo dire» non è una domanda
const BANCO_QUANTE = /(?<!\p{L})(?:quant[ei] (?:volte(?! (?:te l|ti |lo |l['’]|glie|devo|dobbiamo|ve l))|lit[ie]|\p{L}+(?:at|it|ut)e|discussion[ei]|serat[ea]|fest[ea]|sbronz[ea])|in media|ogni quanto|quanto spesso|con che frequenza)(?!\p{L})/iu;
/// Le frasi delle conversazioni che parlano di quella cosa (e di quella persona, se la nomina), una per giorno. Il giorno è quello scritto nella frase, se c'è: una cosa del 3 raccontata il 4 è del 3
/// Solo i litigi: le parole con cui se ne parla sono poche e sicure. Per tutto il resto un conto fatto sulle parole direbbe numeri falsi («quante volte ho dormito poco» contava anche «ho dormito abbastanza»)
async function bancoConto(quante: boolean, nomi: string[], da: Date | null, a: Date, q: string, T: (n: "episodi") => any): Promise<BancoConto | null> {
  const re = BANCO_LITE.sql;
  const righe: any[] = await bancoSql`select e.inizio, e.riassunto, e.riservato, min(e.inizio) over () as primo, (select min(x.inizio) from ${T("episodi")} x) as archivio from ${T("episodi")} e
    where e.fine < ${q} ${da ? bancoSql`and e.fine >= ${da.toISOString()}` : bancoSql``} and e.inizio < ${a.toISOString()} and (e.riassunto ~* ${re} or coalesce(e.riservato, '') ~* ${re}) order by e.inizio limit 200`;
  const nome = nomi.length ? new RegExp(`(?<!\\p{L})(?:${nomi.map((n) => n.slice(0, 3)).join("|")})\\p{L}*`, "iu") : null, voci: BancoVoce[] = [];
  const tocca = (f: string) => BANCO_LITE.js.test(f);
  for (const r of righe) for (const [testo, riservata] of [[String(r.riassunto ?? ""), false], [String(r.riservato ?? ""), true]] as [string, boolean][]) {
    if (!testo || (!riservata && sonnoGrezza(testo) && !tocca(testo))) continue;
    const F = testo.replace(/\s+/g, " ").split(sonnoGrezza(testo) ? /\s·\s/ : /(?<=[.!?;])\s+/);
    F.forEach((f, i) => { if (!tocca(f) || (nome && !nome.test([F[i - 1] ?? "", f, F[i + 1] ?? ""].join(" ")))) return;
      const inizio = new Date(r.inizio), m = f.match(/(?<!\d)(\d{1,2}) (gen|feb|mar|apr|mag|giu|lug|ago|set|ott|nov|dic)\p{L}*/iu); let data = inizio;
      if (m) { const g = new Date(Date.UTC(inizio.getUTCFullYear(), TEMPO_MESI.findIndex((x) => x.startsWith(m[2].toLowerCase())), Number(m[1]), 11)); if (g.getTime() <= inizio.getTime() && inizio.getTime() - g.getTime() < 20 * 86_400_000) data = g; }
      const giorno = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Rome" }).format(data), gia = voci.find((v) => v.giorno === giorno);
      if (!gia) voci.push({ data, giorno, frase: f.trim(), riservata }); else if (gia.riservata && !riservata) Object.assign(gia, { frase: f.trim(), riservata }); });
  }
  voci.sort((x, y) => x.giorno.localeCompare(y.giorno));
  return voci.length ? { quante, voci, da: da ?? new Date(righe[0].archivio), inizio: righe[0].archivio ? new Date(righe[0].archivio) : null } : null;
}
/// Come si legge accanto alla frase. Se non lo chiede lui torna solo col permesso (da soli, sul telefono: mai in vetrina). Se lo chiede, senza permesso si conta solo quello che non è privato, e il conto è «almeno»
function bancoContoRiga(c: BancoConto | null | undefined, permesso: boolean): string {
  const V = (c?.voci ?? []).filter((v) => permesso || !v.riservata); if (!c || !V.length || (!c.quante && !permesso)) return "";
  const dette = (L: BancoVoce[], n: number) => L.map((v) => `${bancoGiorno(v.data)}: ${bancoTaglia(v.frase.replace(/^(?:e|ma|poi|inoltre|ha raccontato di)\s+/iu, "").replace(/[;.,\s]+$/u, ""), n)}`).join(" · ");
  if (!c.quante) return `\n[Di questo ti ha già parlato, le ultime volte: ${dette(V.slice(-2), 200)}]`;
  const prima = c.inizio && c.da.getTime() < c.inizio.getTime() - 86_400_000 ? ` (le tue conversazioni cominciano il ${bancoGiorno(c.inizio)}: di prima non sai)` : "";
  return `\n[Quante volte, contate su tutte le conversazioni del periodo${prima}: ${V.length < c.voci.length ? "almeno " : ""}${V.length} giorn${V.length === 1 ? "o" : "i"} in cui te l'ha raccontato. ${dette(V.slice(-12), 130)}. Di' il numero, e che è quello che ha raccontato a te]`;
}
/// Un ricordo fatto di una cifra torna solo se si parla di soldi. Tutte le volte che raccontava del nuovo cervello, davanti c'era quanto era costato quello di novembre (1° gennaio, prova dal vivo)
const BANCO_CIFRA = /\d[\d.,]*\s*(?:€|\$|euro(?!\p{L})|dollari|crediti)|[€$]\s*\d|ricaricare il credito/iu;
const BANCO_DI_SOLDI = /(?<!\p{L})(?:cost[aoie]|costos|costat|costar|costerà|spes[aoe]|spend|pag(?!in)|sold[oi]|euro|dollar|prezz|credit|budget|compr|vend|cassa|preventiv|guadagn|incass|cifr|quant[oi](?!\p{L})|fattur|ritenut|ricaric|abbonament|vale(?!\p{L})|valgono|offert|cachet|sconto|gratis|econom)|[€$]/iu;
/// Chi chiede che cosa è successo ieri vuole i fatti di ieri, non tutto quello che si sa della persona nominata; e un impegno con la sua data vale per quel giorno
const BANCO_SUCCESSO = /(?<!\p{L})(?:(?:cosa|che) (?:(?:mi|ci|ti|gli|le) )?(?:è|era) success[oa]|com(?:e |['’])(?:è|era) andat[ao]|(?:cosa|che) (?:abbiamo|avevamo|ho|avevo|hai|avevi) (?:fatto|combinato|visto)|ci (?:siamo|eravamo) dett[io])(?!\p{L})/iu;
const BANCO_OGGI = /(?<!\p{L})(?:oggi|stasera|stamattina|stamani|stanotte|domani|adesso|questa (?:sera|notte|mattina)|questo pomeriggio)(?!\p{L})/iu;
/// La data scritta in un ricordo, se ne ha una sola («Sabato 3 maggio c'è la festa»). Senza anno vale quella più vicina al giorno in cui è stato scritto
function bancoDataScritta(testo: string, scritto: Date): Date | null {
  const m = [...testo.matchAll(/(?<!\d)(\d{1,2})(?:º|°)? (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)(?: (\d{4}))?/giu)]; if (m.length !== 1) return null;
  const mese = TEMPO_MESI.indexOf(m[0][2].toLowerCase()), g = Number(m[0][1]), a = scritto.getUTCFullYear();
  if (m[0][3]) return new Date(Date.UTC(Number(m[0][3]), mese, g, 11));
  return [a - 1, a, a + 1].map((x) => new Date(Date.UTC(x, mese, g, 11))).sort((x, y) => Math.abs(x.getTime() - scritto.getTime()) - Math.abs(y.getTime() - scritto.getTime()))[0];
}
type BancoTurno = { righe: string[]; episodi: string; conti: Record<string, number>; candidati?: any[]; lista?: { testo: string; riga: string; quando: string; riservato: string | null }[]; davanti?: { testo: string; passa: boolean; vicine: string[] }[]; giudicate?: boolean; conto?: BancoConto | null };
/// Continuità · Le conversazioni di JARVIS (le due delle ultime 48 ore, la parte privata col suo permesso, «prima della pausa», «ne abbiamo già parlato») restano
/// tutte, come le ha volute il signore; dopo vengono quelle richiamate dalla frase, senza ripetizioni e con la stessa regola per la parte privata.
function bancoUnisci(diJarvis: string, b: BancoTurno, permesso: boolean): string {
  const gia = diJarvis.replace(/\s+/g, " "), nuove = (b.lista ?? []).filter((e) => !gia.includes(e.testo.replace(/\s+/g, " ").trim().slice(0, 120)));
  const riservati = permesso ? nuove.filter((e) => e.riservato) : [];
  return diJarvis + (nuove.length ? `\n[Conversazioni precedenti: ${nuove.map((e) => e.riga).join(" · ")}]` : "")
    + bancoContoRiga(b.conto, permesso)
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
  if (r[0] === "che" && !/^(?:bello|bella|figata|il|lo|la|l|i|gli|le|se|anche|non|mi|ti|poi|ci)$/.test(r[1] ?? "")) return true;      // «che giorno è»; «che il bar di sempre è chiuso» no
  if (r.some((x, n) => x === "che" && n > 0 && n <= 4 && ["a", "ad", "di", "da", "in", "con", "per", "fino"].includes(r[n - 1]))) return true;   // «a che ora», «con che mezzo», «a che punto»
  if ((w.length <= 18 && r.some((x) => x === "avevi" || x === "avevamo")) || (w.length <= 8 && r.includes("avevo"))) return true;   // «poi l'avevamo risolto», «me l'avevi riassunta», «avevo già deciso»: parla di una cosa passata. «Il più bello che avevo visto», in mezzo a un racconto, no
  // la parola che chiede: in testa, dopo una preposizione («fra quanti giorni», «con chi», «di cosa»), o dopo una pausa breve («il 23, cosa facciamo»). «Una cosa», «esatto, infatti quando si attacca» no
  for (let n = 0; n < Math.min(r.length, 6); n++) {
    if (!BANCO_INTERROGATIVE.has(r[n])) continue;
    if (n === 0 || (n <= 2 && BANCO_PREPOSIZIONI.has(r[n - 1]) && !(r[n] === "cosa" && ["la", "le", "e"].includes(r[n - 1])))) return true;
    if (r[n] === "cosa" && !/^(?:un|una|la|qualche|ogni|stessa|altra|questa|quella|sta|qualsiasi|bella|brutta|nessuna|unica|prima|seconda)$/.test(r[n - 1])) return true;
    if (["quale", "quali", "quanto", "quanti", "quanta", "quante", "dove", "chi"].includes(r[n]) && n <= 4) return true;   // «dei miei, quale ti piace», «ma il drone quanto costava»
  }
  return false;
}
/// 1° gennaio · Una domanda può cercare un ricordo («come si chiama il cane di…») o chiedere una cosa di adesso («cosa vedi», «come stai», «che tempo fa», «secondo te è poco?»). Su 320 frasi vere 108 hanno la forma di una
/// domanda e solo una quindicina cerca un ricordo; per tutte il banco allargava le maglie, e accanto a «cosa vedi?» tornava sempre la stessa conversazione di due mesi prima. Le maglie larghe restano a chi cerca un ricordo.
const BANCO_APP = new Set(("tab taba briefing meteo tempo gradi temperatura umidità pioggia piove pioverà vento nebbia freddo fredda caldo vedi guarda guardi guardami vede davanti foto immagine immagini schermo schermata fissa fissala fissale riduci ridurre apri chiudi metti mettimi " +
  "mettile rimetti rimettimi rimettile mostra mostrami leggi leggimi cerca cercami modalità vetrina aereo relax musica volume spotify notifica notifiche sveglia timer test prova prove funzionamento funziona funzionano sezione pagina web chat video bassa ascolto " +
  "ascolti ascoltami ascoltando ascoltare parlo parli senti sente risponde rispondi pronto orario").split(" "));
const BANCO_LEGGERE = new Set(("jarvis favore alta alcune alcuni qualche dovrebbe roba momento tornare rotto risposta attimo secondo minuto passare pensare dirti dimmi ore ora sono solo sola due tre quello quella questo questa così invece dentro fuori adesso vedere allegato bello bella").split(" "));
const BANCO_ALLORA = /(?<!\p{L})(?:(?:ti|mi|te l[oaie]|me l[oaie]) ricordi|(?:si|se l[oaie]) ricorda|ricordami|ieri|l['’]altr[oa] (?:giorno|volta|sera|notte)|la scorsa|scors[oa]|(?:mes[ei]|giorn[io]|settiman[ae]|or[ae]) fa|avev(?:i|amo)|er(?:a|ano|avamo)|dicev(?:i|amo)|parlav(?:i|amo)|(?:com|cos)['’ ]è (?:andat|stat|finit|success)[oa]|è success[oa])(?!\p{L})/iu;
const BANCO_ADESSO = new RegExp("(?<!\\p{L})(?:come (?:stai|va|ti senti|sto|la vedi|ti sembra|ti pare|si dice|si scrive|si pronuncia)|com['’ ]è(?! (?:andat|stat|finit|success))|(?:che|cosa|cos) ne (?:pensi|dici)|che (?:dici|facciamo|si fa|ora è|ore sono|orario|giorno è|tempo (?:fa|farà|c['’ ]è|ci sarà))|(?:che|cosa) (?:faccio|facciamo|fai|devo fare|dovrei fare|mi consigli)"
  + "|secondo te|ti piac\\p{L}+|hai (?:fame|sonno|freddo|caldo|voglia|visto|capito|sentito|fatto bene)|(?:cosa|che) (?:cosa )?vedi|vedi qu[ai]|(?:mi )?guard[ai](?:lo|la|mi)?|quanti gradi|mi senti|ci sei|stai (?:sentendo|ascoltando|vedendo)|mi (?:fai|dai|puoi|potresti) \\p{L}+|indovina|sai (?:che|cosa)"
  + "|(?:che|cosa) (?:vuol dire|significa)|traduci\\p{L}*|(?:come|quanto) (?:ho|abbiamo) dormito|perch[ée] (?:sto|stai|sta|stiamo) \\p{L}+(?:ando|endo)|(?:è )?(?:poco|tanto|troppo) o (?:poco|tanto|troppo))(?!\\p{L})|^(?:\\P{L}*(?:e|ma|allora|ok|sì|no|ora|jarvis|j|jay)[\\s,]+)*(?:sei|riesci|puoi|potresti|vuoi)(?!\\p{L})|\\[allegat", "iu");
/// Quello che l'app scrive fra quadre («[4 foto diverse mandate insieme…]») e le domande per dire («che ti volevo dire?») non sono parole sue da cercare
const bancoSue = (frase: string) => frase.replace(/\[[^\]]*(?:\]|$)/g, " ").replace(BANCO_RETORICA, " ");
const bancoPiene = (frase: string) => bancoParole(bancoSue(frase), 24).filter((w) => !BANCO_APP.has(w) && !BANCO_LEGGERE.has(w) && !BANCO_SALUTI.has(w) && !TEMPO_GENERICHE.has(w));
/// Il tempo che fa e quanto ha dormito si leggono adesso, dal meteo e da Salute: di un'altra volta non serve niente
const BANCO_MISURE = /(?<!\p{L})(?:che tempo (?:fa|farà|c['’ ]è|ci sarà)|quanti gradi|il meteo)(?!\p{L})/iu;
/// «Cosa vedi?», «che cos'è?», «che tempo fa domani», «riduci la tab», «il briefing per favore»: solo parole dell'app e di adesso. Nessun ricordo da richiamare, e nemmeno da cercare: la risposta parte prima.
/// «Che ne pensi?» invece non è qui: da sola non dice niente, e vale il discorso di prima
/// Un giorno o un mese detto per nome: «che foto ti ho fatto vedere il 3 maggio?» ha solo parole dell'app, ma chiede di allora
const BANCO_DATA = /(?<!\p{L})(?:\d{1,2}|primo|inizio|fine|met[aà]|a|ad|di|del|in|tra|fra) (?:gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)(?!\p{L})|(?<!\p{L})settimana del(?:l['’])? ?\d/iu;
/// La frase che l'app manda sotto un allegato: quello che serve è l'allegato
const BANCO_RIASSUMI = /^\P{L}*(?:(?:me|ce) l[oaie] |mi )?riassum[aei]\p{L}*\s*(?::|(?:quest|l['’]allegat|la chat|il file|il documento))/iu;
const BANCO_SIGLA = /(?<!\p{L})(?!TAB|OK|AI|API|AR|GPS|PDF|LED|USB)\p{Lu}{2,}(?!\p{L})/u;   // una sigla è un argomento, anche se è corta
const bancoSoloAdesso = (frase: string): boolean => { const f = bancoSue(frase); if (BANCO_RIASSUMI.test(f)) return true; if (BANCO_MISURE.test(f) && !BANCO_ALLORA.test(f) && bancoArgomenti(f).length < 2) return true; return !bancoPiene(frase).length && !BANCO_ALLORA.test(f) && !BANCO_DATA.test(f) && !BANCO_FONTE.test(f) && !BANCO_SIGLA.test(f)
  && (bancoParole(f, 24).some((w) => BANCO_APP.has(w)) || /^(?:\P{L}*(?:jarvis|j|jay|e|ma|ok)[\s,]+)*(?:che )?cos['’ ]?è(?: (?:quest|quell)[oa])?\P{L}*$/iu.test(f)); };
/// Cerca un ricordo: è una domanda, dice di che cosa parla, e non è su adesso
const bancoCercaRicordo = (frase: string): boolean => { const f = bancoSue(frase); return bancoChiede(f) && !bancoSoloAdesso(frase) && (BANCO_ALLORA.test(f) || (bancoParole(f).length > 0 && !BANCO_ADESSO.test(frase))); };
/// La frase parla di lui, dei suoi o di quello che si sono detti? «Cos'è l'inflazione» no: lì «nessun ricordo forte, se non c'è dillo» era un avviso sbagliato (10 volte su 20), e poteva
/// mandare Claude a cercare nella memoria una cosa che sa già.
const bancoPersonale = (frase: string) => /(?<!\p{L})(?:mi[oae]|miei|nostr[oaie]|(?:mi|ti|me|te|ce|ci|io|noi|ti ricordi|ricordi|ricordami)|ho|abbiamo|avevo|avevamo|ero|eravamo|sono|siamo|so|sto|vado|porto|devo|dovevo|volevo|voglio|\p{L}{3,}(?:avo|evo|ivo|avamo|evamo|ivamo|iamo))(?!\p{L})/u.test(frase.toLowerCase().normalize("NFC").replace(/[’']/g, " "));
/// Le regole su come parlargli («Alessandro non vuole che JARVIS…») non sono ricordi da richiamare per argomento: vedi l'organo 7.
const bancoRegola = (categoria: string | null, testo: string) => categoria === "preferenze" && /JARVIS|^Alessandro:/.test(testo);

type BancoCand = { tipo: string; id: number; testo: string; categoria: string | null; data: Date; sem: number; lex: number; tempo: boolean;
  usi: number; att: number; via: string; pesoParole?: number; sem0: number; sep?: number; seps?: number[] };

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
  sepDice: number; sepChiede: number; sepRegola: number; sepEpDice: number; sepEpChiede: number; sepAppDice: number; sepAppChiede: number; sepPrimi: number; sepOpinioni: number; sepPrimoEp: number; sepLegate: number; sepTempo: number; sepRegolaDice: number; legataDice: number; maxDice: number; maxChiede: number; primi: number; appuntiDice: number; argomenti: boolean; senzaNome: boolean; sepForte: number; parole: number; sepAltro: number; sepEpAltro: number; sepEpMuta: number };
/// (25 dic, dopo aver letto uno per uno i 114 appunti usciti sulle 45 frasi vere: solo 39 c'entravano) Per farsi VEDERE un appunto deve arrivare a 0,70, la stessa
/// soglia dei fatti; per fare da chiave alla sua conversazione basta 0,66. Così i rumori scendono da 75 a 30 e le prove perdono una risposta sola su 487.
const BANCO_APPUNTI = { appunti: 6, carAppunti: 800, semAppunti: 0.66, semMostra: BANCO_SOGLIA, semPeriodo: 0.60, scartoAppunti: 0.04, legame: 0.02,
  seguiti: 3, carSeguiti: 450, seguitoVale: 0.87, seguitoSem: BANCO_PAVIMENTO, seguitoDa: BANCO_FORTE, semIndice: 0.68,
  sepDice: 0.055, sepChiede: 0.06, sepRegola: 0.085, sepEpDice: 0.06, sepEpChiede: 0.045, sepAppDice: 0.07, sepAppChiede: 0.06, sepPrimi: 0.045, sepOpinioni: 0.10, sepPrimoEp: -1, sepLegate: -1, sepTempo: 0.02, sepRegolaDice: 0.12, legataDice: 0.74, maxDice: 5, maxChiede: 30, primi: 6, appuntiDice: 3, argomenti: true, senzaNome: true, sepForte: 0.12, parole: 10, sepAltro: 0.095, sepEpAltro: 0.08, sepEpMuta: 0.08 };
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
  if (organi.cancello === true && undici && !diagnosi && (bancoSaluto(frase) || bancoSoloAdesso(frase))) return { righe: [], episodi: "", ...(conPrivate ? { lista: [] } : {}), conti: { banco_saluto: 1, banco_fatti: 0, banco_episodi: 0, banco_ms: 0 } } as BancoTurno;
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
  const altri = organi.cancello === true && undici && P.argomenti ? bancoAltri(frase) : [], molte = undici && P.argomenti ? 24 : 8;   // gli altri argomenti di una frase lunga prendono il posto del discorso di prima
  const indizi = altri.length ? [frase, ...altri] : conPrima ? [frase, `${frase}\n(prima: ${bancoTaglia(prima!.signore, 200)} / ${bancoTaglia(prima!.jarvis, 200)})`] : [frase];
  const chiesti = organi.cancello === true && undici && P.senzaNome ? indizi.map(bancoSenzaNome) : indizi;   // quello che si manda a Google
  const proprie = bancoParole(frase, molte);
  const parole = proprie.length < 2 && conPrima ? bancoParole(`${frase} ${prima!.signore}`, molte) : proprie;
  // un lutto torna solo se se ne sta parlando: di chi non c'è più, della famiglia, di ricordi, o di qualcosa che pesa. Prima bastava una parola in comune con quel giorno (28 dic: 6 frasi su 1.069, una era un complimento allegro)
  const lecito = !(organi.cancello === true && undici) || [frase, conPrima ? prima!.signore : ""].some((t) => bancoDiLutto(t));
  const perDire = organi.cancello === true && undici && bancoPerDire(frase), senzaLutti = (l: any[]) => perDire ? l.filter((r: any) => !bancoLutto(String(r.testo ?? ""))) : l;
  const chiedeFrase = organi.cancello === true && undici ? bancoChiede(frase) : true;   // organo 6: «ti ho fatto un pezzo stanotte» racconta, non chiede cos'è successo stanotte
  const finestra: { da: Date; a: Date; larga?: boolean } | null = nuove ? (chiedeFrase && bancoCercaPassato(frase) ? (conTempo ? tempoFinestra(frase, quando) : bancoFinestra(frase, quando)) : null) : bancoFinestraV92(frase, quando);
  const lunga = conTempo && organi.cancello === true && undici && !!finestra && finestra.a.getTime() - finestra.da.getTime() > 12 * 86_400_000;   // un mese intero non è un momento: con «quel lavoro di novembre» tornava mezzo novembre (1° gennaio, prova dal vivo)
  const nelTempo = conTempo && !!finestra, generica = nelTempo && !tempoArgomento(proprie).length;   // organo 2: «cosa abbiamo fatto il 3 dicembre?» non ha un argomento, solo un momento
  // fase 1, tutto insieme: il nucleo, i vettori degli indizi e quanto sono rare le parole nella memoria
  let msVettori = 0;
  const centriP = organi.cancello === true && undici ? bancoCentri() : Promise.resolve(null);
  const [nucleo, vettoriTutti, df] = await Promise.all([nucleoP, bancoVettori(chiesti).then((v) => { msVettori = Date.now() - t0; return v; }),
    parole.length ? bancoSql`with m as materialized (select m.fatto ${_al ? bancoSql`, to_tsvector('italian', m.fatto) as t` : bancoSql``} from ${T("memoria")} m)
      select x.w, ${_al ? bancoSql`(select count(*) from m where m.t @@ x.tq)` : bancoSql`(select count(*) from ${T("memoria")} m where to_tsvector('italian', m.fatto) @@ x.tq)`}::int as df, (select count(*) from m)::int as n,
             ${organi.cancello === true ? bancoSql`exists (select 1 from m where strpos(m.fatto, x.nome) > 0 and m.fatto ~ ('[^.!?:«(]' || x.nome || '\\M'))` : bancoSql`false`} as nome
        from (select u.w, u.k, to_tsquery('italian', u.w) as tq, ' ' || initcap(u.w) as nome from unnest(${parole}::text[]) with ordinality as u(w, k) offset 0) x order by x.k` : Promise.resolve([] as any[])]);
  const t1 = Date.now();
  const idNucleo = new Set<number>(nucleo.map((r: any) => Number(r.id)));
  const vettori = vettoriTutti.filter((v): v is string => !!v);
  const v0 = vettoriTutti[0] ?? null, vAltri = v0 ? vettoriTutti.slice(1).filter((v): v is string => !!v).slice(0, altri.length) : [];
  const centri = v0 ? await centriP : null, chiede = !centri || (organi.cancello === true && undici ? bancoCercaRicordo(frase) : chiedeFrase), conModo = organi.modo === true;   // senza i centri il cancello resta aperto
  const simDi = (col: any) => v0 ? bancoSql`1 - (${col} <=> ${v0}::extensions.vector)` : bancoSql`0::float8`;

  // ATTIVAZIONE · 1) significato
  const piu0 = dieci && P.esatto ? bancoSql`+ 0` : bancoSql``;   // «+ 0»: conto esatto, senza l'indice approssimato
  // (2 gennaio, per pesare meno sul database: prima ogni indizio rileggeva tutta la memoria, e ogni distanza ritirava fuori il vettore dal suo magazzino. Ora una lettura sola per tutti gli indizi: «+ zero» lo tira fuori
  // una volta, uguale. Stesse righe, stesso ordine)
  const perSignificato = (V: string[]) => {
    const dist = V.map((v, k) => bancoSql`, x.y <=> ${v}::extensions.vector as ${bancoSql(`d${k}`)}`), D = V.map((_, k) => bancoSql(`d${k}`));
    const somma = (l: any[]) => l.reduce((a, b) => bancoSql`${a} ${b}`), unite = (l: any[]) => l.reduce((a, b) => bancoSql`${a} union all ${b}`);
    const scelte = V.map((_, k) => bancoSql`
      (select ${k}::int as k, 'fatto' as tipo, f.id, f.testo, f.categoria, f.data, 1 - f.${D[k]} as sem from f order by f.${D[k]} ${piu0} limit ${dieci ? P.candFatti : 25})
      union all (select ${k}::int, 'episodio', e.id, e.testo, null, e.data, 1 - e.${D[k]} from e order by e.${D[k]} ${piu0} limit ${dieci ? P.candEpisodi : 15})
      union all (select ${k}::int, 'ricordo', r.id, r.testo, r.categoria, r.data, 1 - r.${D[k]} from r order by r.${D[k]} ${piu0} limit ${dieci ? P.candRicordi : 15})`);
    return bancoSql`with
      f as materialized (select x.id, x.testo, x.categoria, x.data ${somma(dist)} from (select m.id, m.fatto as testo, m.categoria, m.creata as data, m.vettore_g + ${BANCO_ZERO}::extensions.vector as y
        from ${T("memoria")} m where m.vettore_g is not null and m.creata < ${q} and (m.scade is null or m.scade >= ${oggi}::date) offset 0) x),
      e as materialized (select x.id, x.testo, x.data ${somma(dist)} from (select e.id, e.riassunto as testo, e.fine as data, e.vettore_g + ${BANCO_ZERO}::extensions.vector as y
        from ${T("episodi")} e where e.vettore_g is not null and ${pubbliche} and coalesce(e.banale, false) = false and e.fine < ${q} offset 0) x),
      r as materialized (select x.id, x.testo, x.categoria, x.data ${somma(dist)} from (select r.id, r.testo, r.tipo as categoria, coalesce(r.quando, r.creato) as data, r.vettore_g + ${BANCO_ZERO}::extensions.vector as y
        from ${T("ricordi")} r where r.vettore_g is not null and r.creato < ${q} offset 0) x)
      ${unite(scelte)}`.then((righe: any[]) => V.map((_, k) => righe.filter((r) => Number(r.k) === k)));
  };
  // 2) parole e nomi (ricerca per parole, italiano): solo le parole rare nella memoria, come fa l'IDF della ricerca classica
  const dfMax = undici ? Math.max(BANCO_DF_MAX, Math.ceil(P.dfQuota * (Number(df[0]?.n) || 0))) : BANCO_DF_MAX;   // v11: «comune» è una quota della memoria
  // 1° gennaio · prima erano le prime otto parole della frase, e in una frase detta a voce le prime otto sono quasi sempre riempitivi: la parola che contava non veniva cercata. Ora le guarda tutte (fino a 24) e tiene le più rare
  const rare = (r: any) => (r.nome === true ? 1 : 0) - Number(r.df) / Math.max(1, Number(r.n) || 1);
  const paroleBuone = df.filter((r: any) => Number(r.df) <= dfMax).sort((a: any, b: any) => molte > 8 ? rare(b) - rare(a) : 0).slice(0, molte > 8 ? P.parole : 99).map((r: any) => String(r.w));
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
  const conParole = bancoSql`pw as materialized (select u.w, to_tsquery('italian', u.w) as tq from unnest(${paroleBuone}::text[]) with ordinality as u(w, k) order by u.k)`;   // le parole cercate, preparate una volta sola e non una per riga
  const qualiDi = (t: any) => bancoSql`(select array(select pw.w from pw where ${t} @@ pw.tq))`;
  const quali = (col: any) => bancoSql`(select array(select pw.w from pw where t.v @@ pw.tq) from (select to_tsvector('italian', ${col}) as v offset 0) t)`;   // il testo si scompone una volta sola, non una per parola
  const perParole = tsq ? bancoSql`
    with p as (select to_tsquery('italian', ${tsq}) as tq), ${conParole}
    (select 'fatto' as tipo, m.id, m.fatto as testo, m.categoria, m.creata as data, ${simDi(bancoSql`m.vettore_g`)} as sem, ts_rank(m.t, p.tq) as lex, ${qualiDi(bancoSql`m.t`)} as quali
       from (select m.id, m.fatto, m.categoria, m.creata, m.vettore_g, to_tsvector('italian', m.fatto) as t from ${T("memoria")} m, p where to_tsvector('italian', m.fatto) @@ p.tq and m.creata < ${q} and (m.scade is null or m.scade >= ${oggi}::date) offset 0) m, p
      order by lex desc, sem desc, m.id desc limit 15)
    union all
    (select 'episodio', e.id, e.riassunto, null, e.fine, ${simDi(bancoSql`e.vettore_g`)}, ts_rank(e.t, p.tq), ${qualiDi(bancoSql`e.t`)}
       from (select e.id, e.riassunto, e.fine, e.vettore_g, to_tsvector('italian', e.riassunto) as t from ${T("episodi")} e, p where to_tsvector('italian', e.riassunto) @@ p.tq and ${pubbliche} and coalesce(e.banale, false) = false and e.fine < ${q} offset 0) e, p
      order by 7 desc, e.id limit 8)
    union all
    (select 'ricordo', r.id, r.testo, r.tipo, coalesce(r.quando, r.creato), ${simDi(bancoSql`r.vettore_g`)}, ts_rank(r.t, p.tq), ${qualiDi(bancoSql`r.t`)}
       from (select r.id, r.testo, r.tipo, r.quando, r.creato, r.vettore_g, to_tsvector('italian', r.testo) as t from ${T("ricordi")} r, p where to_tsvector('italian', r.testo) @@ p.tq and r.creato < ${q} offset 0) r, p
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
      order by ${lunga && v0 ? bancoSql`e.vettore_g <=> ${v0}::extensions.vector` : bancoSql`e.fine desc`} limit ${nelTempo ? 40 : 4})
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
  const v1 = (altri.length ? vAltri[0] : vettori[1]) ?? v0, v2 = vAltri[1] ?? v1;
  // (prima si guarda chi è vicino, poi solo per quei pochi si controlla che la conversazione d'origine ci sia ancora, uguale e non privata. 28 dic, col cronometro sulle frasi vere: ogni distanza e ogni impronta si calcola
  // una volta sola, 13 millesimi → 5 con le stesse righe. 2 gen: gli spazi si mettono a posto solo se ce n'è bisogno, era il passaggio più caro)
  const perAppunti = notte && undici && v0 ? bancoSql`
    with ${tsq ? bancoSql`${conParole},` : bancoSql``} c as materialized (
      select d.* from (select x.id, x.episodio, x.testo, x.chi, x.quando, x.impronta, 1 - (x.y <=> ${v0}::extensions.vector) as sem, ${v1 !== v0 ? bancoSql`1 - (x.y <=> ${v1}::extensions.vector)` : bancoSql`null::float8`} as sem2, ${v2 !== v1 ? bancoSql`1 - (x.y <=> ${v2}::extensions.vector)` : bancoSql`0::float8`} as sem3, x.y
        from (select n.id, n.episodio, n.testo, n.chi, n.quando, n.impronta, v.vettore + ${BANCO_ZERO}::extensions.vector as y
          from clone_notte n join clone_vettori v on v.impronta = n.impronta_riga
         where n.giro = ${notte} and n.creata <= ${q} and n.quando < ${q} and n.stato <> 'scartato' and (n.ritirata is null or n.ritirata > ${q}) offset 0) x offset 0) d
       order by greatest(d.sem, d.sem2, d.sem3) desc, d.id limit 60),
    i as materialized (select e.id, case when e.riassunto ~ '\\s\\s|[^\\S ]' then clone_impronta_testo(e.riassunto) else encode(sha256(convert_to(btrim(e.riassunto), 'UTF8')), 'hex') end as impronta from clone_episodi e
       where e.id in (select c.episodio from c where greatest(c.sem, c.sem2, c.sem3) >= ${BANCO_PAVIMENTO}) and e.riservato is null and not coalesce(e.banale, false))
    select c.id, c.episodio, c.testo, c.chi, c.quando as data, c.sem, coalesce(c.sem2, c.sem) as sem2, c.sem3, ${centri ? bancoSql`(1 - (c.y <=> ${centri.testo}::extensions.vector)) * ${centri.norma}::float8` : bancoSql`0::float8`} as comune, ${tsq ? quali(bancoSql`c.testo`) : bancoSql`'{}'::text[]`} as quali,
           ${finestra ? bancoSql`(c.quando >= ${finestra.da.toISOString()} and c.quando < ${finestra.a.toISOString()})` : bancoSql`false`} as tempo
      from c join i on i.id = c.episodio and i.impronta = c.impronta
     where greatest(c.sem, c.sem2, c.sem3) >= ${BANCO_PAVIMENTO} order by greatest(c.sem, c.sem2, c.sem3) desc, c.id` : Promise.resolve([] as any[]);
  const vicinoA = (col: any) => vAltri.length ? (v2 !== v1 ? bancoSql`least(${col} <=> ${v0}::extensions.vector, ${col} <=> ${v1}::extensions.vector, ${col} <=> ${v2}::extensions.vector)` : bancoSql`least(${col} <=> ${v0}::extensions.vector, ${col} <=> ${v1}::extensions.vector)`) : bancoSql`(${col} <=> ${v0}::extensions.vector)`;
  // organo 4, la parte gratis · L'INDICE: ogni coppia di frasi del riassunto è una maniglia che richiama la conversazione intera. L'ippocampo fa così: non tiene il ricordo,
  // tiene l'indice, e un pezzo basta a riaverlo tutto (Teyler e DiScenna 1986). Qui le frasi fanno SOLO da chiave: come righe portavano rumore (77 righe inutili su 45
  // frasi vere, contro 31 degli appunti). Niente modello; vale finché quella frase è ancora nel riassunto. Il vettore si trova per testo e non per impronta: calcolare 342 impronte a ogni frase costava 23 millesimi, ora 4
  const perIndice = organi.indice === true && undici && v0 ? bancoSql`
    with p as materialized (
      select x.id_episodio, x.testo, 1 - x.d as sem from (select z.id_episodio, z.testo, z.n, ${vicinoA(bancoSql`z.y`)} as d from (select p.id_episodio, p.testo, p.n, v.vettore ${vAltri.length ? bancoSql`+ ${BANCO_ZERO}::extensions.vector` : bancoSql``} as y
        from clone_pezzi p join clone_vettori v on v.testo = p.testo and v.tipo = 'RETRIEVAL_DOCUMENT' offset 0) z offset 0) x
       order by x.d, x.id_episodio, x.n limit 40)
    select e.id as episodio, p.testo, p.sem from p join ${T("episodi")} e on e.id = p.id_episodio and ${pubbliche} and not coalesce(e.banale, false)
       and e.fine < ${q} and (e.fine < ${q}::timestamptz - interval '26 hours' or clone_notte_dopo(e.fine) <= ${q}) and (strpos(e.riassunto, p.testo) > 0 or position(p.testo in btrim(regexp_replace(e.riassunto, '\\s+', ' ', 'g'))) > 0)
     where p.sem >= ${BANCO_PAVIMENTO} order by p.sem desc, 1 limit 40` : Promise.resolve([] as any[]);
  // organo 2 · gli appunti di quel periodo, con quanto ognuno rappresenta la sua conversazione
  const perPeriodo = notte && undici && nelTempo ? bancoSql`
    ${tsq ? bancoSql`with ${conParole}` : bancoSql``} select n.id, n.episodio, n.testo, n.quando as data, ${v0 ? bancoSql`1 - (v.vettore <=> ${v0}::extensions.vector)` : bancoSql`0::float8`} as sem, 1 - (v.vettore <=> e.vettore_g) as centro,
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
  // quante volte, o l'ennesima: tutte le volte che ne ha parlato
  const nomiP = df.filter((r: any) => r.nome === true).map((r: any) => String(r.w)).filter((w: string) => !TEMPO_GENERICHE.has(w)), quante = BANCO_QUANTE.test(frase) && chiedeFrase, lite = BANCO_LITE.js.test(frase) || SENTE_LITE.test(amPulita(frase));
  const perConto = organi.cancello === true && undici && conTempo && lite && (nomiP.length || !/litig\p{L}* (?:\p{L}+ ){0,2}(?:con|col|coi|per)(?!\p{L})/iu.test(frase)) ? bancoConto(quante, nomiP, finestra?.da ?? (quante ? null : new Date(quando.getTime() - 60 * 86_400_000)), finestra?.a ?? quando, q, T)
    .catch((e) => { console.log(`banco, conto: ${(e as Error).message}`); return null; }) : Promise.resolve(null);
  const [semPerIndizio, lexRighe, recRighe, tempoRighe, jarvisRighe, appuntiRighe, periodoRighe, diarioRighe, indiceRighe, giaDavanti, conto] = await Promise.all([
    vettori.length ? perSignificato(vettori) : Promise.resolve([] as any[][]), perParole, perRecenza, perTempo, perJarvis, perAppunti.then(senzaLutti), perPeriodo.then(senzaLutti), perDiario, perIndice.then(senzaLutti), perGiaDavanti, perConto]);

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
  const segue = !bancoPiene(frase).length && !BANCO_SIGLA.test(bancoSue(frase));   // «che ne pensi?», «e quello?»: la frase da sola non dice di che cosa parla
  const rimanda = segue && !chiede && !!centri && !vAltri.length && !!v1 && v1 !== v0;   // … e da sola somiglia soltanto alle opinioni di JARVIS («che ne pensi, Jarvis?»): conta quello che c'entra col discorso, non con quelle tre parole
  const q0 = centri ? JSON.parse(v0!) as number[] : [], q1 = centri && (chiede || segue || vAltri.length > 0) && v1 && v1 !== v0 ? JSON.parse(v1) as number[] : null, q2 = q1 && v2 && v2 !== v1 ? JSON.parse(v2) as number[] : null;
  const fermo = (q: number[], m: number[]) => bancoScalare(centri!.frasi, m) - bancoScalare(q, m);
  const separa = async (righe: { c: { sep?: number; seps?: number[] }; id: number }[], da: any, media: number[]) => {
    if (!centri || !righe.length) return;
    const col = bancoSql`x.vettore_g`, k0 = fermo(q0, media), k1 = q1 ? fermo(q1, media) : 0, k2 = q2 ? fermo(q2, media) : 0;
    const r = await bancoSql`select x.id, 1 - (${col} <=> ${v0}::extensions.vector) as s0, ${q1 ? bancoSql`1 - (${col} <=> ${v1}::extensions.vector)` : bancoSql`0::float8`} as s1, ${q2 ? bancoSql`1 - (${col} <=> ${v2}::extensions.vector)` : bancoSql`0::float8`} as s2,
      (1 - (${col} <=> ${centri.testo}::extensions.vector)) * ${centri.norma}::float8 as comune from ${da} x where x.id = any(${righe.map((y) => y.id)}::bigint[]) and x.vettore_g is not null`;
    const per = new Map<number, number[]>(r.map((y: any) => [Number(y.id), [Number(y.s0) - Number(y.comune) + k0, q1 ? Number(y.s1) - Number(y.comune) + k1 : -1, q2 ? Number(y.s2) - Number(y.comune) + k2 : -1]]));
    for (const y of righe) { const p = per.get(y.id); y.c.sep = !p ? 0 : vAltri.length ? p[0] : rimanda ? p[1] : Math.max(...p); if (p && (vAltri.length || diagnosi)) y.c.seps = p; }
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
  const senzaSoldi = organi.cancello === true && undici && !BANCO_DI_SOLDI.test(frase), successo = organi.cancello === true && undici && nelTempo && !lunga && BANCO_SUCCESSO.test(frase), perOggi = organi.cancello === true && undici && BANCO_OGGI.test(frase) && !BANCO_SUCCESSO.test(frase) && !BANCO_ALLORA.test(frase);
  const passa = (c: BancoCand): boolean => {
    if (organi.cancello === true && c.tipo === "episodio" && BANCO_GREZZA.test(c.testo)) return false;
    if (bancoLutto(c.testo) && (perDire || (!lecito && c.tipo !== "episodio" && !bancoNomina(frase, c.testo)))) return false;   // «stanco morto»: un modo di dire non riporta su un lutto; e un «bravo» detto ridendo nemmeno
    if (!centri || (nelTempo && c.tempo && generica)) return true;
    const sep = c.sep ?? 0;
    if (rimanda && !(c.tipo === "fatto" && tempoMs - c.data.getTime() < BANCO_ORE_SEMPRE * 3_600_000)) return sep >= (c.tipo === "episodio" ? P.sepEpAltro : c.categoria === "jarvis" ? P.sepRegolaDice : P.sepAltro);   // quello che serve è già nella conversazione
    if (successo && c.tipo !== "episodio" && !c.tempo && sep < P.sepForte) return false;
    if (perOggi && c.tipo !== "episodio" && sep < P.sepForte) { const d = bancoDataScritta(c.testo, c.data); if (d && Math.abs(d.getTime() - tempoMs) > 2 * 86_400_000) return false; }
    if (senzaSoldi && c.tipo !== "episodio" && !(nelTempo && c.tempo) && sep < P.sepAltro && BANCO_CIFRA.test(c.testo)) return false;
    if (nelTempo && c.tempo && !lunga) return sep >= P.sepTempo;   // chiede una cosa precisa di quel momento
    if (conModo && c.tipo === "fatto" && bancoRegola(c.categoria, c.testo)) return sep >= (chiede || (chiedeFrase && !rimanda) ? P.sepRegola : P.sepRegolaDice) || (chiede && sep >= P.sepPrimi && primi.has(`fatto:${c.id}`));   // una regola su come parlargli torna solo se si parla proprio di quella; un po' prima se gli sta chiedendo una cosa («come ho dormito?»: anche i riposini contano)
    if (c.tipo === "episodio") return sep >= (fonte ? P.sepTempo : chiede ? P.sepEpChiede : c.lex > 0 ? P.sepEpDice : P.sepEpMuta) || (c === primoEp && sep >= P.sepPrimoEp) || (chiave.has(c.id) && (chiede ? sep >= (lunga ? P.sepTempo : P.sepLegate) : sep >= P.sepEpChiede && chiave.get(c.id)! + P.legame >= P.legataDice));   // richiamata da un suo appunto o da una sua frase: c'entra per quella
    if (c.categoria === "jarvis") return sep >= P.sepOpinioni || c.via === "contiguità";
    return sep >= (chiede ? P.sepChiede : P.sepDice) || (sep >= P.sepPrimi && primi.has(`${c.tipo}:${c.id}`));
  };
  const contate = !!conto && conto.quante;   // le ha già contate tutte: le conversazioni intere non servono più, e dei fatti solo quelli che c'entrano davvero
  const molti = quante && !conto;   // «quante volte ho…», senza un conto sicuro: più appunti, ognuno col suo giorno
  const entra = (c: BancoCand) => {
    const k = `${c.tipo}:${c.id}`;
    if (dentro.has(k) || !passa(c) || (contate && (c.tipo === "episodio" || (c.sep ?? 0) < P.sepAltro))) return;
    if (c.tipo === "episodio") {
      if (davanti.has(c.id)) return;   // c'è già, la mette JARVIS
      const n = Math.min(c.testo.length, dieci && !episodi.length ? BANCO_CAR_EPISODIO_PRIMO : BANCO_CAR_EPISODIO);
      if (episodi.length >= BANCO_MAX_EPISODI || carEpisodi + n > (dieci ? BANCO_CAR_EPISODI_10 : BANCO_CAR_EPISODI)) return;
      episodi.push(c); carEpisodi += n;
    } else {
      const n = Math.min(c.testo.length, BANCO_CAR_RICORDO);
      if ((centri || pochi) && fatti.length >= (chiede && !pochi ? P.maxChiede : P.maxDice + vAltri.length)) return;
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
  // ogni argomento ha il suo posto: prima i ricordi di quello che la frase intera lascerebbe indietro (due fatti e una conversazione), poi tutti gli altri come sempre
  for (let k = 1; k <= (riserva ? 0 : vAltri.length); k++) {
    let f = 0, e = 0;
    for (const c of tutti.filter((c) => (c.seps?.[k] ?? -1) >= (c.tipo === "episodio" ? P.sepEpAltro : P.sepAltro) && c.seps![k] >= Math.max(...c.seps!)).sort((a, b) => b.seps![k] - a.seps![k])) {
      if (c.categoria === "jarvis" || (c.tipo === "episodio" ? e >= 1 : f >= 2)) continue;
      const n = dentro.size; entra(c); if (dentro.size > n) { if (c.tipo === "episodio") e++; else f++; }
    }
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
  } else if (contate) { /* gli appunti del periodo sono le stesse conversazioni, in piccolo */
  } else if (periodoRighe.length) {   // con un argomento: gli appunti di quel periodo che c'entrano di più
    const voto = (a: any) => { const w = Math.max(0, ...((a.quali ?? []) as string[]).map((x) => pesoParola.get(String(x)) ?? 0)); return (Number(a.sem) || 0) + (w > 0 ? 0.02 + 0.06 * w * w : 0); };
    let car = 0;
    for (const { a, v } of periodoRighe.map((a: any) => ({ a, v: voto(a) })).sort((x: any, y: any) => y.v - x.v || Number(x.a.id) - Number(y.a.id)).slice(0, 8)) { const testo = bancoTaglia(String(a.testo), 240); if (v < P.semPeriodo || (lunga && appunti.length && v < appunti[0].sem - 2 * P.scartoAppunti) || car + testo.length > P.carAppunti) break;
      appunti.push({ testo, data: new Date(a.data), episodio: Number(a.episodio), sem: v, id: Number(a.id) }); car += testo.length; }
  } else if (appuntiRighe.length && !riserva) {
    const voto = (a: any) => { const w = Math.max(0, ...((a.quali ?? []) as string[]).map((x) => pesoParola.get(String(x)) ?? 0)), sem = Math.max(Number(a.sem), Number(a.sem2), Number(a.sem3));
      return sem + (w > 0 && sem >= BANCO_SEM_AIUTO_RARA ? 0.02 + 0.06 * w * w : 0) + (a.tempo ? BANCO_PESO_TEMPO : 0); };
    const ord = appuntiRighe.map((a: any) => ({ a, v: voto(a) })).sort((x: any, y: any) => y.v - x.v || Number(x.a.id) - Number(y.a.id));
    const gia = [...fatti.map((c) => c.testo), ...nucleo.map((r: any) => String(r.fatto ?? ""))].map((t) => ({ r: bancoRadiciDi(t) }));
    let car = 0;
    const k0 = centri?.appunti.length ? fermo(q0, centri.appunti) : 0, k1 = centri?.appunti.length && q1 ? fermo(q1, centri.appunti) : 0, k2 = centri?.appunti.length && q2 ? fermo(q2, centri.appunti) : 0;
    const sepApp = (a: any) => Math.max(rimanda ? -1 : Number(a.sem) - Number(a.comune) + k0, q1 ? Number(a.sem2) - Number(a.comune) + k1 : -1, q2 ? Number(a.sem3) - Number(a.comune) + k2 : -1);
    for (const { a, v } of ord) {
      if (appunti.length >= (chiede ? molti ? 2 * P.appunti : P.appunti : P.appuntiDice) || v < ord[0].v - (molti ? 2 : 1) * P.scartoAppunti) break;
      const testo = bancoTaglia(String(a.testo), 240);
      if (senzaSoldi && BANCO_CIFRA.test(testo)) continue;
      if ((centri?.appunti.length ? v < P.semAppunti || sepApp(a) < (rimanda ? P.sepAltro : chiede ? P.sepAppChiede : P.sepAppDice) : v < P.semMostra) || car + testo.length > (molti ? 2 : 1) * P.carAppunti) continue;
      if (gia.some((g) => { const c = sonnoContenuto(testo, g.r); return c.quota >= SONNO_DOPPIONE && !c.manca.some((x) => /\d/.test(x)); })) continue;
      appunti.push({ testo, data: new Date(a.data), episodio: Number(a.episodio), sem: v, id: Number(a.id) }); car += testo.length;
    }
  }
  // organo 5 · IL SEGUITO: di quello che sta per tornare in mente, che cosa è stato detto DOPO sulla stessa cosa. I legami li prepara la notte (clone_seguiti_fai).
  // Senza, chi chiede «quanto c'è nel fondo cassa?» ritrova il saldo del 7 dicembre e non quello del 9, detto con altre parole. Chi ricorda anche il cambiamento non
  // confonde le due versioni (Wahlheim e Jacoby 2013): il vecchio resta, col nuovo subito dopo, in ordine di tempo.
  const seguiti: { testo: string; data: Date; tipo: string; id: number; categoria: string | null; vale: number; sem: number }[] = [];
  if (organi.seguito === true && notte && undici && v0 && !riserva && !finestra && chiede) {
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
    episodi: testoEpisodi + (conPrivate ? "" : bancoContoRiga(conto, false)),
    ...(conto ? { conto } : {}),
    // per il talamo (organo 18): le due conversazioni delle ultime 48 ore le mette JARVIS; qui si dice quali c'entrano con questa frase, con lo stesso cancello di tutte le altre
    ...(conPrivate ? { giudicate: !!centri, davanti: [...davanti].map((id) => cand.get(`episodio:${id}`)).filter((c): c is BancoCand => !!c).map((c) => ({ testo: c.testo, vicine: vicine(c.id), passa: !!centri && passa(c) })) } : {}),
    ...(conPrivate ? { lista: episodi.map((c, k) => ({ testo: c.testo, riga: rigaEpisodio(c, k), quando: bancoQuando(c.data), riservato: parti.get(c.id) ?? null })) } : {}),
    conti: { banco_fatti: fatti.length, banco_episodi: episodi.length, banco_legati: legati, ...(notte ? { banco_appunti: appunti.length, banco_richiamate: richiamate } : {}), ...(organi.seguito === true ? { banco_seguiti: seguiti.length } : {}), banco_parole: paroleBuone.length,
      banco_tempo: finestra ? 1 : 0, banco_forte: forte ? 1 : 0, ...(conSapere ? { banco_vicino: +piuVicino.toFixed(3) } : {}), banco_indizi: vettori.length, ...(altri.length ? { banco_argomenti: 1 + altri.length } : {}), banco_riserva: riserva ? 1 : 0, banco_ms: Date.now() - t0,
      banco_ms_vettori: msVettori, banco_ms_fase1: t1 - t0, banco_ms_cerca: t2 - t1, banco_ms_uso: t3 - t2, banco_ms_legati: t4 - t3 },
    ...(diagnosi ? { regole, candidati: tutti.slice(0, 60).map((c) => ({ tipo: c.tipo, id: c.id, cat: c.categoria, via: c.via,
      sem: +c.sem.toFixed(3), sem0: +c.sem0.toFixed(3), sep: c.sep === undefined ? null : +c.sep.toFixed(3), ...(c.seps ? { seps: c.seps.map((x) => +x.toFixed(3)) } : {}), att: +c.att.toFixed(3), peso_parole: c.pesoParole === undefined ? null : +c.pesoParole.toFixed(2),
      ore: +((tempoMs - c.data.getTime()) / 3_600_000).toFixed(1), dentro: dentro.has(`${c.tipo}:${c.id}`), testo: bancoTaglia(c.testo, 70) })),
      ...(notte ? { appunti: appunti.map((a) => ({ id: a.id, episodio: a.episodio, voto: +a.sem.toFixed(3), testo: bancoTaglia(a.testo, 70) })), legate: legate.map(([e, x]) => ({ episodio: e, voto: +x.toFixed(3), dentro: dentro.has(`episodio:${e}`) })) } : {}),
      ...(organi.seguito === true ? { seguiti: seguiti.map((x) => ({ tipo: x.tipo, id: x.id, vale: +x.vale.toFixed(3), sem: +x.sem.toFixed(3), testo: bancoTaglia(x.testo, 160) })) } : {}),
      chiede, parole: paroleBuone, ...(altri.length ? { altri } : {}), finestra: finestra ? [finestra.da.toISOString(), finestra.a.toISOString()] : null } : {}),
  } as BancoTurno;
}
// ═══════════════ fine dell'organo 1 ═══════════════
