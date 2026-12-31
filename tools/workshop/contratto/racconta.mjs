// IL SERVER VERO (jarvis-app, su un Supabase finto) racconta una giornata di Workshop: ogni risposta che l'app leggerebbe finisce in un file,
// una per riga. Contratto.swift la legge col codice vero dell'app e dice cosa comparirebbe a schermo. Gratis, senza rete.
//   node --no-warnings tools/workshop/contratto/racconta.mjs FILE
import { writeFileSync } from "node:fs";
import { mondo } from "../../../supabase/prove/mondo-finto.mjs";

const PAGINA = (x = "") => `<!doctype html><html><head></head><body><b data-prova="totale">0</b>\n<p>${x}</p>\n<script>var D={};</script></body></html>`;
const SCHEDA = JSON.stringify({ campi: ["nome", "pezzi"], tasti: ["aggiungi"], numeri: ["totale"], prove: [{ n: "Somma due lotti", cosa: "TOTALE è la somma", valori: { p: { v: 10, da: 2, a: 40 } }, passi: [{ fa: "scrivi", in: "nome", v: "Lotto A" }, { fa: "scrivi", in: "pezzi", v: "$p" }, { fa: "tocca", su: "aggiungi" }, { fa: "numero", in: "totale", v: "$p" }] }] });
const pezzo = (da, a, fatto = "sistemato il totale") => `FATTO: ${fatto}\n<<<<<<< TROVA\n${da}\n=======\n${a}\n>>>>>>> FINE`;
const bene = [["APERTURA", true], ["SCHERMO", true], ["Somma due lotti", true]], male = [["APERTURA", true], ["SCHERMO", false, "il menu esce dallo schermo a destra"], ["Somma due lotti", false, "dopo AGGIUNGI TOTALE dice 10 invece di 20"]];
const macchina = (voti) => async (p, m) => {
  const di = async (azione, altro = {}) => (await m.manda(new Request("http://finto/", { method: "POST", body: JSON.stringify({ azione, corsa: p.corsa, token: p.token, ...altro }) }))).json();
  await m.aspetta(9000); let r = await di("prova_inizio"), visto = -1;
  while (!r.fine && !r.errore) { r = await di("prova_prossima", { visto }); if (r.fine || r.errore) break; if (!r.codice) continue; await m.aspetta(7000); visto = r.giro;
    r = await di("prova_esito", { giro: r.giro, esito: { elenco: voti(r.codice).map(([n, ok, detto]) => ({ n, ok, ...(ok ? {} : { detto, tecnico: "x" }) })), ok: 0, tot: 0, ms: 6000, dati: { lotti: [{ nome: "Lotto A", pezzi: 10 }] } } }); } };
const fuori = [], scrivi = (scena, azione, risposta) => fuori.push(JSON.stringify({ scena, azione, risposta }));

async function lavoro(m, scena, id, avvia) {                                          // un lavoro intero, riletto come fa l'app ogni secondo e mezzo
  scrivi(scena, "avvio", (await avvia()).corpo); let ultimo = "";
  for (let k = 0; k < 400; k++) {
    const e = (await m.chiama({ azione: "elenco" })).corpo, s = (await m.chiama({ azione: "stato", id })).corpo, q = JSON.stringify([e.app.map((a) => [a.id, a.stato, a.fase, a.passo, a.prove?.ok, a.lavora?.fase, a.lavora?.passo, a.lavora?.prove?.ok]), s.esito?.corsa]);
    if (q !== ultimo) { scrivi(scena, "elenco", e); scrivi(scena, "stato", s); ultimo = q; }
    const a = m.app(id); if (!a || (a.stato !== "costruzione" && !a.lavora)) break; await m.aspetta(1500); }
  await m.finisci(); scrivi(scena, "stato", (await m.chiama({ azione: "stato", id })).corpo); scrivi(scena, "leggi", (await m.chiama({ azione: "leggi", id })).corpo); scrivi(scena, "versioni", (await m.chiama({ azione: "versioni", id })).corpo); scrivi(scena, "elenco", (await m.chiama({ azione: "elenco" })).corpo); }
const mondoCon = (voti, modello = {}, altro = {}) => { const m = mondo({ corsa: 60, macchina: voti && macchina(voti), modello: (cosa, x) => { const r = modello[cosa]; if (typeof r === "function") return r(x); if (r) return r;
  return { ms: 2500, testo: { scheda: SCHEDA, "scheda+": SCHEDA, codice: PAGINA("uno"), modifica: pezzo("<p>uno</p>", "<p>due</p>", "fondo chiaro"), correzione: pezzo("<p>uno</p>", "<p>due</p>"), automazione: "{}", voce: "{}", idee: "[]" }[cosa] ?? "" }; }, ...altro });
  const c = m.chiama; m.chiama = async (x) => { const r = await c(x); return "corpo" in r ? r : { corpo: r }; }; return m; };
const nuovo = { azione: "crea", descrizione: "un'app per i lotti in magazzino", tipo: "APP", nome: "Magazzino" };

{ const m = mondoCon((c) => c.includes("due") ? bene : male, { modifica: pezzo("<p>due</p>", "<p>due, chiaro</p>", "fondo chiaro") }); await lavoro(m, "nasce con una correzione", "magazzino", () => m.chiama(nuovo));
  await lavoro(m, "PROVA", "magazzino", () => m.chiama({ azione: "prova", id: "magazzino" }));
  await lavoro(m, "MODIFICA", "magazzino", () => m.chiama({ azione: "modifica", id: "magazzino", richiesta: "fondo chiaro", subito: true })); }
{ const m = mondoCon(() => male); await lavoro(m, "non ci riesce", "magazzino", () => m.chiama(nuovo)); await lavoro(m, "CORREGGI non basta", "magazzino", () => m.chiama({ azione: "correggi", id: "magazzino" })); }
{ const m = mondoCon(null, {}, { github: { stato: 403 } }); await lavoro(m, "GitHub fermo", "magazzino", () => m.chiama(nuovo)); }
{ const m = mondoCon((c) => c.includes("due") ? male : bene); await lavoro(m, "nasce giusta", "magazzino", () => m.chiama(nuovo)); await lavoro(m, "MODIFICA che rompe", "magazzino", () => m.chiama({ azione: "modifica", id: "magazzino", richiesta: "testi giganti", subito: true })); }
{ const m = mondoCon(() => bene); m.tavole.jarvis_app.push({ id: "vecchia", nome: "Vecchia", tipo: "SITO", descrizione: "x", stato: "pronta", pct: 100, passo: "Pronta", versione: 1, online: null, dove: "GitHub", lingua: "HTML", costo: 0.08, creata: m.iso(), aggiornata: m.iso(), pubblicata: null, fase: null, scheda: null, prove: null, lavora: null, inizio: null, online_ok: null, isola: null, esempio: null, avvisa_alle: null });
  scrivi("fatta prima del laboratorio", "elenco", (await m.chiama({ azione: "elenco" })).corpo);
  scrivi("STANOTTE", "avvio", (await m.chiama({ ...nuovo, nome: "Gestionale", stanotte: true })).corpo); scrivi("STANOTTE", "elenco", (await m.chiama({ azione: "elenco" })).corpo); }
writeFileSync(process.argv[2], fuori.join("\n") + "\n"); console.log(fuori.length, "risposte del server"); process.exit(0);
