// ═══════════════ ORGANO 2 · IL TEMPO (prima versione, 25 dic 2026) ═══════════════
// Ricordare è tornare a un momento: chi ricorda riattiva il contesto di allora, e con lui tornano le cose vicine nel tempo (Temporal Context Model,
// Howard e Kahana). JARVIS capisce «ieri» e «martedì», ma non «il 3 dicembre», «la settimana scorsa», «a fine novembre»: il suo strumento cerca solo
// «gli ultimi N giorni» e torna le sei conversazioni più recenti. Qui le parole del tempo diventano una finestra esatta, calcolata dal codice.
// · una data futura vicina è un programma, non un ricordo: nessuna finestra; una data più avanti di due mesi è dell'anno scorso;
// · «ogni lunedì», «il lunedì» sono abitudini: nessuna finestra;
// · finestra larga (settimana, mese): una riga per conversazione, la più rappresentativa, in ordine di tempo.
type TempoFinestra = { da: Date; a: Date; larga: boolean; come: string };
const TEMPO_MESI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
const TEMPO_MESE = "(gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre|gen|feb|mar|apr|mag|giu|lug|ago|sett?|ott|nov|dic)";
const TEMPO_NUMERI: Record<string, number> = { un: 1, uno: 1, una: 1, due: 2, tre: 3, quattro: 4, cinque: 5, sei: 6, sette: 7, otto: 8, nove: 9, dieci: 10, dodici: 12, quindici: 15, venti: 20 };
const TEMPO_GIORNO = "(luned[iì]|marted[iì]|mercoled[iì]|gioved[iì]|venerd[iì]|sabato|domenica)";
const _ggRoma = (d: Date) => Object.fromEntries(new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/Rome", year: "numeric", month: "2-digit", day: "2-digit", weekday: "short" }).formatToParts(d).map((x) => [x.type, x.value]));
/// Mezzanotte di Roma di un giorno del calendario (il giorno può uscire dal mese: 0, 32…).
const tempoGiorno = (anno: number, mese0: number, giorno: number) => bancoMezzanotte(new Date(Date.UTC(anno, mese0, giorno, 11)));
/// Le ore di una parte della giornata, a partire dalla sua mezzanotte.
function tempoParte(f: string, da: Date, a: Date): { da: Date; a: Date } {
  const h = (d: Date, n: number) => new Date(d.getTime() + n * 3_600_000);
  if (/\b(mattin[ao]|mattinata)\b/.test(f)) return { da: h(da, 5), a: h(da, 13) };
  if (/\bpomeriggio\b/.test(f)) return { da: h(da, 13), a: h(da, 19) };
  if (/\b(sera|serata)\b/.test(f)) return { da: h(da, 17), a: h(a, 3) };
  if (/\bnott[ei]|nottata\b/.test(f)) return { da: h(da, -3), a: h(a, 7) };
  return { da, a };
}
/// Il verbo parla di qualcosa di già successo: «ho fatto», «è stato», «parlavamo», «dicevi».
function tempoVerboPassato(f: string): boolean {
  return /(?<!\p{L})(ho|hai|ha|abbiamo|avete|hanno|sono|sei|è|siamo|siete|c'è|avevo|avevi|aveva|avevamo|ero|era|eri|eravamo)(?: (?:già|mai|anche|poi|ti|mi|ci|si|lo|la))* (?:\p{L}{2,}(?:at|ut|it)[oaie]|(?:fatt|dett|pres|mess|vist|scritt|lett|chiest|rimast|success|stat|venut)[oaie])(?!\p{L})/u.test(f)
    || /(?<!\p{L})\p{L}{2,}(?:avo|avi|ava|avamo|avano|evo|evi|eva|evamo|evano|ivo|ivi|iva|ivamo|ivano)(?!\p{L})/u.test(f) || /(?<!\p{L})(scors[oaie]|passat[oa]|fa)(?!\p{L})/u.test(f);
}
function tempoFinestra(frase: string, q: Date): TempoFinestra | null {
  const f = ` ${frase.toLowerCase().normalize("NFC").replace(/[’‘]/g, "'").replace(/\s+/g, " ")} `;
  const p = _ggRoma(q), anno = Number(p.year), mese = Number(p.month) - 1, giorno = Number(p.day), oggi = bancoMezzanotte(q);
  const prima = (n: number) => tempoGiorno(anno, mese, giorno - n), dow = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(p.weekday), lun = (dow + 6) % 7;   // giorni passati da lunedì
  const fino = (d: Date) => (d.getTime() > q.getTime() ? q : d);
  const fatto = (da: Date, a: Date, larga: boolean, come: string): TempoFinestra | null => da.getTime() >= q.getTime() ? null : { da, a: fino(a), larga, come };
  const quale = (t: string) => TEMPO_MESI.findIndex((m) => m.startsWith(t.slice(0, 3)));
  /// l'anno di un giorno detto senza anno: quello passato più vicino. Se cade nei prossimi due mesi è un programma (null), a meno che il verbo sia al passato
  const passato = tempoVerboPassato(f), vicino = (d: Date) => d.getTime() > q.getTime() && d.getTime() - q.getTime() < 61 * 86_400_000;
  const annoDi = (m: number, g: number): number | null => {
    if (tempoGiorno(anno, m, g).getTime() <= q.getTime()) return !passato && vicino(tempoGiorno(anno + 1, m, g)) ? null : anno;
    return vicino(tempoGiorno(anno, m, g)) ? null : anno - 1; };
  let m: RegExpMatchArray | null;
  // 1) da un giorno a un altro: «dal 3 al 7 dicembre», «tra il 28 novembre e il 3 dicembre»
  if ((m = f.match(new RegExp(`\\b(?:dal|tra il|fra il|tra l'|dall')\\s?(\\d{1,2})(?: ${TEMPO_MESE})? (?:al|e il|all'|e l')\\s?(\\d{1,2}) ${TEMPO_MESE}\\b`)))) {
    const m2 = quale(m[4]), m1 = m[2] ? quale(m[2]) : m2, a2 = annoDi(m2, Number(m[3])) ?? anno, a1 = m1 > m2 ? a2 - 1 : a2;
    return fatto(tempoGiorno(a1, m1, Number(m[1])), tempoGiorno(a2, m2, Number(m[3]) + 1), true, "da–a");
  }
  // 2) la settimana di un giorno: «la settimana del 5 dicembre»
  if ((m = f.match(new RegExp(`\\bsettimana (?:del|dell')\\s?(\\d{1,2}) ${TEMPO_MESE}\\b`)))) {
    const mm = quale(m[2]), aa = annoDi(mm, Number(m[1])); if (aa === null) return null;
    const g = tempoGiorno(aa, mm, Number(m[1])), d = (["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(_ggRoma(new Date(g.getTime() + 12 * 3_600_000)).weekday) + 6) % 7;
    return fatto(tempoGiorno(aa, mm, Number(m[1]) - d), tempoGiorno(aa, mm, Number(m[1]) - d + 7), true, "settimana del giorno");
  }
  // 3) un giorno preciso: «il 3 dicembre», «sabato 28 nov», «il primo dicembre 2025», «6/12»
  if ((m = f.match(new RegExp(`\\b(\\d{1,2}|primo)°? (?:di )?${TEMPO_MESE}\\b(?: (?:del )?(20\\d\\d))?`))) || (m = f.match(/\b(?:il|del|al|dal|giorno|era il) (\d{1,2})\/(\d{1,2})(?:\/(\d{2,4}))?\b/))) {
    const g = m[1] === "primo" ? 1 : Number(m[1]), mm = /^\d/.test(m[2]) ? Number(m[2]) - 1 : quale(m[2]);
    if (g >= 1 && g <= 31 && mm >= 0 && mm <= 11) {
      const aa = m[3] ? (Number(m[3]) < 100 ? 2000 + Number(m[3]) : Number(m[3])) : annoDi(mm, g); if (aa === null) return null;
      const x = tempoParte(f, tempoGiorno(aa, mm, g), tempoGiorno(aa, mm, g + 1)); return fatto(x.da, x.a, false, "giorno");
    }
  }
  if ((m = f.match(/\b(?:il|del) giorno (\d{1,2})\b|\bil (\d{1,2}) scorso\b/))) {   // senza mese: l'ultimo passato
    const g = Number(m[1] ?? m[2]); for (let k = 0; k < 3; k++) { const d = tempoGiorno(anno, mese - k, g); if (g >= 1 && g <= 31 && d.getTime() <= q.getTime() && Number(_ggRoma(new Date(d.getTime() + 12 * 3_600_000)).day) === g) { const x = tempoParte(f, d, tempoGiorno(anno, mese - k, g + 1)); return fatto(x.da, x.a, false, "giorno senza mese"); } }
  }
  // 3b) da un mese a un altro: «tra marzo e aprile e inizio maggio», «da settembre a novembre»
  const M = `(?:(inizio|met[aà]|fine) )?(${TEMPO_MESI.join("|")})`;
  if ((m = f.match(new RegExp(`\\b(?:tra|fra|da) ${M} (?:e|a|ad|fino a) ${M}(?: e ${M})?\\b`)))) {
    const [p2, m2] = m[6] ? [m[5], quale(m[6])] : [m[3], quale(m[4])], m1 = quale(m[2]), a2 = annoDi(m2, 1) ?? anno, a1 = m1 > m2 ? a2 - 1 : a2;
    return fatto(tempoGiorno(a1, m1, m[1] === "fine" ? 20 : m[1]?.startsWith("met") ? 10 : 1), p2 === "inizio" ? tempoGiorno(a2, m2, 11) : p2?.startsWith("met") ? tempoGiorno(a2, m2, 21) : tempoGiorno(a2, m2 + 1, 1), true, "da un mese a un altro");
  }
  // 4) un pezzo di mese: «a inizio dicembre», «a metà novembre», «a fine mese», «a novembre», «il mese scorso»
  const pezzo = (aa: number, mm: number, come: string, t: string) => { const fine = tempoGiorno(aa, mm + 1, 1);
    if (/inizio|primi|principio/.test(t)) return fatto(tempoGiorno(aa, mm, 1), tempoGiorno(aa, mm, 11), true, `inizio ${come}`);
    if (/met[aà]/.test(t)) return fatto(tempoGiorno(aa, mm, 10), tempoGiorno(aa, mm, 21), true, `metà ${come}`);
    if (/fine|ultimi/.test(t)) return fatto(tempoGiorno(aa, mm, 20), fine, true, `fine ${come}`);
    return fatto(tempoGiorno(aa, mm, 1), fine, true, come); };
  if ((m = f.match(/\b(inizio|met[aà]|fine|primi (?:giorni )?(?:di|del)|ultimi giorni (?:di|del))? ?(?:lo scorso|il|dello?|del)? ?(?:mese scorso|scorso mese|mese passato)\b/))) return pezzo(anno, mese - 1, "mese scorso", m[1] ?? "");
  if ((m = f.match(/\b(inizio|met[aà]|fine) mese\b/))) return pezzo(anno, m[1] === "fine" && giorno < 20 ? mese - 1 : mese, "mese", m[1]);
  if (/\b(questo mese|in questo mese)\b/.test(f)) return fatto(tempoGiorno(anno, mese, 1), q, true, "questo mese");
  if ((m = f.match(new RegExp(`\\b(?:a|ad|in|nel|di|del mese di|nel mese di|per tutto) ?(l'inizio di|inizio|met[aà]|la fine di|fine|i primi di|gli ultimi di)? ?(gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre)\\b(?: (20\\d\\d))?`))) && !/\d\s*$/.test(f.slice(0, m.index))) {
    const mm = quale(m[2]), aa = m[3] ? Number(m[3]) : mm === mese ? anno : annoDi(mm, 1); if (aa === null) return null;
    return pezzo(aa, mm, "mese detto", m[1] ?? "");
  }
  // 5) le settimane e i fine settimana
  if (/\b(settimana scorsa|scorsa settimana|settimana passata)\b/.test(f)) return fatto(prima(lun + 7), prima(lun), true, "settimana scorsa");
  if (/\b(questa settimana|in settimana)\b/.test(f)) return fatto(prima(lun), q, true, "questa settimana");
  if (/\b(week ?end|fine settimana)\b/.test(f) && !/\b(prossimo|questo) (week|fine)/.test(f)) {
    const sab = (dow + 1) % 7, base = /\b(scorso|passato)\b/.test(f) && sab <= 1 ? sab + 7 : sab;   // di sabato e domenica, «lo scorso» è quello prima
    return fatto(prima(base), prima(base - 2), true, "fine settimana");
  }
  // 6) quanto tempo fa: «tre giorni fa», «una settimana fa», «un paio di settimane fa», «una decina di giorni fa», «un mese fa»
  if ((m = f.match(/\b(\d{1,2}|un paio di|qualche|una decina di|una quindicina di|un|una|due|tre|quattro|cinque|sei|sette|otto|nove|dieci|quindici|venti) (giorn[oi]|settiman[ae]|mes[ei]) fa\b/)) || (m = f.match(/\b(l'altro) (giorno)\b/)) || (m = f.match(/\b()(giorni) fa\b/))) {
    const parola = m[1], n = /^\d/.test(parola) ? Number(parola) : TEMPO_NUMERI[parola] ?? (parola === "un paio di" ? 2 : parola === "una decina di" ? 10 : parola === "una quindicina di" ? 15 : 0);
    if (m[2].startsWith("giorn")) {
      if (!n) return fatto(prima(7), prima(1), true, "qualche giorno fa");
      const s = /paio|decina|quindicina/.test(parola) ? Math.max(1, Math.round(n / 5)) : n >= 5 ? 1 : 0;
      return fatto(prima(n + s), prima(n - s - 1), s > 0, "giorni fa");
    }
    if (m[2].startsWith("settiman")) { const k = (n || 2) * 7; return fatto(prima(k + 3), prima(k - 4), true, "settimane fa"); }
    const k = (n || 1) * 30; return fatto(prima(k + 8), prima(k - 8), true, "mesi fa");
  }
  if ((m = f.match(/\b(?:negli|gli) ultimi (\d{1,2}|due|tre|quattro|cinque|sei|sette|dieci)? ?giorni\b|\bin questi giorni\b/))) { const n = m[1] ? (/^\d/.test(m[1]) ? Number(m[1]) : TEMPO_NUMERI[m[1]] ?? 5) : 5; return fatto(prima(n), q, true, "ultimi giorni"); }
  // 7) ieri e i suoi pezzi
  if (/\bieri (notte|mattina|pomeriggio)\b/.test(f)) { const x = tempoParte(f, prima(1), oggi); return fatto(/ieri notte/.test(f) ? new Date(prima(1).getTime() + 21 * 3_600_000) : x.da, /ieri notte/.test(f) ? new Date(oggi.getTime() + 7 * 3_600_000) : x.a, false, "ieri a pezzi"); }
  // 8) un giorno della settimana detto come abitudine non è un ricordo («ogni lunedì», «il lunedì mattina», «di domenica»)
  if (new RegExp(`(?<!\\p{L})(ogni|tutti i|tutte le|di|il|la) ${TEMPO_GIORNO}(?!\\p{L})(?! scors| \\d)`, "u").test(f)) return null;
  // il resto (oggi, ieri, stamattina, martedì, poco fa) resta com'era
  const v = bancoFinestra(frase, q); return v ? { ...v, larga: false, come: "di prima" } : null;
}
/// Le parole di una frase che non dicono di cosa si parla, solo quando o che si parlava: se resta altro, la domanda ha un argomento.
const TEMPO_GENERICHE = new Set((TEMPO_MESI.join(" ") + " lunedì martedì mercoledì giovedì venerdì sabato domenica lunedi martedi mercoledi giovedi venerdi gen feb mar apr mag giu lug ago set ott nov dic " +
  "uno due tre quattro cinque sei sette otto nove dieci quindici venti giorno giorni settimana settimane mese mesi anno anni weekend week end scorso scorsa scorsi scorse passato passata ultimo ultima ultimi ultime primo primi inizio metà meta fine mattina mattino mattinata pomeriggio sera serata notte nottata decina paio " +
  "parlato parlare parlavamo parlavo parlando discusso discutere successo successa accaduto combinato raccontato raccontavo raccontavi raccontata provato facevo facevamo facevi avevamo eravamo ricordarmi ricordarti riassunto riassumi riassumere elenco lista cose conversazione conversazioni chiacchierata chiacchierate dirmi dicevamo detti dette").split(" "));
const tempoArgomento = (parole: string[]) => parole.filter((w) => !TEMPO_GENERICHE.has(w) && !/^\d+$/.test(w));
const TEMPO_RIGHE = 20, TEMPO_CAR = 2200;
