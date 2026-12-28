// ═══════════════ CLONE · organo 16, «dopamina»: imparare dalle sue reazioni (28 dic) ═══════════════
// I gangli della base scelgono la mossa e la dopamina non segna il premio, segna la SORPRESA: premio vero meno premio atteso (Schultz, Dayan e Montague 1997). Se una mossa andava
// già bene e va bene ancora, non si impara niente; se delude, si impara molto. Quando le mosse sono più d'una insieme («una battuta e un consiglio») la sorpresa si divide fra
// loro (Rescorla e Wagner 1972), così con le settimane il merito e la colpa vanno alla mossa giusta.
// Il premio è la frase dopo del signore: «bravissimo», una risata, «no, non è quello», «te l'ho già detto». Le reazioni nelle conversazioni sono frequenti ma rumorose (Liu e altri
// 2025): perciò si contano solo quelle chiare e rivolte a JARVIS, quello che dice del mondo («che freddo») non conta, e una riga compare solo con prove sufficienti.
// Le correzioni dette a parole (organo 7) restano davanti a tutto: la dopamina non le contraddice mai. Solo codice, nessun modello.
type DopaRiga = { quando: number; mosse: string[]; momento: string; premio: number; lode?: boolean };   // `lode`: l'ha detto con un complimento, non solo con una risata o un «perfetto»
/// Manopole scelte su 160 mesi di vita finta, con le frequenze vere (28 dic): in un mese riconosce 9 gusti forti su 10 e ne inventa 1 o 2 ogni cento caselle; mai uno al contrario
const DOPA = { passo: 1, passoMin: .04, partenza: 4, metaGiorni: 45, peggio: 1.25, soglia: .24, prove: 8, giorni: 120, righe: 2 };
const dopaPiano = (t: string) => String(t ?? "").toLowerCase().normalize("NFC").replace(/[’`']/g, " ").replace(/[^\p{L}\p{N}\p{Extended_Pictographic} ]+/gu, " ").replace(/\s+/g, " ").trim();
const dopaRe = (s: string) => new RegExp(`(?<!\\p{L})(?:${s})(?!\\p{L})`, "u");
/// Non parla di JARVIS, o parla con qualcun altro: non è una reazione
const DOPA_NIENTE = dopaRe("non (?:dicevo|parlavo|era|è) (?:a|per|con) te|non sto parlando con te|era(?:no)? (?:la|gli) (?:tv|tele|televisione)|colpa mia|scusami tantissimo|sono un cretino|scusa ho (?:detto|sbagliato)");
/// Complimenti e critiche a JARVIS come li dice lui a voce. Li usano insieme la dopamina (organo 16) e il modo (organo 7): prima la stessa frase per uno era un complimento e per l'altro niente
const DOPA_LODE = "come sei (?:bell|brav|fort|svelt|intelligent)\\p{L}*|(?<!non )sei (?:molto |tanto |così |davvero |proprio |ancora )*più (?:intelligente|brav[oa]|bello|veloce|svelto|umano|sveglio|fresco)|(?<!non )sei (?:stato )?(?:perfetto|fantastico|incredibile|pazzesco|eccezionale|spettacolare|un mostro)|hai fatto (?:un |una |dei |delle |gran )*(?:lavor\\p{L}+|cos[ae]|roba) (?:\\p{L}+ ){0,2}(?:della madonna|pazzesc\\p{L}+|spettacolar\\p{L}+|incredibil\\p{L}+|eccezional\\p{L}+|bellissim\\p{L}+|da paura)|lavoro (?:della madonna|eccellente|pazzesco|incredibile|spettacolare|perfetto)|che (?:lavoro|figata|spettacolo|bomba) (?:\\p{L}+ ){0,2}hai (?:fatto|combinato)|mi hai (?:svoltato|salvato)|(?:cervello|voce|build|risposta)(?: \\p{L}+){0,2} è (?:una (?:figata|bomba)|(?:pazzesc|spettacolar|incredibil|bellissim)\\p{L}+)";
const DOPA_CRITICA = "(?:voce|risposta|battuta|build|cervello)(?: \\p{L}+){0,2} (?:fa|fanno) (?:cagare|schifo|pena)|(?:merda|schifo|porcata) di (?:risposta|voce|battuta|cervello|build)|hai (?:fatto un casino|combinato un casino|incasinato|rovinato)|non hai fatto (?:niente|nulla|quello)|(?<!mi )fai (?:cagare|schifo|pena)";
const DOPA_SU: [number, RegExp][] = [
  [2, dopaRe(DOPA_LODE)],
  [2, dopaRe("(?:hai|ci hai) spaccato|bravissim[oa]|sei (?:\\p{L}+mente |davvero |proprio |sempre |troppo )?(?:un |il |una )?(?:grande|genio|fortissimo|migliore|mito|mitico|bomba|amico)|ottim[oa] (?:\\p{L}+ )?(?:lavoro|consiglio|idea|risposta)|(?<!cosa )(?<!che )(?<!quando )mi (?:piace(?! (?:\\p{L}+ )?\\p{L}+(?:are|ere|ire)(?!\\p{L}))|è piaciut[oa]|fa(?:i)? (?:morire|ridere))|fantastic[oa]|bellissim[oa] (?:risposta|bravo|questa|davvero)|veramente fic[ao]|(?:ah|eh|ih){2,}|(?:ah ){2,}ah")],
  [2, /\p{Extended_Pictographic}/u],
  [2, /^(?:è |ok |sì |j |jarvis )*perfett[oa](?!\p{L})/u],
  [1, dopaRe("brav[oa]|hai (?:proprio |assolutamente )?ragione|hai fatto (?:bene|benissimo)|concordo|bella (?:questa|risposta|battuta)|(?:è )?proprio vero|(?:il tuo|tuo) merito|sei (?:intelligente|furbo|un furbetto|bello|abbastanza \\p{L}+)|abbiamo spaccato|risposta esatta|come sei bello|hai indovinato|adesso sì|ora sì|non è stata colpa tua|(?:molto|più) (?:bello|fluido|intelligente|veloce)")],
  [1, /^(?:sì |si |ah |e |eh )*(?:esatto|esattamente|giusto|verissimo|è vero)(?!\p{L})/u],
  [1, /^(?:sì |ok )*(?:ti ringrazio|grazie (?:mille|tante|fratello|jarvis|j|sei))(?!\p{L})/u],
];
const DOPA_GIU: [number, RegExp][] = [
  [2, dopaRe(DOPA_CRITICA)],
  [2, dopaRe("(?:mi|ci) stai (?:prendendo|pigliando) (?:in giro|per il culo|per i fondelli)|che (?:cazzo|cavolo) (?:dici|fai(?! di bello)|hai fatto|stai dicendo)|ma che (?:dici|fai(?! (?:di bello|stasera|oggi|adesso|ora))|stai dicendo)|smettil[ao]|bacchettone|che palle|mi hai (?:rotto|stufato|stancato)|te l (?:ho|avevo) (?:già|appena) detto|(?:me )?l hai già (?:detto|chiesto)|l hai (?:già )?detto (?:\\p{L}+ )?volte|(?:stai|hai) sbagliat[oa]|stai sbagliando|(?:spesso|sempre|di solito) (?:\\p{L}+ )?sbagli|sbagli (?:sempre|spesso|di solito|i|le)|non mi (?:dire|devi dire) (?:di|che|più)|non hai capito|non capisci|ma mi ascolti")],
  [1, dopaRe("non (?:ho|si) (?:capito|capisce)(?! (?:dove|come|quando|quale) (?:va|si|devo))|ti ho detto (?!una|tutto)|(?:non )?mi dovevi|avevi detto|(?:non|ma) (?:ci sono|sono|è|c è|le vedo|la vedo|lo vedo) in tab|non ci sono le|non (?:è|era) (?:quello|questo|così)|non quell[oai]|non intendevo|(?:ma |io |no )(?:io )?intend(?:o|evo)|ho detto (?:\\p{L}+ )?ma|lasci(?:a|amo) (?:perdere|stare)|(?:altro|un altro) errore|perché mi (?:hai|stai|chiedi|dici|parli)|perché (?:nn|non) (?:risponde|rispondi|funziona|va|mi)|come ti è venuto in mente|che c entra|cosa c entra|non mi (?:serve|interessa)|dov è (?:sta|questa|la) (?!mia)")],
  [1, /^(?:no no|no jarvis|non jarvis|di nuovo|ancora|scorrere no|duci la|riduci la tab riduci|ma non |eh ma non |ma io intendo|vabbè non|vabbè sul|si vabbè|sì vabbè)(?!\p{L})/u],
];
/// Come ha preso l'ultima risposta di JARVIS: da -2 a +2, 0 se non si capisce o non parla di lui. `prima`: la frase sua di prima (se la rifà uguale, JARVIS non l'ha servito)
function dopaReazione(frase: string, prima = ""): number {
  const f = dopaPiano(frase), p = dopaPiano(prima); if (!f || DOPA_NIENTE.test(f)) return 0;
  const su = Math.max(0, ...DOPA_SU.filter(([, r]) => r.test(f)).map(([v]) => v)), giu = Math.max(0, ...DOPA_GIU.filter(([, r]) => r.test(f)).map(([v]) => v));
  if (su && giu) return su > giu ? 1 : giu > su ? -1 : 0;   // «perfetto, però non mi dire di…»: a metà
  if (su || giu) return su || -giu;
  // rifà la stessa domanda subito dopo: la risposta non bastava
  const A = new Set(f.split(" ").filter((w) => w.length > 3)), B = p.split(" ").filter((w) => w.length > 3);
  return !/\[/.test(frase) && A.size >= 3 && B.length >= 3 && B.filter((w) => A.has(w)).length / Math.max(A.size, new Set(B).size) >= .8 ? -1 : 0;
}
/// JARVIS la correzione la riconosce dalle parole forti, ma il signore le usa per tutto: un'imprecazione sul freddo e «un lavoro della madonna» diventavano «ti sta correggendo o è deluso: calmo, poche parole»,
/// la riga più vicina alla frase (28 dic: nelle 295 frasi vere 10 volte, 6 sbagliate; e 15 correzioni vere non le vedeva). Con la dopamina accesa decide una lettura sola, la stessa da cui JARVIS impara
const DOPA_ENFASI = /che cazzo|porco dio|madonna|sbagli(?:ano|amo|o)(?!\p{L})/giu;
function dopaCorregge(frase: string, prima = ""): boolean {
  const r = dopaReazione(frase, prima); if (r < 0 || modoDi(frase, prima).includes("correzione")) return true;
  return r === 0 && !DOPA_NIENTE.test(dopaPiano(frase)) && ilSignoreCorregge(frase.replace(DOPA_ENFASI, " "));
}
/// Che cosa ha fatto JARVIS con quella risposta: più mosse insieme, se ce n'è più d'una
const DOPA_MOSSE: [string, (t: string, n: number) => boolean][] = [
  ["domanda", (t) => /\?["»”)\s]*$/.test(t)],
  ["consiglio", (t) => /(?<!\p{L})(?:le conviene|le consiglio|dovrebbe|le farebbe bene|(?:è )?meglio (?:se|che|non)|si (?:riposi|copra|conceda|fermi|prenda|sbrighi|stacchi)|(?<!(?:mi|si|lo|la|ne|che|se|ora|chi|dove|come|quando|quanto|purché|sia) )(?:vada|faccia(?! (?:pure|vedere|tutt))|beva|mangi|dorma|provi|eviti|tenga|lasci|stacchi|cominci|parta|torni|chiuda|stia))(?!\p{L})/iu.test(t)],
  ["battuta", (t) => /\[(?:[a-z]+ )*(?:amused|playful|laughs|chuckles|teasing|sarcastic|mischievous|proud)(?: [a-z]+)*\]/i.test(t)],
  ["parere", (t) => /(?<!\p{L})(?:secondo me|per me(?=,| è| sono| va| ha)|io (?:direi|farei|sceglierei|punterei|preferisco)|mi (?:piace|convince|sembra)|la mia (?:idea|preferita)|punterei|preferisco)(?!\p{L})/iu.test(t)],
  ["corta", (_t, n) => n > 0 && n <= 9],
  ["lunga", (_t, n) => n >= 40],
];
function dopaMossa(testo: string): string[] {
  const t = String(testo ?? "").trim(), n = t.replace(/\[[^\]]*\]/g, " ").split(/\s+/).filter((w) => /\p{L}/u.test(w)).length;
  return n ? DOPA_MOSSE.filter(([, e]) => e(t, n)).map(([m]) => m) : [];
}
/// I momenti, pochi: con poche reazioni al giorno più caselle vorrebbero dire non imparare mai
const dopaMomento = (vuole = "", sta = ""): string => /^(?:stanco|giù|teso|arrabbiato)$/.test(sta) ? "giu" : /^(?:allegro|carico)$/.test(sta) || vuole === "scherzo" || vuole === "carica" ? "su" : /^(?:dato|azione|lavoro)$/.test(vuole) ? "lavoro" : "chiacchiera";
/// Il punto di partenza, preso dalle sue correzioni scritte (27 dic): piccolo, perché devono poterlo cambiare le reazioni vere
const DOPA_PRIMA: Record<string, number> = { "consiglio|giu": -.5, "consiglio|chiacchiera": -.2, "battuta|su": .3, "battuta|chiacchiera": .15, "battuta|giu": -.2, "parere|chiacchiera": .2, "parere|su": .15, "lunga|giu": -.2, "domanda|giu": -.1 };
/// Quanto vale ogni mossa in ogni momento, rifacendo la strada dall'inizio: niente da tenere aggiornato, e al passato si vede com'era.
/// Quello che si è imparato sbiadisce verso il punto di partenza (metà in 45 giorni): i gusti cambiano.
function dopaValori(righe: DopaRiga[], adesso: number): Record<string, { v: number; n: number }> {
  const W: Record<string, { v: number; n: number; t: number }> = {};
  const di = (k: string, t: number) => { const w = W[k] ??= { v: DOPA_PRIMA[k] ?? 0, n: 0, t }; const f = .5 ** (Math.max(0, t - w.t) / (DOPA.metaGiorni * 86400_000)), z = DOPA_PRIMA[k] ?? 0; w.v = z + (w.v - z) * f; w.n *= f; w.t = t; return w; };
  for (const r of [...righe].sort((a, b) => a.quando - b.quando)) {
    const K = r.mosse.map((m) => di(`${m}|${r.momento}`, r.quando)); if (!K.length || !r.premio) continue;
    const premio = Math.max(-1, Math.min(1, r.premio / 2)), sorpresa = premio - Math.max(-1, Math.min(1, K.reduce((s, w) => s + w.v, 0)));
    for (const w of K) { w.n++; w.v += Math.max(DOPA.passoMin, DOPA.passo / (w.n + DOPA.partenza)) * sorpresa * (sorpresa < 0 ? DOPA.peggio : 1) / Math.sqrt(K.length); }
  }
  return Object.fromEntries(Object.keys(W).map((k) => { const w = di(k, adesso); return [k, { v: w.v, n: w.n }]; }));
}
const DOPA_DICE: Record<string, [string, string]> = {   // [gli piace, non gli piace]
  domanda: ["gli piace se chiudi con una domanda", "niente domanda in fondo"], consiglio: ["i consigli li prende bene", "niente consigli"], battuta: ["le battute gli vanno", "niente battute"],
  parere: ["di' la tua", "meno pareri"], corta: ["poche parole bastano", "due parole sole gli sembrano poche"], lunga: ["qui gli va anche una risposta lunga", "più corto"],
};
/// Due reazioni storte di fila contano da subito, prima di ogni statistica: si va corti e dritti
const dopaStorte = (ultime: DopaRiga[], adesso: number) => { const u = ultime.filter((r) => adesso - r.quando < 20 * 60_000 && r.premio).slice(-2); return u.length === 2 && u.every((r) => r.premio < 0); };
/// La riga per il momento di adesso: al massimo due cose, solo se le prove bastano
function dopaRiga(righe: DopaRiga[], momento: string, adesso: number): string {
  if (dopaStorte(righe, adesso)) return "le ultime due risposte non gli sono andate bene: dritto al punto, corto, niente battute, niente scuse";
  const V = dopaValori(righe, adesso);
  return Object.entries(V).filter(([k, w]) => k.endsWith(`|${momento}`) && w.n >= DOPA.prove && Math.abs(w.v) >= DOPA.soglia).sort((a, b) => Math.abs(b[1].v) - Math.abs(a[1].v)).slice(0, DOPA.righe)
    .map(([k, w]) => DOPA_DICE[k.split("|")[0]]?.[w.v > 0 ? 0 : 1]).filter(Boolean).join(", ");
}
// ═══════════════ fine dell'organo 16 ═══════════════
