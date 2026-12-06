const M = require("./mod.js");
let ok = 0, ko = 0;
const segna = (giusto, cosa) => { if (giusto) ok++; else { ko++; console.log("SBAGLIATO  " + cosa); } };
const leggi = (x) => x === undefined ? "-" : x === null ? "off" : "on:" + x;
(async () => {
  // 1. modalità dette (287, 289): frasi vere della giornata e casi inventati
  for (const [, f, giusto] of require("./frasi-modalita.js")) if (giusto !== "?") segna(leggi(M.modalitaDetta(f, "")) === giusto, `modalità «${f.slice(0, 60)}» → ${leggi(M.modalitaDetta(f, ""))}, giusto ${giusto}`);
  // 2. parte riservata (291): [dispositivo, frase, modalità accesa, riservata, ore fa, giusto]
  for (const [d, f, nome, ris, ore, giusto] of [
    ["mac", "che ne pensi di Bea?", null, false, 0, false], ["iphone", "che ne pensi di Bea?", null, false, 0, true],
    ["iphone", "che ne pensi di Bea?", "ufficio", false, 0, false], ["iphone", "Modalità confidente. Ho litigato con Bea", "ufficio", true, 0, true],
    ["iphone", "Modalità confidente. Ho litigato con Bea", "vetrina", true, 0, false], ["iphone", "modalità vetrina sono con un cliente", null, false, 0, false],
    ["iphone", "com'è andata con Bea?", "relax", false, 0, true], ["iphone", "com'è andata con Bea?", "confronto", false, 0, true],
    ["iphone", "com'è andata con Bea?", "serata", false, 0, false], ["iphone", "com'è andata con Bea?", "lezione", false, 0, false],
    ["iphone", "fine modalità", "ufficio", false, 0, true], ["iphone", "com'è andata con Bea?", "ufficio", false, 4, true],
    ["orologio", "com'è andata con Bea?", null, false, 0, true]]) {
    M.stato(nome === null ? null : { nome }, new Date(Date.now() - ore * 3600_000).toISOString());
    const r = await M.riservatoPermesso(d, f, "", ris);
    segna(r === giusto, `riservato ${d} ${nome} «${f}» → ${r}, giusto ${giusto}`);
  }
  // 3. eco (277, 279): [frase, come deve uscire]
  for (const [f, g] of [
    ["Niente brioche, quindi. Il bar Federico apre alle sette.", "Il bar Federico apre alle sette."],
    ["Allora, il meteo dice meno due.", "Il meteo dice meno due."], ["Se piove, allora prendi l'ombrello.", "Se piove, allora prendi l'ombrello."],
    ["[warm] Quindi domani si parte.", "[warm] Domani si parte."]]) segna(M.senzaEco(f) === g, `eco inizio «${f}» → «${M.senzaEco(f)}»`);
  for (const [f, g] of [["Va bene, quindi.", "Va bene."], ["È tardi, quindi, vado.", "È tardi, vado."], ["Ok, allora: domani.", "Ok: domani."],
    ["Ci vediamo domani, quindi?", "Ci vediamo domani, quindi?"]]) segna(M.senzaEcoDentro(f) === g, `eco dentro «${f}» → «${M.senzaEcoDentro(f)}»`);
  // 4. scelta del modello (265, 268): Opus solo quando lo chiede
  const O = "claude-opus-5-5", S = "claude-sonnet-5-5";
  for (const [f, d, g] of [["analizzami le spese di questa settimana", "iphone", O], ["pensaci bene e dimmi", "iphone", O], ["fammi un'analisi del lotto", "iphone", O],
    ["controlla il contratto di affitto", "iphone", O], ["che ore sono?", "iphone", S], ["un ottimo ragionamento", "iphone", S],
    ["hai analizzato le casse?", "iphone", S], ["modalità confronto", "iphone", S], ["il contratto scade a marzo", "iphone", S],
    ["analizzami le spese", "orologio", S], ["abbiamo sistemato un sacco di bug", "iphone", S]])
    segna(M.scegliModello(f, false, d) === g, `modello «${f}» (${d}) → ${M.scegliModello(f, false, d)}, giusto ${g}`);
  console.log(`\nBanco del cervello: ${ok} giuste, ${ko} sbagliate`);
  process.exit(ko ? 1 : 0);
})();
