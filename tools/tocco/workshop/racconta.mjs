// IL WORKSHOP PER IL ROBOT (30 dic 2026): il server vero (jarvis-app su un Supabase finto) vive qualche lavoro intero, coi tempi, e ogni risposta
// finisce in «Untitled Project/RaccontoWorkshop.swift». Sull'iPhone virtuale ProveWorkshop.swift le ridà all'app, coi tempi veri, al posto della rete.
//   node --no-warnings tools/tocco/workshop/racconta.mjs
import { writeFileSync, readFileSync } from "node:fs";
import { mondo } from "../../../supabase/prove/mondo-finto.mjs";

const pagina = (stile = "") => `<!doctype html>
<html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Magazzino</title>
<style>*{box-sizing:border-box}body{margin:0;padding:18px;background:#0b1418;color:#e8f6fa;font:16px -apple-system,system-ui}h1{font-size:22px;margin:0 0 14px}input,button{width:100%;min-height:46px;border-radius:10px;border:1px solid #23424d;background:#10222a;color:inherit;font:inherit;padding:0 12px;margin-bottom:8px}button{background:#1fb6d9;color:#04212a;font-weight:700;border:0}.riga{display:flex;gap:10px;align-items:center;padding:11px 0;border-bottom:1px solid #18323b}.riga b{flex:1}.riga button{width:74px;min-height:36px;margin:0;background:#1b3640;color:#e8f6fa}#totale{font-size:30px;font-weight:800;margin:14px 0 0}${stile}</style></head>
<body><h1>Magazzino</h1><input id="nome" data-prova="nome" placeholder="Lotto"><input id="pezzi" data-prova="pezzi" inputmode="numeric" placeholder="Pezzi"><input id="prezzo" data-prova="prezzo" inputmode="decimal" placeholder="Prezzo al pezzo">
<button data-prova="aggiungi" onclick="aggiungi()">AGGIUNGI</button><div id="lista" data-prova="righe"></div><div id="totale" data-prova="totale">0 €</div>
<script>var D=window.JARVIS_DATI||{};D.lotti=D.lotti||[];function salva(){parent.postMessage({app:window.JARVIS_APP,dati:D},"*")}
function vedi(){var t=0;document.getElementById("lista").innerHTML=D.lotti.map(function(l,i){t+=l.pezzi*l.prezzo;return '<div class="riga" data-prova="riga"><b>'+l.nome+'</b><span>'+l.pezzi+' × '+l.prezzo+' €</span><button onclick="togli('+i+')">TOGLI</button></div>'}).join("");document.getElementById("totale").textContent=t.toLocaleString("it-IT")+" €"}
function aggiungi(){var n=document.getElementById("nome"),p=document.getElementById("pezzi"),e=document.getElementById("prezzo");if(!n.value)return;D.lotti.push({nome:n.value,pezzi:+p.value||0,prezzo:+(e.value||"0").replace(",",".")||0});n.value=p.value=e.value="";salva();vedi()}
function togli(i){D.lotti.splice(i,1);salva();vedi()}vedi()<\/script></body></html>`;
const LOTTI = { lotti: [{ nome: "Lotto A", pezzi: 10, prezzo: 5 }, { nome: "Lotto B", pezzi: 4, prezzo: 12.5 }, { nome: "Stampanti", pezzi: 22, prezzo: 31 }] };
const SCHEDA = JSON.stringify({ campi: ["nome", "pezzi", "prezzo"], tasti: ["aggiungi"], numeri: ["totale"], liste: ["righe"], prove: [{ n: "Somma due lotti", cosa: "TOTALE è la somma", valori: { p: { v: 10, da: 2, a: 40 } }, passi: [{ fa: "scrivi", in: "nome", v: "Lotto A" }, { fa: "scrivi", in: "pezzi", v: "$p" }, { fa: "tocca", su: "aggiungi" }, { fa: "numero", in: "totale", v: "$p" }] }] });
const pezzo = (da, a, fatto) => `FATTO: ${fatto}\n<<<<<<< TROVA\n${da}\n=======\n${a}\n>>>>>>> FINE`;
const NOMI = ["APERTURA", "SCHERMO", "TOCCO", "RETE", "CONTATTI", "MEMORIA", "PESO", "Aggiunge un lotto", "Somma due lotti", "Toglie un lotto", "Lotto senza prezzo"];
const voti = (no = {}) => NOMI.map((n) => [n, !(n in no), no[n]]);
const macchina = (dice) => async (p, m) => {
  const di = async (azione, altro = {}) => (await m.manda(new Request("http://finto/", { method: "POST", body: JSON.stringify({ azione, corsa: p.corsa, token: p.token, ...altro }) }))).json();
  await m.aspetta(5000); let r = await di("prova_inizio"), visto = -1;
  while (!r.fine && !r.errore) { r = await di("prova_prossima", { visto }); if (r.fine || r.errore) break; if (!r.codice) continue; await m.aspetta(6000); visto = r.giro;
    r = await di("prova_esito", { giro: r.giro, esito: { elenco: dice(r.codice).map(([n, ok, detto]) => ({ n, ok, ...(ok ? {} : { detto, tecnico: "x" }) })), ok: 0, tot: 0, ms: 6000, dati: LOTTI, manca: r.manca } }); } };
const righe = []; let mondoOra = null;
const metti = (scena, azione, t, risposta) => righe.push(JSON.stringify({ scena, azione, t: Math.round(t), ora: Math.round(mondoOra.adesso()), risposta }));

async function lavoro(m, scena, id, avvia) {
  const t0 = m.adesso(); metti(scena, "avvio", 0, await avvia()); let ultimo = "";
  for (let k = 0; k < 900; k++) {
    const e = await m.chiama({ azione: "elenco" }), s = await m.chiama({ azione: "stato", id }), q = JSON.stringify([e.app.map((a) => [a.id, a.stato, a.fase, a.passo, a.prove?.ok, a.lavora?.fase, a.lavora?.passo, a.lavora?.prove?.ok]), s.esito?.corsa]);
    if (q !== ultimo) { const t = m.adesso() - t0; metti(scena, "elenco", t, e); metti(scena, "stato", t, s); ultimo = q; }
    const a = m.app(id); if (!a || (a.stato !== "costruzione" && !a.lavora)) break; await m.aspetta(400); }
  await m.finisci(); const t = m.adesso() - t0;
  for (const az of ["elenco", "stato", "leggi", "versioni"]) metti(scena, az, t, await m.chiama(az === "elenco" ? { azione: az } : { azione: az, id })); }
const mondoCon = (dice, modello = {}, altro = {}) => mondoOra = mondo({ corsa: 40, macchina: dice && macchina(dice), modello: (cosa, x) => { const r = modello[cosa]; return { ms: cosa === "codice" ? 9000 : 4000, testo: typeof r === "function" ? r(x) : r ?? { scheda: SCHEDA, "scheda+": SCHEDA, codice: pagina() }[cosa] ?? "{}" }; }, ...altro });
const nuovo = (nome, tipo, descrizione) => ({ azione: "crea", descrizione, tipo, nome });
const somma = { "Somma due lotti": "dopo AGGIUNGI il totale dice 50 invece di 70" }, menu = { SCHERMO: "sul telefono «Contatti» esce dallo schermo", TOCCO: "«Contatti» non si tocca: è fuori dallo schermo" };

{ // MAGAZZINO: nasce con una correzione, si riprova, si modifica bene, una modifica rompe
  const m = mondoCon((c) => c.includes("GIGANTI") ? voti(menu) : c.includes("/*ok*/") ? voti() : voti(somma), { correzione: pezzo("*{box-sizing:border-box}", "/*ok*/*{box-sizing:border-box}", "il totale somma tutti i lotti"),
    modifica: (x) => x.n === 1 ? pezzo("body{margin:0;padding:18px;background:#0b1418;color:#e8f6fa;", "body{margin:0;padding:18px;background:#f4f7f8;color:#0b1418;", "fondo chiaro") : pezzo("h1{font-size:22px;", "h1{/*GIGANTI*/font-size:90px;", "titolo gigante") });
  await lavoro(m, "crea", "magazzino", () => m.chiama(nuovo("Magazzino", "APP", "un'app per i lotti in magazzino, con pezzi, prezzo e il totale in euro")));
  m.tavole.jarvis_app_dati.push({ app: "magazzino", dati: LOTTI, aggiornata: m.iso() });
  await lavoro(m, "prova", "magazzino", () => m.chiama({ azione: "prova", id: "magazzino" }));
  await lavoro(m, "modifica", "magazzino", () => m.chiama({ azione: "modifica", id: "magazzino", richiesta: "fondo chiaro", subito: true }));
  await lavoro(m, "rompe", "magazzino", () => m.chiama({ azione: "modifica", id: "magazzino", richiesta: "titolo gigante", subito: true })); }
{ // LISTINO: non ci riesce, e CORREGGI non basta
  const m = mondoCon(() => voti({ ...menu, ...somma }), { correzione: (x) => pezzo("*{box-sizing", `/*${x.n}*/*{box-sizing`, "sposto il menu") });
  await lavoro(m, "nonfinita", "listino", () => m.chiama(nuovo("Listino", "SITO", "un sito col listino delle serigrafie"))); await lavoro(m, "correggi", "listino", () => m.chiama({ azione: "correggi", id: "listino" })); }
{ // VETRINA: GitHub fermo, poi PROVA
  const github = { stato: 403 }, m = mondoCon(() => voti(), { codice: `<!-- MANCA: mail, orari -->\n${pagina()}` }, { github }); await lavoro(m, "daprovare", "vetrina", () => m.chiama(nuovo("Vetrina", "SITO", "una vetrina per le tele"))); delete github.stato;
  await lavoro(m, "provadopo", "vetrina", () => m.chiama({ azione: "prova", id: "vetrina" })); }
{ // quello che c'è già: una di stanotte, una fatta prima del laboratorio
  const m = mondoCon(() => voti(), { automazione: (x) => /denim/i.test(x.domanda) ? '{"nome":"Denim","passi":[{"fai":"sito","url":"https://denim.it","se":"cambiato"},{"fai":"avvisa","testo":"Denim è cambiato, Sir."}]}' : '{"nome":"Acqua","passi":[{"fai":"avvisa","testo":"È ora di bere, Sir."}]}' }, { siti: { "https://denim.it": { stato: 404 } } });
  for (const f of ["ogni giorno alle 9 guarda denim.it e dimmi se cambia", "ogni giorno alle 10 ricordami di bere"]) await m.chiama({ azione: "crea", tipo: "AUTOMAZIONE", descrizione: f, nome: "x" });
  m.tavole.jarvis_app.push({ id: "mostra", nome: "Mostra", tipo: "SITO", descrizione: "x", stato: "pronta", pct: 100, passo: "Pronta", versione: 1, online: null, dove: "GitHub", lingua: "HTML", costo: 0.08, creata: m.iso(), aggiornata: m.iso(), pubblicata: null, fase: null, scheda: null, prove: null, lavora: null, inizio: null, online_ok: null, isola: null, esempio: null, avvisa_alle: null });
  m.tavole.jarvis_app_versioni.push({ id: 900, app: "mostra", numero: 1, codice: pagina(), nota: "Prima versione", costo: 0.08, prove: null, creata: m.iso() });
  await m.chiama({ ...nuovo("Gestionale", "NEGOZIO", "un gestionale per i clienti"), stanotte: true });
  metti("base", "elenco", 0, await m.chiama({ azione: "elenco" })); metti("base", "leggi", 0, await m.chiama({ azione: "leggi", id: "mostra" })); metti("base", "versioni", 0, await m.chiama({ azione: "versioni", id: "mostra" }));
  metti("base", "auto_prova", 0, await m.chiama({ azione: "auto_prova", id: m.tavole.jarvis_automazioni.find((x) => x.nome === "Acqua").id }));
  metti("base", "ch_voci", 0, await m.chiama({ azione: "ch_voci" })); }

const testo = righe.join("\n"); if (testo.includes('"""##')) throw new Error("dentro c'è la fine della stringa");
const righeSwift = `#if DEBUG && os(iOS)
// Scritto da tools/tocco/workshop/racconta.mjs: le risposte vere di jarvis-app, coi tempi (millesimi dall'inizio del lavoro). Solo per il robot.
nonisolated enum RaccontoWorkshop {
    static let testo = ##"""
${testo}
"""##
}
#endif
`;
writeFileSync(new URL("../../../Untitled Project/RaccontoWorkshop.swift", import.meta.url), righeSwift);

// ── il polso (31 dic): la pagina Workshop dell'orologio in ogni momento di un lavoro (ProvaPolso.swift con POLSO_LAB). Le date sono «@millesimi da adesso».
const elenchi = righe.map((r) => JSON.parse(r)).filter((d) => d.azione === "elenco"), adessoDa = (o, ora) => JSON.parse(JSON.stringify(o), (k, v) => typeof v === "string" && /^\d{4}-\d\d-\d\dT[\d:.]+(Z|\+00:00)$/.test(v) ? `@${Date.parse(v) - ora}` : v);
const quando = (scena, f) => { const d = elenchi.filter((x) => x.scena === scena && f(x.risposta.app[0])).at(-1); if (!d) throw new Error("nel racconto non c'è: " + scena); return adessoDa(d.risposta.app, d.ora); };
const [stanotte, mostra] = ["gestionale", "mostra"].map((id) => quando("base", () => true).find((a) => a.id === id)), magazzino = quando("crea", (a) => a.stato === "pronta")[0];
const momenti = [["codice", quando("crea", (a) => a.fase === "codice")], ["prova", quando("crea", (a) => a.fase === "prova" && !a.prove)], ["correggo", quando("crea", (a) => a.fase === "correggo")],
  ["modifica", quando("modifica", (a) => a.lavora?.fase === "codice")], ["correggi", quando("correggi", (a) => a.lavora?.fase === "correggo")]].map(([n, a]) => ({ nome: n, app: [...a, mostra] }));
momenti.push({ nome: "tutte", app: [quando("correggi", (a) => !a.lavora)[0], quando("daprovare", (a) => a.stato === "parziale")[0], stanotte, magazzino, { ...mostra, online: "matteocosta1.github.io/mostra" }] });
momenti.push({ nome: "errore", app: [{ ...magazzino, stato: "errore", fase: null, prove: null, pct: 0, passo: "si è interrotta a metà" }, mostra] });
writeFileSync(new URL("../../../JarvisOrologio Watch App/ProvaPolsoDati.swift", import.meta.url), `#if DEBUG && targetEnvironment(simulator)
import Foundation

// Scritto da tools/tocco/workshop/racconta.mjs: la pagina Workshop del polso in ogni momento di un lavoro, con le risposte vere di jarvis-app. Solo per il banco.
nonisolated enum DatiPolso {
    static let testo = ##"""
${momenti.map((m) => JSON.stringify(m)).join("\n")}
"""##
}

/// Con POLSO_LAB ogni richiesta dell'orologio finisce qui: a jarvis-app il momento scelto, a tutte le altre niente (non esce una richiesta vera).
nonisolated final class FintoPolso: URLProtocol, @unchecked Sendable {
    private static let serratura = NSLock()
    nonisolated(unsafe) private static var riga = "{}"
    nonisolated(unsafe) private static var quante = 0
    static let momenti: [(nome: String, riga: String)] = DatiPolso.testo.split(separator: "\\n").compactMap { r in
        guard let o = (try? JSONSerialization.jsonObject(with: Data(r.utf8))) as? [String: Any], let n = o["nome"] as? String else { return nil }
        return (nome: n, riga: String(r))
    }
    static func metti(_ nome: String) { serratura.lock(); riga = momenti.first { $0.nome == nome }?.riga ?? "{}"; serratura.unlock() }
    static func chieste() -> Int { serratura.lock(); defer { serratura.unlock() }; return quante }

    /// Le date «@millesimi» diventano vere, da adesso.
    private static func adesso() -> String {
        serratura.lock()
        let t = riga
        quante += 1
        serratura.unlock()
        guard let re = try? NSRegularExpression(pattern: "@(-?[0-9]+)") else { return t }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let n = NSMutableString(string: t)
        for m in re.matches(in: t, range: NSRange(location: 0, length: n.length)).reversed() {
            let ms = Double(n.substring(with: m.range(at: 1))) ?? 0
            n.replaceCharacters(in: m.range, with: f.string(from: Date().addingTimeInterval(ms / 1000)))
        }
        return n as String
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.scheme?.hasPrefix("http") == true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let sua: Bool = request.url?.path.hasSuffix("/jarvis-app") == true
        let d = Data((sua ? Self.adesso() : "{}").utf8)
        guard let u = request.url, let h = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: h, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: d)
        client?.urlProtocolDidFinishLoading(self)
    }
}
#endif
`);
const tempi = {}; for (const r of righe) { const d = JSON.parse(r); if (d.azione === "elenco") { const a = d.risposta.app.find((x) => x.lavora || x.stato === "costruzione") ?? d.risposta.app[0]; (tempi[d.scena] ??= []).push(`${(d.t / 1000).toFixed(1)}s ${a?.lavora?.passo ?? a?.passo}${a?.lavora?.prove ? " " + a.lavora.prove.ok + "/" + a.lavora.prove.tot : a?.prove ? " " + a.prove.ok + "/" + a.prove.tot : ""}`); } }
console.log(righe.length, "risposte,", Math.round(testo.length / 1000), "KB"); for (const [k, v] of Object.entries(tempi)) console.log(k.padEnd(10), v.join(" → ")); process.exit(0);
