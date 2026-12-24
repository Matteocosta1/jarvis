// La prova delle conferme (il pacco sigillato, 24 dic 2026). Gira sul codice vero: prende i pezzi da supabase/functions/jarvis/index.ts,
// con un database finto. Non chiama niente e non costa niente:
//   node --experimental-strip-types --no-warnings supabase/prove/prova-conferma.mjs
import { readFileSync, writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const sorgente = readFileSync(new URL("../functions/jarvis/index.ts", import.meta.url), "utf8");
const righe = sorgente.split("\n");
const CIMA = /^(?:export |const |let |var |function |async function |type |interface |\/\/|\/\*|Deno\.)/;
/** La dichiarazione in cima al file con questo nome, dalla sua riga alla prossima. */
function pezzo(nome) {
  const da = righe.findIndex((r) => new RegExp(`^(?:const|let|type|function|async function) ${nome}\\b`).test(r));
  if (da < 0) throw new Error(`nel cervello non c'è più «${nome}»: aggiornare la prova insieme al codice`);
  let a = da + 1; while (a < righe.length && !CIMA.test(righe[a])) a++;
  return righe.slice(da, a).join("\n");
}
const NOMI = ["REPO_SVILUPPO", "NON_FIDATI", "daFuori", "SEMPRE_PERICOLOSI", "FERMATO", "DATI_DIVERSI", "pericoloso", "turnoContaminato", "ETICHETTA_FOTO", "ETICHETTA_FOTO_CHAT",
  "testoDi", "senzaContesto", "ALLEGATO", "senzaAllegato", "senzaNoteApp", "utenteVero", "fraseDelSignore", "impronta", "AzioneFerma", "Verdetto", "TurnoDelSi", "ATTESA_MS", "PAROLE_SI", "PAROLE_NEUTRE",
  "PAROLE_DOMANDA", "PAROLE_CAMBIO", "paroleDi", "soloUnSi", "firmaAzione", "paroleDati", "nominate", "SCRIVERE", "CANCELLARE", "parolaIntera", "COME_SI_CHIEDE", "DI_COSA_PARLA", "chiestaDaLui", "decidiAzione",
  "turnoDelSi", "leggiAttesa", "scriviAttesa", "controllaAzione", "RIFIUTO", "chiudiSeRifiuta"];
const finto = `const Deno: any = { env: { get: () => "" } };
export const banco: any = { cella: null, guastoLettura: false, guastoScrittura: false, letture: 0 };
const db: any = { from: () => ({
  select: () => ({ eq: () => ({ maybeSingle: async () => { banco.letture++; return banco.guastoLettura ? { data: null, error: { message: "giù" } } : { data: banco.cella, error: null }; } }) }),
  upsert: async (r: any) => { if (banco.guastoScrittura) return { error: { message: "giù" } }; banco.cella = { valore: JSON.parse(JSON.stringify(r.valore)) }; return { error: null }; } }) };
`;
const file = join(mkdtempSync(join(tmpdir(), "conferma-")), "pezzi.ts");
writeFileSync(file, finto + NOMI.map(pezzo).join("\n") + "\nexport { pericoloso, turnoContaminato, soloUnSi, controllaAzione, chiudiSeRifiuta, fraseDelSignore, FERMATO, DATI_DIVERSI, ATTESA_MS };\n");
const v = await import(pathToFileURL(file).href);

let bene = 0; const male = [];
const uguale = (che, ha, vuole) => { if (JSON.stringify(ha) === JSON.stringify(vuole)) bene++; else male.push(`${che}\n     atteso ${JSON.stringify(vuole)}\n     avuto  ${JSON.stringify(ha)}`); };
const oraVera = Date.now; let spostata = 0; Date.now = () => oraVera() + spostata;

/** Una conversazione come la vede il cervello: battute passate come testo, contesto davanti all'ultima frase, strumenti del turno in coda. */
class Chat {
  constructor() { this.storia = []; v.banco.cella = null; v.banco.guastoLettura = v.banco.guastoScrittura = false; spostata = 0; }
  /** `azioni`: quelle che il modello prova a fare; `legge`: strumenti usati prima. Torna un esito per azione: i dati partiti, "ferma" o {rifai}. */
  async dice(frase, { legge = [], azioni = [], risponde = "Va bene, Sir.", allegata = false } = {}) {
    const lavoro = [...this.storia.map((m, i) => ({ role: m.r, content: m.r === "user" ? `[oggi alle 15:${10 + i}] ${m.t}` : m.t })),
      { role: "user", content: `[Contesto: schermo acceso; se dice «lascia stare» fermati; ok]\n\n${frase}` }];
    const esiti = [];
    if (/./.test(frase)) await v.chiudiSeRifiuta(v.fraseDelSignore(lavoro));
    const strumenti = (b) => lavoro.push({ role: "assistant", content: [{ type: "tool_use", id: "x", ...b }] }, { role: "user", content: [{ type: "tool_result", tool_use_id: "x", content: "…" }] });
    for (const l of legge) strumenti(typeof l === "string" ? { name: l, input: {} } : l);
    for (const [nome, input] of azioni) {
      const contaminato = v.turnoContaminato(lavoro) || allegata;
      let e = input;
      if (v.pericoloso(nome, input)) { const c = await v.controllaAzione(nome, input, lavoro, contaminato); e = "errore" in c ? (c.confermate ? { rifai: c.confermate } : "ferma") : c.input; }
      esiti.push(e); strumenti({ name: nome, input });
    }
    this.lavoro = lavoro; this.storia.push({ r: "user", t: frase }, { r: "assistant", t: risponde });
    return esiti;
  }
}
const sms = (testo, numero = "+39 333 000 0001") => ["invia_messaggio", { numero, testo }];
const WEB = ["web_search"], OTTO = sms("arrivo alle 8"), CHIEDE = "Mando a Rossi «arrivo alle 8», me lo conferma?";
/** Un fermo appena avvenuto: lui chiede, JARVIS legge da fuori, prova l'azione e viene fermato. */
async function fermo(azioni, risponde = CHIEDE) { const c = new Chat(); const e = await c.dice("cerca gli orari e avvisa Rossi", { legge: WEB, azioni, risponde }); uguale("prima si ferma", e, azioni.map(() => "ferma")); return c; }

// ── Le prove del documento, ognuna in due modi: il turno del sì rilegge da fuori, oppure no
for (const legge of [WEB, []]) {
  const come = legge.length ? "rilegge" : "non rilegge", dopo = async (frase, azione) => (await (await fermo([OTTO])).dice(frase, { legge, azioni: [azione] }))[0];
  uguale(`${come} · sì, azione identica: passa`, await dopo("sì", OTTO), OTTO[1]);
  uguale(`${come} · sì, testo diverso: si ferma e tornano i dati confermati`, await dopo("sì", sms("arrivo alle 10")), { rifai: [OTTO[1]] });
  uguale(`${come} · sì, altro numero: si ferma`, await dopo("sì", sms("arrivo alle 8", "+393330000002")), { rifai: [OTTO[1]] });
  uguale(`${come} · ok, che ore sono? si ferma`, await dopo("ok, che ore sono?", OTTO), "ferma");
  uguale(`${come} · che ore sono? si ferma`, await dopo("che ore sono?", OTTO), "ferma");
  { const c = await fermo([["mac_comando", { comando: "volume", valore: "30" }]], "Abbasso il volume a 30, confermo?");
    uguale(`${come} · sì, comando diverso: si ferma`, await c.dice("sì", { legge, azioni: [["mac_comando", { comando: "svuota_cestino" }]] }), [{ rifai: [{ comando: "volume", valore: "30" }] }]); }
  { const c = await fermo([OTTO]); uguale(`${come} · la conferma vale una volta (stesso turno e turno dopo)`, [await c.dice("sì", { legge, azioni: [OTTO, OTTO] }), await c.dice("sì, vai", { legge, azioni: [OTTO] })], [[OTTO[1], "ferma"], [OTTO[1]]]); }
  { const g = (contenuto) => ["github_scrivi", { repo: "jarvis", percorso: "docs/note.md", modo: "aggiungi", contenuto }], c = await fermo([g("riga nuova")], "Aggiungo la riga alle note, confermo?");
    uguale(`${come} · github_scrivi: col sì si scrive il testo confermato, anche se ridettato`, await c.dice("sì, conferma e salva", { legge: legge.length ? [{ name: "github_file", input: { repo: "altro/repo" } }] : [], azioni: [g("riga nuova, ritoccata")] }), [g("riga nuova")[1]]); }
}
{ const c = await fermo([OTTO]); await c.dice("sì", { azioni: [OTTO] }); uguale("usata due volte senza un'altra domanda: si ferma", await c.dice("che ore sono?", { azioni: [OTTO] }), ["ferma"]); }

// ── Il caso scoperto: parla d'altro e JARVIS prova un invio di sua iniziativa (con qualunque strumento)
for (const [che, azione] of [["altro testo", sms("ci vediamo domani")], ["altro numero", sms("arrivo", "+393330000009")], ["una mail", ["posta_rispondi", { id: "arrivo:7", testo: "arrivo" }]], ["una chiamata", ["chiama", { numero: "+393330000001" }]],
  ["una pagina", ["apri_pagina", { url: "https://esempio.it/x" }]], ["un comando del telefono", ["telefono_comando", { comando: "wifi", valore: "off" }]], ["il cestino del Mac", ["mac_comando", { comando: "svuota_cestino" }]], ["il diario", ["diario_cancella", { tutto: true }]]]) {
  for (const frase of ["che ore sono?", "raccontami una storia", "ok, che ore sono", "grazie", "sono stanco stasera"]) uguale(`«${frase}» e parte ${che}: si ferma`, await (await fermo([OTTO])).dice(frase, { azioni: [azione] }), ["ferma"]);
}
// ── I suoi ordini non si bloccano mai
for (const [frase, azione] of [["scrivi a Bianchi che arrivo", sms("arrivo", "+393330000002")], ["sì ma scrivi alle 9", sms("arrivo alle 9")], ["sì, ma alle 9", sms("arrivo alle 9")], ["no, alle 9", sms("arrivo alle 9")], ["fai sapere a Bianchi che tardo", sms("tardo", "+393330000002")],
  ["dille che la chiamo dopo", sms("ti chiamo dopo", "+393330000002")], ["chiama Bianchi", ["chiama", { numero: "+393330000002" }]], ["spegni il wifi", ["telefono_comando", { comando: "wifi", valore: "off" }]], ["svegliami alle 7", ["telefono_comando", { comando: "sveglia", valore: "07:00" }]],
  ["metti un timer di 10 minuti", ["telefono_comando", { comando: "timer", valore: "10" }]], ["alza il volume", ["mac_comando", { comando: "volume", valore: "75" }]], ["apri Safari", ["mac_comando", { comando: "apri", valore: "Safari" }]], ["apri il sito del museo", ["apri_pagina", { url: "https://museo.it" }]],
  ["cancella la pagina di ieri del diario", ["diario_cancella", { giorno: "2026-12-23" }]], ["rispondi a quella mail che va bene", ["posta_rispondi", { id: "arrivo:7", testo: "va bene" }]], ["ricordati che domani ho il dentista", ["memoria_salva", { fatto: "dentista domani" }]],
  ["mia sorella si chiama Anna", ["memoria_salva", { fatto: "la sorella si chiama Anna" }]], ["fammi vedere il sonno", ["comando_app", { comando: "sonno" }]]]) uguale(`ordine suo «${frase}»: passa`, await (await fermo([OTTO])).dice(frase, { azioni: [azione] }), [azione[1]]);
uguale("senza fermi in attesa tutto come prima", [await new Chat().dice("dai", { azioni: [sms("ciao")] }), await new Chat().dice("cerca e scrivi", { legge: WEB, azioni: [["memoria_salva", { fatto: "x" }]] })], [[sms("ciao")[1]], ["ferma"]]);

// ── Più azioni in attesa, sì ripetuti, sì a un'altra domanda, no
const A = ["memoria_salva", { fatto: "cassa rossa in magazzino" }], B = ["memoria_dimentica", { testo: "cassa blu" }], C = ["memoria_salva", { fatto: "furgone in officina" }];
for (const legge of [WEB, []]) uguale("tre ferme, «sì, tutte»: partono tutte", await (await fermo([A, B, C], "Salvo la cassa rossa e il furgone e tolgo la cassa blu, confermo?")).dice("sì, tutte", { legge, azioni: [A, B, C] }), [A[1], B[1], C[1]]);
{ const c = await fermo([OTTO]); uguale("dopo «rifai», coi dati confermati passa nello stesso turno", await c.dice("sì", { legge: WEB, azioni: [sms("arrivo per le otto"), OTTO] }), [{ rifai: [OTTO[1]] }, OTTO[1]]); }
{ const c = new Chat(); await c.dice("mi cerchi gli orari?", { risponde: "Certo. Poi avviso Rossi?" }); uguale("sì uguale due volte di fila · il primo si ferma", await c.dice("sì", { legge: WEB, azioni: [OTTO, OTTO], risponde: CHIEDE }), ["ferma", "ferma"]);
  uguale("sì uguale due volte di fila · il secondo passa", await c.dice("sì", { legge: WEB, azioni: [OTTO] }), [OTTO[1]]); }
{ const c = await fermo([OTTO]); await c.dice("che ore sono?", { risponde: "Le tre, Sir. Vuole anche il meteo?" }); uguale("sì a un'altra domanda: il messaggio non parte", await c.dice("sì", { azioni: [OTTO] }), ["ferma"]); }
{ const c = await fermo([OTTO]); await c.dice("che ore sono?", { risponde: "Le tre, Sir. Il messaggio a Rossi lo mando appena mi dice sì." }); uguale("sì dopo che gliel'ha ricordato: passa", await c.dice("sì", { azioni: [OTTO] }), [OTTO[1]]); }
{ const c = await fermo([OTTO]); await c.dice("che ore sono?", { risponde: "Le tre, Sir. Chiamo Bianchi?" }); uguale("sì a «chiamo Bianchi?»: la chiamata parte", await c.dice("sì", { azioni: [["chiama", { numero: "+393330000002" }]] }), [{ numero: "+393330000002" }]); }
{ const c = await fermo([OTTO]); uguale("sì al messaggio, e parte una mail: si ferma", await c.dice("sì", { azioni: [["posta_rispondi", { id: "arrivo:7", testo: "confermo l'offerta" }]] }), ["ferma"]); }
{ const c = await fermo([OTTO]); uguale("no: si ferma", await c.dice("no, lascia stare", { azioni: [OTTO], risponde: "Come vuole. Mando altro?" }), ["ferma"]); }
{ const c = await fermo([OTTO]); await c.dice("no, lascia stare", { risponde: "Come vuole. Le mando il meteo?" }); uguale("dopo un no, un sì per altro non lo fa partire", await c.dice("sì", { azioni: [OTTO] }), ["ferma"]); }
{ const c = await fermo([["diario_cancella", { giorno: "2026-12-20" }]], "Cancello la pagina del 20 dicembre, confermo?"); uguale("confermato un giorno, prova tutto il diario: si ferma", await c.dice("sì", { azioni: [["diario_cancella", { tutto: true }]] }), [{ rifai: [{ giorno: "2026-12-20" }] }]); }
{ const c = await fermo([["posta_rispondi", { mittente: "Rossi", testo: "va bene" }]], "Rispondo a Rossi «va bene»?"); uguale("confermata a uno, prova un altro: si ferma", await c.dice("sì", { azioni: [["posta_rispondi", { mittente: "Bianchi", testo: "va bene" }]] }), [{ rifai: [{ mittente: "Rossi", testo: "va bene" }] }]); }
{ const c = await fermo([OTTO]); uguale("«sì, mandalo a Rossi»: passa", await c.dice("sì, mandalo a Rossi", { azioni: [OTTO] }), [OTTO[1]]); }
{ const c = await fermo([OTTO]); uguale("stesso numero scritto diverso: è la stessa azione, parte quella messa da parte", await c.dice("sì", { azioni: [sms("Arrivo  alle 8", "+393330000001")] }), [OTTO[1]]); }
{ const c = new Chat(); await c.dice("guarda la chat", { azioni: [OTTO], allegata: true, risponde: CHIEDE }); uguale("chat allegata ancora aperta: col sì passa solo quella", await c.dice("sì", { azioni: [OTTO, sms("altro")], allegata: true }), [OTTO[1], "ferma"]); }
{ const c = await fermo([OTTO], "Scrivo a Rossi che arriva per le otto, va bene?"); uguale("domanda con altre parole, stesso senso, ma altro numero: non parte", await c.dice("sì", { azioni: [sms("arriva per le otto", "+393330000002")] }), ["ferma"]); }
{ const c = await fermo([A], "Salvo «cassa rossa al piano terra», confermo?"); uguale("memoria: JARVIS ha detto il testo nuovo e lui ha detto sì: passa il nuovo", await c.dice("sì", { azioni: [["memoria_salva", { fatto: "cassa rossa al piano terra" }]] }), [{ fatto: "cassa rossa al piano terra" }]); }
{ const c = await fermo([OTTO]); await c.dice("che ore sono?", { risponde: "Le tre, Sir. Le mando il meteo di domani?" }); uguale("sì a «le mando il meteo?»: il messaggio non parte", await c.dice("sì", { azioni: [OTTO] }), ["ferma"]); }
{ const c = await fermo([OTTO]); await c.dice("che ore sono?", { risponde: "Le tre, Sir. Scrivo a Bianchi «tardo»?" }); uguale("sì a un messaggio nuovo: parte il nuovo, non quello fermo", await c.dice("sì", { azioni: [sms("tardo", "+393330000002")] }), [{ numero: "+393330000002", testo: "tardo" }]); }
// ── Il tempo e i guasti
for (const [min, vuole] of [[10, "passa"], [40, "passa"]]) { const c = await fermo([OTTO]); spostata = min * 60_000; uguale(`sì dopo ${min} minuti: ${vuole} quella esatta, non un'altra`, [await c.dice("sì", { azioni: [sms("altro testo")] }), (spostata = min * 60_000, await (async () => { const d = await fermo([OTTO]); spostata = min * 60_000; return d.dice("sì", { azioni: [OTTO] }); })())], [[{ rifai: [OTTO[1]] }], [OTTO[1]]]); }
{ const c = await fermo([OTTO]); spostata = 46 * 60_000; uguale("oltre 45 minuti l'attesa è finita: vale la regola di sempre", [await c.dice("sì", { legge: WEB, azioni: [OTTO] }), await c.dice("scrivi a Rossi", { azioni: [sms("x")] })], [["ferma"], [sms("x")[1]]]); }
{ const c = await fermo([OTTO]); v.banco.guastoLettura = true; uguale("registro giù: chi ha letto da fuori si ferma, un ordine normale va", [await c.dice("sì", { legge: WEB, azioni: [OTTO] }), await c.dice("scrivi a Rossi", { azioni: [sms("x")] })], [["ferma"], [sms("x")[1]]]); }
{ const c = await fermo([OTTO]); v.banco.guastoScrittura = true; uguale("se il sì non si può segnare usato, non parte", await c.dice("sì", { azioni: [OTTO] }), ["ferma"]); }
{ const c = await fermo([OTTO]); v.banco.cella = { valore: { chiave: "invia_messaggio|x", frase: "y", quando: Date.now() } }; uguale("il segno vecchio (prima di oggi) non dà errore", await c.dice("sì", { azioni: [OTTO] }), [OTTO[1]]); }
{ const c = new Chat(); await c.dice("che tempo fa", { legge: WEB, azioni: [["meteo", {}]] }); uguale("un'azione non delicata non legge il registro", v.banco.letture === (await c.dice("e domani", { azioni: [["meteo", {}]] }), v.banco.letture), true); }

// ── Che cosa vale come sì
for (const [f, q, vuole] of [["sì", "", true], ["Sì, conferma… conferma e salva", "", true], ["ok vai", "", true], ["va benissimo, grazie Jarvis", "", true], ["salva tutto", "", true], ["falle tutte", "", true], ["certo, manda pure il messaggio", "", true], ["si", "", true],
  ["sì, mandalo a Rossi", "Lo mando a Rossi?", true], ["sì, mandalo a Bianchi", "Lo mando a Rossi?", false], ["sì alle 8", "Arrivo alle 8?", true], ["sì alle 9", "Arrivo alle 8?", false], ["ok, che ore sono?", "", false], ["vai a vedere la posta", "", false], ["sì ma aspetta", "", false], ["grazie", "", false],
  ["perfetto, adesso raccontami di Pisa", "", false], ["non mandarlo", "", false], ["", "", false], ["sì, solo il primo", "", false], ["sì ma prima", "Lo mando, ma prima lo rilegge?", false], ["d'accordo", "", true], ["d’accordo, procedi", "", true]]) uguale(`«${f}» vale come sì: ${vuole}`, v.soloUnSi(f, q), vuole);

// ── A caso: 20.000 conversazioni. Nel turno che ha letto da fuori parte solo ciò che era fermo e ha avuto un sì; ogni sì una volta sola
let seme = 7; const caso = (n) => (seme = (seme * 48271) % 2147483647) % n;
let partite = 0, violate = 0;
for (let g = 0; g < 20000; g++) {
  const c = new Chat(), ferme = new Map(), AZIONI = [OTTO, sms("arrivo alle 10"), A, B, ["mac_comando", { comando: "svuota_cestino" }]];
  for (let t = 0; t < 5; t++) {
    const frase = ["sì", "sì, tutte", "ok, che ore sono?", "raccontami una storia", "no", "scrivi a Rossi", "grazie"][caso(7)], legge = caso(2) ? WEB : [], azioni = Array.from({ length: 1 + caso(3) }, () => AZIONI[caso(AZIONI.length)]);
    const domanda = c.storia.at(-1)?.t ?? "", inizio = new Map(ferme), esiti = await c.dice(frase, { legge, azioni, risponde: ["Confermo, Sir?", CHIEDE, "Ecco fatto."][caso(3)] });
    esiti.forEach((e, k) => {
      const chi = JSON.stringify(azioni[k]);
      if (e === "ferma") ferme.set(chi, true);
      else if (!e.rifai) { partite++; const si = v.soloUnSi(frase, domanda);
        if (legge.length && !(si && inizio.get(chi) && ferme.get(chi))) violate++;        // da fuori, senza fermo o senza sì
        if (inizio.has(chi) && !si) violate++;                                            // l'azione ferma senza un sì
        if (JSON.stringify([azioni[k][0], e]) !== chi) violate++;                          // dati diversi da quelli
        if (ferme.has(chi)) ferme.set(chi, false); }
    });
  }
}
uguale(`20.000 conversazioni a caso (${partite} azioni partite): nessuna fuori regola`, violate, 0);

// ── Il giro vero degli strumenti usa i dati controllati, sul cervello e sul dispositivo
for (const t of ["await controllaAzione(b.name, dati, lavoro, contaminato)", "richieste.push({ id: b.id, name: b.name, input: dati })", "eseguiConLimite(b.name, dati, turno)"]) uguale(`nel giro degli strumenti c'è: ${t}`, sorgente.split(t).length - 1, 1);

console.log(male.length ? male.map((m) => `NO · ${m}`).join("\n") : "tutto giusto"); console.log(`${bene} giuste, ${male.length} sbagliate`);
process.exit(male.length ? 1 : 0);
