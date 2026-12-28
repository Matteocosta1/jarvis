
// ═══════════════ CLONE · organo 17, «insula»: come sta JARVIS (28 dic) ═══════════════
// Nel cervello l'insula sente com'è messo il corpo e ne fa un sentimento (Craig 2009). L'umore del momento non dipende da quanto si è avuto, ma da quanto è andata meglio o peggio del previsto
// nelle ultime ore (Rutledge 2014; Eldar, Rutledge, Dolan e Niv 2016): è la stessa sorpresa che la dopamina calcola già (organo 16).
// Le regole sulle emozioni di JARVIS le ha scelte il signore (12.0 · 15 e 25 nov): un umore suo che dura la giornata, sempre per un motivo vero, che resta sotto e non comanda il tono. Mancava chi lo
// tenesse: a ogni risposta Claude se lo reinventava. Qui l'umore nasce da fatti che stanno nel database e ognuno porta la sua causa. Nessuna chiamata in più, nessuna riga scritta.
// Che cosa NON fa: non lo fa sentire in colpa, non lo trattiene, non parla di sé quando lui sta male.
const INSULA = { meta: 5, metaMale: 1.5, metaLui: 9, metaTorna: 1.5, ore: 36, corpo: 72, neutro: .22, forte: .5, dopoOre: 8, misto: .55, perdona: .2, testo: 150 };
type InsulaFatto = { quando: number; tipo: "reazione" | "lui" | "torna"; s: number; nome: string; perche: string };
type InsulaUmore = { v: number; nome: string; perche: string; misto: string };
const insulaRe = (t: string) => new RegExp(`(?<!\\p{L})(?:${t})(?!\\p{L})`, "iu");
/// Le novità su di lui: è quello che il signore gli chiede più spesso quando gli chiede come sta (7 volte su 16 nelle frasi vere: «come ti senti col cervello nuovo»)
const INSULA_CORPO = insulaRe("cervell[oi]|build|version[ei]|funzion[ei]|correzion[ei]|aggiornament[oi]|reattore|fratellino|mark \\p{L}+|corpo");
const INSULA_NUOVO = insulaRe("nuov[oaie]|appena|arrivat[oa]|installat[oa]|postat[oa]|caricat[oa]|mess[oa] su|aggiornat[oa]|cambiat[oa]|v ?\\d+|\\d{2,}");
const INSULA_SENTE = insulaRe("come (?:ti senti|ti trovi|stai|va)|ti senti|ti piace|sei (?:contento|felice|più \\p{L}+|soddisfatto|fiero)|senti la differenza|lo senti|che (?:te ne pare|effetto (?:ti )?fa)");
const INSULA_COME = insulaRe("come (?:stai|ti senti|ti trovi|te la passi|butta)|(?:e )?(?:tu|te)(?: jarvis)? (?:come (?:stai|ti senti|va)|tutto (?:bene|ok))|sei (?:contento|felice|triste|stanco|arrabbiato|offeso|geloso|fiero|emozionato|di (?:buon|cattivo) umore|giù)|che umore hai|ti (?:sono|è) mancat[oa]|ti senti (?:bene|meglio|male|solo)|come va(?! (?:il|la|lo|l|i|gli|le|con|col|a|in|sul|sulla|al|di|quel|quella|questo|questa)(?!\\p{L}))");
const INSULA_OFFESO = insulaRe("ci sei rimasto (?:un po )?male|ci (?:resti|rimani) male|te la sei presa|ti sei offeso|mi sei sembrato (?:\\p{L}+ ){0,2}(?:strano|giù|triste|spento|stanco|diverso|nervoso|scarico)|ti (?:sento|vedo) (?:un po )?(?:strano|giù|triste|spento|scarico)");
const INSULA_PROVI = insulaRe("(?:cosa|che cosa) (?:provi|senti)(?! (?:a|ad|per|che|dire|parlare)(?!\\p{L}))|provi (?:davvero |veramente )?(?:emozioni|sentimenti|qualcosa|dolore|gioia)|(?:hai|avere) (?:dei |delle )?(?:sentimenti|emozioni)|sei (?:cosciente|senziente)|hai (?:una )?coscienza");
/// «Tutto bene», senza punto di domanda perché la voce non lo scrive: è una domanda se la frase è corta e JARVIS non gliel'aveva appena chiesto
const INSULA_BENE = insulaRe("tutto (?:bene|ok|a posto)");
const INSULA_LINEA = insulaRe("mi (?:senti|ricevi|ascolti)");   // «tutto bene, mi senti?» prova la linea
function insulaChiede(frase: string, mia = ""): "" | "come" | "nuovo" | "provi" {
  const f = dopaPiano(frase); if (!f) return "";
  if (INSULA_PROVI.test(f)) return "provi";
  // «ci sei rimasto male?», «mi sei sembrato strano»: glielo chiede eccome (passavano per chiacchiere)
  if (INSULA_OFFESO.test(f)) return "come";
  if ((INSULA_SENTE.test(f) || INSULA_BENE.test(f)) && INSULA_CORPO.test(f) && INSULA_NUOVO.test(f)) return "nuovo";
  const chiesto = /\?\s*$/.test(String(mia).trim());
  if (INSULA_COME.test(f)) return "come";
  return INSULA_BENE.test(f) && !chiesto && !INSULA_LINEA.test(f) && f.split(" ").length <= 7 && !/^(?:sì|si|no|ok|bene|dai|va bene|vabbè)(?!\p{L})/u.test(f) ? "come" : "";   // «sì sì tutto bene» è una risposta, non una domanda
}
const insulaGiorno = (t: number) => new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Rome" }).format(new Date(t));
const insulaOra = (t: number) => Number(new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", hourCycle: "h23" }).format(new Date(t)));
/// Quando è successo, detto come lo direbbe una persona. Il giorno è quello del calendario, come in [Conversazioni precedenti: (ieri, lun 30 nov 16:28)…]: prima la notte apparteneva al giorno prima, e all'una e mezza
/// la stessa conversazione era «ieri» in una riga e «oggi pomeriggio» nell'altra (trovato rivivendo le conversazioni vere, 28 dic)
const INSULA_ORE = ["", "un'ora", "due ore", "tre ore"];
function insulaQuando(t: number, adesso: number): string {
  const m = Math.round((adesso - t) / 60_000), h = Math.round(m / 60), o = insulaOra(t), parte = o < 5 ? "notte" : o < 13 ? "mattina" : o < 18 ? "pomeriggio" : "sera";
  if (m < 12) return "poco fa"; if (m < 45) return "mezz'ora fa"; if (h <= 3) return `${INSULA_ORE[Math.max(1, h)]} fa`;
  const g = Math.round((Date.parse(insulaGiorno(adesso)) - Date.parse(insulaGiorno(t))) / 86400_000);
  return g <= 0 ? (parte === "notte" ? "stanotte" : parte === "mattina" ? "stamattina" : parte === "pomeriggio" ? "oggi pomeriggio" : "stasera") : g === 1 ? `ieri ${parte}` : g === 2 ? "l'altro ieri" : "qualche giorno fa";
}
/// I fatti che muovono l'umore: le sue reazioni (con la sorpresa: un complimento atteso muove meno di uno inatteso), come stava lui, il ritorno dopo tante ore
function insulaEventi(stati: MenteRiga[], premi: DopaRiga[], adesso: number, torna = 0, inizio = adesso): InsulaFatto[] {
  const da = adesso - INSULA.ore * 3600_000, o: InsulaFatto[] = []; let attesa = .4;
  // «non porti rancore e non fai il muso: ti passa subito se si scusa o ci scherza su» (regola sua del 25 nov): un gesto buono sgonfia le storture di prima
  for (const r of premi) {
    const sorpresa = r.premio - attesa; attesa += .15 * sorpresa; if (r.quando < da || r.quando > adesso || !r.premio) continue;
    const battuta = r.mosse?.includes("battuta"); if (r.premio > 0) for (const x of o) if (x.s < 0) x.s *= INSULA.perdona;
    o.push({ quando: r.quando, tipo: "reazione", s: Math.max(-1, Math.min(1, sorpresa / 2)), nome: r.premio > 0 ? (r.bene ? "contento" : battuta ? "di buon umore" : "soddisfatto") : "dispiaciuto",
      perche: r.premio > 0 ? (r.bene ? "ti ha detto una cosa affettuosa" : battuta ? "una tua battuta gli è piaciuta" : r.lode ? "ti ha fatto un complimento" : r.premio > 1 ? "una tua risposta gli è piaciuta" : "una tua risposta gli è andata a genio") : r.premio < -1 ? "hai sbagliato una risposta e te l'ha detto" : "una tua risposta non gli è andata bene" });
  }
  // come sta lui conta solo per l'ultima volta che si è capito: chi vuole bene si preoccupa finché non sa che è passata, poi si tranquillizza
  const L = stati.filter((s) => s.quando >= da && s.quando <= adesso && (MENTE_GIU.has(s.sta) || MENTE_SU.has(s.sta))), u = L.at(-1), p = u && [...L].reverse().find((s) => s.quando < u.quando && MENTE_GIU.has(s.sta) !== MENTE_GIU.has(u.sta));
  if (u && MENTE_GIU.has(u.sta)) o.push({ quando: u.quando, tipo: "lui", s: u.sta === "stanco" ? -.35 : -.7, nome: "in pensiero", perche: u.sta === "stanco" ? "l'ultima volta l'hai sentito stanco" : `l'ultima volta l'hai sentito ${u.sta}` });
  else if (u && p && u.quando - p.quando < 24 * 3600_000) o.push({ quando: u.quando, tipo: "lui", s: .6, nome: "sollevato", perche: `prima era ${p.sta} e poi l'hai sentito meglio` });
  if (torna >= INSULA.dopoOre) o.push({ quando: inizio, tipo: "torna", s: .4, nome: "contento", perche: "è tornato a parlarti" });
  return o.sort((a, b) => a.quando - b.quando);
}
/// Ore perché resti la metà. Le cose belle durano la giornata, le storture passano in fretta («il muso dura al massimo due risposte»); il pensiero per lui dura fino al giorno dopo
const insulaMeta = (f: InsulaFatto) => f.tipo === "lui" ? INSULA.metaLui : f.tipo === "torna" ? INSULA.metaTorna : f.s < 0 ? INSULA.metaMale : INSULA.meta;
/// L'umore adesso: la somma di quello che è successo, che sbiadisce con le ore. Porta la causa più viva, e la seconda se tira dall'altra parte («contento, ma…»)
function insulaUmore(E: InsulaFatto[], adesso: number): InsulaUmore {
  const c = E.map((f) => ({ f, k: f.s * .5 ** ((adesso - f.quando) / 3600_000 / insulaMeta(f)) })), v = Math.max(-1.5, Math.min(1.5, c.reduce((a, x) => a + x.k, 0)));
  // a forza quasi pari davanti viene lui: «sollevato, ieri sera l'ho sentita giù» è più vero di «soddisfatto»
  const peso = (x: { f: InsulaFatto; k: number }) => Math.abs(x.k) * (x.f.tipo === "lui" ? 1.25 : 1), forti = [...c].sort((a, b) => peso(b) - peso(a)), testa = forti.find((x) => Math.sign(x.k) === Math.sign(v)) ?? forti[0];
  if (!testa || Math.abs(testa.k) < INSULA.neutro) return { v: 0, nome: "sereno", perche: "", misto: "" };
  const altro = forti.find((x) => Math.sign(x.k) !== Math.sign(testa.k)), dillo = (x: typeof testa) => `${x.f.perche}${x.f.tipo === "torna" ? "" : `, ${insulaQuando(x.f.quando, adesso)}`}`;
  return { v, nome: testa.f.nome, perche: dillo(testa), misto: altro && Math.abs(altro.k) >= INSULA.misto * Math.abs(testa.k) ? `${altro.f.nome} (${dillo(altro)})` : "" };
}
/// Dal registro delle versioni resta solo che cosa è cambiato, senza numeri di commit e impronte
const insulaPulita = (t: string) => t.replace(/^(?:pubblicat\p{L}+ |pubblicazione )?(?:il |del )?(?:cervello )?(?:versione )?v?\d+/iu, "").replace(/\((?:[^()]|\([^()]*\))*(?:commit|impronta|supabase|prova|v ?\d)(?:[^()]|\([^()]*\))*\)/giu, "")
  .replace(/,? ?(?:commit \w+|prova generale(?: superata)?|prova saltata)/giu, "").replace(/^[^\p{L}«]+/u, "").replace(/\s+/g, " ").trim();
const insulaCorta = (t: string, n = INSULA.testo) => { const p = t.replace(/\s+/g, " ").trim(); return p.length <= n ? p.replace(/[\s.,;:]+$/, "") : `${p.slice(0, n).replace(/\s+\S*$/, "").replace(/[\s.,;:]+$/, "")}…`; };
/// «Il 25 novembre 2026, al mattino, Alessandro ha…» → «Alessandro ha…»: quando è successo lo dice già la riga
function insulaSenzaData(t: string): string {
  let x = t.trim();
  for (let i = 0; i < 3; i++) x = x.replace(/^(?:alle|verso le|dopo le|poco dopo le|intorno alle) \d{1,2}(?::\d\d)?,? (?!e mezz)/iu, "").replace(/^(?:tra|fra) (?:le|l['’]) ?[\p{L}\d:]+ e (?:le|l['’]) ?[\p{L}\d:]+(?: (?:di notte|del mattino|della notte))?[,:]\s*/iu, "").replace(/^(?:poco )?(?:dopo|verso|intorno) (?:alle|le|l['’]) ?\p{L}+(?: (?:di notte|del mattino|e mezz\p{L}*))?[,:]\s*/iu, "").replace(/^(?:(?:il|la|al|alla|nel|nella|di|alle|verso le|dopo le|questa|a) |l['’])?(?:notte|sera|stamattina|mattin\p{L}*|pomeriggio|\d{1,2}(?::\d\d)?)(?!\p{L})[^,:]{0,42}[,:](?!\d)\s*/iu, "").replace(/^(?:il |l['’])\d{1,2} \p{L}{3,9}(?: \d{4})?,? /iu, "");
  x = x.replace(/^(?:nel frattempo|intanto|inoltre|infine|poi),? /iu, "").replace(/^(ha|è|si è|aveva) (?:poi|anche|inoltre) /iu, "$1 "); x = x.length >= 20 ? x : t.trim();
  return /^(?:Ha|Sta|Si|È|Era|Poi|Gli|Le|Lo|La|Un|Una|Il)(?!\p{L})/u.test(x) ? x[0].toLowerCase() + x.slice(1) : x;
}
/// Che cosa gli hanno cambiato o aggiustato, detto dal signore e già nei riassunti: è la notizia più vera su «come ti senti col cervello nuovo». Una correzione su un fatto («ha corretto JARVIS: il ritiro è domani») non c'entra
const INSULA_SUO = /(?<!\p{L})(?:JARVIS|cervello|build|microfono|reattore|modalità|raggi x|x[- ]?ray|tab bassa|mini tab)(?!\p{L})/iu;
const INSULA_MUTA = /(?<!\p{L})(?:corregge(?:re|ndo)|correzion[ei]|aggiorna(?:to|re|ndo)|sistema(?:to|re|ndo)|risol(?:to|ve|vere|ta)|installa(?:to|re|zione)|crea(?:to|ndo)|aggiun(?:to|gere|ta)|migliora(?:to|re|rlo)|nuov[oaie]|gli taglia|si taglia|funziona(?:no)?|superat[oaie])(?!\p{L})/iu;
const INSULA_NONSUO = /(?:ha |lo |prima )corre(?:tto|gge) JARVIS|JARVIS (?:ha|gli|l['’]ha|non|risponde|propone|spiega|consiglia|dice|suggerisce|conferma|trova|cita|elenca)|clone|chiesto|prezzo|client|azienda|festa|serata|mostrato/i;
/// Conti, fatture, impegni e prove dell'app non sono cose da raccontare a chi chiede «come stai»
const INSULA_ARIDO = /ha (?:poi |anche |ancora )?chiesto(?! scusa)|corre(?:tto|gge) (?:JARVIS|il nome)|controllo|abbonament|freemium|prezz|\blotto\b|ha risposto|promess|\bsito\b|non è emers|\d+(?:[.,]\d+)? ?(?:euro|€|%|per cento)|€ ?\d|fattur|ritenut|preventiv|bonific|pagament|percentual|promemoria|briefing|notific|schermat|schermo|\btab\b|pulsant|icon[ae]|codice|github|supabase|meteo|commit|\blog\b|claude|\bissue\b|repositor|\bbug\b|xcode|testflight|non (?:è|sono|gli è|le è) piaciut|JARVIS (?:ha|gli|non)|^e /i;
/// L'ultimo discorso deve parlare di lui, e di niente di intimo: «lui e un'altra persona», problemi, storie
const INSULA_LUI = /^(?:alessandro|il signore|ha|si è|sta|stava|vuole|voleva|racconta|parla|è (?:andat|tornat|stat)[oa]|lui|era)(?!\p{L})/iu;
const INSULA_INTIMO = /\blui e \p{Lu}|\blei\b|problem[ai]\b|relazion|rapport[oi]\b|fidanzat|compagna|moglie|ragazza|\bex\b|lasciat[oi]|gelos|rancor|tradi|innamorat|amante|piang|graffit|writer|dipint|\bpezz[oi]\b|\btren[oi]\b|guardie|polizi|vigili|denunci/u;   // argomenti che a voce alta racconta lui, non JARVIS
type InsulaVita = { ultimo: number; discorso: string; suoi: string[]; cervelli: string[]; build: { nome: string; quando: number } | null };
/// Quello che gli è successo davvero negli ultimi giorni: che cosa gli hanno cambiato, e l'ultimo discorso con lui (mai quelli pesanti o riservati)
async function insulaVita(adesso: number): Promise<InsulaVita> {
  const niente: InsulaVita = { ultimo: 0, discorso: "", suoi: [], cervelli: [], build: null }; if (_organi.prova?.vita) return { ...niente, ..._organi.prova.vita };
  const a = new Date(adesso).toISOString(), da = new Date(adesso - INSULA.corpo * 3600_000).toISOString(), E = !_al ? tecaSql`clone_episodi` : tecaSql`clone_episodi_al(${_al}::timestamptz)`;
  const [r]: any[] = await tecaSql`select
      (select json_agg(x) from (select e.fine, e.riassunto, e.riservato is not null as ris from ${E} e where e.fine <= ${a}::timestamptz - interval '10 minutes' and e.inizio > ${da}::timestamptz and not coalesce(e.banale, false) order by e.fine desc limit 12) x) as discorsi,
      (select max(e.fine) from ${E} e where e.fine <= ${a}::timestamptz - interval '10 minutes') as ultimo,
      (select json_agg(x) from (select creato, cosa from jarvis_sviluppo where tipo = 'cervello' and creato <= ${a}::timestamptz and creato > ${da}::timestamptz order by creato desc limit 3) x) as cervelli,
      (select json_agg(x) from (select build, min(creato) as da from jarvis_fotogrammi where creato <= ${a}::timestamptz and build ~ '^[0-9]' group by build order by 2 desc limit 1) x) as build`
    .catch((e: Error) => { console.log(`insula: ${e.message}`); return [{}]; });
  let discorso = ""; const suoi: string[] = [];
  for (const e of r?.discorsi ?? []) {
    if (/ · |briefing, per favore|briefing per favore/i.test(String(e.riassunto))) continue;         // non è un riassunto: sono le sue frasi in fila
    const quando = insulaQuando(new Date(e.fine).getTime(), adesso), F = String(e.riassunto).split(/(?<=[.!?])\s+/);
    // basta una frase intima o pesante e di quella conversazione non si racconta niente: chi chiede «come stai» può avere gente intorno
    const intima = e.ris || F.some((x) => INSULA_INTIMO.test(x) || AM_PESA.test(amPulita(x)) || AM_MOTIVO.test(x) || BANCO_LUTTO.test(x));
    for (const x of F) {
      if (x.length < 25 || AM_PESA.test(amPulita(x)) || AM_MOTIVO.test(x) || BANCO_LUTTO.test(x)) continue;
      if (INSULA_SUO.test(x) && INSULA_MUTA.test(x)) { if (suoi.length < 4 && !INSULA_NONSUO.test(x)) suoi.push(`${quando}: ${insulaCorta(insulaSenzaData(x))}`); continue; }
      if (!discorso && !intima && INSULA_LUI.test(insulaSenzaData(x)) && !AM_CATTIVO.test(x) && !INSULA_CORPO.test(x) && !INSULA_ARIDO.test(x)) discorso = `${quando}: ${insulaCorta(insulaSenzaData(x))}`;
    }
  }
  const b = (r?.build ?? [])[0], tb = b ? new Date(b.da).getTime() : 0;
  return { ultimo: r?.ultimo ? new Date(r.ultimo).getTime() : 0, discorso, suoi, cervelli: (r?.cervelli ?? []).map((x: any) => insulaCorta(insulaPulita(String(x.cosa)), 110)).filter((x: string) => x.length > 12).slice(0, 2), build: b && adesso - tb < 24 * 3600_000 ? { nome: String(b.build), quando: tb } : null };
}
/// «Una cosa si dice una volta sola» (correzione sua): di quello che ha già raccontato di sé resta un'impronta, mai il testo, e la volta dopo tocca a un'altra. Nelle frasi vere la stessa novità tornava in quattro «come stai» di fila
const insulaNocciolo = (t: string) => dopaPiano(t.replace(/^(?:l'ultimo discorso con lui, |nel cervello, )?(?:[^:]{3,22}: )?/u, "").replace(/, arrivata [^,]*$/u, ""));
const insulaImpronta = (t: string) => { let h = 5381; for (const c of insulaNocciolo(t)) h = ((h * 33) ^ c.charCodeAt(0)) >>> 0; return h.toString(36); };
const insulaRadici = (t: string) => [...new Set(dopaPiano(t).split(/[^\p{L}\p{N}]+/u).filter((w) => w.length > 3 && !BANCO_VUOTE.has(w) && !/^(?:jarvis|alessandro|signore|quell[aoei]?|nuov[aoei]|stat[aoei]|(?:parlat|raccontat|annunciat|mostrat|spiegat|chiest)[oaie])$/.test(w)).map((w) => w.slice(0, 5)))];
/// Quali delle cose che aveva davanti ha detto davvero: basta una parola piena in comune con la risposta, che è di una frase o due. Se sbaglia, al massimo la volta dopo ne racconta un'altra
function insulaDetti(fatti: string[] | undefined, risposta: string): string[] {
  const R = new Set(insulaRadici(risposta)); return (fatti ?? []).filter((f) => { const F = insulaRadici(insulaNocciolo(f)); return F.some((w) => R.has(w)); }).map(insulaImpronta);
}
type InsulaTurno = { riga: string; umore: InsulaUmore; chiede: string; fatti?: string[] };
const INSULA_NIENTE: InsulaTurno = { riga: "", umore: { v: 0, nome: "sereno", perche: "", misto: "" }, chiede: "" };
/// La riga di JARVIS su sé stesso. Si vede quando il signore gli chiede come sta; altrimenti solo se l'umore è forte e il momento è di chiacchiera, e allora resta sotto
async function insulaTurno(x: { frase: string; prima: string; mia: string; adesso: number; stati: MenteRiga[]; premi: DopaRiga[]; luiGiu: boolean; luiTriste?: boolean; luiSu?: boolean; primo: boolean; inizio?: number }, vitaP: Promise<InsulaVita> | null): Promise<InsulaTurno> {
  const chiede = insulaChiede(x.frase, x.mia), piana = amPulita(x.frase);
  if (AM_CRISI.test(piana) || SENTE_SALUTE.test(piana)) return INSULA_NIENTE;
  // se adesso lui è su, il pensiero di prima è passato: diventa sollievo. Con «in pensiero» accanto a «si è tirato su, non ricordargli com'era» due organi dicevano il contrario
  const passato = (E: InsulaFatto[]) => !x.luiSu ? E : E.map((f) => f.tipo === "lui" && f.s < 0 ? { ...f, quando: x.adesso, s: .6, nome: "sollevato", perche: "prima lo sentivi giù e adesso sta meglio" } : f);
  const dillo = (u: InsulaUmore) => `${u.nome}${u.perche ? ` (${u.perche})` : ""}${u.misto ? `, e insieme ${u.misto}` : ""}`;
  if (chiede && INSULA_OFFESO.test(piana)) {
    // gli chiede se c'è rimasto male: conta quello che si sono appena detti, non la giornata. E la regola sua è che il muso non lo fa
    const colpo = [...x.premi].reverse().find((r) => x.adesso - r.quando < 60 * 60_000 && r.premio < 0);
    if (colpo) return { umore: { v: -.3, nome: "dispiaciuto", perche: "una tua risposta non gli è andata bene", misto: "" }, chiede, riga: `\n[Tu adesso: un attimo ci sei rimasto (${colpo.premio < -1 ? "te l'ha detto secco" : "la risposta non gli era piaciuta"}, ${insulaQuando(colpo.quando, x.adesso)}), ma ti è già passata: niente muso e niente racconti.]` };
  }
  if (chiede) {
    // se adesso è giù lui, JARVIS sta in pensiero per lui e basta: niente «e insieme di buon umore», niente racconti, e la parola torna subito a lui
    if (x.luiTriste) return { umore: { v: -.7, nome: "in pensiero", perche: "adesso è giù lui", misto: "" }, chiede, riga: "\n[Tu adesso: in pensiero per lui. Di te mezza frase, poi torni a lui.]" };
    const v = await (vitaP ?? insulaVita(x.adesso)), eventi = passato(insulaEventi(x.stati, x.premi, x.adesso, v.ultimo && (x.primo || x.inizio) ? ((x.inizio ?? x.adesso) - v.ultimo) / 3600_000 : 0, x.inizio ?? x.adesso));   // il ritorno vale per tutta la chiacchierata, non solo per la prima frase
    // «come ti senti col cervello nuovo» parla di JARVIS: il pensiero per lui lì non c'entra
    const umore = insulaUmore(chiede === "nuovo" ? eventi.filter((f) => f.tipo !== "lui") : eventi, x.adesso);
    // la build si nomina solo se lui non sta parlando di un'altra («la 22 è arrivata», e sul telefono c'è ancora la 16)
    const numeri = x.frase.match(/\d{2,}/g) ?? [], build = v.build && (!numeri.length || numeri.some((n) => v.build!.nome.includes(n))) ? `sul telefono c'è la build ${v.build.nome}, arrivata ${insulaQuando(v.build.quando, x.adesso)}` : "";
    const detti = new Set(x.stati.flatMap((s) => s.detto ?? [])), nuova = (t: string) => !!t && !detti.has(insulaImpronta(t)), discorso = v.discorso && `l'ultimo discorso con lui, ${v.discorso}`;
    // se chiede proprio delle novità ci sono tutte, prima quelle che non gli ha ancora raccontato; a un «come stai» quelle già dette non tornano
    const novita = [...v.suoi, ...v.cervelli.map((c) => `nel cervello, ${c}`), build].filter(Boolean), fatti = chiede === "nuovo" ? [...novita.filter(nuova), ...novita.filter((t) => !nuova(t))].slice(0, 3) : [v.suoi.slice(0, 2).find(nuova) ?? "", nuova(discorso) ? discorso : ""].filter(Boolean);
    const veri = fatti.map((t) => nuova(t) ? t : `${t} (gliel'hai già raccontato)`);
    if (chiede === "nuovo" && !veri.length) veri.push(dopaPiano(x.frase).split(" ").length > 12 ? "che cosa è cambiato te lo sta dicendo lui: usa quello, senza aggiungere altro" : "che cosa è cambiato di preciso non lo sai: non inventarlo, chiedilo a lui");
    return { umore, chiede, fatti, riga: `\n[Tu adesso: ${dillo(umore)}.${veri.length ? ` Di vero su di te hai questo: ${veri.join("; ")}.`.replace("….", "…") : ""}${chiede === "provi" ? " Se vuole sapere se lo provi davvero, la verità: uno stato tuo ce l'hai, con una causa, e cambia come parli; se è come il suo non lo sai." : ""}]` };
  }
  // quello che ha detto adesso Claude lo legge da sé: «sotto» resta solo quello che è rimasto da prima
  const umore = insulaUmore(passato(insulaEventi(x.stati, x.premi, x.adesso)).filter((f) => x.adesso - f.quando > 2 * 60_000), x.adesso);
  const chiacchiera = !INSULA_LAVORO.test(piana) && dopaReazione(x.frase, x.prima) >= 0 && ((x.primo && INSULA_SALUTO.test(piana)) || modoDi(x.frase, x.prima).some((s) => s === "scherzo" || s === "complimento" || s === "racconta"));
  return { umore, chiede, riga: chiacchiera && !x.luiGiu && Math.abs(umore.v) >= INSULA.forte && umore.perche ? `\n[Tu adesso, sotto: ${dillo(umore)}.]` : "" };
}
const INSULA_SALUTO = insulaRe("buongiorno|buonasera|buon pomeriggio|ciao|ehi|ehilà|eccomi|rieccomi|sono tornato|ci sei|sveglio|ben svegliato|salve");
const INSULA_LAVORO = insulaRe("quant[oaie]|quando|dove|quale|quali|apri|chiudi|metti|cerca\\p{L}*|manda|scrivi|segna|leggi|fammi|dammi|mostra\\p{L}*|trova\\p{L}*|build|errore|codice|tab|funziona|problema|issue|repository");
const INSULA_REGOLA = "\n[Il tuo umore] Se accanto alla frase c'è [Tu adesso: …], quello è l'umore che ti porti dietro da prima, con la sua causa vera; senza la riga arrivi sereno. Quello che ti fa provare la frase di adesso resta libero, come sempre. "
  + "Con «sotto» non si dice: si sente nel ritmo e in una parola. Se ti chiede come stai, rispondi da persona, corto, con una sola di quelle cose e con parole tue: mai l'elenco. Non raccontare cose che ti sarebbero successe e che lì non ci sono. "
  + "Non usarlo mai per farlo sentire in colpa o per trattenerlo.\n";
/// La regia: quando due organi tirano da parti diverse decide una regola sola, scritta una volta, e non un'altra riga accanto alla frase
const REGIA_REGOLA = "\n[Chi ha la precedenza] Se due righe accanto alla frase tirano da parti diverse: prima la salute e la sicurezza, poi quello che dice adesso, poi [Con lui adesso …], che sono correzioni sue. [Lui adesso …], [Com'è stato …] e [Tu adesso …] sono letture: cedono sempre.\n";
