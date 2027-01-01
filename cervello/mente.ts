// ═══════════════ CLONE · organo 15, «mente»: che cosa vuole da questa frase e come sta (28 dic) ═══════════════
// La corteccia prefrontale mediale e la giunzione temporo-parietale si fanno un'idea di quello che l'altro ha in testa PRIMA di rispondergli (Saxe e Kanwisher 2003). Con i modelli
// serve la stessa cosa: far scrivere loro che cosa vuole l'altro, prima della risposta, migliora la conversazione (ToMA, 2025). JARVIS oggi parte subito a rispondere.
// Qui Claude comincia con due parole fra quadre, «[ascolto, stanco]», che il signore non vede e non sente: il cervello le toglie dal flusso e le tiene. È lo stesso trucco di
// «[aspetto]», che JARVIS usa già. Costa sette parole di computer a risposta (meno di un decimo di secondo, circa un centesimo di dollaro al giorno) e nessuna chiamata in più.
// Quelle due parole servono poi a tutti: al freno (dopo un saluto niente domande), alla dopamina (in che momento quella mossa è piaciuta), all'amigdala, alla marcia.
type MenteLetta = { vuole: string; sta: string };
type MenteRiga = MenteLetta & { quando: number; mosse: string[]; momento: string; detto?: string[] };   // `detto`: le impronte di quello che JARVIS gli ha già raccontato di sé (organo 17)
const MENTE_VUOLE: Record<string, string> = { dato: "dato", risposta: "dato", informazione: "dato", azione: "azione", comando: "azione", parere: "parere", opinione: "parere", consiglio: "parere", ascolto: "ascolto", sfogo: "ascolto",
  compagnia: "compagnia", chiacchiera: "compagnia", scherzo: "scherzo", gioco: "scherzo", carica: "carica", continua: "continua", continuare: "continua", chiudere: "chiudere", saluto: "chiudere", lavoro: "lavoro" };
const MENTE_STA: Record<string, string> = { neutro: "neutro", normale: "neutro", bene: "bene", tranquillo: "bene", sereno: "bene", allegro: "allegro", contento: "allegro", carico: "carico", entusiasta: "carico", concentrato: "concentrato",
  stanco: "stanco", giù: "giù", giu: "giù", triste: "giù", teso: "teso", preoccupato: "teso", agitato: "teso", arrabbiato: "arrabbiato", nervoso: "arrabbiato", seccato: "arrabbiato" };
/// Le due parole, o niente se la parentesi è un'altra cosa (i toni della voce sono in inglese: «[slightly warm]»)
function menteLeggi(dentro: string): MenteLetta | null {
  const p = dentro.toLowerCase().normalize("NFC").split(/[^\p{L}]+/u).filter(Boolean); if (!p.length || p.length > 5) return null;
  const vuole = p.map((x) => MENTE_VUOLE[x]).find(Boolean), sta = p.map((x) => MENTE_STA[x]).find(Boolean);
  return vuole || sta ? { vuole: vuole ?? "", sta: sta ?? "" } : null;
}
/// Toglie le due parole dal flusso, dovunque capitino, anche se arrivano a pezzi. Il resto passa com'è, toni compresi.
function menteFiltro(nota: (m: MenteLetta) => void) {
  let coda = "", mangia = false;
  const testo = (t: string) => { if (mangia) { t = t.replace(/^\s+/, ""); if (t) mangia = false; } return t; };
  return (d: string, fine = false): string => {
    coda += d; let o = "";
    while (coda) {
      const i = coda.indexOf("["); if (i < 0) { o += testo(coda); coda = ""; break; }
      o += testo(coda.slice(0, i)); coda = coda.slice(i);
      const f = coda.indexOf("]");
      if (f < 0 && coda.length < 48 && !coda.includes("\n") && !fine) break;                       // forse non è finita
      // «[aspetto, neutro]»: Claude ha messo insieme il segnale dell'ascolto e le due parole. Prima si toglieva tutto, la risposta restava vuota e JARVIS diceva «non ho trovato nulla da dire» sopra di lui che parlava
      const g = f < 0 ? null : coda.slice(1, f).match(/aspett|silenz/i); if (g) { o += testo(/^a/i.test(g[0]) ? "[aspetto]" : "[silenzio]"); coda = coda.slice(f + 1); continue; }
      const m = menteLeggi(f < 0 ? (coda.match(/^\[\s*([\p{L}]+(?:\s*[,;·]\s*[\p{L}]+)?)/u)?.[1] ?? "") : coda.slice(1, f));
      if (m) { nota(m); coda = f < 0 ? coda.replace(/^\[\s*[\p{L}]+(?:\s*[,;·]\s*[\p{L}]+)?[\s\].:,–-]*/u, "") : coda.slice(f + 1); mangia = true; continue; }
      const n = f < 0 ? 1 : f + 1; o += testo(coda.slice(0, n)); coda = coda.slice(n);
    }
    return o;
  };
}
/// Sta in testa, nella parte che si rilegge dalla cache
const MENTE_REGOLA = `\n[Quando accanto alla sua frase trovi «comincia con le due parole», prima di parlare scrivi due parole solo per te, fra quadre e in italiano: che cosa vuole da questa frase e come sta. Lui non le vede e non le sente. Esempio: «[ascolto, stanco] …». Se invece devi dire soltanto «[aspetto]» o «[silenzio]», scrivi solo quello.
Che cosa vuole: dato (la risposta e basta) · azione (la fai, poche parole) · parere (una posizione tua e il perché) · ascolto (prima lui: una reazione sentita a quello che gli è successo, poi la tua; una premura sì, un consiglio no, niente riassunto) · compagnia (un pensiero tuo, leggero; se ti chiede di che cosa parlare, proponi cose che gli piacciono o che state facendo) · scherzo (stai al gioco, con una battuta nuova, meglio se su di te, anche quando ti prende in giro per un tuo difetto) · carica (forza, con fatti suoi) · continua (due parole e lo lasci parlare) · chiudere (lo saluti, senza domande) · lavoro (preciso, i fatti in ordine).
Come sta: neutro, bene, allegro, carico, concentrato, stanco, giù, teso, arrabbiato. Si capisce da parole, voce e da quello che gli è successo; nel dubbio neutro. Se è seccato per una cosa che non sei tu, non trattarlo come se ce l'avesse con te.
Poi rispondi a quello che vuole, non alla prima cosa che ti viene.
Quando si chiacchiera, dai suoi voti alla cieca: gli piace se ti agganci a una cosa precisa che ha appena detto o che è appena successa; se è contento stai sulla sua onda, senza correggerlo su un dettaglio; se chiede un perché, la tua ipotesi e che cosa servirebbe. Una risposta viva vale più di una secca, e prima viene lui, poi tu.
Se racconta un pericolo, un malanno o una giornata storta, si deve sentire che ti importa: il sollievo o il dispiacere, e come sta. Una cosa dolorosa o privata la riapre lui, non tu.]`;
const MENTE_RICORDA = "\n[Comincia con le due parole, fra quadre: che cosa vuole, come sta.]";
/// Le ultime righe vengono dai suoi voti alla cieca (tre giri, 62 coppie decise, dal 26 dic al 1° gennaio). Vince chi si aggancia a un fatto vero e recente; fra due risposte ha scelto quella che parla di più di lui 30 volte
/// su 45 e la più lunga 40 su 61; perde chi lo corregge su un dettaglio mentre è contento e chi risponde secco. Sono indizi per la prossima prova, non dimostrazioni
/// Con l'ascolto dell'app («rispondi soltanto «[aspetto]»…», più su nello stesso messaggio) le due parole valgono solo se risponde: la riga più vicina alla frase non deve vincere sul «non ha finito di parlare»
const menteRicorda = (ascolta: boolean) => ascolta ? "\n[Se rispondi, comincia con le due parole, fra quadre: che cosa vuole, come sta.]" : MENTE_RICORDA;
/// Un comando o una domanda secca non hanno bisogno di pensarci: lì le due parole non si chiedono, e la voce parte com'è oggi
const MENTE_SECCA = /^(?:ehi |ok )?(?:jarvis |j )?(?:per favore |adesso |ora |poi )?(?:apri|chiudi|metti|mettimi|mostra|mostrami|fissa|cerca|cercami|trova|trovami|segna|segnami|segnala|manda|mandami|chiama|accendi|spegni|riduci|alza|abbassa|leggi|leggimi|scrivi|cancella|togli|rimetti|rimettimi|ricordami|imposta|avvia|ferma|scorri|che ore sono|che ora è|che tempo fa|che tempo farà|quanti gradi|che giorno è|qual è (?:il|la) (?:data|temperatura))(?!\p{L})/u;
const menteChiede = (frase: string): boolean => { const f = dopaPiano(frase); return f.length > 1 && !MENTE_SECCA.test(f); };
/// JARVIS ha una riga per quando il signore racconta un guasto («una frase sul fatto, niente cause né diagnosi»), e la mette appena sente «build», «issue» o «claude code». Ma il signore ci lavora tutto il giorno: sulle
/// frasi vere era giusta 4 volte su 44, e toglieva la spiegazione proprio a chi l'aveva chiesta. Con la mente accesa serve che un guasto lo stia raccontando davvero
const MENTE_GUASTO = dopaRe("non (?:mi |ti |si |lo |la |li |le )?(?:sent\\p{L}+|funziona\\p{L}*|va|vanno|risponde\\p{L}*|rispondi|parte|partono|apre|aprono|vede|vedono|carica|arriva\\p{L}*|registra|prende|appare|compare|parl\\p{L}+)|ti sento (?:\\p{L}+ ){0,3}(?:piano|bass[oa]|male|a scatti|lontano)|(?:più |troppo |un po )(?:lent[oa]|bass[oa]|piano)|lentamente|(?:si |è |sono )(?:\\p{L}+ )?(?:blocca\\p{L}*|spent[oaie]|sparit[oaie]|spegne|spengono|chius[oa] da sol[oa]|taglia\\p{L}*)|sparisc\\p{L}+|mi tagli\\p{L}*|taglia\\p{L}* (?:la|le) (?:prima |ultima )?(?:frase|frasi|parola|parole)|doppi[oa]|bug|errore|errori|problema|difetto|crash\\p{L}*|impallat[oa]|scatta(?! una)|a scatti|gracchia|ronzi\\p{L}+|eco|fallit[oa]|non mi permett\\p{L}+|in riservato");
const menteSintomo = (frase: string): boolean => MENTE_GUASTO.test(dopaPiano(frase));
// ── l'emisfero destro: il tono della voce insieme alle parole ──
// Le parole le legge l'emisfero sinistro, il tono il destro; quando non vanno d'accordo l'uomo si fida del tono. L'app misura già velocità, forza, esitazioni, risate, sospiri e
// sussurri contro il suo solito («[Come parla: …]»); qui si mette insieme quello che ha detto e come l'ha detto. Niente «rilevatore di ironia»: nella voce spontanea i segni
// dell'ironia sono misti (italiano compreso) e sbaglierebbe spesso. Si dice solo quando la voce non va con le parole, e il perché.
const TONO_BENE = dopaRe("tutto (?:bene|ok|a posto|apposto|tranquillo)|(?:sto|va) (?:tutto )?bene|bene dai|niente(?: di che| di grave)?|non è (?:niente|nulla)|tranquillo|ci sta|figurati|va be(?:ne|h)|sì sì");
const TONO_MALE = dopaRe("(?:che|una) (?:merda|schifo|palle)|cazzo|vaffanculo|ti (?:odio|ammazzo|butto|spengo)|sei (?:scemo|stupido|un idiota|uno stronzo|pessimo|inutile)|maledetto|stronz[oa]|che nervi|mi gira(?:no)?");
const TONO_SU = dopaRe("bell[oai]|bellissim\\p{L}+|spaccat\\p{L}*|grande|evvai|finalmente|perfett[oa]|funziona|ce l ho fatta|ce l abbiamo fatta|che figata|fic[ao]|andiamo|dai");
type TonoLetto = { dice: string; sta: string };   // la riga per Claude, e come sembra che stia
function tonoFonde(voce: string | undefined, frase: string, ora: number): TonoLetto {
  const v = dopaPiano(voce ?? ""), f = dopaPiano(frase); if (!v || !f) return { dice: "", sta: "" };
  const ha = (s: string) => dopaRe(s).test(v);
  const ride = ha("riso|ride|ridendo"), sospira = ha("sospirat[oa]|sospira|sospiro"), sussurra = ha("sussurra|sussurrato"), veloce = ha("più veloce"), lento = ha("più lento"), forte = ha("voce più forte"), bassa = ha("voce più bassa"),
    piatta = ha("tono più (?:basso|piatto)|voce (?:più )?piatta"), viva = ha("tono più alto|voce più viva"), esita = ha("esita");
  const spento = sospira || piatta || (lento && bassa), acceso = (veloce && (forte || viva)) || (viva && forte);
  if (ride && TONO_MALE.test(f)) return { dice: "lo dice ridendo: sta scherzando, stai al gioco", sta: "allegro" };
  if (spento && !ride && TONO_BENE.test(f)) return { dice: `dice che va bene, ma la voce no (${[sospira && "sospira", piatta && "tono piatto", lento && "più lento", bassa && "più basso"].filter(Boolean).join(", ")}): non farglielo notare, stagli più vicino e lascia una porta aperta`, sta: "giù" };
  if (ride) return { dice: "ha appena riso", sta: "allegro" };
  if (acceso && TONO_MALE.test(f)) return { dice: "voce forte e svelta su parole dure: è agitato, tu resta calmo e corto", sta: "teso" };
  if (acceso) return { dice: TONO_SU.test(f) ? "voce forte e svelta: è carico, vagli dietro" : "", sta: TONO_SU.test(f) ? "carico" : "" };
  if (spento) return { dice: "voce lenta e bassa rispetto al suo solito: ha poca energia, frasi corte e calde", sta: "stanco" };
  // correzione sua: se la sera parla piano è perché è stanco, non perché voglia che si parli piano
  if (sussurra) return { dice: ora >= 21 || ora < 7 ? "parla piano perché è tardi o è stanco: tu parla normale" : "", sta: "" };
  return esita && lento ? { dice: "esita e va piano: sta ancora cercando le parole, non anticiparlo", sta: "" } : { dice: "", sta: "" };
}
// ── il quadro, una riga sola accanto alla sua frase ──
const MENTE_GIU = new Set(["stanco", "giù", "teso", "arrabbiato"]), MENTE_SU = new Set(["allegro", "carico"]);
/// In che momento siamo, prima che Claude lo dica: serve solo a scegliere che cosa ricordargli delle sue reazioni
function menteStima(frase: string, prima: string, sta: string): string {
  const s = modoDi(frase, prima); if (sta) { const m = dopaMomento("", sta); if (m !== "chiacchiera") return m; }
  return s.includes("stanco") || s.includes("racconta") ? "giu" : s.includes("scherzo") || s.includes("carica") || s.includes("complimento") ? "su" : s.includes("lavoro") || !menteChiede(frase) ? "lavoro" : "chiacchiera";
}
type MenteTurno = { tu?: string; umore?: InsulaUmore; fatti?: string[]; detto?: string[]; riga: string; tono: TonoLetto; delicato: boolean; imparato: DopaRiga | null; zitta?: boolean };   // `zitta`: la Confidente e il Profiler non lasciano tracce, nemmeno etichette (la stessa regola dei ricordi di JARVIS)
/// Legge quello che si sa di lui adesso: l'ultima volta che si è capito come stava, le sue reazioni, la voce. Al passato vede solo quello che c'era allora.
async function menteRighe(adesso: number): Promise<{ stati: MenteRiga[]; premi: DopaRiga[] }> {
  if (Array.isArray(_organi.prova?.mente)) return { stati: _organi.prova.mente.filter((x: any) => x.vuole !== undefined).map((x: any) => ({ mosse: [], momento: dopaMomento(x.vuole, x.sta), sta: "", ...x, quando: adesso - (x.minuti ?? 0) * 60_000 })), premi: _organi.prova.mente.filter((x: any) => x.premio !== undefined).map((x: any) => ({ ...x, quando: adesso - (x.minuti ?? 0) * 60_000 })) };
  const a = new Date(adesso).toISOString(), da = new Date(adesso - DOPA.giorni * 86400_000).toISOString(), poco = new Date(adesso - (_organi.insula ? INSULA.corpo : 3) * 3600_000).toISOString();
  const r: any[] = await tecaSql`select creato, organo, dati from clone_dialogo where creato <= ${a}::timestamptz and ((organo = 'dopamina' and creato > ${da}::timestamptz) or (organo = 'mente' and creato > ${poco}::timestamptz)) order by creato limit 6000`
    .catch((e: Error) => { console.log(`mente: ${e.message}`); return []; });
  const di = (o: string) => r.filter((x) => x.organo === o).map((x) => ({ ...(x.dati ?? {}), quando: new Date(x.creato).getTime() }));
  return { stati: di("mente") as MenteRiga[], premi: di("dopamina") as DopaRiga[] };
}
/// Quello che ha sentito davvero: se l'ha interrotto, il resto della risposta non l'ha mai sentito e non può averci reagito (24 frasi su 100 le dice mentre JARVIS parla, 1–19 dic)
const menteUdita = (mia: string) => /^\s*\(il signore mi ha interrotto prima/i.test(mia) ? "" : mia.split("(qui il signore mi ha interrotto")[0].trim();
async function menteTurno(y: { frase: string; prima: string; mia: string; voce?: string; adesso: number; dopamina: boolean; insula?: boolean; primo?: boolean; inizio?: number }): Promise<MenteTurno> {
  const x = { ...y, prima: senzaNoteApp(y.prima), mia: menteUdita(y.mia) }, salute = [x.frase, x.prima].some((t) => senteCorpo(t));
  const vitaP = x.insula && insulaChiede(x.frase, x.mia) ? insulaVita(x.adesso) : null;   // organo 17: si va a leggere solo se gli chiede come sta, insieme al resto
  const { stati: tuttiStati, premi } = await menteRighe(x.adesso), stati = tuttiStati.filter((s) => x.adesso - s.quando < 3 * 3600_000), ora = Number(new Intl.DateTimeFormat("it-IT", { timeZone: "Europe/Rome", hour: "2-digit", hourCycle: "h23" }).format(new Date(x.adesso)));
  const stato = stati.at(-1) ?? null, tono = tonoFonde(x.voce, x.frase, ora), fresco = stato && MENTE_GIU.has(stato.sta) && x.adesso - stato.quando < 90 * 60_000 ? stato : null;
  // la reazione alla risposta di prima: vale solo se la risposta c'è stata ed è di poco fa
  const reazione = x.mia ? dopaReazione(x.frase, x.prima) : 0;
  // a chi va il merito (corteccia orbitofrontale laterale: la sorpresa deve toccare la scelta che l'ha causata). Dopo un comando, un dato o un lavoro lui reagisce al risultato, non al modo: «le immagini non ci sono»
  // non vuol dire che due parole erano poche. Rivivendo le conversazioni vere intere (28 dic) erano 13 delle 24 reazioni che insegnavano una mossa, e nei momenti storti insegnavano «risposte corte: no». L'umore invece si muove lo stesso
  const risultato = !!stato && (/^(?:dato|azione|lavoro)$/.test(stato.vuole) || (!stato.vuole && !menteChiede(x.prima))), bene = reazione > 0 && DOPA_BENE.test(dopaPiano(x.frase));
  const imparato: DopaRiga | null = reazione && stato && x.adesso - stato.quando < 30 * 60_000 ? { quando: x.adesso, mosse: risultato || bene ? [] : x.mia !== y.mia.trim() ? dopaMossa(x.mia).filter((m) => m !== "corta" && m !== "lunga") : stato.mosse?.length ? stato.mosse : dopaMossa(x.mia), momento: stato.momento, premio: reazione, ...(bene ? { bene: true } : reazione > 0 && modoDi(x.frase, x.prima).includes("complimento") ? { lode: true } : {}) } : null, tutti = imparato ? [...premi, imparato] : premi;
  const sta = tono.sta || fresco?.sta || "", momento = menteStima(x.frase, x.prima, sta), scherza = modoDi(x.frase, x.prima).some((s) => s === "scherzo" || s === "complimento");
  // se adesso scherza lui, «niente battute» non vale più. E se si parla del suo corpo le mosse che gli piacciono non contano
  const storte = dopaStorte(tutti, x.adesso), sue = x.dopamina && !salute && !(scherza && storte) ? dopaRiga(tutti, momento, x.adesso) : "";
  const min = fresco ? Math.max(1, Math.round((x.adesso - fresco.quando) / 60_000)) : 0;
  // l'andamento: com'era poco fa e com'è adesso. Una persona nota soprattutto il cambio. Se l'ha appena detto lui a parole non serve
  const dice = modoDi(x.frase, x.prima), corregge = reazione < 0 || dice.includes("correzione"), oraGiu = MENTE_GIU.has(tono.sta), detto = dice.includes("stanco") || dice.includes("racconta"), oraSu = MENTE_SU.has(tono.sta) || dice.includes("scherzo") || dice.includes("complimento");
  const eraSu = stati.filter((s) => MENTE_SU.has(s.sta) && x.adesso - s.quando < 3 * 3600_000).at(-1), eraGiu = fresco && min >= 2;
  const andamento = oraGiu && !detto && eraSu && stato && !MENTE_GIU.has(stato.sta) ? `poco fa era ${eraSu.sta}, adesso no: qualcosa è cambiato, lascia che sia lui a dirlo`
    : oraSu && eraGiu ? "si è tirato su: vagli dietro, senza ricordargli com'era prima" : fresco && !oraGiu && !detto && !(corregge && /teso|arrabbiato/.test(fresco.sta)) && min >= 5 ? `${min} minuti fa era ${fresco.sta}: non cambiare registro di colpo` : "";
  // quando lo corregge, «calmo, poche parole» glielo dice già JARVIS nella riga più vicina alla frase: qui resta solo quello che lì non c'è (prima erano quattro righe per dire la stessa cosa)
  const parti = salute ? [] : [tono.dice, andamento, sue && (storte ? (corregge ? "è la seconda risposta di fila che non gli va bene: niente battute" : sue) : `dalle sue reazioni, in momenti così: ${sue}`)].filter(Boolean);
  // «che ore sono» resta una domanda da rispondere subito, anche se è giù. E uno stato di prima fa ragionare solo se è di poco fa e non è semplice stanchezza: se no, dopo un «sono stanco», ogni frase per un'ora e mezza
  // partiva più lenta (trovato spegnendo un organo alla volta: 59 frasi su 81). Il registro invece resta quello giusto per tutto il tempo: lo dice la riga del quadro
  const giuAdesso = oraGiu || detto, giuAppena = !!fresco && fresco.sta !== "stanco" && min <= 15;
  const delicato = menteChiede(x.frase) && (salute || (giuAdesso && (detto || !oraSu)) || (giuAppena && !oraSu));
  const tu = x.insula ? await insulaTurno({ frase: x.frase, prima: x.prima, mia: x.mia, adesso: x.adesso, stati: tuttiStati, premi: tutti, luiGiu: delicato || (MENTE_GIU.has(sta) && !oraSu), luiTriste: !oraSu && (sta === "giù" || sta === "stanco" || detto), luiSu: oraSu && !oraGiu, primo: x.primo === true, inizio: x.inizio }, vitaP)
    .catch((e) => { console.log(`insula: ${(e as Error).message}`); return INSULA_NIENTE; }) : INSULA_NIENTE;
  const zitta = [senzaNoteApp(x.frase), x.prima, x.mia].some((t) => NON_MEMORIZZARE.test(String(t ?? "").trim()));
  return { ...(zitta ? { zitta } : {}), ...(tu.riga ? { tu: tu.riga } : {}), ...(tu.fatti?.length ? { fatti: tu.fatti } : {}), umore: tu.umore, riga: parti.length ? `\n[Lui adesso, una lettura (se la frase dice altro, vale la frase): ${parti.join(" · ")}.]` : "", tono, delicato, imparato };
}
/// A turno finito le due parole si tolgono anche dal lavoro: lo leggono l'archivista dei ricordi e la giornata, e non le devono prendere per parole di JARVIS
const mentePulisci = (lavoro: any[]): any[] => lavoro.map((m) => {
  if (m?.role !== "assistant" || !Array.isArray(m.content) || !m.content.some((b: any) => b?.type === "text" && /\[\s*\p{L}/u.test(String(b.text)))) return m;
  const c = m.content.map((b: any) => { if (b?.type !== "text") return b; const f = menteFiltro(() => {}), t = f(String(b.text)) + f("", true); return t === b.text ? b : { ...b, text: t }; }).filter((b: any) => b?.type !== "text" || String(b.text).trim());
  return c.length ? { ...m, content: c } : m;
});
// ── un turno può finire in un'altra richiesta ──
// Succede con gli strumenti del telefono e con la risposta preparata mentre il signore fa una pausa (6 turni su 10, 7–19 dic): il cervello manda il lavoro all'app, l'app lo rimanda quando serve.
// Quello che la mente ha letto e che il freno ha fermato viaggia lì dentro, che per l'app è un pacco chiuso. Al ritorno si toglie subito: Claude rifiuta i campi che non conosce.
type MenteFreno = { perche: string; che: string };
function menteInSacca(lavoro: any[], letta: MenteLetta | null, ora: MenteTurno | null, freno: MenteFreno[] = []): any[] {
  const ultimo = ora?.fatti?.length ? [...lavoro].reverse().find((m) => m?.role === "assistant")?.content : null, d = ultimo ? insulaDetti(ora!.fatti, typeof ultimo === "string" ? ultimo : (ultimo as any[]).map((b) => b?.type === "text" ? b.text : "").join(" ")) : [];
  const s = { ...(d.length ? { d } : {}), ...(letta ? { l: letta } : {}), ...(ora?.imparato ? { i: ora.imparato } : {}), ...(ora?.tono.sta ? { s: ora.tono.sta } : {}), ...(ora?.zitta ? { z: 1 } : {}), ...(freno.length ? { f: freno.slice(0, 6).map((x) => ({ perche: x.perche, che: x.che })) } : {}) };
  return Object.keys(s).length && lavoro.length ? [...lavoro.slice(0, -1), { ...lavoro[lavoro.length - 1], _mente: s }] : lavoro;
}
function menteDaSacca(lavoro: any[]): { letta: MenteLetta | null; ora: MenteTurno | null; freno: MenteFreno[] } {
  let s: any = null; for (const m of lavoro) if (m && typeof m === "object" && "_mente" in m) { s = m._mente; delete m._mente; }
  // passa dal telefono: si riprende solo quello che ha la forma giusta
  const una = (x: unknown, n = 24) => typeof x === "string" && x.length <= n && /^[\p{L}, ]*$/u.test(x) ? x : "", sta = Object.values(MENTE_STA).includes(s?.s) ? s.s : "";
  const l = s?.l && (una(s.l.vuole) || una(s.l.sta)) ? { vuole: una(s.l.vuole), sta: una(s.l.sta) } : null, p = Number(s?.i?.premio), mosse = Array.isArray(s?.i?.mosse) ? s.i.mosse.map((x: unknown) => una(x)).filter(Boolean).slice(0, 6) : [];
  const i: DopaRiga | null = s?.i && Number.isFinite(p) && Math.abs(p) <= 2 && p !== 0 ? { quando: Number(s.i.quando) || Date.now(), mosse, momento: una(s.i.momento), premio: p, ...(s.i.lode === true ? { lode: true } : {}), ...(s.i.bene === true ? { bene: true } : {}) } : null;
  const detto = (Array.isArray(s?.d) ? s.d : []).filter((x: unknown) => typeof x === "string" && /^[a-z0-9]{3,8}$/.test(x)).slice(0, 4) as string[];
  return { letta: l, ora: i || sta || s?.z || detto.length ? { riga: "", tono: { dice: "", sta }, delicato: false, imparato: i, ...(s?.z ? { zitta: true } : {}), ...(detto.length ? { detto } : {}) } : null,
    freno: (Array.isArray(s?.f) ? s.f : []).map((x: any) => ({ perche: una(x?.perche, 60), che: una(x?.che) })).filter((x: MenteFreno) => x.che).slice(0, 6) };
}
/// Dopo la risposta si segnano le due parole e che mosse ha fatto; della risposta di prima, com'è andata; e quante volte il freno ha fermato qualcosa, e perché. Solo etichette, mai il testo. Nelle prove non si scrive niente.
async function menteSegna(letta: MenteLetta | null, risposta: string, prima: MenteTurno | null, freno: { perche: string; che: string }[] = []): Promise<void> {
  if (prima?.zitta || !_prova || (_prova.secco && _organi.prova?.segna !== true) || (_al && _organi.prova?.segna !== true)) return;
  const sta = letta?.sta || prima?.tono.sta || "", vuole = letta?.vuole ?? "", righe: any[] = [];
  // una battuta senza il tono scritto («[amused]») dal testo non si riconosce: lo dice Claude, che ha appena scelto di stare al gioco. Lo stesso per un parere (28 dic, provando il giro intero sul server)
  const mosse = [...new Set([...dopaMossa(risposta), ...(vuole === "scherzo" ? ["battuta"] : vuole === "parere" ? ["parere"] : [])])];
  if (prima?.imparato) { const { quando: _q, ...p } = prima.imparato; righe.push({ organo: "dopamina", dati: p }); }
  const detto = prima?.detto ?? insulaDetti(prima?.fatti, risposta);
  if (_organi.mente && (vuole || sta || mosse.length)) righe.push({ organo: "mente", dati: { vuole, sta, mosse, momento: dopaMomento(vuole, sta), ...(detto.length ? { detto } : {}) } });
  for (const f of freno) righe.push({ organo: "freno", dati: { perche: f.perche, che: f.che } });
  if (righe.length) await _fetchVero(`${TECA_URL}/rest/v1/clone_dialogo`, { method: "POST", headers: _intestazioni(undefined, { ..._servizio(), "content-type": "application/json", prefer: "return=minimal" }), body: JSON.stringify(righe) })
    .then((r) => { if (!r.ok) console.log(`mente: non segnata, ${r.status}`); return r.body?.cancel(); }).catch((e) => console.log(`mente: ${(e as Error).message}`));
}
// ═══════════════ fine dell'organo 15 ═══════════════
