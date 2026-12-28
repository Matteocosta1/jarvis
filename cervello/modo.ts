// ═══════════════ ORGANO 7 · IL MODO (memoria procedurale) ═══════════════
// Le correzioni del signore su come parlargli («non dire più…», «quando sono stanco non…») JARVIS le ha in memoria come fatti, e gli tornano davanti solo se la frase parla dello
// stesso ARGOMENTO: la regola su una parola da non dire torna quando si parla di quella parola, cioè mai quando serve. Nella mente i modi di fare stanno in un'altra memoria (gangli
// della base, non ippocampo: Squire 2004): non si ricordano, scattano nella SITUAZIONE giusta. Qui uguale: poche righe sempre presenti (in testa, nella cache) e, per la frase
// di adesso, al massimo due righe della sua situazione. Il testo sta nella tabella clone_modo (è roba sua, non sta nel codice); qui ci sono solo le situazioni. Nessun modello.
type ModoRiga = { situazione: string; testo: string; peso: number };
let _modo: { righe: ModoRiga[]; letto: number } | null = null;
async function modoRighe(): Promise<ModoRiga[]> {
  if (Array.isArray(_organi.prova?.modo)) return _organi.prova.modo.map((x: any) => ({ situazione: String(x.situazione), testo: String(x.testo), peso: Number(x.peso) || 1 }));   // solo per le prove al passato: le correzioni che c'erano già quel giorno
  if (_modo && _DateVera.now() - _modo.letto < 10 * 60_000) return _modo.righe;
  const r: any[] = await tecaSql`select situazione, testo, peso from clone_modo where stato = 'valido' order by situazione, peso desc, id`.catch((e: Error) => { console.log(`modo: ${e.message}`); return []; });
  _modo = { righe: r.map((x) => ({ situazione: String(x.situazione), testo: String(x.testo), peso: Number(x.peso) || 1 })), letto: _DateVera.now() };
  return _modo.righe;
}
/// Sta in testa, insieme a chi è il signore, quindi si rilegge dalla cache: quello che vale sempre e, sotto, una riga per situazione. Perché tutte: su 90 frasi vere mai usate prima
/// (26 dic) le parole delle situazioni ne riconoscevano 6 su 20, sulle frasi con cui erano nate 14 su 15. In testa ci sono comunque; quella riconosciuta torna anche accanto alla frase.
async function modoSempre(): Promise<string> {
  const tutte = (await modoRighe()).filter((x) => x.situazione !== "parola"), r = tutte.filter((x) => x.situazione === "sempre"), viste = new Set<string>(["sempre"]);
  const q = tutte.filter((x) => !viste.has(x.situazione) && viste.add(x.situazione));   // le righe arrivano in ordine di peso: la prima di ogni situazione è la più forte
  const testa = r.length ? `\n[Come vuole che gli parli, correzioni sue che valgono sempre:\n${r.map((x) => `- ${x.testo}`).join("\n")}]` : "";
  return testa + (q.length ? `\n[Altre correzioni sue, una per situazione: vale solo quella del momento, se c'è:\n${q.map((x) => `- ${x.testo}`).join("\n")}]` : "");
}
const MODO_L = "(?<!\\p{L})", MODO_R = "(?!\\p{L})";
const modoRe = (s: string) => new RegExp(`${MODO_L}(?:${s})${MODO_R}`, "u");
/// Le situazioni, dalla più specifica alla più larga. Guardano la frase di adesso; la stanchezza vale anche se l'ha detta nella battuta prima.
const MODO_SITUAZIONI: { nome: string; e: (f: string, prima: string, coda: boolean) => boolean }[] = [
  { nome: "congedo", e: (f, _p, coda) => coda && /^(?:va bene |ok |allora |dai |grazie )*(?:ciao(?: ciao)?|a dopo|a domani|a presto|ci sentiamo(?: dopo| domani)?|buona ?notte|notte)(?: jarvis| j| fratello| bro)?$/u.test(f) },
  { nome: "carica", e: (f) => modoRe("(?:dammi|dare|dai|darmi|mi serve|voglio|un po di|intendo) (?:la |un po di |una )?carica|caricami|mi carichi").test(f) },
  { nome: "correzione", e: (f, p) => modoRe("(?:hai|stai) sbagliat[oa]|stai sbagliando|non è così|non (?:è|e) vero|ti ho (?:già |appena )?detto (?:di no|che no|di non)|te l ho già detto|l hai già detto|me l hai già (?:detto|chiesto)|smettila|non (?:dirlo|ripeterlo|farlo) più|ma che dici|che (?:cazzo|cavolo) dici|sbagli (?:sempre|spesso|i|le|il|la|gli|lo|di|a)|(?:spesso|sempre|di solito) (?:\\p{L}+ )?sbagli|non mi dire (?:di|che|più)|non mi dovevi|(?:mi|me lo|me la|me li) dovevi (?:\\p{L}+(?:are|ere|ire|armi|ermi))|non (?:ti )?ho detto (?:questo|così)").test(f) || dopaReazione(f, p) <= -2 },
  { nome: "complimento", e: (f) => (modoRe("(?:hai|ci hai) spaccato|brav(?:o|issimo|a)|hai fatto bene|(?:il |tuo |tuoi )merit[oi]|sei (?:\\p{L}+mente |davvero |proprio |sempre |troppo )?(?:un |il |una )?(?:grande|genio|fortissimo|forte|migliore|mito|mitico|bomba|amico|fratello|furb\\p{L}+|intelligente)|(?:grande|mitico|fantastico) (?:jarvis|j|fratello)|ottimo lavoro|complimenti|funziona da dio|bellissima risposta").test(f) || dopaRe(DOPA_LODE).test(f)) && !modoRe("sono (?:stato )?brav[oa]|un brav[oa]").test(f) },
  { nome: "stanco", e: (f, p) => modoRe("(?:sono|sto|mi sento) (?:\\p{L}+ )?(?:stanc\\p{L}+|a pezzi|distrutt[oa]|cott[oa]|esaust[oa]|giù|morto|fuso)|ho dormito (?:poco|male|niente|pochissimo)|non ho dormito|non riesco a dormire|ho sonno|che sonno").test(f) || modoRe("ho dormito (?:poco|male|niente|pochissimo)|non ho dormito|sono (?:\\p{L}+ )?stanc\\p{L}+").test(p) },
  { nome: "racconta", e: (f) => modoRe("mi gira(?:no)? (?:il|le)|sono (?:incazzat|arrabbiat|deluso|triste|nervos)\\p{L}*|ho litigato|abbiamo litigato|ci siamo (?:lasciati|litigati)|mi (?:manca|mancano|dispiace|ha fatto male|sento solo|ricorda (?:i|le|la|il|quando|mia|mio|tanto)|mette tristezza|preoccupa)|più tristezza|sono (?:\\p{L}+ ){0,2}preoccupat\\p{L}+|(?:la )?mi[ao] (?:mamma|madre|nonna|nonno|padre|babbo)|le cose con (?!calma|ordine|metodo|attenzione)\\p{L}+|ti (?:devo|voglio) raccontare|sai cosa mi è successo|sto male").test(f) },
  { nome: "scherzo", e: (f) => modoRe("barzelletta|battuta|fammi ridere|(?:ah ?){2,}|scherz\\p{L}+|sono (?:troppo )?(?:bellissimo|bello|figo|un figo|un genio|il più bello)").test(f) },
  { nome: "opere", e: (f) => modoRe("(?:mio|miei|sto|questo) (?:pezzo|pezzi|treni|treno|muro|graffito|lettering)|(?:pezzo|pezzi|treni|treno|muro|graffito) (?:mio|miei)|ho (?:dipinto|fatto un pezzo|fatto un treno|fatto un muro)|il mio stile|la mia lettera|come (?:ti sembra|è venuto)").test(f) && !modoRe("(?:cerca|trova|mostra|apri|metti|rimetti)(?:mi|meli|mela)?").test(f) },
  { nome: "lavoro", e: (f) => modoRe("fattur[ae]|bonific[oi]|pagament[oi]|preventiv[oi]|contratt[oi]|scadenz[ae]|client[ei]|incass[oi]|fondo cassa|biglietti a|vado in pari|ritenuta").test(f) },
  { nome: "parere", e: (f) => modoRe("secondo te|(?:cosa|che) ne (?:pensi|dici)|consigliami|consigliarmi|(?:qualche|un) consiglio (?:su|per|a)|mi conviene|cosa faresti|tu che faresti|ti piace|ti piacciono").test(f) },
  { nome: "esempio", e: (f) => modoRe("(?:faccio|facciamo|ti faccio|farti) (?:un )?esempio|metti che|mettiamo che|come (?:nel film|in iron man|quando tony)|la scena (?:in cui|dove|quando|di)").test(f) },
];
/// Al massimo due situazioni: di più sarebbero di nuovo tante regole insieme, e tante regole insieme si seguono male (Jaroslawicz e altri 2025).
function modoDi(frase: string, prima = "", inCorso = true): string[] {
  const n = (t: string) => t.toLowerCase().normalize("NFC").replace(/^\s*(?:jarvis|j)\s*[,.!]?\s*/u, "").replace(/[’']/g, " ").replace(/[^\p{L}\p{N} ]+/gu, " ").replace(/\s+/g, " ").trim();
  const f = n(frase), p = n(prima);
  return f ? MODO_SITUAZIONI.filter((s) => s.e(f, p, inCorso)).map((s) => s.nome).slice(0, 2) : [];
}
async function modoAdesso(frase: string, prima = "", inCorso = true): Promise<string> {
  const di = modoDi(frase, prima, inCorso); if (!di.length) return "";
  const r = await modoRighe(), righe = di.map((s) => r.find((x) => x.situazione === s)?.testo).filter(Boolean);
  return righe.length ? `\n[Con lui adesso, correzioni sue: ${righe.join(" · ")}]` : "";
}
// ═══════════════ fine dell'organo 7 ═══════════════
