// ═══════════════ ORGANO 10 · L'AMIGDALA (che cosa ha pesato, e il momento che sta vivendo) ═══════════════
// Il signore l'aveva chiesto a JARVIS: quando dice di essere stanco o giù, prima di rispondere collega la frase a com'è andata nei giorni scorsi (litigi, impegni, notti corte).
// Cercare per somiglianza qui non basta: «sono stanco morto» somiglia a tutte le altre volte che l'ha detto, non a quello che gli è successo ieri. Nella mente gli eventi carichi
// restano più vivi degli altri (l'amigdala dice all'ippocampo che cosa conta: McGaugh 2004), e uno stato d'animo richiama i ricordi dello stesso segno (Bower 1981). Qui uguale:
// · la notte dà a ogni appunto un peso, da -3 a +3 (colonna «peso»); l'umore e la parte privata di ogni conversazione JARVIS li scrive già;
// · solo quando parla di come sta tornano le cose che hanno pesato negli ultimi cinque giorni, scelte per peso e vicinanza; se invece chiede la carica, le cose andate bene delle
//   ultime due settimane: lo stesso meccanismo, col segno opposto. Nessun modello, nessun vettore.
// La parte privata passa solo quando JARVIS la farebbe passare; dal Mac e in vetrina niente. Se sta male davvero l'organo tace: valgono le regole di JARVIS.
const AM = { giorni: 5, sbiadisce: .85, carica: 14, regge: .95, minimo: 1, quanti: 3, caratteri: 520, motivo: 170, lei: 2, altro: .5 };
const amPulita = (t: string) => t.toLowerCase().normalize("NFC").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ").replace(/\s+/g, " ").trim();
const amRe = (s: string, f = "u") => new RegExp(`(?<!\\p{L})(?:${s})(?!\\p{L})`, f);
const AM_CRISI = amRe("voglio morire|morire davvero|farla finita|farmi del male|suicid\\p{L}*|ammazzarmi|non voglio più vivere|panico|non respiro|dolore al petto|mi fa male il petto|sto svenendo|chiama(?:te)? (?:il )?(?:112|118)|pronto soccorso");
const AM_COME = amRe("come (?:sto|mi vedi|mi trovi)(?= secondo| oggi| in questi| ultimamente|$)|secondo te come sto");
const AM_PESA = amRe("giornat[ae] (?:pesant[ei]|dur[ae]|stort[ae]|difficil[ei]|brutt[ae]|no)|(?:sono|mi sento|sto) (?:\\p{L}+ ){0,2}(?:preoccupat[oa]|agitat[oa]|nervos[oa]|trist[ei]|abbattut[oa]|demoralizzat[oa]|sfinit[oa])|non ce la faccio più|ho (?:un po di )?ansia");
/// Racconta di adesso, non di una volta: un ricordo caro è un'altra cosa, e i guai di questi giorni lì non c'entrano (28 dic, rivivendo 295 frasi vere)
const AM_ADESSO = amRe("mi gira(?:no)? (?:il|le)|sono (?:\\p{L}+ ){0,2}(?:incazzat|arrabbiat|delus|trist|nervos|preoccupat)\\p{L}*|(?:ho|abbiamo) litigato|ci siamo (?:lasciati|litigati)|mi (?:manca|mancano|ha fatto male|sento solo|mette tristezza|preoccupa)|più tristezza|sto male|le cose con (?!calma|ordine|metodo|attenzione)\\p{L}+");
/// Quello che racconta di allora («una volta ero stanco morto», «quell'anno ero a terra») e «mi dispiace» detto per cortesia non dicono come sta adesso.
const AM_NON_ORA = /(?<!\p{L})(?:(?:ero|eravamo|stavo)(?!\p{L})[^.!?]{0,40}|mi dispiace(?!\p{L})|sono (?:andat|finit|cadut|entrat)[oa] in (?:depressione|crisi)[^.!?]{0,40})/giu;
const AM_CATTIVO = /stanc|pesant|\bdur[ao]|giù|nervos|innervos|agitat|frustrat|trist|delus|arrabb|preoccup|confus|affrant|abbattut/i;
const AM_MOTIVO = /litig|(?<!\p{L})lite(?!\p{L})|discuss|(?<!(?:schermo|telefono|iphone|display|computer|mac|build|conversazione|app|notifiche) )bloccat|dormit|notte in bianco|notte (?:spezzata|corta)|stanc|pesant|giornata dura|delus|perdita|saltat|annullat|rifiut|preoccup|nervos|arrabb|non riesc|(?<!\p{L})male(?!\p{L})|trasloc/iu;
const amCorta = (t: string, n: number) => { const s = t.replace(/\s+/g, " ").trim(); if (s.length <= n) return s; const k = s.slice(0, n), p = Math.max(k.lastIndexOf(". "), k.lastIndexOf("; "), k.lastIndexOf(", ")); return `${(p > n * .45 ? k.slice(0, p) : k.slice(0, k.lastIndexOf(" "))).trim()}…`; };
/// Le persone nominate: per la carica non si tira in ballo chi c'entra col guaio di adesso (se ha appena discusso con qualcuno, niente cinema con quella persona).
const amNomi = (t: string) => [...t.matchAll(/(?<=\p{Ll}[,;:]? )\p{Lu}\p{Ll}{2,}/gu)].map((x) => x[0].toLowerCase()).filter((x) => !["alessandro", "jarvis"].includes(x));
const amNominata = (perche: string, parole: string[]) => amNomi(perche).some((n) => parole.some((w) => w.length >= 3 && (n.startsWith(w) || w.startsWith(n))));
const AM_PARENTI = /^(?:mamma|madre|padre|babbo|papà|nonna|nonno|sorella|figli[oa]|moglie|compagna|fidanzata)$/u;
/// Parla di come sta? «stanco» e «racconta» sono le situazioni dell'organo 7; qui in più chi chiede «come sto secondo te» e le giornate pesanti. Vale anche per la frase dopo.
function amMomento(frase: string, prima = "", voceGiu = false): "come" | "pesa" | "carica" | null {
  if ([frase, prima].some((t) => senteCorpo(t))) return null;
  const f = frase.replace(AM_NON_ORA, " "), p = prima.replace(AM_NON_ORA, " "), dice = (t: string, q = "") => AM_PESA.test(amPulita(t)) || AM_ADESSO.test(amPulita(t)) || SENTE_LITE.test(amPulita(t)) || SENTE_GIU.test(amPulita(t)) || modoDi(t, q).includes("stanco");
  if (AM_COME.test(amPulita(f))) return "come";
  if (modoDi(frase).includes("carica")) return "carica";
  // un comando, una domanda secca, un pezzo di parola o uno scherzo non sono il momento di tirare fuori i giorni pesanti, anche se la frase prima lo era
  const ora = modoDi(frase); if (!menteChiede(frase) || amPulita(f).length < 3 || ((ora.includes("scherzo") || ora.includes("complimento")) && !AM_PESA.test(amPulita(f)))) return null;
  return amPulita(f) && (dice(f, p) || (p && dice(p)) || voceGiu) ? "pesa" : null;   // `voceGiu`: lo dice la voce di adesso (organo 15), anche se le parole no. Come stava prima non basta: se ha cambiato discorso, i giorni pesanti non si tirano di nuovo in ballo
}
async function amigdala(frase: string, prima: string, giaDavanti: string, riservatoOk: boolean, giro: string | null, voceGiu = false): Promise<string> {
  const m = amMomento(frase, prima, voceGiu); if (!m) return "";
  const adesso = Date.now(), a = new Date(adesso).toISOString(), da = new Date(adesso - (m === "carica" ? AM.carica : AM.giorni) * 86400_000).toISOString();
  const T = !_al ? tecaSql`clone_episodi` : tecaSql`clone_episodi_al(${_al}::timestamptz)`;
  const R: any[] = await tecaSql`
    select e.inizio, e.umore, e.riassunto, e.riservato, (select json_agg(json_build_array(n.testo, n.peso) order by abs(n.peso) desc, n.id) from clone_notte n
        where n.giro = ${giro ?? ""} and n.episodio = e.id and n.peso <> 0 and n.stato = 'valido' and n.creata <= ${a}::timestamptz and n.impronta = clone_impronta_testo(e.riassunto)) as pesi
      from ${T} e where e.inizio > ${da}::timestamptz and e.fine <= ${a}::timestamptz and not coalesce(e.banale, false) order by e.inizio desc limit 80`
    .catch((e: Error) => { console.log(`amigdala: ${e.message}`); return []; });
  const guai = amPulita(`${frase} ${prima}`).split(" "), righe: { t: Date; umore: string; perche: string; vale: number }[] = [];
  // di chi sta parlando: i nomi che stanno già nei ricordi di questi giorni (a voce la maiuscola spesso manca), e i parenti
  const nomi = [...new Set(R.flatMap((e) => amNomi(`${e.riassunto} ${e.riservato ?? ""}`)))], persone = guai.filter((w) => w.length >= 3 && !BANCO_VUOTE.has(w) && (AM_PARENTI.test(w) || nomi.some((n) => n.startsWith(w) || w.startsWith(n))));
  for (const e of R) {
    const t = new Date(e.inizio), giorni = (adesso - t.getTime()) / 86400_000, bene = m === "carica", ris = !bene && riservatoOk && e.riservato && AM_MOTIVO.test(e.riservato) ? String(e.riservato) : "";
    const umore = !bene && e.umore && (m === "come" || AM_CATTIVO.test(e.umore)) ? String(e.umore) : "";
    const nota = ((Array.isArray(e.pesi) ? e.pesi : []) as [string, number][]).find(([, p]) => (m === "come" || (bene ? p > 0 : p < 0)) && (Math.abs(p) >= 2 || umore));
    if (bene ? !nota || amNominata(nota[0], guai) : !ris && !umore && !nota) continue;
    const frasi = umore ? String(e.riassunto).split(/(?<=[.!?;])\s+/).filter((x) => AM_MOTIVO.test(x)) : [];
    const perche = amCorta(ris || nota?.[0] || frasi[0] || "", AM.motivo), peso = ris ? 3 : nota ? Math.abs(nota[1]) : perche ? 1.5 : .7;
    // il ricordo deve c'entrare anche con chi: se racconta di una persona, un impegno saltato non spiega niente. Chi c'entra vale doppio, gli altri guai la metà
    const chi = !bene && persone.length ? (persone.some((n) => amPulita(`${perche} ${ris}`).split(" ").some((w) => w.length >= 3 && (w.startsWith(n) || n.startsWith(w)))) ? AM.lei : AM.altro) : 1;
    righe.push({ t, umore, perche, vale: chi * peso * (bene ? AM.regge : AM.sbiadisce) ** giorni });
  }
  const out: { t: Date; s: string }[] = [], visti: Set<string>[] = []; let car = 0;
  for (const x of righe.filter((x) => x.vale >= AM.minimo).sort((p, q) => q.vale - p.vale)) {
    const r = abRadici(x.perche);
    if (x.perche && (giaDavanti.includes(x.perche.slice(0, 60)) || visti.some((v) => [...r].filter((w) => v.has(w)).length >= Math.max(2, Math.min(v.size, r.size) * .5)))) continue;   // già davanti, o la stessa cosa già detta
    const s = `(${new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }).format(x.t)}${x.umore ? `, umore ${x.umore}` : ""}) ${x.perche}`.trim();
    if (out.length >= AM.quanti || car + s.length > AM.caratteri) break;
    out.push({ t: x.t, s }); car += s.length + 3; if (x.perche) visti.push(r);
  }
  const testa = m === "carica" ? "Cose andate bene di recente (per dargli la carica con fatti suoi: una o due, dette con forza, senza elenco)"
    : "Com'è stato in questi giorni, dal più vicino (lo sai e basta: ti serve a capire da dove viene quello che dice adesso; se c'entra bastano poche parole, senza elenco e senza consigli non chiesti)";
  return out.length ? `\n[${testa}: ${out.sort((p, q) => q.t.getTime() - p.t.getTime()).map((x) => x.s).join(" · ")}]` : "";
}
// ═══════════════ fine dell'organo 10 ═══════════════
