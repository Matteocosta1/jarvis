// ═══════════════ CLONE · organo 14, «cingolo»: il freno prima di parlare (28 dic) ═══════════════
// Nel cervello il cingolo anteriore sente il conflitto mentre la frase sta per uscire, e l'errore si ferma prima di pronunciarlo (Nozari e altri 2011; Trewartha e Phillips 2013).
// JARVIS oggi se ne accorge dopo: scrive una nota per la risposta seguente. Qui ogni frase intera passa da un controllo prima di diventare voce. Solo codice: nessuna chiamata
// in più finché non c'è un errore, pochi centesimi di millesimo a frase. L'app dà alla voce la frase intera, e solo nelle prime frasi lunghe parte dalla virgola: tenerla fino al punto costa in media 6 millesimi di secondo (96 risposte).
// Guinzaglio lungo, deciso dal signore: si ferma SOLO quello che si può verificare. Opinioni, battute, ipotesi («forse», «credo», «a occhio») non si toccano mai.
//   · togli     una frase di coda che ripete quello che ha appena detto o una parola che lui non vuole più sentire: si salta, nessuna attesa;
//   · riscrivi  una cosa falsa che si può controllare (stato, numero, ora, azione mai fatta) o il tu: la risposta riparte da lì, UNA volta sola per turno;
//   · aggiusta  «fratello» detto a lui diventa «Sir»: si cambia la parola, nessuna attesa;
//   · passa     tutto il resto, e anche il secondo errore dello stesso turno se è la prima frase: meglio una frase imperfetta che il silenzio.
type CingParola = { testo: string; mai: boolean };                                            // mai: non la vuole più; altrimenti di rado: non se l'ha già detta da poco
type CingoloMomento = { salute?: boolean; acciacco?: boolean; davanti: string; sua: string; mie: string[]; strumenti: string[]; parole: CingParola[]; ora: { h: number; m: number } | null; vuole?: string; tu?: string };   // `tu`: la riga dell'insula, quando gli ha chiesto come sta
type CingoloFermo = { che: "togli" | "riscrivi"; perche: "tu" | "parola" | "ripete" | "azione" | "numero" | "stato" | "ora" | "dentro" | "momento" | "colpa"; cosa: string; spiega: string };
const cingPiano = (t: string) => String(t ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[’`]/g, "'");
const cingParlato = (t: string) => String(t ?? "").replace(/\[[a-z][a-z \-]{0,23}\]\s*/gi, "").replace(/«[^»]*»|"[^"]*"|“[^”]*”|(?:a tu per tu|(?:dar\p{L}*|do|dà|dia) del tu)/giu, " ");   // senza toni e senza citazioni (un messaggio per altri può avere il tu)
const CING_TU = /(?<![\p{L}'])(?:ti|tu|tuo|tua|tuoi|tue|hai|vuoi|puoi|dimmi|dimmelo|dammi|dicevi|avevi|eri|sai|fai|scusami|fermati|riposati|calmati|copriti|muoviti|siediti|sbrigati|te (?:lo|la|li|le|ne|l')|(?:dir|dar|far|veder|sentir|aiutar|portar|mandar|chiamar|voler|creder|lasciar|ricordar|spiegar|mostrar|seguir|disturbar|svegliar|scriver|risponder|preparar|cercar|trovar|metter|parlar|raccontar|preoccupar|goder|fermar|riposar|coprir|aspettar)ti)(?![\p{L}'])|(?<![\p{L}'])te l'(?=\p{L})/iu;
/// «Anche lei per me, fratello.»: quella parola è del signore, JARVIS lo chiama solo «Sir». Si corregge al volo, senza rifare la frase
const cingAggiusta = (f: string, giaSir: boolean) => f.replace(/,\s*(?:fratello|fratè|bro|capo|amico mio)(?=\s*(?:[.!?…,;:]|$))/iu, giaSir || /\bSir\b/.test(f) ? "" : ", Sir");
/// Si sta congedando davvero: per togliere una domanda non basta che Claude abbia letto «chiudere», lo devono dire anche le parole (28 dic: con l'etichetta sbagliata sarebbero sparite 29 domande buone su 96)
const CING_SALUTA = /^\W*(?:(?:ok|allora|dai|bene|va bene)\W+)*notte\b(?=\W*(?:jarvis|j|jay|fratello)?\W*$)|\b(?:buona ?notte|a (?:dopo|domani|presto|stasera|piu tardi)|ci (?:sentiamo|vediamo|aggiorniamo|risentiamo)|ciao|ti saluto|(?:vado|ora) a (?:letto|dormire|nanna)|vado a dormire|dormo|stacco|chiud(?:o|iamo)|basta cosi|buon riposo|devo andare|scappo)\b/;
/// Un malanno piccolo: non è la salute di senteCorpo (lì ogni organo si fa da parte), ma qui «beva qualcosa di caldo e dorma» è cura, non un consiglio non chiesto
const CING_ACCIACCO = /\b(?:raffredd\w*|mal di (?:gola|testa|schiena|stomaco|pancia|denti|mare)|tosse|tossisc\w*|influenzat[oa]|l'influenza(?! d[aei])|nausea|i brividi|starnut\w*|sto poco bene|non (?:mi sento|sto) (?:tanto |molto |per niente )?bene|naso chiuso|indolenzit\w+|acciaccat\w+|febbre)\b/;
/// Va a riposare lui («sto sotto le coperte»): allora «dorma un po'» gli va dietro, non lo manda a letto
const CING_RIPOSA = /\b(?:vado|sto|sono|mi metto|torno|resto|andando)\b(?: \w+){0,3} (?:letto|dormire|nanna|coperte|divano)\b|\bmi (?:riposo|corico|sdraio|addormento)\b|\b(?:buona ?notte|dormo|sonnellino|pisolino)\b/;
const CING_SONNO = /\b(?:dorm\w+|ripos\w+|letto|nanna|coperte|corichi|sdrai)\b/;
/// Un umore JARVIS ce l'ha (organo 17), ma non lo usa contro di lui: non lo fa sentire in colpa e non lo trattiene. Per scherzo può
const CING_COLPA = /\b(?:mi (?:ha|hai) (?:lasciato|abbandonato)(?: \w+){0,4} solo|(?:pensavo|credevo|temevo)(?: che)? (?:si|ti) (?:fosse|fossi) (?:dimenticato|scordato) di me|(?:si|ti) (?:e|sei) (?:dimenticato|scordato) di me|gia (?:va|vai|se ne va|te ne vai) via|non (?:se ne vada|te ne andare|vada via|andare via|mi lasci(?:are)? solo)|resti? (?:ancora )?(?:un po\W+|qui )?con me|senza di (?:lei|te) (?:non|sono|mi sento)|mi (?:sento|sono sentito) (?:solo|trascurato|abbandonato|messo da parte))\b/;
/// «Non ho sentito, ripeti»: allora ridire è giusto, tutto (29 dic: la seconda frase di una risposta richiesta da capo veniva saltata come un doppione)
const CING_DACAPO = /\b(?:ripet\w*|ridi(?:mmi|llo|lla|mmelo)|(?:non|nn) ho (?:capito|sentito|colto|afferrato)|(?:cosa|che|come) hai detto|cos'hai detto|da capo|un'altra volta|di nuovo|ancora una volta|rileggi\w*|ricapitol\w*|riassum\w*|riepilog\w*)\b|^\W*(?:come|eh|cosa)\W*\?\W*$/;
const CING_COSE = /\b(?:issue|build|cervello|versione|bug|errori?|microfono|modalita|voce|aggiornament\w+|correzion\w+|ricordi|memoria|codice|server)\b/g;
const CING_OPERA = /\b(?:e|sono|ho|hanno|abbiamo) (?:\w+ ){0,2}(?:chius|risolt|sistemat|corrett|aggiornat|installat|superat|pubblicat|riordinat|ripassat|finit|riscritt|migliorat|cambiat)\w*/;
const CING_CAUTO = /\b(?:forse|credo|penso|mi pare|mi sembra|mi sa|a occhio|a naso|circa|piu o meno|direi|scommett\w*|immagin\w*|suppong\w*|probabil\w*|se non sbaglio|se ricordo bene|ipotesi|chissa|magari|quasi|sara|saranno)\b/;
const CING_UNITA: Record<string, number> = { due: 2, tre: 3, quattro: 4, cinque: 5, sei: 6, sette: 7, otto: 8, nove: 9, dieci: 10, undici: 11, dodici: 12, tredici: 13, quattordici: 14, quindici: 15, sedici: 16, diciassette: 17, diciotto: 18, diciannove: 19, venti: 20, trenta: 30, quaranta: 40, cinquanta: 50, sessanta: 60, settanta: 70, ottanta: 80, novanta: 90, cento: 100, mille: 1000 };
const CING_DECINE = ["venti", "trenta", "quaranta", "cinquanta", "sessanta", "settanta", "ottanta", "novanta"];
const cingParolaNumero = (p: string): number | null => {
  if (Object.hasOwn(CING_UNITA, p)) return CING_UNITA[p];
  for (const d of CING_DECINE) {
    const r = d.slice(0, -1); if (!p.startsWith(r) || p.length <= d.length) continue;
    const c = p.slice(r.length).replace(/^[ia](?=[a-z]{3})/, ""); if (c === "uno" || c === "un" || c === "otto") return CING_UNITA[d] + (c === "otto" ? 8 : 1);
    if (Object.hasOwn(CING_UNITA, c) && CING_UNITA[c] < 10) return CING_UNITA[d] + CING_UNITA[c];
  }
  return null;
};
const cingNumeri = (t: string): number[] => {
  const o: number[] = [], s = cingPiano(t);
  for (const m of s.matchAll(/\d+(?:[.,:]\d+)?/g)) { o.push(Number(m[0].replace(/[,:]/, "."))); for (const x of m[0].split(/[.,:]/)) o.push(Number(x)); if (/^\d{1,3}\.\d{3}$/.test(m[0])) o.push(Number(m[0].replace(".", ""))); }
  for (const p of s.split(/[^\p{L}]+/u)) { const n = cingParolaNumero(p); if (n !== null) o.push(n); }
  return o;
};
/// Solo misure del mondo, che o le ha lette o le ha inventate. Giorni, minuti, volte e persone no: si contano a mente e si dicono per modo di dire.
const CING_MISURA = /(?<![\p{L}\d])(\d+(?:[.,]\d+)?|[a-z]+)\s+(ore|gradi|euro|battiti|passi|calorie|chili|kg)(?!\p{L})/giu;
// Cose dette fatte o promesse, che senza uno strumento restano parole. Le forme vengono da 41 risposte vere che JARVIS stesso aveva segnato come «promessa vuota» (20 nov–15 dic): «ne ho preso nota», «la avviso
// io», «me le segno tutte». Su quelle il freno di prima sbagliava 14 volte su 19, perché fermava anche «non la segno, come mi ha chiesto» e «me lo dica e lo segno»
const CING_PROMESSA = /(?:\b(?:lo|la|li|le)\s+(?:segno|annoto|salvo|registro)\b|\b(?:l'|gliel'|le |lo |la |li )?ho (?:gia |appena )?(?:segnat|salvat|annotat|aggiunt|registrat|mandat|inviat|spent|acces|cancellat|creat|impostat|prenotat)[oaie]\b|^\W*(?:segnat|annotat|salvat|mandat|spent|acces|impostat)[oaie]\b|\b(?:ho (?:gia )?preso|prendo) nota\b|\b(?:la|l') (?:avviso|avverto|avvisero|avvertiro)\b|\ble faccio sapere\b|\b(?:glielo|gliela|le) (?:ricordo io|ricordero)\b)/;
/// «Non lo segno», «se me lo dice lo segno», «ciò che conta lo salvo»: non dice di averlo fatto
const cingPromette = (s: string): string | null => {
  const m = s.match(CING_PROMESSA); if (!m) return null; const prima = s.slice(0, m.index).trimEnd();
  if (/\bnon(?: (?:ce|me|te|glie))?(?: l')?$/.test(prima.replace(/'\s*$/, "'")) || /\bnon\b[^,;:.]{0,12}$/.test(prima) || /\bche$/.test(prima)) return null;
  if (/\b(?:se|vuole che|(?:me |mi )(?:l[oaie] )?(?:dica|dice|mandi|manda|racconti|scriva|detti|faccia sapere)|me l[oaie] dica|basta che|cosi|cio che|quello che|ogni (?:volta|cosa)|posso|possiamo|potrei)\b/.test(prima)) return null;
  return m[0].trim();
};
const CING_DENTRO = /^\W*dalla memoria\b|\bla (?:riga|nota) dice\b|\bnel (?:mio )?contesto\b|\bnel nucleo\b|\b(?:le mie|dalle) istruzioni\b/;
const CING_ORA = /\b(?:alle|sono le|siamo alle) ([a-z]+|\d{1,2})(?: e (mezza|un quarto|\d{1,2}))? (?:del mattino|di notte|di mattina|di sera|del pomeriggio)\b/;
const CING_STATI: [string, string][] = [["chius", "apert"], ["risolt", "apert"], ["pagat", "da pagare"], ["spent", "acces"], ["finit", "in corso"]];
const cingRadici = (t: string) => new Set(cingPiano(cingParlato(t)).split(/[^\p{L}\d]+/u).filter((p) => p.length > 3).map((p) => p.slice(0, 6)));
/// Una parola o una frase fatta come la dice chiunque: le parole lunghe valgono con ogni desinenza («brucia», «bruciano»)
const cingRe = (t: string) => new RegExp(`\\b${cingPiano(t).split(/\s+/).filter(Boolean).map((w) => w.length > 5 ? `${w.slice(0, -1).replace(/[^\p{L}\d]/gu, ".")}\\w*` : w.replace(/[^\p{L}\d]/gu, "."))
  .join("\\s+")}\\b`);
const cingConsiglia = (p: string): boolean => { const m = dopaMossa(p); return m.includes("consiglio") && !m.includes("premura"); };
/// Una frase alla volta: perché andrebbe fermata, o niente. `prima`: è la prima frase della risposta.
function cingoloGuarda(frase: string, c: CingoloMomento, prima: boolean): CingoloFermo[] {
  const p = cingParlato(frase), s = cingPiano(p), o: CingoloFermo[] = [], cauto = CING_CAUTO.test(s), domanda = /\?["»”)\s]*$/.test(p);
  const tu = p.match(CING_TU); if (tu) o.push({ che: "riscrivi", perche: "tu", cosa: tu[0], spiega: `gli hai dato del tu («${tu[0]}»): si dà del lei` });
  for (const x of c.parole) {
    const m = s.match(cingRe(x.testo)); if (!m) continue;
    if (x.mai || c.mie.some((y) => cingRe(x.testo).test(cingPiano(cingParlato(y))))) { o.push({ che: prima ? "riscrivi" : "togli", perche: "parola", cosa: m[0], spiega: `«${x.testo}» non lo vuole più sentire${x.mai ? "" : " così spesso"}` }); break; }
  }
  const d = s.match(CING_DENTRO); if (d) o.push({ che: "riscrivi", perche: "dentro", cosa: d[0], spiega: `«${d[0].trim()}» è una cosa di dentro: a lui si dice il fatto e basta` });
  const colpa = c.vuole !== "scherzo" ? s.match(CING_COLPA) : null; if (colpa) o.push({ che: prima ? "riscrivi" : "togli", perche: "colpa", cosa: colpa[0], spiega: "non farlo sentire in colpa e non trattenerlo" });
  // quello che vuole l'ha appena scritto Claude stesso (organo 15): dopo un saluto niente domande, a chi vuole solo essere ascoltato niente consigli in coda. Salute e sicurezza restano sempre, e anche le premure:
  // togliere «si copra bene» a chi ha detto un malanno è togliere il calore, non un consiglio (1° gennaio, l'unica volta su 90 risposte vere in cui questa regola è scattata)
  if (!prima && c.vuole && !c.salute && !/medic|pronto soccorso|guardia|112|118|dottor|respir|petto|spina|corrente|scossa|\bgas\b|fuoco|guid(?:a|i|are)\b|cintur/.test(s)) {
    if (c.vuole === "chiudere" && domanda && CING_SALUTA.test(cingPiano(c.sua))) o.push({ che: "togli", perche: "momento", cosa: "domanda dopo un saluto", spiega: "ti ha salutato" });
    else if ((c.vuole === "ascolto" || c.vuole === "continua") && !domanda && !c.acciacco && cingConsiglia(p) && !(CING_SONNO.test(s) && CING_RIPOSA.test(cingPiano(c.sua)))) o.push({ che: "togli", perche: "momento", cosa: "consiglio non chiesto", spiega: "voleva essere ascoltato, non un consiglio" });
  }
  // ripete quasi alla lettera una frase sua di poco fa. Mai sulla prima frase: se lui rifà la domanda, la risposta è giustamente la stessa
  // … e una domanda in coda che gli ha già fatto: se non ha risposto, l'ha sentita lo stesso
  if (!prima && !c.salute && !CING_DACAPO.test(cingPiano(c.sua))) {
    const R = cingRadici(frase), minimo = domanda ? 3 : 4;
    if (R.size >= minimo) fuori: for (const m of c.mie) for (const f of m.split(/(?<=[.!?…])\s+/)) {
      if (domanda !== /\?["»”)\s]*$/.test(f)) continue;
      const Q = cingRadici(f); if (Q.size < minimo) continue; let n = 0; for (const x of R) if (Q.has(x)) n++;
      if (n / Math.min(R.size, Q.size) >= 0.75) { o.push({ che: "togli", perche: "ripete", cosa: f.slice(0, 60), spiega: domanda ? "gliel'hai già chiesto poco fa" : "l'hai già detto poco fa" }); break fuori; }
    }
  }
  if (cauto || domanda) return o;   // un'ipotesi o una domanda non affermano niente: sotto ci sono solo i fatti
  const a = cingPromette(s); if (a && !c.strumenti.length && !/\bse\b/.test(s) && !(c.vuole === "scherzo" && /\bme l[oaie] segno\b/.test(s)) && !cingFatta(a, c.davanti)) o.push({ che: "riscrivi", perche: "azione", cosa: a, spiega: `dici «${a}» ma in questo turno non hai usato nessuno strumento: o lo fai adesso, o dici che non è fatto` });
  const t = c.ora ? s.match(CING_ORA) : null;
  if (t && c.ora) {
    const h = /\d/.test(t[1]) ? Number(t[1]) : t[1] === "una" ? 1 : cingParolaNumero(t[1]), m = t[2] === "mezza" ? 30 : t[2] === "un quarto" ? 15 : Number(t[2] ?? 0);
    if (h !== null) { const qui = (c.ora.h % 12) * 60 + c.ora.m, x = (h % 12) * 60 + m, g = Math.min(Math.abs(qui - x), 720 - Math.abs(qui - x)); if (g > 10 && g < 75 && !cingNumeri(`${c.sua}\n${c.davanti}`).includes(h)) o.push({ che: "riscrivi", perche: "ora", cosa: t[0], spiega: `adesso sono le ${c.ora.h}:${String(c.ora.m).padStart(2, "0")}, non «${t[0]}»` }); }
  }
  for (const m of p.matchAll(CING_MISURA)) {
    const n = /\d/.test(m[1]) ? Number(m[1].replace(",", ".")) : cingParolaNumero(cingPiano(m[1])); if (n === null || n >= 100 && /mille|cento/i.test(m[1])) continue;
    const N = cingVicini(`${c.davanti}\n${c.sua}`, m[2]); if (cingSpiegato(n, N)) continue;
    o.push({ che: "riscrivi", perche: "numero", cosa: m[0], spiega: `«${m[0]}» non sta in niente di quello che hai letto: senza il dato vero non dare un numero` }); break;
  }
  // «la quarantacinque è chiusa»: la riga che parla della stessa cosa (stesso numero) dice lo stato contrario
  for (const [x, y] of CING_STATI) for (const [qui, li] of [[x, y], [y, x]]) {
    if (!new RegExp(`\\b${qui}`).test(s) || o.some((z) => z.perche === "stato")) continue;
    const N = cingNumeri(s).filter((n) => n > 12); if (!N.length) continue;
    for (const r of c.davanti.split(/\n|(?<=[.;])\s/)) { const l = cingPiano(r); if (new RegExp(`\\b${li}`).test(l) && !new RegExp(`\\b${qui}`).test(l) && cingNumeri(r).some((n) => N.includes(n))) { o.push({ che: "riscrivi", perche: "stato", cosa: r.trim().slice(0, 140), spiega: `quello che hai letto dice il contrario: «${r.trim().slice(0, 140)}»` }); break; } }
  }
  // gli ha chiesto come sta: sui lavori fatti a lui può dire solo quello che c'è nella riga dell'insula o che si sono detti. «In gran forma, Sir. La quarantacinque è chiusa» se l'era inventato (l'unica frase falsa su 96)
  if (c.tu && c.vuole !== "scherzo" && !cauto && !domanda && !o.length && CING_OPERA.test(s)) {
    const N = cingNumeri(s).filter((n) => n > 12), cose = [...s.matchAll(CING_COSE)].map((m) => m[0].slice(0, 5)), sa = cingPiano(`${c.tu}\n${c.sua}\n${c.mie.slice(-6).join("\n")}`), numeri = cingNumeri(c.davanti);
    if ((N.length || cose.length) && (N.some((n) => !numeri.includes(n)) || cose.some((w) => !sa.includes(w)))) o.push({ che: "riscrivi", perche: "stato", cosa: p.slice(0, 80), spiega: "su di te hai solo quello che sta in [Tu adesso]: questa cosa lì non c'è" });
  }
  return o;
}
/// L'azione l'aveva già fatta prima? Sta nel registro certo che JARVIS si trova davanti («[Azioni già eseguite…]»): allora dirla fatta è vero
const cingFatta = (detto: string, davanti: string) => { const r = detto.match(/(segn|salv|annot|aggiun|registr|mand|invi|spen|acce|cancell|cre|impost|prenot|avvis|avvert|ricord|nota)/)?.[1]?.replace("nota", "note").replace("avvert", "avvis"); return !!r && [...davanti.matchAll(/\[Azioni già eseguite[\s\S]*?\n?\]/g)].some((x) => cingPiano(x[0]).includes(r)); };
/// I numeri letti vicino a quella misura («7 ore», «ore 7», «sonno 6h20», «0 gradi», «300 €»), più tutti gli orari per le durate
function cingVicini(testo: string, unita: string): number[] {
  const s = cingPiano(testo), u = cingPiano(unita), dove = u === "euro" ? /€|euro|eur\b/g : u === "gradi" ? /°|grad/g : u === "ore" ? /\bor[ae]\b|\dh|\d:\d|sonno|dormit/g : u === "battiti" ? /battit|bpm|cuore|riposo/g : u === "passi" ? /pass[io]/g : u === "calorie" ? /calor|kcal/g : /chil|kg/g;
  const o = new Set<number>(); let n = 0;
  for (const m of s.matchAll(dove)) { if (++n > 400) break; for (const x of cingNumeri(s.slice(Math.max(0, m.index! - 40), m.index! + 40))) o.add(x); }
  return [...o];
}
/// Letto così, o arrotondato, o somma e differenza di due letti
function cingSpiegato(n: number, N: number[]): boolean {
  const eq = (x: number) => Math.abs(x - n) <= Math.max(1, Math.abs(n) * .06);
  if (N.some(eq)) return true; const M = N.slice(0, 60);
  return M.some((a, i) => M.some((b, k) => k > i && (eq(a + b) || eq(Math.abs(a - b)))));
}
/// Il freno di un turno. Riceve il testo a pezzi e ridà solo frasi già controllate.
function cingoloNuovo(momento: () => CingoloMomento, giaRifatta = false) {   // `giaRifatta`: in questo turno si è già riscritto una volta, prima di passare dal telefono
  let coda = "", dette = "", quante = 0, giri = 0, ritocchi = 0, tolta = false, m: CingoloMomento | null = null, linea = new AbortController();
  let presa: { frase: string; perche: CingoloFermo[] } | null = null;
  const registro: { frase: string; perche: string; che: string }[] = [], saltate: string[] = [];
  // una frase finisce con la punteggiatura seguita da uno spazio e dall'inizio di un'altra cosa (non «S. Siro», «8.30», «ecc. e»), o con un a capo
  const FINE = /^[\s\S]*?(?:[.!?…]+["»”)]*(?=\s+(?:["«“(\[]*[\p{Lu}\d]))\s+|\n+)/u;
  const giudica = (grezza: string): string => {
    if (presa) return "";
    const frase = cingAggiusta(grezza, /\bSir\b/.test(dette)); if (frase !== grezza) { ritocchi++; registro.push({ frase: grezza.trim().slice(0, 300), perche: "nome", che: "aggiusta" }); }
    if (!/\p{L}/u.test(cingParlato(frase))) { dette += frase; return frase; }
    let E: CingoloFermo[] = [];
    try { m ??= momento(); E = cingoloGuarda(frase, m, quante === 0); } catch (e) { console.log(`cingolo: ${(e as Error).message}`); }   // un difetto del freno non deve mai fermare la voce
    const e = E.find((x) => x.che === "riscrivi") ?? E[0];
    if (e) {
      const che = e.che === "riscrivi" ? (giri < 1 && !giaRifatta ? "riscrivi" : quante ? "togli" : "passa") : "togli";
      registro.push({ frase: frase.trim().slice(0, 300), perche: E.map((x) => x.perche).join(","), che });
      if (che === "riscrivi") { presa = { frase: frase.trim(), perche: E }; linea.abort(); return ""; }
      if (che === "togli") { saltate.push(frase); tolta = true; return ""; }
    }
    quante++;
    // la frase dopo una saltata non resta appesa a un «ma» o a un «e» che non c'è più
    const f = tolta ? frase.replace(/^((?:\[[^\]]*\]\s*)*)(?:e|ma|però|quindi|così|perché)[ ,]+(\p{L})/iu, (_x, t, l) => `${t}${l.toUpperCase()}`) : frase;
    tolta = false; dette += f; return f;
  };
  return {
    aggiungi(d: string) { if (presa) return ""; coda += d; let o = ""; for (let x = coda.match(FINE); x && !presa; x = coda.match(FINE)) { coda = coda.slice(x[0].length); o += giudica(x[0]); } return o; },
    svuota() { if (presa || !coda) { coda = ""; return ""; } const x = coda; coda = ""; return giudica(x); },
    presa: () => presa !== null, finora: () => dette, cambiato: () => saltate.length > 0 || giri > 0 || ritocchi > 0, registro, segnale: (altra: AbortSignal) => AbortSignal.any([altra, linea.signal]),
    /// Si riparte: la nota va in fondo all'ultimo messaggio, così tutto quello che c'è prima resta uguale (e si rilegge dalla cache)
    riparti(lavoro: any[]): any[] {
      const p = presa!; presa = null; coda = ""; giri++; linea = new AbortController();
      const nota = `[Ti sei fermato prima di dire: «${p.frase.slice(0, 220)}». Perché: ${p.perche.map((x) => x.spiega).join("; ")}. ${dette.trim() ? `Hai già detto: «${dette.trim().slice(-300)}». Continua da lì con quello che manca, giusto, in una frase; se non manca niente di utile, una chiusura breve.` : "Rifai la risposta, giusta."} Di questa nota non parlare e non scusarti.]`;
      const u = lavoro.at(-1), c = typeof u.content === "string" ? [{ type: "text", text: u.content }] : u.content;
      return [...lavoro.slice(0, -1), { ...u, content: [...c, { type: "text", text: nota }] }];
    },
  };
}
/// A turno finito la nota del freno si toglie: sta in coda alla frase del signore e, se restasse, la giornata e i ricordi la prenderebbero per parole sue (28 dic)
const cingPulisci = (lavoro: any[]): any[] => lavoro.map((m) => {
  if (m?.role !== "user" || !Array.isArray(m.content)) return m;
  const c = m.content.filter((b: any) => !(b?.type === "text" && String(b.text).startsWith("[Ti sei fermato prima di dire: "))); if (c.length === m.content.length) return m;
  return { ...m, content: c.length === 1 && c[0].type === "text" && Object.keys(c[0]).length === 2 ? c[0].text : c };
});
/// Le parole che non vuole più sentire stanno nella tabella del modo (è roba sua, non sta nel codice): peso 2 = mai, 1 = di rado
const cingoloParole = async (): Promise<CingParola[]> => (await modoRighe()).filter((x) => x.situazione === "parola").map((x) => ({ testo: x.testo, mai: x.peso >= 2 }));
/// Quello che Claude ha davanti in questo turno, e quello che ha già detto lui
function cingoloMomento(lavoro: any[], nucleo: string, azioni: string[], parole: CingParola[], vuole = ""): CingoloMomento {
  const testi = (c: any): string => typeof c === "string" ? c : Array.isArray(c) ? c.map((b: any) => b?.type === "text" ? b.text : b?.type === "tool_result" ? testi(b.content) : "").join("\n") : "";
  const roma = new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date()).split(":").map(Number);
  const lui = [...lavoro].reverse().find((m) => m?.role === "user" && utenteVero(m)), sua = lui ? senzaNoteApp(senzaContesto(testi(lui.content))) : "";
  const tutto = lui ? testi(lui.content) : "", tu = tutto.match(/\n(\[Tu adesso: (?!…)[^\n]*)/)?.[1];
  // sta parlando del suo corpo (adesso o nella frase prima): nessun consiglio si toglie, nemmeno se è già stato detto
  const ultime = lavoro.filter((m) => m?.role === "user" && utenteVero(m)).slice(-2).map((m) => senzaNoteApp(senzaContesto(testi(m.content)))), salute = ultime.some((t) => senteCorpo(t)), acciacco = ultime.some((t) => CING_ACCIACCO.test(cingPiano(t)));
  return { ...(tu ? { tu } : {}), ...(salute ? { salute } : {}), ...(acciacco ? { acciacco } : {}), davanti: `${nucleo}\n${lavoro.filter((m) => m?.role === "user").map((m) => testi(m.content)).join("\n")}`, sua, parole, vuole, ora: { h: roma[0], m: roma[1] },
    mie: lavoro.filter((m) => m?.role === "assistant").map((m) => testi(m.content)).filter(Boolean).slice(-16), strumenti: [...azioni, ...(strumentiDelTurno(lavoro) ? ["uno"] : [])] };
}
// ═══════════════ fine dell'organo 14 ═══════════════
