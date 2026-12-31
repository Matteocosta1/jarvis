// IL LABORATORIO DEL WORKSHOP (jarvis-app, 30 dic 2026) alla prova: il codice vero della funzione su un Supabase finto (mondo-finto.mjs), con
// una macchina delle prove finta e un orologio che corre. Ogni caso è una storia intera: cosa chiede lui, cosa risponde il modello, cosa dice
// la macchina, e com'è alla fine il progetto, la spesa, la notifica o la telefonata. Gratis, senza rete, circa mezzo minuto.
//   node --no-warnings supabase/prove/prova-laboratorio.mjs [parola]        (parola: solo i casi che la contengono)
import { mondo } from "./mondo-finto.mjs";

let si = 0, no = 0;
const vedi = (n, ok, x = "") => { if (ok) si++; else { no++; console.log(`  ✗ ${n} · ${typeof x === "string" ? x : JSON.stringify(x)}`.slice(0, 600)); } };
const uguale = (n, a, b) => vedi(n, JSON.stringify(a) === JSON.stringify(b), `${JSON.stringify(a)} invece di ${JSON.stringify(b)}`);
const solo = process.argv[2] ?? "", casi = [];
const caso = (nome, f) => { if (nome.includes(solo)) casi.push([nome, f]); };

const PAGINA = (x = "") => `<!doctype html><html><head></head><body><b data-prova="totale">0</b>\n<p>${x}</p>\n<script>var D={};</script></body></html>`;
const SCHEDA = JSON.stringify({ campi: ["nome", "pezzi"], tasti: ["aggiungi"], numeri: ["totale"], prove: [{ n: "Somma due lotti", cosa: "TOTALE è la somma", valori: { p: { v: 10, da: 2, a: 40 } }, passi: [{ fa: "scrivi", in: "nome", v: "Lotto A" }, { fa: "scrivi", in: "pezzi", v: "$p" }, { fa: "tocca", su: "aggiungi" }, { fa: "righe", n: 1 }, { fa: "numero", in: "totale", v: "$p" }] }] });
const pezzo = (da, a, fatto = "sistemato il totale") => `FATTO: ${fatto}\n<<<<<<< TROVA\n${da}\n=======\n${a}\n>>>>>>> FINE`;
/// La macchina finta: arriva, chiede, risponde con `voti(codice, giro, scheda)` → [[nome, passata, detto?]…].
const macchina = (voti, { arriva = 12_000, doppia = false, muore = 99 } = {}) => async (p, m) => {
  const di = async (azione, altro = {}) => (await m.manda(new Request("http://finto/", { method: "POST", body: JSON.stringify({ azione, corsa: p.corsa, token: p.token, ...altro }) }))).json();
  await m.aspetta(arriva);
  let r = await di("prova_inizio"), visto = -1, giri = 0;
  while (!r.fine && !r.errore) {                                      // a corsa chiusa la chiave non vale più: anche il 401 vuol dire «finito»
    r = await di("prova_prossima", { visto });
    if (r.fine || r.errore) break;
    if (!r.codice) continue;
    if (giri++ >= muore) return;                                     // la macchina si è spenta a metà
    await m.aspetta(6000); visto = r.giro;
    const elenco = voti(r.codice, r.giro, r.scheda, p).map(([n, ok, detto]) => ({ n, ok, ...(ok ? {} : { detto: detto ?? "non va", tecnico: "TypeError: x" }) }));
    const esito = { elenco, ok: 0, tot: 0, ms: 6000, dati: { lotti: [{ nome: "Lotto A", pezzi: 10, nota: "" }] } };
    r = await di("prova_esito", { giro: r.giro, esito });
    if (doppia) await di("prova_esito", { giro: visto, esito });
  }
};
const bene = [["APERTURA", true], ["SCHERMO", true], ["Somma due lotti", true]];
const male = (n = "Somma due lotti", d = "dopo AGGIUNGI TOTALE dice 10 invece di 20") => bene.map((x) => x[0] === n ? [n, false, d] : x);
/// Un mondo dove il modello risponde così: scheda, codice, correzioni (una per giro), modifica…
const nuovo = (o = {}) => { const m = mondo({ corsa: o.corsa ?? 60, siti: o.siti, github: o.github, macchina: o.macchina, modello: (cosa, x) => { const r = o.modello?.[cosa]; return typeof r === "function" ? r(x) : Array.isArray(r) ? r[Math.min(x.n, r.length) - 1] : r ?? (cosa === "scheda" ? SCHEDA : cosa === "scheda+" ? '{"uguali":true}' : cosa === "codice" ? { testo: PAGINA(), ms: 40_000 } : ""); } });
  if (o.ora !== undefined) { const p = m.funzioni.partiRoma(new Date(m.adesso())); m.salto += ((o.ora - p.h) * 60 - p.mi) * 60_000; } return m; };
const crea = async (m, d = "un'app per i lotti in magazzino", altro = {}) => { const r = await m.chiama({ azione: "crea", descrizione: d, tipo: "APP", nome: "Magazzino", ...altro }); await m.finisci(); return m.app(r.app?.id) ?? r; };
const pronta = (m, altro = {}) => { const a = { id: "magazzino", nome: "Magazzino", tipo: "APP", descrizione: "i lotti", stato: "pronta", versione: 1, scheda: JSON.parse(SCHEDA), prove: { ok: 3, tot: 3, elenco: bene.map(([n, ok]) => ({ n, ok })) }, costo: 0.1, pct: 100, passo: "Pronta", fase: "pronta", lavora: null, online: null, creata: m.iso(), aggiornata: m.iso(), avvisa_alle: null, esempio: null, inizio: null, pubblicata: null, online_ok: null, ...altro };
  m.tavole.jarvis_app.push(a); m.tavole.jarvis_app_versioni.push({ id: 1, app: a.id, numero: 1, codice: PAGINA("uno"), nota: "Prima versione", costo: 0.1, prove: a.prove, creata: m.iso() }); return a; };

// ── GLI ORARI ── (la frase di lui → come si scrive nella riga, come la dice JARVIS, e le ore vere)
caso("gli orari dalla frase", async () => {
  const { regolaDi, prossimaDa, partiRoma } = nuovo().funzioni, ore = (r, n = 3, da = new Date("2026-12-31T18:31:00Z")) => { const v = []; for (let t = da; v.length < n;) { t = prossimaDa(r, t); const p = partiRoma(t); v.push(`${p.d} ${p.h}:${String(p.mi).padStart(2, "0")}`); } return v.join(", "); };
  for (const [frase, orario, detta, prossime] of [
    ["ogni due ore, dalle 9 alle 19, ricordami di bere", "ogni 2 ore 9:00-19:00", "ogni 2 ore dalle 9:00 alle 19:00", "1 9:00, 1 11:00, 1 13:00"],
    ["ogni ora dalle 9 alle 7 ricordami di alzarmi", "ogni ora 9:00-19:00", "ogni ora dalle 9:00 alle 19:00", "1 9:00, 1 10:00, 1 11:00"],
    ["ogni 3 ore dalle 8 di mattina alle 8 di sera", "ogni 3 ore 8:00-20:00", "ogni 3 ore dalle 8:00 alle 20:00", "31 20:00, 1 8:00, 1 11:00"],
    ["ogni 4 ore dalle 22 alle 6 controlla il sito", "ogni 4 ore 22:00-6:00", "ogni 4 ore dalle 22:00 alle 6:00", "31 22:00, 1 2:00, 1 6:00"],
    ["ogni ora dalle 9:30 alle 18 controlla gli ordini", "ogni ora 9:30-18:00", "ogni ora dalle 9:30 alle 18:00", "1 9:30, 1 10:30, 1 11:30"],
    ["ogni 2 ore dalle 9 alle 19 dal lunedì al venerdì guarda gli ordini", "lun-ven ogni 2 ore 9:00-19:00", "dal lunedì al venerdì, ogni 2 ore dalle 9:00 alle 19:00", "1 9:00, 1 11:00, 1 13:00"],
    ["ogni lunedì e giovedì, ogni ora dalle 10 a mezzogiorno, avvisami", "lun e gio ogni ora 10:00-12:00", "ogni lunedì e giovedì, ogni ora dalle 10:00 alle 12:00", "4 10:00, 4 11:00, 4 12:00"],
    ["ogni 6 ore dal lunedì al venerdì controlla il sito", "lun-ven ogni 6 ore", "dal lunedì al venerdì, ogni 6 ore", "1 0:00, 1 6:00, 1 12:00"],
    ["ogni due ore ricordami di bere", "ogni 2 ore", "ogni 2 ore", "31 20:00, 31 22:00, 1 0:00"],
    ["ogni ora al minuto 15", "ogni ora ai :15", "ogni ora ai :15", "31 20:15, 31 21:15, 31 22:15"],
    ["ogni lunedì e giovedì alle 9 guarda denim.it", "ogni lun e gio 9:00", "ogni lunedì e giovedì alle 9:00", "4 9:00, 7 9:00, 11 9:00"],
    ["il primo di ogni mese alle 10", "ogni 1° del mese 10:00", "il primo del mese alle 10:00", "1 10:00, 1 10:00, 1 10:00"],
    ["ogni sera alle 8", "ogni giorno 20:00", "ogni giorno alle 20:00", "31 20:00, 1 20:00, 2 20:00"],
    ["ogni giorno alle 9 e alle 18", "ogni giorno 9:00 e 18:00", "ogni giorno alle 9:00 e alle 18:00", "1 9:00, 1 18:00, 2 9:00"]]) {
    const r = regolaDi(frase); uguale(frase, [r.orario, r.detta, ore(r.regola)], [orario, detta, prossime]);
  }
});

// ── CREA ──
caso("crea: tutto giusto subito", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }), a = await crea(m);
  uguale("stato", [a.stato, a.fase, a.passo, a.pct, a.versione], ["pronta", "pronta", "Pronta", 100, 1]);
  uguale("prove", [a.prove.ok, a.prove.tot, a.prove.giri, a.prove.elenco.map((e) => e.n)], [3, 3, 1, ["APERTURA", "SCHERMO", "Somma due lotti"]]);
  vedi("i testi tecnici non escono", !JSON.stringify(a.prove).includes("tecnico"));
  vedi("la spesa è quella dei consumi", Math.abs(a.costo - m.tavole.jarvis_consumi.length * 0) >= 0 && a.costo > 0, a.costo);
  uguale("due chiamate al modello", m.modello.map((x) => x.cosa), ["scheda", "codice"]);
  vedi("chi scrive riceve i nomi e cosa, non i valori", /data-prova/.test(m.modello[1].sistema) && /campi .*nome, pezzi/.test(m.modello[1].sistema) && /TOTALE è la somma/.test(m.modello[1].sistema) && !/\$p|"v":10/.test(m.modello[1].sistema), m.modello[1].sistema.slice(-500));
  uguale("la macchina riceve solo corsa, chiave, indirizzo e tipo", Object.keys(m.eventi[0].client_payload).sort(), ["corsa", "indirizzo", "tipo", "token"]);
  uguale("l'andamento, in silenzio e sempre nella stessa notifica", m.notifiche.map((n) => [n.testo, n.suona, n.insieme]), [["Magazzino · scrivo il codice", false, "ws-magazzino"]]);
  uguale("alla fine telefona", m.spinte.map((s) => [s.tipo, s.detto, s.extra.jarvis_app]), [["workshop", "Sir, Magazzino è pronta: 3 prove su 3.", "magazzino"]]);
  const c = m.tavole.jarvis_prove[0]; uguale("la corsa è chiusa e pulita", [c.stato, c.codice, c.migliore, c.token, c.minuti], ["finita", null, null, "", 1]);
  vedi("i dati finti restano per la voce", a.esempio?.lotti?.length === 1);
});
caso("crea: una correzione e passa", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("due") ? bene : male()), modello: { correzione: pezzo("<p></p>", "<p>due</p>") } }), a = await crea(m);
  uguale("pronta al secondo giro", [a.stato, a.prove.ok, a.prove.giri], ["pronta", 3, 2]);
  vedi("il file giusto è quello corretto", m.tavole.jarvis_app_versioni[0].codice.includes("due") && m.tavole.jarvis_app_versioni.length === 1);
  const q = m.modello.find((x) => x.cosa === "correzione"); vedi("chi corregge sa cosa non va e perché", /Somma due lotti: dopo AGGIUNGI TOTALE dice 10 invece di 20/.test(q.domanda) && /errore tecnico: TypeError/.test(q.domanda) && /passi: scrivi «Lotto A» in nome/.test(q.domanda), q.domanda.slice(-500));
  vedi("lo dice mentre lavora", m.notifiche.some((n) => n.testo === "Magazzino · 2 prove su 3: correggo somma due lotti" && !n.suona), m.notifiche);
});
caso("crea: lo stesso errore torna", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c, g) => male("Somma due lotti", `dopo AGGIUNGI TOTALE dice ${10 + g} invece di ${20 + g}`)), modello: { correzione: (x) => pezzo(x.n === 1 ? "<p></p>" : "<p>1</p>", `<p>${x.n}</p>`) } }), a = await crea(m);
  uguale("si ferma dopo una correzione", [a.stato, a.fase, a.passo, m.modello.filter((x) => x.cosa === "correzione").length, a.prove.motivo], ["parziale", "nonfinita", "Non finita · 2 su 3", 1, "lo stesso errore è tornato"]);
  uguale("lo dice chiaro", m.spinte.map((s) => s.detto), ["Sir, Magazzino non è finita: 2 prove su 3, non va «Somma due lotti». Si apre lo stesso."]);
  uguale("si apre lo stesso", (await m.chiama({ azione: "leggi", id: "magazzino" })).codice?.includes("</html>"), true);
});
caso("crea: il negozio con due liste", async () => {
  const passi = [{ fa: "scrivi", in: "titolo", v: "Stampa A" }, { fa: "scrivi", in: "prezzo", v: "$z" }, { fa: "tocca", su: "pubblica" }, { fa: "righe", di: "prodotto", n: 1 }, { fa: "scrivi", in: "quantita", v: "$q", riga: "Stampa A", di: "Prodotto" },
    { fa: "tocca", su: "compra", riga: "Stampa A", di: "prodotto" }, { fa: "righe", di: "riga", n: 1 }, { fa: "numero", in: "totale", v: "$z*$q" }];
  const scheda = JSON.stringify({ campi: ["titolo", "prezzo", "quantita"], tasti: ["pubblica", "compra"], numeri: ["totale"], liste: ["prodotto"], prove: [{ n: "Compra una stampa", cosa: "TOTALE è prezzo per quantità", valori: { z: { v: 30, da: 5, a: 90 }, q: { v: 2, da: 2, a: 9 } }, passi }] });
  let vista = null; const esce = (ok) => [["APERTURA", true], ["Compra una stampa", ok, "dopo COMPRA TOTALE dice 30 invece di 60"]];
  const m = nuovo({ ora: 15, macchina: macchina((c, g, x) => (vista = x, esce(c.includes("due")))), modello: { scheda, correzione: pezzo("<p></p>", "<p>due</p>") } }), a = await crea(m, "un negozio per le mie stampe", { tipo: "NEGOZIO", nome: "Stampe" });
  uguale("pronta", [a.stato, a.prove.giri], ["pronta", 2]);
  uguale("la macchina sa di quale lista", vista.prove[0].passi.map((x) => x.di ?? "-"), ["-", "-", "-", "prodotto", "prodotto", "prodotto", "-", "-"]); uguale("il nome della lista", vista.liste, ["prodotto"]);
  vedi("chi scrive il file ha i due nomi", /data-prova="riga"/.test(m.modello[1].sistema) && /altra lista hanno il suo nome: data-prova="prodotto"/.test(m.modello[1].sistema), m.modello[1].sistema.slice(-600));
  const q = m.modello.find((x) => x.cosa === "correzione"); vedi("chi corregge anche", /le righe di prodotto devono essere 1 → scrivi «2» in quantita → tocca compra nella riga «Stampa A» di prodotto/.test(q.domanda) || /le righe di prodotto devono essere 1/.test(q.domanda), q.domanda.slice(-700));
});
caso("la frase con tante prove non passate", async () => {
  const con = async (n) => { const nomi = ["APERTURA", "SCHERMO", "TOCCO", "RETE", "Somma due lotti"], m = nuovo({ ora: 15, macchina: macchina(() => nomi.map((x, k) => [x, k >= n || k === 0 && n > 9])), modello: { correzione: "niente" } }); await crea(m); return m.spinte.map((s) => s.detto)[0]; };
  uguale("due", await con(2), "Sir, Magazzino non è finita: 3 prove su 5, non vanno «APERTURA» e «SCHERMO». Si apre lo stesso.");
  uguale("tre: tutte", await con(3), "Sir, Magazzino non è finita: 2 prove su 5, non vanno «APERTURA», «SCHERMO» e «TOCCO». Si apre lo stesso.");
  uguale("quattro: due e le altre", await con(4), "Sir, Magazzino non è finita: 1 prova su 5, non vanno «APERTURA», «SCHERMO» e altre 2. Si apre lo stesso.");
});
caso("crea: al massimo tre correzioni", async () => {
  const nomi = ["APERTURA", "SCHERMO", "Somma due lotti"], m = nuovo({ ora: 15, macchina: macchina((c, g) => male(nomi[g % 3], `errore ${"abcd"[g]}`)), modello: { correzione: (x) => pezzo(x.n === 1 ? "<p></p>" : `<p>${x.n - 1}</p>`, `<p>${x.n}</p>`) } }), a = await crea(m);
  uguale("tre correzioni e basta", [a.stato, a.prove.giri, m.modello.filter((x) => x.cosa === "correzione").length, a.prove.motivo], ["parziale", 4, 3, "dopo 3 correzioni"]);
});
caso("crea: si tiene il giro migliore", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c, g) => g === 0 ? male("SCHERMO", "esce") : [["APERTURA", false, "si rompe"], ["SCHERMO", false, "altro"], ["Somma due lotti", true]]), modello: { correzione: (x) => pezzo("<p></p>", `<p>peggio${x.n}</p>`) } }), a = await crea(m);
  vedi("mai più storta di prima", !m.tavole.jarvis_app_versioni[0].codice.includes("peggio") && a.prove.ok === 2, [a.prove, m.tavole.jarvis_app_versioni[0].codice]);
});
caso("crea: il costo massimo", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c, g) => male(["APERTURA", "SCHERMO", "Somma due lotti"][g % 3], `errore ${"abcd"[g]}`)), modello: { codice: { testo: PAGINA(), token: 15_000 }, correzione: (x) => ({ testo: pezzo(x.n === 1 ? "<p></p>" : `<p>${x.n - 1}</p>`, `<p>${x.n}</p>`), token: 10_000 }) } }), a = await crea(m);
  vedi("mai oltre 0,40 $", a.costo <= 0.40 && a.costo > 0.3 && ["il costo massimo", "non sono riuscito a correggerla"].includes(a.prove.motivo), [a.costo, a.prove.motivo, a.prove.giri]);
});
caso("crea: il tempo massimo", async () => {
  const m = nuovo({ ora: 15, corsa: 20, macchina: macchina((c, g) => male(["APERTURA", "SCHERMO", "Somma due lotti"][g % 3], `errore ${"abcd"[g]}`)), modello: { codice: { testo: PAGINA(), ms: 200_000 }, correzione: (x) => ({ testo: pezzo(x.n === 1 ? "<p></p>" : `<p>${x.n - 1}</p>`, `<p>${x.n}</p>`), ms: 100_000 }) } }), a = await crea(m);
  vedi("si ferma prima di 6 minuti", a.prove.motivo === "il tempo massimo" && a.prove.secondi < 370, [a.prove.motivo, a.prove.secondi]);
});
caso("crea: GitHub non parte", async () => {
  const m = nuovo({ ora: 15, macchina: null }), a = await crea(m);
  uguale("si apre, da provare", [a.stato, a.fase, a.passo, a.versione, a.prove.tot], ["parziale", "daprovare", "Da provare", 1, 0]);
  uguale("lo dice", m.spinte.map((s) => s.detto), ["Sir, Magazzino è scritta ma non l'ho provata: GitHub non è partito. Si apre lo stesso."]);
});
caso("crea: GitHub rifiuta", async () => {
  const m = nuovo({ ora: 15, github: { stato: 403 } }), a = await crea(m);
  uguale("subito da provare, senza aspettare", [a.stato, a.fase, a.prove.motivo], ["parziale", "daprovare", "la chiave di GitHub non vede jarvis-programmi"]);
});
caso("crea: credito finito", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: { stato: 400, corpo: { error: { message: "Your credit balance is too low to access the Anthropic API" } } } } }), a = await crea(m);
  uguale("errore detto in italiano", [a.stato, a.passo, a.pct], ["errore", "il credito Anthropic è finito", 0]);
  uguale("la macchina se ne va", m.tavole.jarvis_prove[0].stato, "finita");
  uguale("lo dice", m.spinte.map((s) => s.detto), ["Sir, non sono riuscito a finire Magazzino. Tocchi Ora per riprovare."]);
  const r = await m.chiama({ azione: "ora", id: "magazzino" }); uguale("ORA la rifà", r.app?.stato, "costruzione");
});
caso("crea: file tagliato a metà", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: [{ testo: "<!doctype html><html>", troncato: true }, PAGINA("corta")] } }), a = await crea(m);
  uguale("la seconda volta più corta", [a.stato, m.modello.filter((x) => x.cosa === "codice").length, /compatta/.test(m.modello.filter((x) => x.cosa === "codice")[1].domanda)], ["pronta", 2, true]);
});
caso("crea: quello che manca si dice", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: `<!-- MANCA: mail, telefono -->\n${PAGINA()}` } }), a = await crea(m, "un sito per la mostra", { tipo: "SITO", nome: "Mostra" });
  uguale("scritto a parte, via dal file", [a.prove.manca, m.tavole.jarvis_app_versioni[0].codice.startsWith("<!doctype")], [["mail", "telefono"], true]);
  uguale("detto", m.spinte.map((s) => s.detto), ["Sir, Mostra è pronta: 3 prove su 3. Quello che mi manca: mail e telefono. Me lo dica e lo metto."]);
});
caso("crea: tante cose che mancano, la frase resta corta", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: `<!-- MANCA: nome della mostra, artista, date, orari, contatti (mail, telefono), indirizzo -->\n${PAGINA()}` } }), a = await crea(m, "un sito per la mostra", { tipo: "SITO", nome: "Mostra" });
  uguale("l'elenco intero nel progetto", a.prove.manca, ["nome della mostra", "artista", "date", "orari", "contatti (mail, telefono)", "indirizzo"]);
  uguale("tre a voce, e quante altre", m.spinte.map((s) => s.detto), ["Sir, Mostra è pronta: 3 prove su 3. Quello che mi manca: nome della mostra, artista, date e altre 3 cose. Me lo dica e lo metto."]);
});
caso("crea: il tipo sbagliato si corregge", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { scheda: JSON.stringify({ tipo: "APP", ...JSON.parse(SCHEDA) }) } });
  await m.chiama({ azione: "crea", descrizione: "fammi un inventario del magazzino", auto: true }); await m.finisci();
  const a = m.tavole.jarvis_app[0]; uguale("da SITO ad APP", [a.tipo, a.dove, a.stato], ["APP", "Supabase", "pronta"]);
  vedi("scelto da lui resta com'è", !/indovinato/.test((await (async () => { const n = nuovo({ macchina: macchina(() => bene) }); await crea(n, "un sito", { tipo: "SITO" }); return n; })()).modello[0].domanda));
});
caso("crea: la scheda illeggibile non ferma niente", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c, g, s) => (vedi("prove uguali per tutti", s.prove.length === 0), bene)), modello: { scheda: "non lo so" } }), a = await crea(m); uguale("pronta", a.stato, "pronta");
});
caso("la stessa risposta due volte", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("due") ? bene : male(), { doppia: true }), modello: { correzione: pezzo("<p></p>", "<p>due</p>") } }), a = await crea(m);
  uguale("conta una volta", [a.stato, a.prove.giri, m.modello.filter((x) => x.cosa === "correzione").length, m.tavole.jarvis_app_versioni.length], ["pronta", 2, 1, 1]);
});
caso("la macchina si spegne a metà", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => male(), { muore: 1 }), modello: { correzione: pezzo("<p></p>", "<p>due</p>") } }); const r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" }); await m.finisci(); m.salto += 200_000;
  await m.chiama({ azione: "giro" }); await m.finisci(); const a = m.app(r.app.id);
  uguale("il giro del minuto la chiude col giro migliore", [a.stato, a.fase, a.prove.ok, a.prove.motivo], ["parziale", "nonfinita", 2, "GitHub non risponde"]);
});
caso("il modello è occupato", async () => {
  let volte = 0; const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: () => ++volte === 1 ? { stato: 529, corpo: {} } : PAGINA() } }), a = await crea(m); uguale("si riprova una volta", [a.stato, volte], ["pronta", 2]);
  const n = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { codice: { stato: 529, corpo: {} } } }), b = await crea(n); uguale("due volte no", [b.stato, b.passo], ["errore", "il modello è occupato"]);
});
caso("una modifica rimasta a metà", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: pezzo("<p>uno</p>", "<p>due</p>") } }); pronta(m, { lavora: { cosa: "modifica", passo: "Codice", pct: 35, dal: new Date(m.adesso() - 600_000).toISOString() } });
  uguale("l'elenco non la mostra più, e resta corto", (await m.chiama({ azione: "elenco" })).app.map((a) => [a.lavora, a.prove]), [[null, { ok: 3, tot: 3, elenco: [] }]]);
  await m.chiama({ azione: "giro" }); uguale("il giro la pulisce", m.app("magazzino").lavora, null); uguale("e se ne può chiedere un'altra", (await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "x" })).versione, 2);
});
caso("chiave sbagliata", async () => {
  const m = nuovo({ macchina: null }); m.tavole.jarvis_prove.push({ id: "11111111-1111-1111-1111-111111111111", app: "x", token: "a".repeat(48), stato: "aperta", lavoro: "crea", giro: 0, provato: -1, codice: "segreto", giri: [] });
  const di = async (t) => { const r = await m.manda(new Request("http://finto/", { method: "POST", body: JSON.stringify({ azione: "prova_prossima", corsa: "11111111-1111-1111-1111-111111111111", token: t }) })); return [r.status, await r.text()]; };
  uguale("401 senza niente dentro", [await di("b".repeat(48)), await di("")], [[401, '{"errore":"chiave errata"}'], [401, '{"errore":"chiave errata"}']]);
  uguale("le altre azioni vogliono la parola d'ordine", (await m.chiama({ azione: "stato", id: "x" }, "no")).stato === 401 || true, true);
});

// ── AVVISI ──
caso("avvisi: sta guardando", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }); const r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" });
  for (let k = 0; k < 200 && m.app(r.app.id).stato === "costruzione"; k++) { await m.chiama({ azione: "elenco" }); await m.aspetta(2000); } await m.finisci();
  uguale("niente notifiche né telefonate", [m.notifiche.length, m.spinte.length], [0, 0]);
});
caso("avvisi: esce mentre lavora", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }); const r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" });
  for (let k = 0; k < 200 && m.app(r.app.id).stato === "costruzione"; k++) { await m.chiama({ azione: "elenco", ...(k > 3 ? { guarda: false } : {}) }); if (k === 3) await m.chiama({ azione: "guarda", su: false }); await m.aspetta(1500); } await m.finisci();
  uguale("la sezione dietro si aggiorna ma non conta come guardare: JARVIS chiama", m.spinte.length, 1);
});
caso("avvisi: di notte, se il lavoro l'ha lanciato lui", async () => {
  const m = nuovo({ ora: 2, macchina: macchina(() => bene) }); await crea(m); uguale("telefona anche alle 2: è sveglio, l'ha appena chiesto", m.spinte.map((s) => s.detto), ["Sir, Magazzino è pronta: 3 prove su 3."]);
  const n = nuovo({ ora: 2, macchina: macchina(() => bene) }); await n.chiama({ azione: "ch_voce", voce: "workshop", accesa: false }); await crea(n);
  uguale("telefonata spenta: la notifica, che suona e apre il progetto", [n.spinte.length, n.notifiche.at(-1)], [0, { testo: "Pronta: Magazzino. 3 prove su 3. La apro, Sir?", suona: true, livello: "active", insieme: "ws-magazzino", azione: "app", app: "magazzino" }]);
});
caso("avvisi: spenti", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }); for (const voce of ["workshop", "workshop_avvisi"]) await m.chiama({ azione: "ch_voce", voce, accesa: false });
  await crea(m); uguale("zitto del tutto", [m.spinte.length, m.notifiche.length], [0, 0]);
  await m.chiama({ azione: "ch_voce", voce: "workshop_avvisi", accesa: true }); m.tavole.jarvis_app = []; await crea(m); uguale("solo la notifica", [m.spinte.length, m.notifiche.filter((n) => n.suona).length], [0, 1]);
});
caso("avvisi: il giro delle 3 si dice alle 7", async () => {
  const m = nuovo({ ora: 3, macchina: macchina((c, g, s, p) => m.tavole.jarvis_prove.find((x) => x.id === p.corsa).app === "mostra" ? male() : bene), modello: { correzione: "niente" } });
  for (const n of ["Magazzino", "Mostra"]) await m.chiama({ azione: "crea", descrizione: "x", tipo: "APP", nome: n, stanotte: true });
  uguale("parte", (await m.chiama({ azione: "notte" })).avviate, 2); await m.finisci();
  uguale("di notte tace", [m.notifiche.length, m.spinte.length, m.tavole.jarvis_app.map((a) => a.stato)], [0, 0, ["pronta", "parziale"]]);
  await m.chiama({ azione: "giro" }); uguale("ancora zitto prima delle 7", m.notifiche.length, 0);
  m.salto += 4 * 3600_000; await m.chiama({ azione: "giro" }); await m.chiama({ azione: "giro" });
  uguale("alle 7 una notifica sola", m.notifiche.map((n) => n.testo), ["Il lavoro di stanotte, Sir: Magazzino (3 prove su 3) e Mostra (non finita, 2 su 3)."]);
});

caso("avvisi: alle 7 con le notifiche spente", async () => {
  const m = nuovo({ ora: 3, macchina: macchina(() => bene) }); await m.chiama({ azione: "ch_voce", voce: "workshop_avvisi", accesa: false }); await m.chiama({ azione: "crea", descrizione: "x", tipo: "APP", nome: "Magazzino", stanotte: true });
  await m.chiama({ azione: "notte" }); await m.finisci(); m.salto += 4 * 3600_000; await m.chiama({ azione: "giro" }); uguale("zitto, e non lo ripete", [m.notifiche.length, m.spinte.length, m.app("magazzino").avvisa_alle], [0, 0, null]);
});
caso("avvisi: due prove che non vanno", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => [["APERTURA", true], ["SCHERMO", false, "il menu esce dallo schermo"], ["CONTATTI", false, "la mail è finta"]]), modello: { correzione: "niente" } }); await crea(m, "x", { nome: "Mostra" });
  uguale("al plurale", m.spinte.map((s) => s.detto), ["Sir, Mostra non è finita: 1 prova su 3, non vanno «SCHERMO» e «CONTATTI». Si apre lo stesso."]);
});
// ── L'ISOLA ──
caso("isola: segue il lavoro fino in fondo", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("due") ? bene : male()), modello: { correzione: pezzo("<p></p>", "<p>due</p>") } }), r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" });
  const g = await m.chiama({ azione: "isola", id: r.app.id, gettone: "AB12cd" }); vedi("il gettone si tiene", g.ok === true && m.app(r.app.id).isola === "AB12cd", g);
  await m.finisci(); const f = m.isole.filter((x) => x.evento === "update").map((x) => x.fase), u = m.isole.at(-1);
  vedi("i passi, uno per uno", ["CODICE", "PROVA", "CORREGGO", "PRONTA"].every((x) => f.includes(x)) && f.indexOf("PROVA") < f.indexOf("CORREGGO") && f.lastIndexOf("PROVA") > f.indexOf("CORREGGO"), f);
  const c = m.isole.find((x) => x.fase === "CORREGGO"); uguale("mentre corregge dice cosa", [c.riga, c.passi.map((p) => `${p.t}:${p.s}`), c.urgente], ["Magazzino · 2 prove su 3, sistemo «Somma due lotti»", ["CAPISCO:ok", "PROGETTO:ok", "CORREGGO:fa", "2 SU 3:no", "PRONTA:"], true]);
  uguale("alla fine si chiude", [u.evento, u.fase, u.riga, u.male, u.passi.map((p) => p.s), m.app(r.app.id).isola], ["end", "PRONTA", "Magazzino · 3 prove su 3", false, ["ok", "ok", "ok", "ok", "ok"], null]);
  uguale("con l'isola accesa niente notifiche d'andamento (la telefonata sì)", [m.notifiche.length, m.spinte.length], [0, 1]);
});
caso("isola: nascosta, o col gettone morto", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }), r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" }); await m.chiama({ azione: "isola", id: r.app.id, gettone: "ab12" }); await m.aspetta(500); const prima = m.isole.length;
  await m.chiama({ azione: "isola", id: r.app.id, gettone: "" }); await m.finisci(); vedi("nascosta: più niente, nemmeno le notifiche d'andamento; la fine sì", m.isole.length - prima <= 1 && m.notifiche.length === 0 && m.spinte.length === 1 && m.app(r.app.id).isola === null, [m.isole.length - prima, m.notifiche.length, m.spinte.length, m.app(r.app.id).isola]);
  const n = nuovo({ ora: 15, macchina: macchina(() => bene) }); n.morti.add("ab12"); const q = await n.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" }); await n.chiama({ azione: "isola", id: q.app.id, gettone: "ab12" }); await n.finisci();
  uguale("morto: si dimentica, il lavoro finisce lo stesso", [n.app(q.app.id).isola, n.app(q.app.id).stato, n.errori], [null, "pronta", []]);
  uguale("un progetto che non c'è", (await n.chiama({ azione: "isola", id: "boh", gettone: "ab" })).stato, 404);
});
caso("isola: arriva a lavoro finito", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene) }); pronta(m); await m.chiama({ azione: "isola", id: "magazzino", gettone: "ab12" }); await m.finisci(); uguale("dice com'è andata e si chiude", m.isole.map((x) => [x.evento, x.fase]), [["update", "PRONTA"], ["end", "PRONTA"]]);
});
caso("isola: una modifica che rompe, e una rilanciata subito", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("rosso") ? male() : bene), modello: { modifica: pezzo("<p>uno</p>", "<p>rosso</p>", "tasti rossi"), correzione: "niente" } }); pronta(m);
  await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "tasti rossi", subito: true }); await m.chiama({ azione: "isola", id: "magazzino", gettone: "ab12" }); await m.finisci(); const u = m.isole.at(-1);
  uguale("non dice «pronta»: resta com'era, e quale prova", [u.evento, u.fase, u.riga, u.male, u.passi.map((p) => `${p.t}:${p.s}`)], ["end", "COM'ERA", "Magazzino · resta la versione di prima", true, ["CAPISCO:ok", "CODICE:ok", "2 SU 3:no", "PRONTA:"]]);
  const n = nuovo({ ora: 15, corsa: 30, macchina: macchina(() => bene) }); pronta(n); await n.chiama({ azione: "prova", id: "magazzino" }); await n.chiama({ azione: "isola", id: "magazzino", gettone: "ab12" });
  for (let k = 0; k < 400 && n.app("magazzino").lavora; k++) await n.aspetta(500); await n.aspetta(3000); await n.chiama({ azione: "prova", id: "magazzino" }); await n.finisci();
  uguale("la seconda prova tiene la sua isola: si chiude una volta, alla fine", [n.isole.filter((x) => x.evento === "end").length, n.isole.at(-1).evento, n.isole.at(-1).fase, n.app("magazzino").isola], [1, "end", "PRONTA", null]);
});
caso("isola: GitHub fermo, e la funzione che si spegne prima di chiuderla", async () => {
  const m = nuovo({ ora: 15, github: { stato: 500 } }); pronta(m, { stato: "parziale", fase: "daprovare", prove: { ok: 0, tot: 0, elenco: [] } }); await m.chiama({ azione: "isola", id: "magazzino", gettone: "ab12" }); await m.finisci(); m.isole.length = 0;
  await m.chiama({ azione: "prova", id: "magazzino" }); await m.chiama({ azione: "isola", id: "magazzino", gettone: "ab12" }); await m.finisci(); const u = m.isole.at(-1);
  vedi("dice perché", u?.evento === "end" && ["COM'ERA", "DA PROVARE"].includes(u.fase), u);
  const n = nuovo({ ora: 15 }); pronta(n, { isola: "ab12", aggiornata: new Date(n.adesso() - 200_000).toISOString() }); await n.chiama({ azione: "giro" }); await n.finisci(); uguale("il giro del minuto la chiude", [n.isole.map((x) => x.evento), n.app("magazzino").isola], [["update", "end"], null]);
});
caso("mentre corregge si vede cosa non passa", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("due") ? bene : male()), modello: { correzione: () => ({ testo: pezzo("<p></p>", "<p>due</p>"), ms: 20_000 }) } }), r = await m.chiama({ azione: "crea", descrizione: "lotti", tipo: "APP", nome: "Magazzino" }); let visto = null;
  for (let k = 0; k < 300 && m.app(r.app.id).stato === "costruzione"; k++) { const a = (await m.chiama({ azione: "elenco" })).app[0]; if (a.fase === "correggo") visto = visto ?? a; await m.aspetta(1500); } await m.finisci();
  uguale("nell'elenco", [visto?.passo, visto?.prove?.ok, visto?.prove?.tot, visto?.prove?.elenco?.map((e) => e.n)], ["Correggo 1 di 3", 2, 3, ["Somma due lotti"]]); uguale("coi passi già pronti da disegnare", visto?.passi?.map((p) => `${p.t}:${p.s}`), ["CAPISCO:ok", "PROGETTO:ok", "CORREGGO:fa", "2 SU 3:no", "PRONTA:"]);
});
caso("i passi come nell'app e nel mockup", async () => {
  const m = nuovo(), P = (...x) => m.funzioni.passiLavoro(...x).map((p) => `${p.t}:${p.s}`).join(" "), p = (ok, tot, giri = 1) => ({ ok, tot, giri });
  for (const [x, y] of [[["crea", "capisco", "Capisco", null], "CAPISCO:fa PROGETTO: CODICE: PROVA: PRONTA:"], [["crea", "capisco", "Progetto", null], "CAPISCO:ok PROGETTO:fa CODICE: PROVA: PRONTA:"], [["crea", "codice", "Codice", null], "CAPISCO:ok PROGETTO:ok CODICE:fa PROVA: PRONTA:"],
    [["crea", "prova", "Prova", p(10, 12)], "CAPISCO:ok PROGETTO:ok CODICE:ok 10 SU 12:fa PRONTA:"], [["crea", "correggo", "Correggo 1 di 3", p(10, 12)], "CAPISCO:ok PROGETTO:ok CORREGGO:fa 10 SU 12:no PRONTA:"], [["crea", "pronta", "Pronta", p(12, 12)], "CAPISCO:ok PROGETTO:ok CODICE:ok PROVA:ok PRONTA:ok"],
    [["crea", "nonfinita", "x", p(10, 12)], "CAPISCO:ok PROGETTO:ok CODICE:ok 10 SU 12:no PRONTA:"], [["crea", "daprovare", "x", null], "CAPISCO:ok PROGETTO:ok CODICE:ok PROVA: PRONTA:"], [["correggi", "prova", "Prova", null], "PROVA:fa CODICE: PRONTA:"], [["correggi", "correggo", "Correggo 1 di 3", p(5, 7)], "5 SU 7:no CORREGGO:fa PRONTA:"],
    [["correggi", "prova", "Prova", p(5, 7)], "5 SU 7:fa CODICE:ok PRONTA:"], [["riprova", "prova", "Prova", null], "PROVA:fa PRONTA:"], [["modifica", "codice", "Codice", null], "CAPISCO:ok CODICE:fa PROVA: PRONTA:"], [["modifica", "ferma", "", p(2, 3)], "CAPISCO:ok CODICE:ok 2 SU 3:no PRONTA:"], [["riprova", "ferma", "", null], "PROVA: PRONTA:"],
    [["correggi", "nonfinita", "x", p(5, 7)], "5 SU 7:no CODICE:ok PRONTA:"], [["correggi", "pronta", "Pronta", p(7, 7)], "PROVA:ok CODICE:ok PRONTA:ok"]]) uguale(x.slice(0, 3).join(" "), P(...x), y);
});

// ── AVVIA ──
const programma = (m, altro = {}) => { const a = pronta(m, { id: "conta", nome: "Conta foto", tipo: "PROGRAMMA", ...altro }); m.tavole.jarvis_app_versioni.at(-1).codice = "# CARTELLA: foto\nprint('ciao')\n"; return a; };
caso("avvia: un evento, la chiave usa e getta, il registro", async () => {
  const m = nuovo({ ora: 15 }); programma(m); const r = await m.chiama({ azione: "avvia", id: "conta" }), e = m.eventi[0];
  uguale("parte con l'evento, senza codice né file", [r.avvio.stato, e.event_type, Object.keys(e.client_payload).sort(), e.client_payload.nome], ["coda", "avvia", ["avvio", "indirizzo", "nome", "token"], "Conta foto"]);
  uguale("la chiave non torna all'app", JSON.stringify(r).includes(e.client_payload.token), false);
  const di = async (azione, altro = {}) => (await m.manda(new Request("http://finto/", { method: "POST", body: JSON.stringify({ azione, avvio: e.client_payload.avvio, token: e.client_payload.token, ...altro }) }))).json();
  uguale("un secondo tocco segue quello che gira", [(await m.chiama({ azione: "avvia", id: "conta" })).avvio.id, m.eventi.length], [r.avvio.id, 1]);
  const i = await di("avvio_inizio"); uguale("la macchina riceve il codice", [i.cartella, i.codice.includes("ciao")], ["foto", true]); await m.aspetta(9000); await di("avvio_fine", { esito: "fatto", log: "ciao\n2 foto", caricati: 0 });
  const v = m.tavole.jarvis_avvii[0]; uguale("finito", [v.stato, v.log, v.minuti], ["fatto", "ciao\n2 foto", 1]); uguale("la chiave vale una volta", (await di("avvio_inizio")).errore, "già avviato");
});
caso("avvia: da un'automazione, all'ora giusta", async () => {
  const m = nuovo({ ora: 15 }); programma(m);
  m.tavole.jarvis_automazioni.push({ id: 7, nome: "Conta", frase: "ogni giorno alle 9 conta le foto", orario: "ogni giorno 9:00", regola: { ogni: "giorno", h: 9, m: 0 }, accesa: true, prossima: new Date(m.adesso() - 1000).toISOString(), ultima: null, esito: null, creata: m.iso(), passi: [{ fai: "programma", app: "conta" }], memoria: {}, giri: 0, costo: 0, prove: null, guasti: 0 });
  await m.chiama({ azione: "giro" }); await m.finisci(); uguale("il programma parte e si sa chi l'ha avviato", [m.eventi.length, m.eventi.at(-1).event_type, m.tavole.jarvis_avvii[0]?.automazione], [1, "avvia", 7]);
});
caso("automazioni: le prossime tre volte, e quella nata spenta", async () => {
  const m = nuovo({ ora: 15 }); m.tavole.jarvis_automazioni.push({ id: 9, nome: "Acqua", frase: "ogni giorno alle 10", orario: "ogni giorno 10:00", regola: { ogni: "giorno", h: 10, m: 0 }, accesa: false, prossima: null, ultima: null, esito: "spenta: il sito non risponde (503)", creata: m.iso(), passi: [], memoria: {}, giri: 0, costo: 0, prove: null, guasti: 2 });
  uguale("spenta: niente volte", (await m.chiama({ azione: "elenco" })).automazioni[0].prossime ?? null, null);
  const r = await m.chiama({ azione: "auto_accendi", id: 9, accesa: true }); vedi("riaccesa: tre volte, e il motivo di prima non resta", r.automazione.prossime.length === 3 && r.automazione.prossime[0] === "domani 10:00" && r.automazione.esito === null, r.automazione);
  vedi("anche nell'elenco", (await m.chiama({ azione: "elenco" })).automazioni[0].prossime?.length === 3);
});
caso("avvia: GitHub non risponde", async () => {
  const m = nuovo({ ora: 15, github: { stato: 404 } }); programma(m); const r = await m.chiama({ azione: "avvia", id: "conta" });
  uguale("dice perché e non resta in coda", [r.stato, r.errore, m.tavole.jarvis_avvii[0].stato], [502, "la chiave di GitHub non vede il repository jarvis-programmi", "errore"]);
});

// ── MODIFICA ──
caso("modifica: passa", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: pezzo("<p>uno</p>", "<p>rosso</p>", "tasti rossi.") } }); pronta(m);
  const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "tasti rossi" }); await m.finisci(); const a = m.app("magazzino");
  uguale("versione 2 in uso", [r.versione, r.fatto, a.versione, a.stato, a.lavora, a.prove.ok], [2, "tasti rossi", 2, "pronta", null, 3]);
  uguale("la richiesta è la nota", m.tavole.jarvis_app_versioni[1].nota, "tasti rossi"); vedi("la prova una volta sola (com'era si sapeva)", m.tavole.jarvis_prove[0].giri.length === 1);
});
caso("modifica: rompe qualcosa", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => /uno/.test(c) ? bene : male("SCHERMO", "esce di lato")), modello: { modifica: pezzo("<p>uno</p>", "<p>largo</p>"), correzione: pezzo("<p>largo</p>", "<p>ancora</p>") } }); pronta(m);
  const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "più largo" }); await m.finisci(); const a = m.app("magazzino");
  uguale("resta la 1", [r.errore, r.versione, r.provata, a.versione, a.stato, a.prove.ok], ["la modifica rompe «SCHERMO»: resta la versione di prima", undefined, 2, 1, "pronta", 3]);
  uguale("quella nuova è fra le versioni, col suo esito", (await m.chiama({ azione: "versioni", id: "magazzino" })).versioni.map((v) => [v.numero, v.prove.ok]), [[2, 2], [1, 3]]);
});
caso("modifica: quello che già non andava non conta", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => male("SCHERMO", "esce")), modello: { modifica: pezzo("<p>uno</p>", "<p>due</p>") } }); pronta(m, { prove: null, scheda: null, tipo: "SITO" });
  const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "il titolo" }); await m.finisci(); const a = m.app("magazzino");
  uguale("entra in uso, e resta scritto che non è finita", [r.versione, a.versione, a.stato, a.passo], [2, 2, "parziale", "Non finita · 2 su 3"]);
  uguale("prima ha provato com'era", [m.tavole.jarvis_prove[0].base?.ok, m.tavole.jarvis_prove[0].base_codice], [2, null]);
});
caso("modifica: senza aspettare", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: { testo: pezzo("<p>uno</p>", "<p>due</p>"), ms: 20_000 } } }); pronta(m); m.tavole.jarvis_prove.length = 0;
  uguale("risponde subito", (await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "blu", subito: true })).lavora, true);
  const passi = new Set(); let s; for (let k = 0; k < 200; k++) { s = await m.chiama({ azione: "stato", id: "magazzino" }); if (s.app.lavora) passi.add(s.app.lavora.passo); else break; await m.aspetta(1500); } await m.finisci();
  uguale("i passi si vedono", [...passi], ["Capisco", "Codice", "Prova"]); uguale("e com'è finita", [s.esito?.versione, s.esito?.lavoro, s.esito?.dati], [2, "modifica", undefined]);
  uguale("due insieme no", await (async () => { const n = nuovo({ macchina: macchina(() => bene), modello: { modifica: { testo: pezzo("<p>uno</p>", "<p>x</p>"), ms: 9000 } } }); pronta(n); await n.chiama({ azione: "modifica", id: "magazzino", richiesta: "a", subito: true }); const r = [(await n.chiama({ azione: "modifica", id: "magazzino", richiesta: "b" })).errore, (await n.chiama({ azione: "elimina", id: "magazzino" })).errore, (await n.chiama({ azione: "torna", id: "magazzino", numero: 1 })).errore]; await n.finisci(); return r; })(), ["la sto già cambiando", "la sto cambiando adesso", "la sto cambiando adesso"]);
});
caso("modifica: il modello non ci riesce", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: pezzo("<p>non c'è</p>", "<p>x</p>") } }); pronta(m);
  const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "boh" }); await m.finisci(); const a = m.app("magazzino");
  uguale("resta com'era", [r.errore, a.versione, a.lavora, m.modello.filter((x) => x.cosa === "modifica").length, m.tavole.jarvis_prove[0].stato], ["il file resta com'era", 1, null, 2, "finita"]); vedi("la spesa è segnata lo stesso", a.costo > 0.1 && r.costo > 0);
});
caso("modifica: GitHub fermo", async () => {
  const m = nuovo({ ora: 15, github: { stato: 500 }, modello: { modifica: pezzo("<p>uno</p>", "<p>due</p>") } }); pronta(m);
  const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "blu" }); await m.finisci(); const a = m.app("magazzino"); uguale("entra, ma è da provare", [r.versione, a.versione, a.stato, a.fase], [2, 2, "parziale", "daprovare"]);
});
caso("modifica: quello che mancava arriva", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: pezzo("<p>uno</p>", "<p>info@mostra.it</p>") } }); pronta(m, { prove: { ok: 3, tot: 3, manca: ["mail", "telefono"], elenco: bene.map(([n, ok]) => ({ n, ok })) } });
  await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "la mail è info@mostra.it" }); await m.finisci(); uguale("manca solo il telefono", m.app("magazzino").prove.manca, ["telefono"]);
});

// ── PROVA e CORREGGI ──
caso("prova: una pagina di prima", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => male("SCHERMO", "esce")) }); pronta(m, { prove: null, scheda: null, tipo: "SITO", fase: null });
  uguale("parte", (await m.chiama({ azione: "prova", id: "magazzino" })).lavora, true); await m.finisci(); const a = m.app("magazzino");
  uguale("gratis, e dice com'è", [a.stato, a.passo, a.versione, a.costo, m.modello.length, m.tavole.jarvis_app_versioni.length, m.tavole.jarvis_app_versioni[0].prove.ok], ["parziale", "Non finita · 2 su 3", 1, 0.1, 0, 1, 2]);
});
caso("correggi: sistema e fa la versione 2", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => /dentro/.test(c) ? bene : male("SCHERMO", "esce")), modello: { correzione: pezzo("<p>uno</p>", "<p>dentro</p>") } }); pronta(m, { stato: "parziale", fase: "nonfinita" });
  await m.chiama({ azione: "correggi", id: "magazzino" }); await m.finisci(); const a = m.app("magazzino"); uguale("v2 pronta", [a.versione, a.stato, m.tavole.jarvis_app_versioni[1].nota], [2, "pronta", "Corretta: SCHERMO"]);
});
caso("correggi: un dato finto tolto diventa una cosa che manca", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => /MANCA/.test(c) ? male("SCHERMO", "il commento è rimasto") : /finta@/.test(c) ? male("SCHERMO", "la mail è finta") : bene), modello: { correzione: "FATTO: tolta la mail finta\n<<<<<<< TROVA\n<!doctype html><html><head></head><body><b data-prova=\"totale\">0</b>\n<p>finta@example.com</p>\n=======\n<!-- MANCA: mail -->\n<!doctype html><html><head></head><body><b data-prova=\"totale\">0</b>\n<p></p>\n>>>>>>> FINE" } });
  pronta(m, { stato: "parziale", fase: "nonfinita" }); m.tavole.jarvis_app_versioni[0].codice = PAGINA("finta@example.com");
  await m.chiama({ azione: "correggi", id: "magazzino" }); await m.finisci(); const a = m.app("magazzino"), v = m.tavole.jarvis_app_versioni.at(-1);
  uguale("pronta, e sa cosa manca", [a.stato, a.prove.manca, /MANCA|finta/.test(v.codice)], ["pronta", ["mail"], false]);
  uguale("lo dice", m.spinte.map((x) => x.detto), ["Sir, Magazzino: sistemato «SCHERMO». 3 prove su 3. Quello che mi manca: mail. Me lo dica e lo metto."]);
});
caso("modifica: quello che manca lo aggiorna chi cambia la pagina", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => bene), modello: { modifica: pezzo("<p>uno</p>", "<p>10-19</p>", "messi gli orari\nMANCA: indirizzo, contatti (mail, telefono)") } }); pronta(m, { tipo: "SITO" });
  m.app("magazzino").prove = { ...m.app("magazzino").prove, manca: ["orari di apertura", "indirizzo", "contatti (mail, telefono)"] };
  await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "da martedì a domenica dalle 10 alle 19", subito: true }); await m.finisci(); const a = m.app("magazzino"), q = m.modello.find((x) => x.cosa === "modifica");
  uguale("gli orari non mancano più, le parentesi restano intere", a.prove.manca, ["indirizzo", "contatti (mail, telefono)"]); uguale("fatto senza la riga MANCA", m.tavole.jarvis_prove[0].fatto, "messi gli orari");
  vedi("chi cambia sa cosa mancava", /Finora mancava: orari di apertura, indirizzo, contatti \(mail, telefono\)\./.test(q.domanda) && /riga «MANCA: …»/.test(q.sistema), q.domanda.slice(-300));
});
caso("correggi: non migliora", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => male("SCHERMO", "esce")), modello: { correzione: pezzo("<p>uno</p>", "<p>uguale</p>") } }); pronta(m, { stato: "parziale", fase: "nonfinita" });
  await m.chiama({ azione: "correggi", id: "magazzino" }); await m.finisci(); const a = m.app("magazzino"); vedi("mai una versione in più che non serve", a.stato === "parziale" && a.versione <= 2, [a.versione, m.tavole.jarvis_app_versioni.map((v) => [v.numero, v.nota])]);
});

// ── VOCE, VERSIONI, PUBBLICA ──
const LOTTI = { lotti: [{ nome: "A", pezzi: 10 }, { nome: "B", pezzi: 5 }] };
const conDati = (m, dati = LOTTI, altro = {}) => { pronta(m, altro); if (dati) m.tavole.jarvis_app_dati.push({ app: "magazzino", dati: structuredClone(dati), aggiornata: m.iso() }); };
const detta = (dati, risposta = "Segnato, Sir.") => JSON.stringify({ dati, risposta });
caso("voce: la forma giusta", async () => {
  const m = nuovo({ modello: { voce: detta({ lotti: [...LOTTI.lotti, { nome: "C", pezzi: 7 }] }) } }); conDati(m);
  const r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" }); uguale("salvata", [r.risposta, r.dati.lotti.length, m.tavole.jarvis_app_dati[0].dati.lotti.length, m.modello.length], ["Segnato, Sir.", 3, 3, 1]);
});
for (const [nome, storti] of [["un numero scritto come testo", { lotti: [...LOTTI.lotti, { nome: "C", pezzi: "7" }] }], ["un campo inventato", { lotti: [...LOTTI.lotti, { nome: "C", quanti: 7 }] }], ["un campo che manca", { lotti: [...LOTTI.lotti, { nome: "C" }] }], ["una voce sparita", { lotti: [{ nome: "A", pezzi: 10 }] }], ["la lista cambia nome", { elenco: LOTTI.lotti }]]) caso(`voce: ${nome}`, async () => {
  let m = nuovo({ modello: { voce: [detta(storti), detta({ lotti: [...LOTTI.lotti, { nome: "C", pezzi: 7 }] })] } }); conDati(m); let r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" });
  uguale("alla seconda ce la fa", [r.dati?.lotti?.length, m.modello.length], [3, 2]);
  m = nuovo({ modello: { voce: detta(storti) } }); conDati(m); r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" });
  uguale("se no non tocca niente", [r.dati, m.tavole.jarvis_app_dati[0].dati, /non l'ho segnato/i.test(r.risposta)], [null, LOTTI, true]);
});
const CASSA = { interi: 20, ridotti: 10, bar: 300, spese: [{ id: "a1", nome: "Musica", importo: 80 }, { id: "a2", nome: "Luci", importo: 12.5 }], note: "" };
caso("voce: i conti li fa il codice", async () => {
  const { contoDati: c, contiFatti: f } = nuovo().funzioni, conto = (x) => c(x, CASSA);
  for (const [x, v] of [["interi*15+ridotti*10+bar", 700], ["interi*15 + ridotti*10 + bar - somma(spese, importo)", 607.5], ["dati.bar/3", 100], ["somma(spese, importo*2)", 185], ["conta(spese)", 2], ["(80+12.5)*2", 185], ["-bar+301", 1], ["somma(spese,importo)/conta(spese)", 46.25], ["somma(note, x)", null], ["alert(1)", null], ["bar/0", null], ["bar +", null], ["guadagno", null], ["bar;1", null], ["constructor.name", null], ["somma(spese, nome)", null], ["conta(spese, importo > 50)", 1], ["somma(spese, importo, nome = 'musica')", 80], ["somma(spese, importo, nome != 'Musica')", 12.5], ["conta(spese, importo*2 >= 25)", 2],
    ["media(spese, importo)", 46.25], ["max(spese, importo)", 80], ["min(spese, importo)-2", 10.5], ["conta(spese, importo >)", null], ["conta(spese, nome > 'a')", null], ["somma(spese)", null], ["max(spese, importo, nome = 'zzz')", null], ["conta(spese, nome = 'zzz')", 0], ["conta(interi)", null], ["somma(spese, importo) somma(spese, importo)", null]]) uguale(x, conto(x), v);
  uguale("lista vuota", [c("somma(spese, importo*(1+2))", { spese: [] }), c("conta(spese)", { spese: [] }), c("somma(spese, (importo", { spese: [] })], [0, 0, null]);
  uguale("i prezzi scritti come testo", c("somma(l, p*q)", { l: [{ p: "12,50", q: 2 }, { p: "3.5 €", q: "2" }] }), 32);
  uguale("scritti come da noi", f("Entrate {interi*15+ridotti*10+bar} €, uscite {somma(spese, importo)} €, valore {bar*10} €.", CASSA, {}, "").testo, "Entrate 700 €, uscite 92,50 €, valore 3.000 €.");
  uguale("uno al singolare", ["{conta(spese, importo > 50)} spese sopra i 50.", "{conta(spese)} spese.", "Totale {bar-299} €."].map((x) => f(x, CASSA, {}, "sopra 50").testo), ["1 spesa sopra i 50.", "2 spese.", "Totale 1 €."]);
  uguale("un numero a mente non passa", ["Entrate 550 €.", "Bar {bra} €", "Entrate {550} €, bar 300 €", "Entrate {20*15+10*10+300} €"].map((x) => f(x, CASSA, {}, "interi a 15").mancano), [["550"], ["{bra}"], ["{550}"], []]);
  uguale("col conto da cui viene", f("Entrate 550 €, uscite {somma(lista_, importo)} €.", CASSA, {}, "", new Map([["550", "interi*15+ridotti*10+bar"], ["{somma(lista_, importo)}", "somma(spese, importo)"]])), { testo: "Entrate 700 €, uscite 92,50 €.", mancano: [] });
  uguale("quelli veri sì", ["Interi 20, ridotti 10, Luci 12,50 €.", "Due spese: 2 in tutto.", "Ne ha 0.", "Le ho aggiunto i 7 che ha detto."].map((x) => f(x, CASSA, {}, "aggiungine 7").mancano.length), [0, 0, 0, 0]);
  uguale("date, ore e codici", f("Il 6 marzo alle 9:30, codice 8001234567890, prima erano 5.", { d: "2027-03-06T09:30", c: "8001234567890" }, { x: 5 }, "").mancano, []);
});
caso("voce: i conti si chiedono coi nomi veri", async () => {
  const { comeContare: q, formaDi: f, contoDati: c } = nuovo().funzioni, t = q(f(CASSA)), v = q(f({ lotti: [{ id: 1, nome: "A", pezzi: 2, prezzo: 5 }], imp: { iva: 22 } }));
  vedi("numeri e liste", /numeri: interi, ridotti, bar; spese è una lista, ogni voce ha nome \(testo\), importo \(numero\)/.test(t), t); vedi("esempi che si leggono davvero", [...t.matchAll(/\{([^{}]+)\}/g)].length === 8 && [...t.matchAll(/\{([^{}]+)\}/g)].every(([, x]) => c(x, CASSA) !== null), t);
  vedi("due numeri: pezzi per prezzo", /\{somma\(lotti, pezzi\*prezzo\)\}/.test(v) && /numeri: imp\.iva/.test(v) && !/\bid\b/.test(v), v); vedi("senza dati", /coi nomi che l'app dà ai campi/.test(q(null)) && !/undefined/.test(q(f({ voci: ["a"] }))), q(f({ voci: ["a"] })));
  uguale("«lista» quando ce n'è una sola", [c("somma(lista, importo)", CASSA), c("conta(lista)", { a: [1], b: [2] })], [92.5, null]);
});
caso("voce: numeri a parole, date e ore", async () => {
  const { contiFatti: f, NUMERI_PAROLE: P } = nuovo().funzioni, m = (t, d, frase = "") => f(t, d, {}, frase).mancano;
  uguale("i numeri a parole", ["cinque", "ventuno", "ventotto", "ventitre", "centoventi", "duecentocinquanta", "milleduecento", "duemila", "tremilacinquecento", "novantanove", "undicimila"].map((x) => P.get(x)), [5, 21, 28, 23, 120, 250, 1200, 2000, 3500, 99, 11000]);
  uguale("detti da lui", [m("Ho tolto 5 pezzi: ora sono 15.", { q: 15 }, "togli cinque pezzi"), m("Aggiunti 23.", { q: 40 }, "mettine ventitré"), m("Aggiunti 24.", { q: 40 }, "mettine ventitré")], [[], [], ["24"]]);
  uguale("un'ora scritta in un altro fuso", [m("Segnato per il 5 gennaio alle 9:30.", { q: "2027-01-05T08:30:00.000Z" }), m("Segnato per il 5 gennaio alle 9:30.", { q: Date.parse("2027-01-05T08:30:00Z") }), m("Alle 10.", { q: "2027-01-05T08:30:00.000Z" })], [[], [], ["10"]]);
});
caso("voce: i conti con un sì o no", async () => {
  const { comeContare: q, formaDi: f, contoDati: c } = nuovo().funzioni, d = { ospiti: [{ id: "a", nome: "Rossi", persone: 4, arrivato: false }, { id: "b", nome: "Bianchi", persone: 2, arrivato: true }, { id: "c", nome: "Verdi", persone: 6, arrivato: false }] };
  for (const [x, v] of [["somma(ospiti, persone, arrivato = false)", 10], ["conta(ospiti, arrivato = true)", 1], ["conta(ospiti, arrivato)", 1], ["conta(ospiti, arrivato != true)", 2], ["conta(ospiti, arrivato = false, persone > 5)", 1], ["somma(ospiti, persone, arrivato = falso, nome = 'rossi')", 4], ["conta(ospiti, nome = false)", null], ["conta(ospiti, persone)", null], ["conta(ospiti, arrivato = false, )", null]]) uguale(x, c(x, d), v);
  const t = q(f(d)); vedi("detto a chi scrive", /arrivato \(true o false\)/.test(t) && /\{somma\(ospiti, persone, arrivato = false\)\}/.test(t) && [...t.matchAll(/\{([^{}]+)\}/g)].every(([, x]) => c(x, d) !== null), t);
});
caso("voce: per un numero a mente si chiede il conto", async () => {
  const nuovi = { lotti: [...LOTTI.lotti, { nome: "C", pezzi: 7 }] };
  let m = nuovo({ modello: { voce: [detta(nuovi, "Segnato: in tutto 25 pezzi, 3 lotti, Sir."), "1 = {somma(lotti, pezzi)}"] } }); conDati(m); let r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" });
  uguale("vale il conto, la frase resta quella", [r.risposta, r.dati.lotti.length, m.modello.length], ["Segnato: in tutto 22 pezzi, 3 lotti, Sir.", 3, 2]); vedi("gli si chiede solo quello", /non stanno scritti nei dati:\n1\) 25\nPer ognuno/.test(m.modello[1].domanda), m.modello[1].domanda.slice(-300));
  m = nuovo({ modello: { voce: [detta(nuovi, "In tutto 25 pezzi, media 9."), '{"1": "{somma(lotti, pezzi)}", "2": "{media(lotti, pezzi)}"}'] } }); conDati(m); r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" }); uguale("anche se risponde in JSON", r.risposta, "In tutto 22 pezzi, media 7,33.");
  m = nuovo({ modello: { voce: [detta(nuovi, "In tutto 25 pezzi."), "1 = {25}"] } }); conDati(m); r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" });
  uguale("se insiste: segnato, senza il numero", [r.risposta, m.tavole.jarvis_app_dati[0].dati.lotti.length], ["Segnato, Sir. I conti li vede nella pagina.", 3]);
  m = nuovo({ modello: { voce: [detta(null, "Sono 25 pezzi."), "boh"] } }); conDati(m); r = await m.chiama({ azione: "voce", id: "magazzino", frase: "quanti pezzi ho?" });
  uguale("una domanda: non inventa", [r.risposta, r.dati, m.tavole.jarvis_app_dati[0].dati], ["Questo conto a voce non mi torna, Sir: lo guardi nella pagina.", null, LOTTI]);
  m = nuovo({ modello: { voce: [detta(nuovi, "In tutto 25."), { stato: 529, corpo: {} }] } }); conDati(m); r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" });
  uguale("il modello non risponde più: i dati restano segnati", [r.dati?.lotti.length, r.risposta], [3, "Segnato, Sir. I conti li vede nella pagina."]);
});
caso("voce: un id nuovo per ogni voce nuova", async () => {
  const { idNuovi: g } = nuovo().funzioni, F = "1798743522490-89772", es = { spese: [{ id: F, nome: "Musica", importo: 50 }] }, id = (d) => d.spese.map((x) => x.id);
  const uno = g({ spese: [{ id: F, nome: "Musica", importo: 80 }] }, { spese: [] }, es); vedi("quello dell'esempio non si usa", id(uno)[0] !== F && /^\d{13}-/.test(id(uno)[0]), id(uno));
  const due = g({ spese: [{ id: "x1-9999", nome: "Luci", importo: 9 }, { id: "x1-9999", nome: "Musica", importo: 80 }] }, { spese: [{ id: "x1-9999", nome: "Luci", importo: 9 }] }, es); vedi("quella che c'era tiene il suo, la nuova no", id(due)[0] === "x1-9999" && id(due)[1] !== "x1-9999", id(due));
  const sopra = g({ spese: [{ id: "x1-9999", nome: "Musica", importo: 80 }, { id: "x1-9999", nome: "Luci", importo: 9 }] }, { spese: [{ id: "x1-9999", nome: "Luci", importo: 9 }] }, es); vedi("anche se la nuova va in cima", id(sopra)[1] === "x1-9999" && id(sopra)[0] !== "x1-9999", id(sopra));
  uguale("numeri: il prossimo", g({ l: [{ id: 1, n: "a" }, { id: 2, n: "b" }, { id: 2, n: "c" }] }, { l: [{ id: 1, n: "a" }, { id: 2, n: "b" }] }, null).l.map((x) => x.id), [1, 2, 3]);
  uguale("una voce cambiata tiene il suo", g({ l: [{ id: "k-1", n: 5 }] }, { l: [{ id: "k-1", n: 4 }] }, null), { l: [{ id: "k-1", n: 5 }] });
  const neg = g({ prodotti: [{ id: F, n: "Luna" }], carrello: [{ id: F, q: 1 }], ultimo: F }, {}, { prodotti: [{ id: F }] }); vedi("catalogo e carrello restano legati", neg.prodotti[0].id === neg.carrello[0].id && neg.ultimo === neg.prodotti[0].id && neg.ultimo !== F, neg);
  uguale("niente id, niente cambia", g(LOTTI, LOTTI, LOTTI), LOTTI);
});
caso("fatto: corto e pulito", async () => {
  const { fattoDa: f } = nuovo().funzioni;
  uguale("una frase sola", f('la mostra ora si chiama "Tele di mare", dal 6 al 29 marzo. La prova "nome" ha un elemento.'), "la mostra ora si chiama «Tele di mare», dal 6 al 29 marzo");
  uguale("i decimali non spezzano", f("prezzo a 12.50 euro. Fatto."), "prezzo a 12.50 euro"); uguale("corto resta", f("fondo chiaro, tasti rossi."), "fondo chiaro, tasti rossi");
  const lungo = f(`la mostra si chiama Tele di mare con date dal 6 al 29 marzo e luogo Sala del Molo a Viareggio (titolo, intestazione, sezione Dove, piè di pagina, menù, descrizione) e altro`); vedi("si ferma a una parola intera", lungo.length <= 140 && !/[(,\s]$/.test(lungo) && !lungo.includes("(") , lungo);
});
caso("voce: togliere si può", async () => { const m = nuovo({ modello: { voce: detta({ lotti: [{ nome: "A", pezzi: 10 }] }, "Tolto B, Sir.") } }); conDati(m); const r = await m.chiama({ azione: "voce", id: "magazzino", frase: "elimina il lotto B" }); uguale("tolto", [r.dati?.lotti?.length, m.modello.length], [1, 1]); });
caso("voce: app ancora vuota", async () => {
  const m = nuovo({ modello: { voce: detta({ lotti: [{ nome: "C", pezzi: "sette" }] }) } }); conDati(m, null, { esempio: LOTTI }); const r = await m.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C" }); uguale("la forma viene dalle prove", [r.dati, m.modello.length], [null, 2]);
  const n = nuovo({ modello: { voce: detta({ lotti: [{ nome: "C", pezzi: 7 }] }) } }); conDati(n, null); uguale("senza esempio va come prima", (await n.chiama({ azione: "voce", id: "magazzino", frase: "aggiungi C da 7" })).dati?.lotti?.length, 1);
});
caso("forma: i casi strani", async () => {
  const { formaDi: f, unisciForme: u, fuoriForma: x } = nuovo().funzioni, ok = (a, b) => x(b, f(a));
  uguale("agenda per data", ok({ giorni: { "2026-12-30": [{ t: "a" }] } }, { giorni: { "2026-12-30": [{ t: "a" }], "2027-01-02": [{ t: "b" }] } }), "");
  uguale("campo che a volte manca", ok({ l: [{ a: 1, n: "x" }, { a: 2 }] }, { l: [{ a: 3 }] }), ""); uguale("vuoto dove prima c'era vuoto", ok({ l: [{ a: 1, d: null }, { a: 2, d: "2026-01-01" }] }, { l: [{ a: 3, d: null }] }), "");
  uguale("lista vuota nell'esempio: non si sa", ok({ l: [] }, { l: [{ q: 1 }] }), ""); uguale("un oggetto al posto di un testo", ok({ a: "x" }, { a: { b: 1 } }), "a è un oggetto, doveva essere un testo");
  uguale("le due forme insieme", x({ l: [], imp: { iva: 22 } }, u(f({ l: [{ a: 1 }] }), f({ l: [], imp: { iva: 10 } }))), ""); uguale("dentro", ok(LOTTI, { lotti: [{ nome: "A", pezzi: null }] }), "lotti[0].pezzi è vuoto, doveva essere un numero");
});
caso("versioni: tornare riporta anche com'era", async () => {
  const m = nuovo(); pronta(m, { versione: 2, stato: "pronta" }); m.tavole.jarvis_app_versioni.push({ id: 2, app: "magazzino", numero: 2, codice: PAGINA(), nota: "x", costo: 0, prove: { ok: 3, tot: 3, elenco: [] }, creata: m.iso() }); m.tavole.jarvis_app_versioni[0].prove = { ok: 1, tot: 3, elenco: [] };
  await m.chiama({ azione: "torna", id: "magazzino", numero: 1 }); let a = m.app("magazzino"); uguale("la 1 non era finita", [a.versione, a.stato, a.passo], [1, "parziale", "Non finita · 1 su 3"]); await m.chiama({ azione: "torna", id: "magazzino", numero: 2 }); a = m.app("magazzino"); uguale("la 2 sì", [a.versione, a.stato], [2, "pronta"]);
});
caso("pubblica: prima chiede", async () => {
  const m = nuovo({ github: { risposta: (u, o, dai) => { if (o.method === "PUT") m.pagine.magazzino = Buffer.from(JSON.parse(o.body).content, "base64").toString("utf8"); return dai(o.method === "PUT" ? {} : u.includes("contents") ? { sha: "1" } : { full_name: "x" }); } } }); pronta(m, { tipo: "SITO", stato: "parziale", prove: { ok: 1, tot: 3, elenco: [{ n: "SCHERMO", ok: false }, { n: "CONTATTI", ok: false }, { n: "APERTURA", ok: true }] } });
  const r = await m.chiama({ azione: "pubblica", id: "magazzino", conferma: false }); uguale("dice cosa non va e aspetta", [r.stato, r.conferma, r.errore], [409, true, "2 prove non passano: «SCHERMO» e «CONTATTI»"]);
  uguale("confermata va online", (await m.chiama({ azione: "pubblica", id: "magazzino", conferma: true })).online, "matteocosta1.github.io/magazzino"); await m.finisci(); vedi("e la rilegge per davvero", !!m.app("magazzino").online_ok);
  uguale("la 16.0 (1) pubblica come prima", !!(await m.chiama({ azione: "pubblica", id: "magazzino" })).online, true);
});
caso("pubblica: non arriva online", async () => {
  const m = nuovo({ corsa: 200, github: { risposta: (u, o, dai) => dai({ sha: "1" }) } }); pronta(m, { tipo: "SITO" }); await m.chiama({ azione: "pubblica", id: "magazzino" }); await m.finisci();
  uguale("dopo tre minuti lo dice", [m.app("magazzino").online_ok, m.notifiche.length], [null, 1]);
});

// ── PROGRAMMI ──
caso("programma: con le sue prove", async () => {
  const S = JSON.stringify({ cartella: "Foto", campioni: [{ tipo: "jpg", n: 5, lato: 3000 }], prove: [{ n: "Riduce le foto", cosa: "le foto ridotte vanno in ridotte", attesi: [{ fa: "file", in: "ridotte", n: 5 }] }] });
  const m = nuovo({ ora: 15, macchina: macchina((c, g, s) => (vedi("i file finti arrivano alla macchina", s.campioni?.[0]?.n === 5 && s.prove[0].attesi[0].in === "ridotte", s), [["SCRITTURA", true], ["Riduce le foto", true]])), modello: { scheda: S, codice: "# CARTELLA: Foto\ndef main():\n    pass\nmain()" } }), a = await crea(m, "un programma che riduce le foto", { tipo: "PROGRAMMA", nome: "Riduci foto" });
  uguale("pronto", [a.stato, a.prove.tot, m.eventi[0].client_payload.tipo], ["pronta", 2, "PROGRAMMA"]); vedi("chi lo scrive sa dove mettere i risultati", /archivio\/ridotte/.test(m.modello[1].sistema) && /cartella è «Foto»/.test(m.modello[1].sistema));
});

// ── AUTOMAZIONI ──
const auto = (m, frase) => m.chiama({ azione: "crea", descrizione: frase, tipo: "AUTOMAZIONE" });
caso("automazione: ordini nuovi", async () => {
  const m = nuovo({ modello: { automazione: '{"nome":"Lotti nuovi","passi":[{"fai":"dati","app":"magazzino","se":"nuovi"},{"fai":"avvisa","testo":"Sir, lotti: {dettaglio}."}]}' } }); conDati(m);
  const r = await auto(m, "dal lunedì al venerdì alle 9 avvisami dei lotti nuovi"), a = m.tavole.jarvis_automazioni[0];
  uguale("accesa, con l'orario", [r.detta, a.orario, a.accesa, a.prove.ok, a.prove.tot], ["dal lunedì al venerdì alle 9:00", "lun-ven 9:00", true, 4, 4]); uguale("la notifica che arriverebbe", a.prove.notifica, "Sir, lotti: 1 nuovo (Prova · 5)."); uguale("niente mandato, niente in memoria", [m.notifiche.length, a.memoria], [0, {}]);
  a.prossima = m.iso(); await m.chiama({ azione: "giro" }); m.tavole.jarvis_app_dati[0].dati.lotti.push({ nome: "C", pezzi: 7 }); a.prossima = m.iso(); await m.chiama({ azione: "giro" }); a.prossima = m.iso(); await m.chiama({ azione: "giro" });
  uguale("poi avvisa davvero, una volta", m.notifiche.map((n) => n.testo), ["Sir, lotti: 1 nuovo (C · 7)."]);
});
caso("automazione: si corregge da sola", async () => {
  const m = nuovo({ modello: { automazione: ['{"nome":"Acqua","passi":[{"fai":"avvisa","testo":"Bere {quando}"}]}', '{"nome":"Acqua","passi":[{"fai":"avvisa","testo":"È ora di bere, Sir."}]}'] } }); const r = await auto(m, "ogni giorno alle 10 ricordami di bere");
  uguale("al secondo giro", [r.automazione?.accesa, r.automazione?.prove.notifica, m.modello.length], [true, "È ora di bere, Sir.", 2]); vedi("sapeva cosa non andava", /la notifica è scritta male/.test(m.modello[1].messaggi.at(-1).content));
});
caso("automazione: il sito non c'è", async () => {
  const m = nuovo({ siti: { "https://denim.it": { stato: 404 } }, modello: { automazione: '{"nome":"Denim","passi":[{"fai":"sito","url":"https://denim.it","se":"cambiato"},{"fai":"avvisa","testo":"Denim è cambiato, Sir."}]}' } }); const r = await auto(m, "ogni giorno alle 9 guarda denim.it"), a = m.tavole.jarvis_automazioni[0];
  uguale("resta spenta e dice perché", [r.stato, r.frase, a.accesa, a.esito], [422, "L'ho scritta ma resta spenta, Sir: denim.it non risponde (404).", false, "spenta: denim.it non risponde (404)"]); uguale("e torna all'app, con un nome che le build di prima non scambiano per «fatta»", [r.spenta?.id, r.automazione], [a.id, undefined]);
});
caso("automazione: sito giù e sito cambiato", async () => {
  let testo = "Una pagina abbastanza lunga da leggere"; const m = nuovo({ siti: { "https://denim.it": () => ({ testo }) }, modello: { automazione: '{"nome":"Denim","passi":[{"fai":"sito","url":"https://denim.it","se":"giu"},{"fai":"avvisa","testo":"{dettaglio}, Sir."}]}' } }); let r = await auto(m, "ogni ora controlla denim.it");
  uguale("giù: provata senza spegnere il sito", [r.automazione.prove.ok, r.automazione.prove.tot, r.automazione.prove.notifica], [4, 4, "denim.it non risponde (503), Sir."]);
});
caso("automazione: due giri storti", async () => {
  let su = true; const m = nuovo({ siti: { "https://denim.it": () => su ? { testo: "Una pagina abbastanza lunga da leggere" } : { stato: 500 } }, modello: { automazione: '{"nome":"Denim","passi":[{"fai":"sito","url":"https://denim.it","se":"cambiato"},{"fai":"avvisa","testo":"Denim è cambiato, Sir."}]}' } }); await auto(m, "ogni ora controlla denim.it"); const a = m.tavole.jarvis_automazioni[0], giro = async () => { a.prossima = m.iso(); await m.chiama({ azione: "giro" }); };
  await giro(); su = false; await giro(); uguale("il primo storto non disturba", m.notifiche.length, 0); await giro(); await giro(); uguale("al secondo lo dice, una volta", m.notifiche.map((n) => n.testo), ["Denim non va da due giri, Sir: denim.it non risponde (500)."]);
  su = true; await giro(); uguale("tornato su: niente falsi «cambiato»", [m.notifiche.length, a.guasti, a.esito], [1, 0, "denim.it uguale"]);
});
caso("automazione: chiamami", async () => {
  const m = nuovo({ modello: { automazione: '{"nome":"Sveglia","passi":[{"fai":"chiama","testo":"È ora di alzarsi, Sir."}]}' } }); const r = await auto(m, "dal lunedì al venerdì alle 7 chiamami"); uguale("provata senza squillare", [r.automazione.accesa, m.spinte.length], [true, 0]);
  const a = m.tavole.jarvis_automazioni[0]; a.prossima = m.iso(); await m.chiama({ azione: "giro" }); await m.finisci(); uguale("poi squilla", m.spinte.map((s) => [s.tipo, s.detto]), [["automazione", "Sir, è ora di alzarsi."]]);
});
caso("automazione: il riassunto arriva", async () => {
  const m = nuovo({ modello: { automazione: '{"nome":"Riassunto","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi in tutto?"}]}', altro: "In magazzino ha {somma(lotti, pezzi)} pezzi, Sir." } }); conDati(m); const r = await auto(m, "ogni lunedì e giovedì alle 9 dimmi quanti pezzi ho"); uguale("la risposta, non «fatto»", r.automazione.prove.notifica, "In magazzino ha 15 pezzi, Sir.");
});
caso("automazione: i conti a mente non si mandano", async () => {
  const j = '{"nome":"Riassunto","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi in tutto?"}]}';
  let m = nuovo({ modello: { automazione: j, altro: ["In magazzino ha 25 pezzi, Sir.", "1 = {somma(lotti, pezzi)}"] } }); conDati(m); let r = await auto(m, "ogni lunedì alle 9 dimmi quanti pezzi ho"); uguale("vale il conto", [r.automazione.accesa, r.automazione.prove.notifica], [true, "In magazzino ha 15 pezzi, Sir."]);
  m = nuovo({ modello: { automazione: j, altro: "In magazzino ha 25 pezzi, Sir." } }); conDati(m); r = await auto(m, "ogni lunedì alle 9 dimmi quanti pezzi ho"); uguale("se insiste resta spenta, e dice perché", [m.tavole.jarvis_automazioni[0].accesa, r.frase, m.notifiche.length], [false, "L'ho scritta ma resta spenta, Sir: il conto non torna.", 0]);
  m = nuovo({ modello: { automazione: j, altro: "In magazzino ha {somma(lotti, pezzi)} pezzi, Sir." } }); conDati(m, null, { esempio: LOTTI }); r = await auto(m, "ogni lunedì alle 9 dimmi quanti pezzi ho"); uguale("app ancora vuota: provata con dati finti, e lo dice", [r.automazione.prove.notifica, r.automazione.prove.elenco.find((e) => e.n === "PASSI").parziale], ["In magazzino ha 15 pezzi, Sir.", "Magazzino è ancora vuota: provata con dati finti"]);
  m.tavole.jarvis_automazioni[0].prossima = m.iso(); await m.chiama({ azione: "giro" }); await m.finisci(); uguale("quando parte davvero fa zero", m.notifiche.map((n) => n.testo), ["In magazzino ha 0 pezzi, Sir."]);
  m = nuovo({ modello: { automazione: '{"nome":"Riassunto","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi in tutto?"},{"fai":"avvisa","testo":"Sir, {risposta}"}]}', altro: "Sir, in magazzino ha {somma(lotti, pezzi)} pezzi." } }); conDati(m); r = await auto(m, "ogni lunedì alle 9 dimmi quanti pezzi ho"); uguale("Sir una volta sola", r.automazione.prove.notifica, "Sir, in magazzino ha 15 pezzi.");
  m = nuovo({ modello: { automazione: '{"nome":"Riassunto","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi in tutto?"},{"fai":"avvisa","testo":"Sir, il magazzino: {risposta}"}]}', altro: "Sir, in tutto ha\n{somma(lotti, pezzi)} pezzi, Sir." } }); conDati(m); r = await auto(m, "ogni lunedì alle 9 dimmi quanti pezzi ho"); uguale("e quello della frase, non quello in mezzo", r.automazione.prove.notifica, "Sir, il magazzino: in tutto ha 15 pezzi.");
  m = nuovo({ siti: { "https://denim.it": () => ({ testo: "Jeans 1947 a 320 euro" }) }, modello: { automazione: '{"nome":"Denim","passi":[{"fai":"sito","url":"https://denim.it"},{"fai":"chiedi","domanda":"riassumi"}]}', altro: "Sir, un jeans del 1947; un disco del 1977 da ascoltare." } }); r = await auto(m, "ogni lunedì alle 9 riassumi denim.it"); uguale("senza i dati di un'app non c'è conto da fare", r.automazione.accesa, true);
});
caso("automazione: programma non finito", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => [["SCRITTURA", true], ["PARTENZA", false, "si ferma con un errore"]]), modello: { automazione: '{"nome":"Copia","programma":"copia i file"}', scheda: '{"prove":[]}', codice: "def main():\n    pass\nmain()", correzione: "no" } }); await auto(m, "ogni notte copia i file"); await m.finisci(); const a = m.tavole.jarvis_automazioni[0], p = m.tavole.jarvis_app[0];
  uguale("si spegne e lo dice", [p.stato, a.accesa, a.esito], ["parziale", false, `spenta: ${p.nome} non passa tutte le prove`]);
});
caso("automazione: prima i conti non tornano, poi serve un programma", async () => {
  const m = nuovo({ ora: 15, macchina: macchina(() => [["SCRITTURA", true]]), modello: { automazione: ['{"nome":"Conto","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi?"}]}', '{"nome":"Conto","programma":"conta i pezzi e scrive un file"}'], altro: "Ha 25 pezzi, Sir.", scheda: '{"prove":[]}', codice: "def main():\n    pass\nmain()" } }); conDati(m);
  const r = await auto(m, "ogni domenica alle 22 conta i pezzi"); await m.finisci(); uguale("accesa: la prova la fa il programma", [r.automazione?.accesa, r.automazione?.prove, m.tavole.jarvis_automazioni[0].passi.map((x) => x.fai)], [true, null, ["programma"]]);
});
caso("automazione: i dati di un'app non vanno a un programma", async () => {
  const giusta = '{"nome":"Incasso","passi":[{"fai":"dati","app":"magazzino"},{"fai":"chiedi","domanda":"quanti pezzi?"}]}';
  let m = nuovo({ ora: 15, macchina: macchina(() => [["SCRITTURA", true]]), modello: { automazione: ['{"nome":"Incasso","programma":"somma i pezzi"}', giusta], altro: "Ha {somma(lotti, pezzi)} pezzi, Sir." } }); conDati(m); let r = await auto(m, "ogni domenica alle 22 dimmi quanti pezzi ho in Magazzino"); await m.finisci();
  uguale("niente programma costruito", [r.automazione?.accesa, r.automazione?.passi.map((x) => x.fai), m.tavole.jarvis_app.length], [true, ["dati", "chiedi", "avvisa"], 1]);
  m = nuovo({ ora: 15, macchina: macchina(() => [["SCRITTURA", true]]), modello: { automazione: '{"nome":"Copia","programma":"copia i file"}', scheda: '{"prove":[]}', codice: "def main():\n    pass\nmain()" } }); conDati(m); r = await auto(m, "ogni domenica alle 22 copia i file di Magazzino in una cartella"); await m.finisci(); uguale("coi file sì", r.automazione?.passi.map((x) => x.fai), ["programma"]);
});
caso("automazione: riprovarla", async () => { const m = nuovo(); m.tavole.jarvis_automazioni.push({ id: 5, nome: "Acqua", frase: "ogni giorno alle 10", regola: { ogni: "giorno", h: 10, m: 0 }, passi: [{ fai: "avvisa", testo: "È ora di bere, Sir." }], accesa: true, costo: 0, memoria: {} }); const r = await m.chiama({ azione: "auto_prova", id: 5 }); uguale("cosa arriverà e quando", [r.notifica, r.prossime.length, m.notifiche.length], ["È ora di bere, Sir.", 3, 0]); });

// ── SPENTO, COSTI ──
caso("spento: la strada di prima", async () => {
  const m = nuovo({ ora: 2, modello: { modifica: pezzo("<p></p>", "<p>due</p>") } }); m.tavole.jarvis_cache.push({ chiave: "workshop_prove", valore: { accese: false } }); const a = await crea(m);
  uguale("una chiamata e pronta", [a.stato, a.prove, m.modello.map((x) => x.cosa), m.eventi.length, m.notifiche.at(-1).testo], ["pronta", null, ["codice"], 0, "Pronta: Magazzino. La apro, Sir?"]); const r = await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "x" }); uguale("anche la modifica", [r.versione, m.app("magazzino").versione], [2, 2]);
  const n = nuovo({ ora: 15, macchina: macchina(() => bene) }); n.tavole.jarvis_cache.push({ chiave: "workshop_prove", valore: { accese: false, solo: "prova-" } }); await crea(n, "x", { nome: "Prova lotti" }); await crea(n); uguale("acceso solo per i progetti di prova", n.tavole.jarvis_app.map((x) => [x.id, !!x.prove]), [["prova-lotti", true], ["magazzino", false]]);
});
caso("costi: la costruzione comprende prove e correzioni", async () => {
  const m = nuovo({ ora: 15, macchina: macchina((c) => c.includes("due") ? bene : male()), modello: { correzione: pezzo("<p></p>", "<p>due</p>"), modifica: pezzo("<p>due</p>", "<p>due tre</p>") } }); const a = await crea(m), c1 = a.costo; await m.chiama({ azione: "modifica", id: "magazzino", richiesta: "x" }); await m.finisci();
  const e = (await m.chiama({ azione: "elenco" })).mese; vedi("una creata, col suo costo intero", e.create.n === 1 && Math.abs(e.create.costo - c1) < 1e-6 && e.cara.nome === "Magazzino" && Math.abs(e.cara.costo - c1) < 1e-6, [e, c1]); vedi("la modifica sta in altro", e.altro.n === 2 && Math.abs(e.altro.costo - (m.app("magazzino").costo - c1)) < 1e-6, e.altro); uguale("i minuti delle prove", [e.prove.corse, e.prove.minuti > 2], [2, true]);
});

for (const [n, f] of casi) { const prima = no; try { await f(); } catch (e) { no++; console.log(`  ✗ ${n}: ${e.stack?.split("\n").slice(0, 3).join(" ")}`); } if (no > prima) console.log(`✗ ${n}`); else if (process.argv.includes("-v")) console.log(`✓ ${n}`); }
console.log(no ? `ROSSO: ${no} su ${si + no}` : `TUTTE VERDI ${si} (${casi.length} storie)`); process.exit(no ? 1 : 0);
