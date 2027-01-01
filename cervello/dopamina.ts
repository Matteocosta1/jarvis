// ═══════════════ CLONE · organo 16, «dopamina»: imparare dalle sue reazioni (28 dic) ═══════════════
// I gangli della base scelgono la mossa e la dopamina non segna il premio, segna la SORPRESA: premio vero meno premio atteso (Schultz, Dayan e Montague 1997). Se una mossa andava
// già bene e va bene ancora, non si impara niente; se delude, si impara molto. Quando le mosse sono più d'una insieme («una battuta e un consiglio») la sorpresa si divide fra
// loro (Rescorla e Wagner 1972), così con le settimane il merito e la colpa vanno alla mossa giusta.
// Il premio è la frase dopo del signore: «bravissimo», una risata, «no, non è quello», «te l'ho già detto». Le reazioni nelle conversazioni sono frequenti ma rumorose (Liu e altri
// 2025): perciò si contano solo quelle chiare e rivolte a JARVIS, quello che dice del mondo («che freddo») non conta, e una riga compare solo con prove sufficienti.
// Le correzioni dette a parole (organo 7) restano davanti a tutto: la dopamina non le contraddice mai. Solo codice, nessun modello.
type DopaRiga = { quando: number; mosse: string[]; momento: string; premio: number; lode?: boolean; bene?: boolean };   // `lode`: l'ha detto con un complimento, non solo con una risata o un «perfetto»; `bene`: «ti voglio bene», «grazie per ieri»: non parla di una risposta
/// Manopole scelte su 160 mesi di vita finta, con le frequenze vere (28 dic): in un mese riconosce 9 gusti forti su 10 e ne inventa 1 o 2 ogni cento caselle; mai uno al contrario
const DOPA = { passo: 1, passoMin: .04, partenza: 4, metaGiorni: 45, peggio: 1.25, soglia: .24, prove: 8, giorni: 120, righe: 2 };
const dopaPiano = (t: string) => String(t ?? "").toLowerCase().normalize("NFC").replace(/[’`']/g, " ").replace(/[^\p{L}\p{N}\p{Extended_Pictographic} ]+/gu, " ").replace(/\s+/g, " ").trim()
  .replace(/(?<![\p{L}\p{N}])66(?= (?:un|una|il|la|mio|di più|molto|più|troppo|così|veramente|davvero|proprio|sempre|stat[oa]|\p{L}+issim[oa]|brav[oa]|forte|bell[oa]|fi[cg][oa])(?!\p{L}))/gu, "sei");   // «se' sei un amico» detto a voce arriva scritto «66 un amico»
const dopaRe = (s: string) => new RegExp(`(?<!\\p{L})(?:${s})(?!\\p{L})`, "u");
/// Non parla di JARVIS, o parla con qualcun altro: non è una reazione
const DOPA_NIENTE = dopaRe("non (?:dicevo|parlavo|era|è) (?:a|per|con) te|non sto parlando con te|era(?:no)? (?:la|gli) (?:tv|tele|televisione)|colpa mia|scusami tantissimo|sono un cretino|scusa ho (?:detto|sbagliato)");
// Le parole vengono da come parla lui. Il 28 dic sono state provate su 720 frasi vere di dicembre che nessuna regola aveva mai visto (le frasi a metà che JARVIS segna da sé nei consumi): i complimenti erano
// giusti 93 volte su 100, ma le critiche solo 33: uno sbuffo detto per altro, o un «non si capisce» su un'altra persona, finivano per dispiacere a JARVIS. Ora una critica deve essere
// rivolta a lui (seconda persona) e riguardare quello che ha detto o fatto.
const DOPA_ELOGIO = "(?:grande|genio|fort(?:e|issim[oa])|miglior[ei]?|mito|mitico|bomba|amico|fratell(?:o|ino)|fi[cg](?:o|a|hissim[oa])|spettacol(?:o|are)|mostro|creativo|gentil(?:e|issim[oa])|bravissim[oa]|bellissim[oa]|simpatic(?:o|issim[oa])|intelligentissim[oa]|eccezionale|fantastic[oa]|incredibile|pazzesc[oa]|perfett[oa]|fluid[oa]|unic[oa]|preferito)";
/// Complimenti e critiche a JARVIS come li dice lui a voce. Li usano insieme la dopamina (organo 16) e il modo (organo 7): prima la stessa frase per uno era un complimento e per l'altro niente
const DOPA_LODE = "come sei (?:bell|brav|fort|svelt|intelligent)\\p{L}*|(?<!non )sei (?:molto |tanto |così |davvero |proprio |ancora )*più (?:intelligente|brav[oa]|bello|veloce|svelto|umano|sveglio|fresco)|(?<!(?:non|se|quando) )(?:sei|sarai) (?:\\p{L}+mente |davvero |proprio |sempre |troppo |così |stato |già |ormai |anche |un |uno |il |lo |una |mio )*" + DOPA_ELOGIO
  + "|(?<!se )(?:stai|sei) (?:\\p{L}+ )?(?:migliorando|migliorat[oa])|(?<!se )(?:stai|sei) diventa(?:ndo|t[oa]) (?:\\p{L}+ ){0,3}(?:fort|brav|intelligent|veloc|uman|svegli|potent|fi[cg])\\p{L}*|(?:questo|questa|questo cervello|cervello|versione|voce)(?: \\p{L}+){0,4} è (?:\\p{L}+ )?(?:il|la) miglior\\p{L}*"
  + "|hai fatto (?:un |una |dei |delle |gran )*(?:lavor\\p{L}+|cos[ae]|roba) (?:\\p{L}+ ){0,2}(?:della madonna|pazzesc\\p{L}+|spettacolar\\p{L}+|incredibil\\p{L}+|eccezional\\p{L}+|bellissim\\p{L}+|da paura)|hai detto (?:una |la )?(?:\\p{L}+ )?bellissim[oa]|lavoro (?:della madonna|eccellente|pazzesco|incredibile|spettacolare|perfetto)|che (?:lavoro|figata|spettacolo|bomba) (?:\\p{L}+ ){0,2}hai (?:fatto|combinato)|mi hai (?:svoltato|salvato)|(?:cervello|voce|build|risposta)(?: \\p{L}+){0,2} è (?:una (?:figata|bomba)|(?:pazzesc|spettacolar|incredibil|bellissim)\\p{L}+)";
const DOPA_CRITICA = "(?:voce|risposta|battuta|build|cervello)(?: \\p{L}+){0,2} (?:fa|fanno) (?:cagare|schifo|pena)|(?:merda|schifo|porcata) di (?:risposta|voce|battuta|cervello|build)|hai (?:fatto un casino|combinato un casino|incasinato|rovinato)|non hai fatto (?:niente|nulla|quello)|(?<!mi )fai (?:cagare|schifo|pena)";
/// «Bravo» è per JARVIS, a meno che non lo dica di un altro: «è molto bravo» (un film), «anche se fosse più bravo». Lo stesso per i complimenti: «mi hanno fatto i complimenti» li ha presi lui (29 dic, parlando dal vivo:
/// due volte su quindici il clone ringraziava per una lode che non era sua)
const DOPA_ALTRI = "(?<!(?<!\\p{L})(?:è|era|fosse|sarebbe|sarà|sembra|sembrava|sono|erano|siamo) (?:(?:stat[oaie]|molto|davvero|veramente|proprio|più|anche|così|un|uno|troppo|abbastanza|tanto|sempre|il|la|quello|quella) )*)";
const DOPA_BRAVO = DOPA_ALTRI + "brav(?:o|a|issim[oa])|brav(?:o|issimo) (?:jarvis|j|jay|fratello)", DOPA_COMPLIMENTI = "(?:ti (?:faccio|devo fare|rifaccio) (?:i |tanti )?(?:miei )?|i miei |tanti )complimenti|(?<!\\p{L} )complimenti|complimenti (?:jarvis|j|jay|fratello|davvero|veramente)";
/// Un film, un libro, un posto: «mi è piaciuto molto» parla di quello
const DOPA_COSA = dopaRe("film|serie|libro|fumett[oi]|romanzo|canzone|disco|album|concerto|mostra|ristorante|bar|locale|posto|personaggio|attore|regista|trama|piatto");
/// «Ti voglio bene», «grazie per la compagnia»: non giudica una risposta, vuole bene. Muove l'umore, non insegna nessuna mossa
const DOPA_BENE = dopaRe("ti (?:voglio|vorrò|vogliamo) (?:\\p{L}+ ){0,4}bene(?! che)|mi sto affezionando|ti adoro|mi fai (?:un sacco di |tanta |molta )compagnia|mi aiuti (?:tant\\p{L}+|molto|un sacco|in un sacco)|grazie (?:\\p{L}+ )?per (?:ieri|la preoccupazione|esserti|avermi|quello che fai|la compagnia)|(?:sei|66) (?:\\p{L}+ ){0,3}(?:amico|fratello)");
const DOPA_SU: [number, RegExp][] = [
  [2, dopaRe(DOPA_LODE)], [2, DOPA_BENE],
  [2, dopaRe("(?:hai|ci hai) spaccato|" + DOPA_ALTRI + "bravissim[oa]|ottim[oaie] (?:\\p{L}+ )?(?:lavoro|consigli?o?|ide[ae]|rispost[ae]|propost[ae]|analisi|spiegazion[ei])|(?<!cosa )(?<!che )(?<!quando )mi (?:piace(?! (?:\\p{L}+ )?\\p{L}+(?:are|ere|ire)(?!\\p{L}))|fa(?:i)? (?:\\p{L}+ )?(?:morire|ridere)|stai facendo (?:morire|ridere))|(?<!(?:il|lo|la|i|gli|le|l|quel|quello|quella) \\p{L}{3,}(?: \\p{L}+)? )mi è piaciut[oa]|(?:battuta|risposta|idea|frase|analisi|spiegazione|barzelletta|ironia)(?: \\p{L}+){0,2} mi è piaciuta|(?<!(?:mi|tu|su)a )(?<!(?:una|la|un|il) )fantastic[oa]|(?:bellissim[oa] (?:\\p{L}+ )?(?:risposta|bravo|questa|davvero|analisi|battuta|barzelletta|idea|frase))|(?:battuta|barzelletta|analisi) (?:\\p{L}+ )?bellissima|veramente fic[ao]|(?:ah|eh|ih){2,}|(?:ah ){2,}ah")],
  [2, /\p{Extended_Pictographic}/u],
  [2, /^(?:è |ok |sì |j |jarvis )*(?:perfett|bellissim)[oa](?!\p{L})/u],
  [2, /^(?:ah |oh |eh )*(?:grand(?:e|issimo)|mitico|spettacol(?:o|are)|pazzesco|incredibile)(?: (?:grande|oh|ma|j|jarvis|fratello|bro|dai|davvero|veramente|cioè)(?!\p{L})|$)/u],
  [1, dopaRe(DOPA_BRAVO + "|hai (?:proprio |assolutamente |veramente |perfettamente )?ragione|hai fatto (?:bene|benissimo)|concordo|bella (?:questa|risposta|battuta)|(?:è )?proprio vero|(?:il tuo|tuo) merito|sei (?:intelligente|furbo|un furbetto|bello|abbastanza \\p{L}+)|abbiamo spaccato|risposta esatta|hai (?:indovinato|imparato)|adesso sì|ora sì|non è stata colpa tua|(?:(?:sei|è|va|ora|adesso|molto|parli|rispondi) (?:\\p{L}+ )?più|molto) (?:bello|fluido|intelligente|veloce|reattivo)(?! possibile)|capisc\\p{L} (?:te |molto )?(?:di )?più (?:te )?di una persona")],
  [1, /^(?:sì |si |ah |e |eh )*(?:esatto|esattamente|giusto|verissimo|è vero)(?!\p{L})/u],
  [1, /^(?:\p{L}+ )?(?:sì |ok )*(?:ti ringrazio|grazie (?:grazie|mille|tante|davvero|fratello|jarvis|j|sei))(?!\p{L})/u],
];
const DOPA_GIU: [number, RegExp][] = [
  [2, dopaRe(DOPA_CRITICA)],
  [2, dopaRe("(?:mi|ci) stai (?:prendendo|pigliando) (?:in giro|per il culo|per i fondelli)|(?:che )?(?:cazzo|cavolo) (?:dici|fai(?! di bello)|stai (?:dicendo|facendo|combinando)|(?:ti )?hai (?:fatto|detto|combinato))|ma che (?:dici|fai(?! (?:di bello|stasera|oggi|adesso|ora))|stai dicendo)|smettil[ao]|mi hai (?:rotto|stufato|stancato)|quante volte (?:te l(?:o|a)? ?(?:ho|devo)|ti (?:ho|devo)|devo)(?= (?:detto|dir|ripet|corregg|spieg))|te l (?:ho|avevo) (?:già|appena) detto|(?:me )?l hai già (?:detto|chiesto)|l hai (?:già )?detto (?:\\p{L}+ )?volte|(?:stai|hai) sbagliat[oa]|stai sbagliando|(?:spesso|sempre|di solito) (?:\\p{L}+ )?sbagli|sbagli (?:sempre|spesso|di solito|i|le)|non mi (?:dire|devi dire) (?:di|che|più)|non hai capito(?! che)|non capisci (?:niente|nulla|un cazzo|quello che (?:dico|ti dico))|ma mi ascolti|svarion[ei]|(?:mi hai detto|hai detto|mi tiri fuori|mi spari|dici) (?:\\p{L}+ ){0,2}minchiat[ae]")],
  [1, dopaRe("bacchettone|ti sei vantato|non ho capito (?:questo|quello che (?:dici|hai detto|vuoi)|cosa (?:dici|intendi|vuoi))|non si capisce (?:niente|nulla|cosa dici|quello che dici|quando parli)|(?<!(?:se|quando|che|come) )ti ho detto (?!una|tutto|tant)|non (?:ti )?ho detto questo|(?:non )?mi dovevi|(?:prima|mi) avevi detto(?! (?:giusto|bene))|(?:non|ma) (?:ci sono|sono|è|c è|le vedo|la vedo|lo vedo) in tab|non ci sono le (?:immagini|foto)|non quell[oai]|non intendevo|(?:ma |io |no )(?:io )?intend(?:o|evo)|ho detto (?:\\p{L}+ )?ma|(?:altro|un altro) errore|perché mi (?:hai (?:detto|chiesto|mostrato|messo)|stai|chiedi|dici|parli)|perché (?:nn|non) (?:rispondi|mi (?:rispondi|senti|ascolti|hai))|come ti è venuto in mente|(?:strano|possibile|come mai|perché) (?:\\p{L}+ ){0,4}non ti (?:sei ricordat[oa]|ricordi)|ti sei (?:dimenticat|scordat)[oa] (?!di me)")],
  // le regole su come parlare: non sono un rimprovero, ma l'ultima risposta non andava bene
  [1, dopaRe("(?:non si dice|non dire|non devi dire|smetti di dire|smettere di dir\\p{L}*|(?:non )?ripeter(?:e|lo|la) (?:troppe|sempre|troppo)|(?:dirlo|dirla|dici|dirmi|ripeti)(?: \\p{L}+){0,2} (?:troppe|tante|cento|cinquanta) volte|(?:non|mica) (?:che )?(?:100|cento|mille) volte|(?:diventa|sembri|suona|sei) (?:\\p{L}+ )?(?:meccanico|finto|robotico)|è brutto dic\\p{L}+|devi essere (?:\\p{L}+ ){0,3}dinamico)")],
  [1, /^(?:(?:no no|no jarvis|non jarvis|di nuovo)(?!\p{L})|ancora$|(?:eh )?ma non (?:c è|ci sono|è|sono|funziona|va|si vede)(?!\p{L})|ma io intendo|(?:si |sì )?vabbè (?:non (?:è|va|funziona|ci siamo)|sul web)|(?:\p{L}+ ){0,2}non (?:è|era) (?:quello|questo|così)(?!\p{L})|(?:\p{L}+ ){0,2}lasci(?:a|amo) (?:perdere|stare)(?!\p{L})|(?:no )?non mi (?:serve|interessa)$|(?:\p{L}+ ){0,2}non ho capito(?! (?:dove|come|quando|quale|perché|cosa è|se)(?!\p{L}))|perché (?:nn|non) (?:risponde|funziona|va)(?!\p{L})|\p{L}+ no$|dov è sta (?!mia))/u],
];
/// Lo corregge giocando: «sei un bacchettone a volte». La correzione vale, ma detta ridendo si prende ridendo. Il 1° gennaio, a questa frase, il clone ha risposto dritto e JARVIS con una
/// battuta su sé stesso: ha scelto JARVIS. Se c'è una parola da seccato, non è un gioco
const DOPA_GIOCO = dopaRe("(?:sei|sembri|diventi|(?:sei|stai) diventa(?:to|ndo)|fai) (?:\\p{L}+ ){0,3}(?:bacchetton[ei]|furbett[oi]|furbacchion[ei]|permalos[oi]|pignol[oi]|secchion[ei]|brontolon[ei]|teston[ei]|testard[oi]|maestrin[oa]|precisin[oi]|sapienton[ei]|saputell[oi]|pesanton[ei]|rompi(?:scatole|balle|palle)|lagn[oa]|despota|tiranno|suocera|nonnett[oa]|mammina|mi[ao] (?:madre|mamma|nonna|nonno|suocera|zia))|(?<!non )(?:sto|stavo) scherzand[oi]|in modo amichevole|ti prendo in giro|(?:ah ?){2,}|haha|che ridere|mi fai (?:morire|ridere)");
const DOPA_SECCATO = dopaRe("cazz\\p{L}+|minchi\\p{L}+|merd\\p{L}+|madonna|cristo|vaffanculo|basta|smettil[ao]|mi hai (?:rotto|stufato|stancato)|svarion[ei]|hai sbagliato|te l (?:ho|avevo) (?:già|appena) detto|non funziona(?! così)|sul serio|seriamente|incazzat[oa]|arrabbiat[oa]");
const dopaGioca = (frase: string): boolean => { const f = dopaPiano(frase); return DOPA_GIOCO.test(f) && !DOPA_SECCATO.test(f); };
/// Come ha preso l'ultima risposta di JARVIS: da -2 a +2, 0 se non si capisce o non parla di lui. `prima`: la frase sua di prima (se la rifà uguale, JARVIS non l'ha servito)
function dopaReazione(frase: string, prima = ""): number {
  const f = dopaPiano(frase), p = dopaPiano(prima); if (!f || DOPA_NIENTE.test(f)) return 0;
  const g = DOPA_COSA.test(f) ? f.replace(/(?<!\p{L})mi è piaciut[oaie](?! (?:la|quella|questa) (?:battuta|risposta|idea|frase|analisi))(?!\p{L})/gu, " ") : f;
  const su = Math.max(0, ...DOPA_SU.filter(([, r]) => r.test(g)).map(([v]) => v)), giu = Math.max(0, ...DOPA_GIU.filter(([, r]) => r.test(f)).map(([v]) => v));
  if (su && giu) return su > giu ? 1 : giu > su ? -1 : 0;   // «perfetto, però non mi dire di…»: a metà
  if (giu) return dopaGioca(f) ? -1 : -giu;
  if (su) return su;
  // rifà la stessa domanda subito dopo: la risposta non bastava
  const A = new Set(f.split(" ").filter((w) => w.length > 3)), B = p.split(" ").filter((w) => w.length > 3);
  return !/\[/.test(frase) && !/briefing/.test(f) && A.size >= 3 && B.length >= 3 && B.filter((w) => A.has(w)).length / Math.max(A.size, new Set(B).size) >= .8 ? -1 : 0;
}
/// JARVIS la correzione la riconosce dalle parole forti («hai detto», «madonna», «te l'ho detto»), ma il signore le usa per tutto: un'imprecazione sul freddo, «un lavoro della madonna» e perfino «hai detto una cosa
/// bellissima» diventavano «ti sta correggendo o è deluso: calmo, poche parole», la riga più vicina alla frase (28 dic: su 720 frasi vere mai viste, giusta 7 volte su 33). Con la dopamina accesa decide una
/// lettura sola, la stessa da cui JARVIS impara
const dopaCorregge = (frase: string, prima = ""): boolean => !dopaGioca(frase) && (dopaReazione(frase, prima) < 0 || modoDi(frase, prima).includes("correzione"));
/// «Calmo, poche parole» serve quando è seccato davvero. Se corregge con calma («non si dice così», «lo ripeti troppo») gela e basta: lì resta la riga del modo, «se è seccato vai dritto, se scherza stai al gioco»
const dopaSecca = (frase: string, prima = ""): boolean => dopaCorregge(frase, prima) && (dopaReazione(frase, prima) <= -2 || DOPA_SECCATO.test(dopaPiano(frase)));
/// Una premura non è un consiglio: gli dice di avere cura di sé («si copra», «mangi qualcosa», «vada piano»), non che cosa deve fare. Erano la stessa mossa, e il 1° gennaio il freno, a un malanno detto di passaggio, ha
/// tolto proprio «si copra bene»: è rimasta una risposta fredda, e il signore ha scelto JARVIS. Mandarlo a dormire invece resta un consiglio: gliel'ha detto lui che non lo vuole
const DOPA_PREMURA = /(?<!\p{L})(?:si (?:copra|riguardi|scaldi|conceda|goda|metta (?:comod[oa]|al caldo|(?:qualcosa|una|un|la|il) (?:di )?(?:caldo|felpa|giacca|giubbotto|sciarpa|maglia|coperta))|prenda (?:il (?:suo )?tempo|cura|una pausa|qualcosa di caldo|un (?:attimo|momento|caffè|tè))|tenga (?:al )?(?:caldo|coperto)|fermi un (?:attimo|momento))|stia (?:al caldo|attento|tranquillo|coperto)|faccia (?:con (?:calma|comodo)|piano|attenzione)|vada piano|(?<!(?:si|lo|la|li|le|ne|che|se|chi|quando|come) )(?:beva|mangi)|abbia cura|(?:mi )?(?:scriva|avvisi|dica|faccia sapere) quando (?:arriva|è (?:arrivato|a casa|rientrato))|non (?:prenda (?:freddo|acqua)|si (?:stanchi|strapazzi|affatichi|bagni)|esageri))(?!\p{L})/iu;
/// «Una faccia», «il mese ha cambiato faccia», «dovrebbe passare il bus», «il meglio che potesse fare»: le stesse parole, ma nessun consiglio (1° gennaio, su 1.003 frasi vere e di prova: dei 24 «consigli» erano veri 2)
const DOPA_CONSIGLIO = new RegExp("(?<!\\p{L})(?:le conviene|le converrebbe|le consiglio|le farebbe bene|farebbe (?:bene|meglio) a|(?:lei |forse |sir,? )dovrebbe|dovrebbe (?:\\p{L}+ )?(?:parlar|dir|chiamar|scriver|ripos|dorm|lasciar|smetter|staccar|aspettar|chieder(?:le|gli)|prender(?:si|la|lo)|pensar|provar)\\p{L}*"
  + "|(?:è|sarebbe|forse|allora) meglio (?:se|che|non|\\p{L}+(?:are|ere|ire|ar\\p{L}{2}|er\\p{L}{2}|ir\\p{L}{2}))|si (?:riposi|sbrighi|corichi|sdrai|stacchi)|riposi un)(?!\\p{L})|(?:^|[.!?…,:;—]\\s*)meglio (?:se|che|non|aspettar|lasciar|parlar|dormir)\\p{L}*"
  // l'imperativo di cortesia sta all'inizio di quello che dice («provi a…», «e poi lasci stare»), non dopo un «che» o un nome («spero che vada», «il treno parta»)
  + "|(?:^|[.!?…,:;—«]\\s*|(?<!\\p{L})(?:e|ma|o|poi|prima|adesso|allora|intanto|quindi|però|magari|piuttosto|domani|stasera|oggi|dopo|non|ci|almeno|sir) )(?:vada(?! (?:pure|piano|bene|tutto))|faccia(?! (?:pure|vedere|tutt|con (?:calma|comodo)|piano|attenzione|sapere))|dorma|provi|eviti|tenga(?! (?:al |presente|conto)?(?:caldo|coperto|presente|conto))|lasci(?! (?:fare a me|pure))|stacchi(?! la)|cominci|parta|torni|chiuda|stia(?! (?:al caldo|attento|tranquillo|coperto)))(?!\\p{L})", "iu");
/// Che cosa ha fatto JARVIS con quella risposta: più mosse insieme, se ce n'è più d'una
const DOPA_MOSSE: [string, (t: string, n: number) => boolean][] = [
  ["domanda", (t) => /\?["»”)\s]*$/.test(t)],
  ["consiglio", (t) => DOPA_CONSIGLIO.test(t)],
  ["premura", (t) => DOPA_PREMURA.test(t)],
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
  domanda: ["gli piace se chiudi con una domanda", "niente domanda in fondo"], consiglio: ["i consigli li prende bene", "niente consigli"], premura: ["una premura gli fa piacere", "niente raccomandazioni"], battuta: ["le battute gli vanno", "niente battute"],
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
