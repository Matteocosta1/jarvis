// ═══════════════ CLONE · organo 12, «svelto»: quanto pensare prima di parlare ═══════════════
// Il signore, 27 dic: «in base alla domanda, scegli il modello che risponde più velocemente».
// Misure su JARVIS (7–19 dic, 226 risposte intere; stima dai token d'uscita): Sonnet 5.5 è già il più pronto. A rallentarlo è il
// ragionamento prima della prima parola: c'è in una risposta su sette e costa circa 2 s. Haiku parte uguale (tabella di Anthropic: 0,50 s contro 0,44 a 17 mila token, 0,76
// contro 0,74 a 100 mila) e senza ragionare sbaglia di più, quindi non è una strada. Sonnet 5.5 è l'unico che accetta «between_tools»:
// niente ragionamento prima di parlare, resta quello fra uno strumento e l'altro. Il modello, la voce e le regole non cambiano.
// Opus resta come in JARVIS, solo quando il signore chiede di ragionare. Spento di base.
const SVELTO_MODELLO = "claude-sonnet-5-5";
const sveltoPiano = (t: string) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[’`]/g, "'").toLowerCase();
/// Le domande che un momento per pensare lo meritano: conti, date da calcolare, scelte, riassunti, opinioni, più cose in una volta.
const SVELTO_PENSA: [string, RegExp][] = [
  ["conti", /\b(?:quanto (?:fa|fanno|viene|vengono|verrebbe|spend\w*|guadagn\w*|risparmi\w*|mi (?:costa|resta|rimane)|ci (?:costa|resta|rimane))|percentual\w*|per cento|diviso|moltiplic\w*|sottra\w*|la somma|sconto|scontat\w*|in totale|a testa|la media|al netto|al lordo|convert\w*)\b|\d\s*(?:per|x|\+|diviso)\s*\d|\d\s*%/],   // non «14:30» né «10-12»: sono orari
  ["date", /\b(?:quant[ie] (?:giorn[io]|ore|settiman[ae]|mes[ie]|ann[io]) (?:mancan\w*|manca|son[o]?|e|fa|passan\w*|ci|ho|abbiamo|hai)|quanto manca|quanto tempo (?:manca|e|ci|fa|passa)|(?:tra|fra) quant[oiae]|che giorno (?:cad\w*|era|sara|viene))\b/],
  ["scelta", /\b(?:conviene|converrebbe|pro e contro|differenz[ae] (?:tra|fra)|(?:cos'e|cosa|che cosa|quale|qual e|chi|cosa sarebbe) (?:il |la )?(?:meglio|migliore)|meglio .{2,60}\bo\b|al posto mio|cosa sceglier\w*|quale scegli\w*|mi consigli|consigliami)\b/],
  ["opinione", /\b(?:secondo te|che ne pensi|cosa ne pensi|che ne dici|come la vedi|cosa ne dici|dimmi la verita|sii sincero|ho sbagliato|faccio bene|ho fatto bene)\b/],
  ["riassunto", /\b(?:riassum\w*|riassunto|riepilog\w*|ricapitol\w*|(?:fammi|facciamo|fai) il punto|a che punto (?:siamo|sono|e)|spiega\w*|organizza(?:mi|re|iamo)?|pianific\w*|metti in ordine|traduc\w*|tradurre)\b/],
];
/// Il motivo per cui la domanda va ragionata, o "" se si può rispondere subito. `botta`: quello che JARVIS gli ha appena chiesto.
function sveltoPensa(frase: string): string {
  const t = sveltoPiano(frase);
  for (const [nome, r] of SVELTO_PENSA) if (r.test(t)) return nome;
  if (t.split(/\s+/).filter(Boolean).length > 60 || (t.match(/\?/g) ?? []).length > 2) return "lunga";   // racconti lunghi o tre domande insieme: meglio non perderne un pezzo
  return "";
}
// ═══════════════ fine dell'organo 12 ═══════════════
