// ═══════════════ CLONE · organo 13, «corte»: le istruzioni che servono adesso ═══════════════
// Le istruzioni di JARVIS sono 17.700 parole, sempre tutte davanti. Qui una base di 4.600 parole resta sempre (cervello/corte/base.md) e 24
// schede (cervello/corte/schede.md) arrivano solo quando servono: le fa scattare la frase, una nota dell'app, la modalità accesa o una foto.
// Rete di sicurezza: se la frase non l'ha fatta scattare ma Claude usa uno strumento di quella scheda, la scheda arriva col risultato dello
// strumento, prima della risposta. Ogni riga dell'originale ha un posto (cervello/laboratorio/corte/mappa.py). Decisioni del signore, 27 dic. Spento di base.
// Correzioni, gusti e obiettivi stanno nella base: non hanno uno strumento che faccia da rete, e su 40 frasi mai viste ne saltavano 4 su 7.
type CorteMomento = { f: string; p: string; j: string; note: string; foto: boolean; allegato: boolean; modalita: string };
const cortePiano = (t: string) => String(t ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[’`]/g, "'").toLowerCase();
const CORTE_PAROLE: Record<string, RegExp> = {
  S3: /\b(?:barzellett\w*|freddur\w*|fammi ridere|(?:dimmi|fammi|raccontami) una battuta)\b/,
  S6: /\b(?:diario|com'e andata (?:oggi|la giornata)|ti racconto la giornata)\b/,
  S7: /\b(?:dormi\w*|sonno|pisolin\w*|ripos\w*|addorment\w*|riaddorment\w*|sveglia\w* (?:tutta|presto|tardi)|battit\w*|cardiac\w*|passi|allenament\w*|vitals|parametri|come sto|salute|pressione)\b/,
  S9: /\b(?:bea|beatrice)\b/,
  S10: /\b(?:cucin\w*|frigo\w*|dispensa|ricett\w*|cosa (?:mi )?(?:mangio|preparo|faccio (?:da mangiare|per cena|per pranzo))|(?:per|a) (?:cena|pranzo) cosa)\b/,
  S11: /\b(?:interprete|traduc\w*|tradur\w*|traduzion\w*|come si dice)\b/,
  S13: /\b(?:profiler|sentinella|schede? di|chi e|cosa sa[ip](?:ete|amo)? di|che sai di|cosa sappiamo di)\b/,
  S14: /\b(?:foto\w*|guard(?:a|i|ami|alo|ala|ate)|occhiata|vedi|vedere|occhi|zoom\w*|video|inquadr\w*|panoramica|galleria|rullino|scatt(?:a|o|ami|are)|(?:cos'e|che (?:\w+ )?e|chi e) quest\w*|che cos'e|(?:che|cosa) e quell[oa]|raggi x|x ray|vinil[ei]|copertina)\b/,
  S15: /\b(?:musica|canzon\w*|brano|brani|playlist|album|shazam|riproduc\w*|metti (?:su|la|il|un[ao']?|qualcosa)|suona|suonare|play|pausa|traccia|disco|dischi)\b/,
  S16: /\b(?:messagg[io]\w*|whatsapp|sms|scriv[ie]\w* a|scrivigli|scrivile|(?:mand|invi)(?:a|agli|ale|are|iamo) (?:un |il )?(?:messaggio|vocale|a|al|alla)|mandagli|mandale|rispondi(?:gli|le)|telefon(?:a|are|ami|ata)|numero di|richiam\w*)\b|(?<!\bsi )(?<!\bti )(?<!\bmi )\bchiama(?:lo|la|mi|re)?\b/,
  S17: /\b(?:e-?mail|mail|posta|casella|newsletter)\b/,
  S18: /\b(?:torcia|luminosita del|batteria|timer|sveglia (?:alle|per|tra)|metti la sveglia|wi-?fi|bluetooth|modalita aereo|non disturbare|naviga\w*|mappa|mappe|portami|indicazioni|apri(?:mi)? (?:il sito|la pagina|google|youtube|safari|maps))\b/,
  S19: /\b(?:meteo|che tempo|tempo fa|piov\w*|pioggia|nebbia|gradi|temperatura|ombrello|nev(?:e|ica|icare)|vento|freddo|freddin\w*|fresco|caldo|umido|umidita)\b/,
  S20: /\b(?:serata disco\w*|discosizer|disco ?(?:size|cyber|sizer)|incass\w*|magazzino|cassa|ingressi|margin\w*|giacenz\w*|drink|chupit\w*|ultima serata|la serata)\b/,
  S21: /\b(?:ritenuta|prestazion\w*|fattur\w*|ricevuta)\b/,
  S22: /\b(?:immagin[ei]|instagram|follower|commenti|like|storie|profilo ig|i miei post)\b|\b(?:cerca|trova|mostra|metti|rimetti)\w*\b.{0,40}\b(?:treni|treno|foto|pezzi|quadri|opere)\b/,
  S23: /\b(?:github|git ?hub|guitar hub|issue|isciu|aisha|supabase|supa ?bays?|repository|repo|deposito jarvis|commit|archivi[oa]\w*|codice|swift|database|xcode|build)\b/,
  S24: /\b(?:credito|crediti|quanto (?:ho|hai|abbiamo) speso|quanto cost[ai]\w*|diagnostica|pulisci|scansion\w*|codice a barre|prodotto)\b/,
  S25: /\b(?:briefing|buongiorno,? (?:jarvis|j|jay))\b/,
  S26: /\b(?:vetrina|ti presento|ti faccio conoscere|quest[oa] e (?:un |una )?(?:mio|mia)|salut(?:a|alo|ala|ali|ami)|ciao (?!jarvis|j\b|fratello|bro)[a-z]{3,}, noi|c'e qui|(?:sono|siamo) qui con)\b/,
  S27: /\bmodalit\w*\b/,
};
/// Le schede degli argomenti che continuano: valgono anche se la parola era nella frase prima («e poi?», «e domani?»)
const CORTE_SEGUE = new Set(["S9", "S10", "S14", "S15", "S16", "S17", "S19", "S20", "S21", "S22", "S7", "S13"]);
const CORTE_STRUMENTI: [string, RegExp][] = [
  ["S14", /^(?:guarda|foto_|discogs)/], ["S15", /^(?:musica_|riconosci_musica|apri_apple_music)/], ["S16", /^(?:invia_messaggio|messaggio|chiama|contatti_cerca)/], ["S17", /^(?:posta_|email_)/],
  ["S18", /^(?:telefono_|naviga|apri_pagina)/], ["S19", /^meteo/], ["S20", /^(?:serata_|dati_leggi|bar_magazzino)/], ["S21", /^documento/], ["S22", /^(?:immagini_cerca|instagram)/],
  ["S23", /^(?:github_|supabase_|archivio_)/], ["S24", /^(?:credito|diagnostica|conversazione_pulisci|prodotto_scansiona|impegni_conferma)/], ["S9", /^bea_/], ["S6", /^diario_/],
  ["S7", /^(?:salute_|vitals|riposo_segna)/], ["S11", /^interprete/],
];
const corteTesto = (id: string, modalita = "") => {
  const s = CORTE_SCHEDE[id]; if (!s) return "";
  let t = s.testo;
  if (id === "S27") {   // le righe comuni e solo la modalità accesa
    const r = t.split("\n"), m = cortePiano(modalita).match(/modalita attiva: ([a-z]+)/)?.[1] ?? "";
    t = [r[0], ...r.slice(1).filter((x) => !m || x.startsWith(m))].join("\n");
  }
  return `[Regole · ${s.nome.toLowerCase()}: ${t}]`;
};
/// Quali schede servono adesso, nell'ordine in cui sono scritte.
function corteQuali(c: CorteMomento): string[] {
  const f = cortePiano(c.f), p = cortePiano(c.p), j = cortePiano(c.j), si = new Set<string>();
  if (/^\((?:riprendo|aggiunta|ti ho interrotto)/.test(f) || /\((?:qui il signore mi ha interrotto|il signore mi ha interrotto prima)/.test(j)) si.add("S1");
  for (const [id, r] of Object.entries(CORTE_PAROLE)) if (r.test(f)) si.add(id);
  const parole = f.split(/\s+/).filter(Boolean).length;
  if (parole <= 6 || /^(?:e|eh,? ma|si,? ma|ma|quindi|invece|anche|pero)\b/.test(f)) for (const id of CORTE_SEGUE) if (CORTE_PAROLE[id].test(p)) si.add(id);
  if (/^diario\b/.test(j)) si.add("S6");
  if (/^modalita confidente/.test(f) || /^modalita confidente/.test(j) || c.allegato) si.add("S8");
  if (/^wiretap:/.test(f)) { si.clear(); si.add("S12"); }
  if (/^modalita profiler/.test(f)) si.add("S13");
  if (c.foto) si.add("S14");
  if (/\[Salute letta adesso/i.test(c.note)) si.add("S7");
  if (/\[(?:Avviso credito|Impegni da confermare)/i.test(c.note)) si.add("S24");
  if (/\[Briefing pronto/i.test(c.note)) si.add("S25");
  if (/vetrina/i.test(c.modalita)) si.add("S26");
  if (/modalit[aà] (?:attiva|spenta|accesa)/i.test(c.modalita)) si.add("S27");
  return Object.keys(CORTE_SCHEDE).filter((id) => si.has(id));
}
/// La rete: gli strumenti appena usati portano la loro scheda, una volta per turno. Si aggiunge solo all'ultimo messaggio, prima di mandarlo.
function corteDagliStrumenti(lavoro: any[]) {
  const u = lavoro.at(-1), a = lavoro.at(-2);
  if (u?.role !== "user" || !Array.isArray(u.content) || !u.content.some((b: any) => b?.type === "tool_result") || !Array.isArray(a?.content)) return;
  const gia = JSON.stringify(lavoro.slice(-12)), nuove = new Set<string>();
  for (const b of a.content) if (b?.type === "tool_use") for (const [id, r] of CORTE_STRUMENTI) if (r.test(String(b.name)) && !gia.includes(`[Regole · ${CORTE_SCHEDE[id].nome.toLowerCase()}:`)) nuove.add(id);
  if (nuove.size) u.content = [...u.content, { type: "text", text: [...nuove].map((id) => corteTesto(id)).join("\n") }];
}
// ═══════════════ fine dell'organo 13 ═══════════════
