// ═══════════════ CLONE · organo 18, «talamo»: lo spazio comune degli organi (29 dic) ═══════════════
// Nel cervello quasi niente arriva alla corteccia senza passare dal talamo: il suo guscio (il nucleo reticolare) spegne quello che adesso non serve, e il poco che passa finisce in uno spazio piccolo che tutte
// le aree leggono insieme (Baars 1988; Dehaene e Changeux 2011). Claude uno spazio così ce l'ha già dentro: tiene insieme qualche decina di concetti, e nominargli una cosa basta a mettercela, anche per
// dirgli di lasciarla stare (Anthropic 2026, «Verbalizable representations form a global workspace in language models»). Accanto a ogni frase JARVIS mette circa 12.500 caratteri; su 96 risposte vere le
// conversazioni di prima sono servite una volta o due, e la riga privata solo quando ne parlava lui.
// Qui ogni organo propone e il talamo decide dove va:
//   · quello che è uguale a ogni frase (il catalogo dell'app, le regole dell'ascolto, la misura) sale in testa, una volta sola, e si rilegge dalla cache;
//   · quello che c'entra con questa frase resta accanto alla frase;
//   · il resto non si nomina. I consigli e le battute già dette tornano solo quando la frase sta per farli ridire («sono stanco» → il consiglio sul sonno). Nel registro vero quelli che JARVIS aveva davanti
//     nell'elenco «da non ridare» li ridiceva almeno quanto gli altri (9,7 ogni mille risposte contro 2,6, a parità di ore passate: è un'osservazione, non una prova). Le frasi e le domande già dette in questa
//     conversazione le ferma il freno (organo 14).
// Solo codice, nessuna chiamata in più. Vale sul telefono: orologio e Mac restano com'erano. Spento, la richiesta è quella di JARVIS lettera per lettera.
const TAL = { battute: 2, consigli: 2, azioni: 3, azioniMinuti: 20, estratto: 900, traccia: 170, tracciaOre: 14, tracciaFrasi: 2 };
/// Parole che dice in ogni discorso e non dicono di che cosa parla (contate su 1.069 frasi vere)
const TAL_COMUNI = new Set(("cioe sono perch quest anche cosa cose jarvi jarvis signo aless come quell pero comun fare quind veram bene facci cosi fatto fatta qualc quand ricor tutto tutta tutti tutte detto detta solo secon abbia sempr vogli " +
  "guard magar prend tranq vabbe nient dico adess arriv dove nella nello negli nelle veder alla allo alle altro altra altri altre prima prati devo bravo visto vista dici doman della dello degli delle vedi stai piace tanto dicev giorn molto andia grand " +
  "nuovo nuova nuove nuovi allor oggi propr stavo parla parte corre siamo capit chiam riesc giust chiar scusa buong ieri rispo funzi migli meglio megli vorre senti cazzo cerca bravi andar mette metti sacco esser tipo ascol dice volta volte dopo stato " +
  "stata dire male fuori proba sembr avant aspet messo messa capir puoi diven vado forse attim ancor facen consi invec ragio andat capis fine chied pensa pensi penso grazi avevo avevi succe ultim mostr potre credo vuoi farlo conos trova trovi belli bello bella " +
  "mentr stess riusc dell pensi dimmi solit insom manda volev loro stama stase notte infat favor mente vero dato dati devi quant tropp almen dentr certo ovvia posso modo figo cambi dobbi esatt vedia indov preso presa dovre oltre passa venut inizi prese perfe " +
  "apri nell insie sicur tempo meno porta ogni senza sopra sotto dalla dallo dagli dalle sulla sullo sulle sugli quale quali hanno aveva essere avere deve dando qua qui due tre ore sia ero dov pro max boh bro bel giu ehi far via man fra gli dai fai vai mah tra ros vol fino verso circa primo ultimo mezza mezzo numer signore usare usato dirgl dirle stare stato resta risul").split(" "));
const talPiano = (t: string) => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
const TAL_VUOTE = new Set([...BANCO_VUOTE].map((w) => talPiano(w).slice(0, 5)));
/// Anche le sigle e i nomi di tre lettere («BRT», «Ste», «TAB»): sono fra le parole che dicono di più
const talRadici = (t: string): Set<string> => new Set(talPiano(t).split(/[^a-z0-9]+/).filter((w) => w.length > 2 && !/^\d+$/.test(w)).map((w) => w.slice(0, 5)).filter((w) => !TAL_COMUNI.has(w) && !TAL_VUOTE.has(w)));
/// Di che cosa parla, quando le parole sono diverse: «vado a letto» e «riposare un'oretta» sono la stessa cosa
const TAL_TEMI: [string, RegExp][] = [["sonno", /(?<!\p{L})(?:dorm\p{L}+|sonn[oi]|assonnat\p{L}|stanc[oa]|nottata|a (?:letto|nanna)|ripos\p{L}+|svegli\p{L}*|pisolino|insonne)(?!\p{L})/iu],
  ["freddo", /(?<!\p{L})(?:fredd\p{L}+|gel(?:o|a|at\p{L}|id\p{L})|ghiacc\p{L}+|copr\p{L}+|sciarpa|guanti|giacc\p{L}+|cappott\p{L}|felpa|scald\p{L}+|al caldo|nebbia)(?!\p{L})/iu], ["pioggia", /(?<!\p{L})(?:piogg\p{L}+|piov\p{L}+|ombrell\p{L}|temporale)(?!\p{L})/iu],
  ["mangiare", /(?<!\p{L})(?:fame|mangi\p{L}*|colazion\p{L}|pranz\p{L}+|cen(?:a|are|iamo)|cornett\p{L}|brioche|ciambell\p{L}|bere|bev\p{L}+|bicchiere|caffè|cappuccin\p{L}|boccone|panin\p{L}|pizz\p{L})(?!\p{L})/iu],
  ["lite", /(?<!\p{L})(?:litig\p{L}+|lit[ei]|discuss\p{L}+|arrabbiat\p{L}|bloccat[oa]|a mente fredda)(?!\p{L})/iu]];
const talTemi = (t: string): string[] => TAL_TEMI.filter(([, x]) => x.test(t)).map(([n]) => n);
type TalScena = { r: Set<string>; vicine: Set<string>; parole: string[]; temi: string[]; secca: boolean; passato: boolean; larga: boolean; chiedeFatto: boolean; adesso: number };
// Chiede del passato: lo richiama («ti ricordi», «dicevamo»), nomina un momento passato («ieri com'è andata») o domanda di una cosa avvenuta («cosa ho mangiato»). «Cosa vedi qua» no
const TAL_RICHIAMO = /(?<!\p{L})(?:ti ricordi|ricordi (?:che|quando|cosa|chi|dove|di)|si ricorda|ricordami (?!di |che |domani|tra |fra |alle |stasera)|raccontami|parlav(?:i|amo)|dicev(?:i|amo)|accennavi|nominavi|cosa (?:ti |le |vi )?(?:dicevo|raccontavo|(?:stavo|stavamo|stavi) dicendo)|di (?:che )?cosa (?:parlavo|(?:stavo|stavamo) parlando)|l['’]altr[oa] (?:giorno|volta|sera|notte)|la scorsa volta|scorsa settimana|settimana scorsa)(?!\p{L})/iu;
const TAL_AVVENUTO = /(?<!\p{L})(?:ho|abbiamo|hai|avevo|avevi|avevamo|ero|eri|eravamo|era|erano|com['’]è|sono|siamo) (?:già |appena |mai |anche |poi |stat[oaie] )?(?:\p{L}{2,}(?:at|ut|it)[oaie]|fatt[oaie]|dett[oaie]|pres[oaie]|mess[oaie]|vist[oaie]|scritt[oaie]|success[oaie]|venut[oaie])(?!\p{L})/iu;
const TAL_FATTO = /(?<!\p{L})(?:hai (?:già )?(?:fatt|segnat|salvat|mandat|mess|scritt|cancellat|aggiunt|tolt|impostat|chiamat)[oaie]|(?:l['’]|le |li |lo |la )hai (?:già )?\p{L}+t[oaie]|(?:cosa|che) hai (?:fatto|segnato)|è (?:stat[oa] )?(?:fatt|segnat|salvat|mandat|partit)[oa])(?!\p{L})/iu;
/// Di che cosa si parla: la frase e, se da sola dice poco («e quello?», «sì dai»), anche la sua frase di prima
function talScena(frase: string, prima = "", adesso = Date.now()): TalScena {
  const f = senzaNoteApp(frase), p = senzaNoteApp(prima), r = talRadici(f), vicine = talRadici(p);
  const proprie = r.size, parole = bancoParole(f), poche = r.size < 2; if (poche) { for (const w of vicine) r.add(w); parole.push(...bancoParole(p)); }
  const momento = !!bancoFinestra(f, new Date(adesso)), passato = GIA_PARLATO.test(f) || TAL_RICHIAMO.test(f) || (momento && bancoCercaPassato(f)) || (bancoChiede(f) && TAL_AVVENUTO.test(f));
  return { r, vicine, parole, temi: talTemi(poche ? `${f} ${p}` : f), secca: !menteChiede(f), passato, larga: passato && (momento || !proprie), chiedeFatto: TAL_FATTO.test(f), adesso };
}
/// Quanto una riga c'entra: le parole non comuni che hanno insieme, e una persona o un posto nominato da tutti e due («Ste» e «Stefano» sono lo stesso)
const talTocca = (t: string, s: TalScena, nome = 1): number => {
  const N = amNomi(t).filter((n) => s.parole.some((w) => w.length >= 3 && (n.startsWith(w) || w.startsWith(n)))).map((n) => n.slice(0, 5)); let k = N.length ? nome : 0;
  for (const w of talRadici(t)) if (s.r.has(w) && !N.includes(w)) k++;   // il nome si conta una volta sola
  return k;
};

// ── lo schermo ──
// L'app manda a ogni frase il catalogo di tutte le sezioni e di quello che sanno fare: 4.400 caratteri, un terzo di quello che Claude legge accanto alla frase, sempre uguali. Di nuovo c'è solo che cosa ha davanti.
const TAL_FISSO = /^(?:REGIA \(|SI APRONO: |SEMPRE: |SA FARE ANCHE DA CHIUSE)/;
let _talCatalogo: { testo: string; letto: number } | null = null;
/// L'ultimo catalogo intero sta anche in una riga del registro del clone: un cervello appena sveglio (o il turno che torna dal telefono, che lo schermo non lo rimanda) lo ritrova lì
const talRilegge = async (): Promise<string> => { try { const r = await _fetchVero(`${TECA_URL}/rest/v1/clone_consumi?select=testo:riga->>testo&riga->>tipo=eq.schermo&order=id.desc&limit=1`, { headers: _intestazioni(undefined, _servizio()), signal: AbortSignal.timeout(3000) }); return r.ok ? String((await r.json())?.[0]?.testo ?? "") : ""; } catch { return ""; } };
const talSegna = async (testo: string): Promise<void> => { try { (await _fetchVero(`${TECA_URL}/rest/v1/clone_consumi`, { method: "POST", headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer: "return=minimal" }), body: JSON.stringify([{ riga: { tipo: "schermo", testo } }]) })).body?.cancel(); } catch { /* si riprova al prossimo cambio */ } };
const talSpezza = (schermo: string) => { const p = schermo.split(" ‖ "); return { fisso: p.filter((x) => TAL_FISSO.test(x)), mosso: p.filter((x) => !TAL_FISSO.test(x)) }; };
/// Il catalogo intero si vede solo quando non c'è niente di aperto (le sezioni aperte escono dall'elenco): si tiene l'ultimo intero, così la testa non cambia ogni volta che lui apre una sezione
async function talCatalogo(schermo = ""): Promise<string> {   // senza la riga dello schermo (il turno che torna dal telefono) vale l'ultimo conosciuto
  const { fisso, mosso } = talSpezza(schermo), intero = fisso.length >= 4 && !schermo.endsWith("…") && !mosso.some((x) => /^DIETRO /.test(x)) && mosso.some((x) => /^DAVANTI JARVIS\b/.test(x));
  if (intero) {
    const testo = fisso.join(" ‖ "), nuovo = _talCatalogo?.testo !== testo;
    if (nuovo && _prova && !_prova.secco && !_al) _sottofondo.push(talRilegge().then((x) => x === testo ? undefined : talSegna(testo)));   // in sottofondo: la frase non aspetta
    if (nuovo) _talCatalogo = { testo, letto: _DateVera.now() };
    return testo;
  }
  if (!_talCatalogo) { const testo = await talRilegge(); if (testo) _talCatalogo = { testo, letto: _DateVera.now() }; }
  return _talCatalogo?.testo ?? "";
}
/// Accanto alla frase resta quello che si muove; sulla schermata principale, senza niente di aperto, non c'è niente da dire
function talSchermo(schermo: string | undefined, catalogo: string): string | undefined {
  if (!schermo || !catalogo) return schermo;
  const { mosso } = talSpezza(schermo);
  return mosso.length === 1 && /^DAVANTI JARVIS\b/.test(mosso[0]) ? undefined : mosso.join(" ‖ ");
}

// ── la testa ──
// Le regole dell'ascolto e la misura sono quelle di JARVIS, parola per parola: cambia solo il posto. Accanto alla frase resta un richiamo corto, perché l'ultima cosa letta è quella che pesa di più.
const talDentro = (nota: string) => nota.replace(/^\s*\[[^:]{1,40}:\s*/, "").replace(/\]\s*$/, "");
function talTesta(catalogo: string): string {
  return `\n[Come leggere le righe fra quadre accanto alla sua frase, una volta per tutte:
· Sono materia tua: lui non le vede. Accanto alla frase arriva solo quello che può c'entrare con quella frase: se una cosa serve davvero usala, la più viva, con parole tue; se non serve, lasciala dov'è. Quello che ti serve e non c'è, cercalo.
· [Già detto …] porta solo quello che c'entra adesso. Il resto vale lo stesso: battute, consigli, domande e chiusure già usate non tornano, nemmeno con altre parole.
· [Schermo …] c'è solo se ha davanti qualcosa o se è appena successo qualcosa. Se manca, davanti ha la schermata principale.
· [Ascolto: a voce …]: ${talDentro(NOTA_ASPETTO)}
· [Ascolto libero …]: ${talDentro(NOTA_SILENZIO)}
· [Come rispondere adesso: la misura di sempre …]: ${talDentro(MISURA_TURNO)}]${catalogo ? `\n[Schermo, quello che non cambia (il catalogo dell'app, vale a ogni frase): ${catalogo}]` : ""}\n`;
}
const TAL_MISURA = "[Come rispondere adesso: la misura di sempre, a voce, una o due frasi, al massimo tre; una per ogni argomento che ha toccato]";
const talMisura = (m: string) => m === MISURA_TURNO ? TAL_MISURA : m;
const TAL_ASCOLTO = "\n[Ascolto: a voce. Se la frase è chiaramente spezzata a metà, rispondi soltanto «[aspetto]»]";
const TAL_LIBERO = "\n[Ascolto libero: se è chiaro che non sta parlando con te, rispondi soltanto «[silenzio]»";
const talAscolto = (nota: string) => nota.replace(NOTA_ASPETTO, TAL_ASCOLTO).replace(NOTA_SILENZIO.slice(0, -1), TAL_LIBERO);

// ── quello che ha già detto ──
/// Le battute e i consigli che questa frase sta per far tornare: stesso argomento, o due parole in comune. Una sola non basta (29 dic: «la build è più fresca» tirava su «parlarne a mente fresca»), e nominarne
/// uno che non c'entra è peggio che tacerlo. Quello che riguarda un litigio torna solo se ne parla lui
const talGia = (righe: string[], s: TalScena, n: number): string[] => righe.map((t, i) => { const T = talTemi(t); return { t, i, v: T.includes("lite") && !s.temi.includes("lite") ? 0 : talTocca(t, s) + (T.some((x) => s.temi.includes(x)) ? 2 : 0) }; }).filter((x) => x.v >= 2).sort((a, b) => b.v - a.v || a.i - b.i).slice(0, n).sort((a, b) => a.i - b.i).map((x) => x.t);
function talGiaDetto(battute: string[], consigli: string[], storia: any[]): { battute: string[]; consigli: string[] } {
  const testi = (c: any): string => typeof c === "string" ? c : Array.isArray(c) ? c.filter((b: any) => b?.type === "text").map((b: any) => b.text).join(" ") : "";
  const sue = storia.filter((m) => m?.role === "user").map((m) => testi(m.content)), s = talScena(sue.at(-1) ?? "", sue.at(-2) ?? "");
  return { battute: talGia(battute, s, TAL.battute), consigli: talGia(consigli, s, TAL.consigli) };
}

// ── le azioni già fatte ──
/// Restano quelle appena fatte e quelle che c'entrano; delle altre si dice solo che ci sono, così «l'hai già segnato?» ha la sua risposta e una lista di tredici righe non sta accanto a un «buongiorno»
/// Una cosa appena messa in memoria torna col suo testo solo se la frase la tocca: scritta lì la si ha in mente. Il 1° gennaio, a «parliamo di qualcosa», il ricordo salvato un quarto d'ora prima non era
/// una cosa da riaprire, e il clone ha proposto proprio quella; JARVIS, che aveva davanti altro, ha proposto cose leggere e ha vinto
const TAL_MEMORIA = /^(?:memoria_|ricorda$|ricordi_|diario)/;
function talAzioni(tutte: string[], s: TalScena): string[] {
  const zitta = (a: string) => TAL_MEMORIA.test(a.split(" · ")[1]?.trim() ?? "") && !talTocca(a, s);
  if (s.chiedeFatto || s.passato || (tutte.length <= 1 && !tutte.some(zitta))) return tutte;   // se chiede che cosa ha fatto, il registro intero
  const stessa = (a: string) => a.split(" · ").slice(1).join(" · "), fatte = tutte.filter((a, i) => !tutte.slice(i + 1).some((b) => stessa(b) === stessa(a)));   // la stessa azione rifatta conta una volta, l'ultima
  const ora = new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date(s.adesso)).split(":").map(Number), qui = ora[0] * 60 + ora[1];
  const eta = (a: string) => { const m = a.match(/^(\d{2}):(\d{2})/); return m ? (qui - Number(m[1]) * 60 - Number(m[2]) + 1440) % 1440 : 0; };
  const voti = fatte.map((a, i) => ({ a, i, v: (eta(a) <= TAL.azioniMinuti && !zitta(a) ? 2 : 0) + talTocca(a, s) })), tieni = new Set(voti.filter((x) => x.v > 0).sort((x, y) => y.v - x.v || y.i - x.i).slice(0, TAL.azioni).map((x) => x.i));
  if (fatte.length && !tieni.size && !zitta(fatte.at(-1)!)) tieni.add(fatte.length - 1);
  const fuori = fatte.filter((_a, i) => !tieni.has(i)), conta = new Map<string, number>(); for (const a of fuori) { const n = a.split(" · ")[1]?.trim() ?? "azione"; conta.set(n, (conta.get(n) ?? 0) + 1); }
  return [...(fuori.length ? [`(nelle ${tieni.size ? "tre ore prima anche" : "ultime tre ore"}: ${[...conta].map(([n, k]) => k > 1 ? `${n} ×${k}` : n).join(", ")})`] : []), ...fatte.filter((_a, i) => tieni.has(i))];
}

// ── le conversazioni di prima ──
// JARVIS a ogni frase rimette per intero le due conversazioni delle ultime 48 ore. Quelle che questa frase richiama (lo dice il banco, organi 1 e 6) restano, sulla parte che c'entra; dell'ultima, se è di poco fa e
// si sta chiacchierando, resta una traccia; le altre aspettano che serva. La parte privata torna solo se il discorso tocca proprio quella: scritta lì con un «non lo tiri fuori tu» sarebbe comunque in mente.
// Che la sua conversazione c'entri per altro non basta (29 dic, dal vivo: accanto a un film c'era una cosa privata di tre settimane prima).
type TalDavanti = { testo: string; passa: boolean; vicine: string[] };
/// Di una faccenda privata il riassunto dice solo «una questione personale»: scritto accanto alla frase non dice niente e ce lo fa pensare
const TAL_VAGA = /question[ei] personal[ei]|cos[ae] privat[ae]|senza dettagli|poco chiar|non (?:è|sono) (?:stat[oaei] )?(?:chiar|compres)/i;
const TAL_TITOLO = /^\((?:oggi|ieri|\d+ giorni fa|\p{L}{3} \d|\d{1,2} \p{L}{3})[^()]{0,90}\) /u;
const talVoci = (b: string): string[] => { const o: string[] = []; for (const x of b.split(" · ")) if (!o.length || TAL_TITOLO.test(`${x} `)) o.push(x); else o[o.length - 1] += ` · ${x}`; return o; };
function talConversazioni(testo: string, banco: { davanti?: TalDavanti[]; giudicate?: boolean }, s: TalScena, parole: string[], quante: number): string {
  if (!testo || s.larga) return testo;   // «che cosa ti dicevo ieri»: tutto resta com'è. Se chiede di una cosa precisa («come si chiamava il negozio»), passa solo quello che c'entra: in una domanda sul passato una conversazione che non c'entra fa sbagliare (Lost in the Noise, 2026)
  const piano = (t: string) => t.replace(/\s+/g, " ").trim(), blocchi = testo.split(/(?=\n\[(?:Conversazioni precedenti|Riservato|Prima della pausa|Quante volte|Di questo ti ha))/), peso = new Map(parole.map((w): [string, number] => [w, 0.6]));
  const davanti = banco.davanti ?? [], servono = (banco.giudicate && !s.passato) || s.secca ? 2 : 1; let primo = true;   // se il significato ha già detto di no, una parola in comune non basta
  return blocchi.map((b) => {
    const c = b.match(/^\n\[Conversazioni precedenti: ([\s\S]*)\]$/);
    if (c && primo) {   // il primo blocco è quello di JARVIS; il secondo l'ha già scelto il banco
      primo = false; const voci = talVoci(c[1]), out: string[] = [];
      voci.forEach((v, i) => {
        const t = v.match(TAL_TITOLO)?.[0] ?? "", corpo = piano(v.slice(t.length)), d = davanti.find((x) => piano(x.testo).startsWith(corpo.slice(0, 100))), suo = talTocca(corpo, s, 2);
        // «che tempo fa domani», «apri la posta»: basta il comando
        if ((d?.passa && !s.secca) || suo >= servono) { out.push(t + bancoEstratto(corpo, [...new Set([...parole, ...[...s.r]])], peso, TAL.estratto, d?.vicine ?? [])); return; }
        const ore = talOre(t, s.adesso);
        // l'inizio di un discorso nuovo: di che cosa parlavano l'ultima volta, in una frase. Dopo, il filo è la conversazione stessa
        const f = i === voci.length - 1 && !s.secca && !s.passato && quante <= TAL.tracciaFrasi && ore !== null && ore <= TAL.tracciaOre ? corpo.split(/(?<=[.!?])\s+(?=[\p{Lu}«])/u).find((x) => x.length >= 30 && !TAL_VAGA.test(x)) : undefined;
        if (f) out.push(t + bancoTaglia(f, TAL.traccia));
      });
      return out.length ? `\n[Conversazioni precedenti: ${out.join(" · ")}]` : "";
    }
    if (c) return b;
    const r = b.match(/^(\n\[Riservato[^:]*: )([\s\S]*)\]$/);
    if (r) { const voci = talVoci(r[2]).filter((v) => amNominata(v, s.parole) || (s.temi.includes("lite") && talTemi(v).includes("lite")) || talTocca(v.replace(TAL_TITOLO, ""), s) >= 2); return voci.length ? `${r[1]}${voci.join(" · ")}]` : ""; }
    return b;
  }).join("");
}
/// Quante ore fa, dal titolo «(oggi, dom 6 dic 16:07, umore stanco)»
function talOre(titolo: string, adesso: number): number | null {
  const g = titolo.match(/^\((oggi|ieri)/)?.[1], o = titolo.match(/(\d{1,2}):(\d{2})/); if (!g || !o) return null;
  const x = new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date(adesso)).split(":").map(Number);
  return (x[0] * 60 + x[1] - Number(o[1]) * 60 - Number(o[2])) / 60 + (g === "ieri" ? 24 : 0);
}
// ═══════════════ fine dell'organo 18 ═══════════════
