// ═══════════════ CLONE · organo 14, «cingolo»: il freno prima di parlare (prototipo, 28 dic) ═══════════════
// Nel cervello il cingolo anteriore si accorge dell'errore mentre la frase sta per uscire, e la ferma. JARVIS oggi se ne accorge dopo: scrive una nota per la risposta seguente
// (TU_A_LUI, parole-vizio, già detto). Qui ogni frase intera passa da un controllo prima di diventare voce. Solo codice: nessuna chiamata, nessuna spesa, meno di un millesimo di secondo.
type CingoloMomento = { davanti: string; sua: string; mie: string[]; strumenti: string[]; vietate: RegExp[]; ora: { h: number; m: number } | null };   // davanti: tutto quello che Claude ha letto (ricordi, note, strumenti, chat)
type CingoloFermo = { perche: "tu" | "vietata" | "ripete" | "azione" | "numero" | "stato" | "ora" | "dentro"; cosa: string };
const cingPiano = (t: string) => String(t ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[’`]/g, "'");
const cingParlato = (t: string) => String(t ?? "").replace(/\[[a-z][a-z \-]{0,23}\]\s*/gi, "").replace(/«[^»]*»|"[^"]*"|“[^”]*”/g, " ");   // senza toni e senza citazioni
const CING_TU = /(?<![\p{L}'])(?:ti|tu|tuo|tua|tuoi|tue|hai|vuoi|puoi|dimmi|dimmelo|dammi|dicevi|avevi|eri|sai|fai|scusami|fermati|riposati|calmati)(?![\p{L}'])/iu;
const CING_UNITA: Record<string, number> = { due: 2, tre: 3, quattro: 4, cinque: 5, sei: 6, sette: 7, otto: 8, nove: 9, dieci: 10, undici: 11, dodici: 12, tredici: 13, quattordici: 14, quindici: 15, sedici: 16, diciassette: 17, diciotto: 18, diciannove: 19, venti: 20, trenta: 30, quaranta: 40, cinquanta: 50, sessanta: 60, settanta: 70, ottanta: 80, novanta: 90, cento: 100 };
const cingParolaNumero = (p: string): number | null => {
  if (p in CING_UNITA) return CING_UNITA[p];
  for (const d of ["venti", "trenta", "quaranta", "cinquanta", "sessanta", "settanta", "ottanta", "novanta"]) {
    const r = d.slice(0, -1); if (!p.startsWith(r)) continue;
    const c = p.slice(r.length).replace(/^[ia]/, ""); if (c === "uno" || c === "un") return CING_UNITA[d] + 1; if (c in CING_UNITA && CING_UNITA[c] < 10) return CING_UNITA[d] + CING_UNITA[c];
  }
  return null;
};
const cingNumeri = (t: string): number[] => {
  const o: number[] = [], s = cingPiano(t);
  for (const m of s.matchAll(/\d+(?:[.,]\d+)?/g)) { o.push(Number(m[0].replace(",", "."))); for (const x of m[0].split(/[.,]/)) o.push(Number(x)); }
  for (const p of s.split(/[^\p{L}]+/u)) { const n = cingParolaNumero(p); if (n !== null) o.push(n); }
  return o;
};
/// Un numero che misura qualcosa del mondo (ore, gradi, euro, giorni…): se non sta da nessuna parte in quello che ha letto, l'ha inventato
const CING_MISURA = /(?<![\p{L}\d])(\d+(?:[.,]\d+)?|[a-z]+)\s+(ore|minuti|gradi|euro|giorni|settimane|mesi|anni|chilometri|metri|passi|battiti|volte|lezioni|persone|pezzi|messaggi|mail|foto)(?!\p{L})/giu;
/// Parole di dentro che lui non deve sentire: le note, le righe, la memoria come archivio
const CING_DENTRO = /^\W*dalla memoria\b|\bla (?:riga|nota) dice\b|\bnel (?:mio )?contesto\b|\bnel nucleo\b|\b(?:le mie|dalle) istruzioni\b/;
/// «alle tre del mattino», «sono le due»: l'ora di adesso detta sbagliata (più di mezz'ora)
const CING_ORA = /\b(?:alle|sono le|siamo alle|sono quasi le) ([a-z]+|\d{1,2})(?: e (mezza|un quarto|\d{1,2}))?(?: (?:del mattino|di notte|di mattina|di sera|del pomeriggio))/;
const CING_AZIONE = /(?:^|[.,;:!?…]\s+|\b(?:l'|gliel'|te l'|le |lo |la |li )?ho (?:gia |appena )?)(segnat|salvat|mandat|inviat|spent|acces|cancellat|creat|aggiunt|impostat|scritt|prenotat|chius|apert)[oaie]\b/;
const CING_STATI: [string, string][] = [["chius", "apert"], ["finit", "in corso"], ["pagat", "da pagare"], ["spent", "acces"], ["risolt", "apert"]];
const cingRadici = (t: string) => new Set(cingPiano(t).split(/[^\p{L}\d]+/u).filter((p) => p.length > 3).map((p) => p.slice(0, 6)));
/// Una frase alla volta: perché andrebbe fermata, o niente.
function cingoloGuarda(frase: string, c: CingoloMomento): CingoloFermo[] {
  const p = cingParlato(frase), s = cingPiano(p), o: CingoloFermo[] = [];
  const tu = p.match(CING_TU); if (tu) o.push({ perche: "tu", cosa: tu[0] });
  for (const r of c.vietate) { const m = s.match(r); if (m) o.push({ perche: "vietata", cosa: m[0] }); }
  const d = s.match(CING_DENTRO); if (d) o.push({ perche: "dentro", cosa: d[0] });
  const t = c.ora ? s.match(CING_ORA) : null;
  if (t && c.ora) {
    const h = /\d/.test(t[1]) ? Number(t[1]) : cingParolaNumero(t[1]), m = t[2] === "mezza" ? 30 : t[2] === "un quarto" ? 15 : Number(t[2] ?? 0);
    if (h !== null) { const qui = (c.ora.h % 12) * 60 + c.ora.m, x = (h % 12) * 60 + m, g = Math.min(Math.abs(qui - x), 720 - Math.abs(qui - x)); if (g > 10 && g < 75 && !cingNumeri(c.sua).includes(h)) o.push({ perche: "ora", cosa: t[0] }); }
  }
  const R = cingRadici(s);
  if (R.size >= 4) for (const m of c.mie) for (const f of cingParlato(m).split(/(?<=[.!?…])\s+/)) {
    const Q = cingRadici(f); if (Q.size < 4) continue; let n = 0; for (const x of R) if (Q.has(x)) n++;
    if (n / Math.min(R.size, Q.size) >= 0.75) { o.push({ perche: "ripete", cosa: f.slice(0, 60) }); break; }
  }
  const a = s.match(CING_AZIONE); if (a && !c.strumenti.length && !/\?\s*$/.test(s) && !cingPiano(c.davanti).includes(a[1])) o.push({ perche: "azione", cosa: a[0].trim() });
  let noti: Set<number> | null = null;
  for (const m of p.matchAll(CING_MISURA)) {
    const n = /\d/.test(m[1]) ? Number(m[1].replace(",", ".")) : cingParolaNumero(cingPiano(m[1])); if (n === null) continue;
    noti ??= new Set(cingNumeri(c.davanti + "\n" + c.sua)); if (!noti.has(n)) o.push({ perche: "numero", cosa: m[0] });
  }
  // «la quarantacinque è chiusa»: si cerca la riga che parla della stessa cosa (stesso numero) e dice lo stato contrario
  for (const [x, y] of CING_STATI) for (const [qui, li] of [[x, y], [y, x]]) {
    if (!new RegExp(`\\b${qui}`).test(s)) continue;
    const N = cingNumeri(s).filter((n) => n > 12); if (!N.length) continue;
    for (const r of c.davanti.split("\n")) { const l = cingPiano(r); if (new RegExp(`\\b${li}`).test(l) && !new RegExp(`\\b${qui}`).test(l) && cingNumeri(r).some((n) => N.includes(n))) { o.push({ perche: "stato", cosa: r.slice(0, 80) }); break; } }
  }
  return o;
}
// ═══════════════ fine dell'organo 14 ═══════════════
