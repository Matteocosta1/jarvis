/* ── 29 dic · CIELO negli OCCHI (il signore: «quindi cielo notturno, costellazioni, eventi celesti, e anche un po di astrosofia», «in cielo metti la
   classica icona tonda che so con delle stelle, e rispetta il layout attuale»). Il tasto, i comandi a voce e la prova; i conti, le parole e il disegno
   stanno in cielo/cielo.js, caricato quando serve. Nell'app la direzione la danno la bussola e l'inclinazione del telefono; qui il dito ── */
const VOCI_CIELO = [
  ["Jarvis, che stella è quella?", "CIELO_STELLA"], ["Jarvis, che costellazione è?", "CIELO_COST"], ["Jarvis, leggi le stelle", "CIELO"], ["Jarvis, cosa si vede stanotte?", "CIELO_STANOTTE"], ["Jarvis, che eventi ci sono in cielo?", "CIELO_EVENTI"],
  ["Jarvis, dov'è Giove?", "CIELO_DOVE:Giove"], ["Jarvis, trovami Orione", "CIELO_DOVE:Orione"], ["Jarvis, dov'è la Stella Polare?", "CIELO_DOVE:Stella Polare"], ["Jarvis, quanto è lontana?", "CIELO_QUANTO"], ["Jarvis, raccontami il mito", "CIELO_MITO"],
  ["Jarvis, che senso ha?", "CIELO_SENSO"], ["Jarvis, aggancia un'altra stella", "CIELO_ALTRA"], ["Jarvis, allinea il cielo", "CIELO_ALLINEA"], ["Jarvis, spegni il cielo", "CIELO_OFF"],
];
let CIELO_FILE = null; const cieloCarica = () => (CIELO_FILE ??= new Promise((si, no) => { const s = document.createElement("script"); s.src = "cielo/cielo.js"; s.onload = () => (window.CieloVista ? si() : no()); s.onerror = no; document.head.appendChild(s); }).catch((e) => { CIELO_FILE = null; throw e; }));
// l'ora del cielo nella prova: adesso, o un'ora della notte in corso (di giorno, della prossima)
let CIELO_DIFF = 0; const cieloAdesso = () => Date.now() + CIELO_DIFF, cieloOraRoma = (d) => +new Date(d).toLocaleTimeString("it-IT", { timeZone: "Europe/Rome", hour: "2-digit" }).slice(0, 2);
function cieloDiff(v) { if (v === "ADESSO") return 0; const h = +v, ora = Date.now(), qui = cieloOraRoma(ora), g = new Date(ora + (qui < 8 ? -864e5 : 0) + (h < 12 ? 864e5 : 0)).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" }); let t = Date.parse(`${g}T${String(h).padStart(2, "0")}:00:00Z`); t -= ((cieloOraRoma(t) - h + 24) % 24) * 36e5; return t - ora; }
function cieloOraPrima() { const h = cieloOraRoma(Date.now()), v = h >= 18 || h < 6 ? "ADESSO" : "22"; CIELO_DIFF = cieloDiff(v); return v; }
function cieloOraScelta(v) { const prima = cieloAdesso(); CIELO_DIFF = cieloDiff(v); window.oraBarra?.(); if (window.OCCHI_CIELO_ON && OCCHI_ATTIVI?.vivo()) OCCHI_ATTIVI.cieloOra(prima); else cieloProva("Jarvis, leggi le stelle", "CIELO"); }
// un tasto della prova è come dirlo a voce; se JARVIS non è ancora aperto, prima si apre
async function cieloProva(frase, prot) { const mio = (cieloProva.n = (cieloProva.n || 0) + 1), fase = () => document.querySelector("#cornice .testi .fase")?.textContent || "", chiuso = document.querySelector("#cornice .pulito-avvio"); cieloCarica().catch(() => {});
  if (chiuso?.offsetWidth) { chiuso.click(); await attesa(1500); for (let i = 0; i < 80 && !/ASCOLTO|ATTESA/.test(fase()); i++) await attesa(250); await attesa(900); if (mio !== cieloProva.n) return; }
  if (window.TASTIERA_MAIN?.aperta()) { window.TASTIERA_MAIN.chiudi(); await attesa(450); if (mio !== cieloProva.n) return; } voce22(frase, "Occhi", prot); }
// le frasi sul cielo, dette o scritte (lo stesso elenco che poi va nell'app). «Scansiona il cielo» resta di AEREO, «com'è il cielo» resta del Meteo
const CIELO_NOMI = "luna|mercurio|venere|marte|giove|saturno|stazione spaziale|iss|stella polare|polare|pleiadi|grande carro|piccolo carro|orsa maggiore|orsa minore|orione|cassiopea|cigno|lira|aquila|leone|toro|gemelli|vergine|scorpione|sagittario|bilancia|cancro|ariete|capricorno|acquario|pesci|pegaso|andromeda|perseo|auriga|boote|ercole|dragone|cefeo|ofiuco|cane maggiore|cane minore|balena|idra|corvo|eridano|lepre|delfino|sirio|vega|arturo|capella|rigel|procione|betelgeuse|altair|aldebaran|antares|spica|polluce|castore|regolo|deneb|fomalhaut|algol|mizar|alcor|bellatrix|alnilam|alnitak|mintaka|dubhe|merak|alcione|albireo";
function cieloComando(frase) {
  const t = " " + frase.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/^\s*jarvis\b/, "").replace(/[^a-z0-9]+/g, " ").trim() + " ", on = window.OCCHI_CIELO_ON, ha = (r) => r.test(t), nome = t.match(new RegExp(` (?:${CIELO_NOMI}) `))?.[0].trim();
  if (ha(/ (spegni|chiudi|togli|basta) (con )?(il cielo|le stelle|le costellazioni) /)) return "CIELO_OFF";
  if (ha(/ (allinea|calibra) (il )?cielo /) || (on && ha(/^ (allinea|allineati) $/))) return "CIELO_ALLINEA";
  if (ha(/ eventi (ci sono )?(in|del|nel) cielo /) || ha(/ eventi (celesti|astronomici) /) || ha(/ prossim[ao] (eclissi|pioggia di stelle|stelle cadenti) /)) return "CIELO_EVENTI";
  if (ha(/ (cosa|che cosa|che|quali|pianeti|stelle) .*(si vede|si vedono|vedo|c e in cielo|ci sono in cielo) .*(stanotte|stasera|questa notte|in cielo) /) || ha(/ (cosa|che) (c e|si vede) in cielo /)) return "CIELO_STANOTTE";
  if (ha(/ che stella e | che stelle sono | che pianeta e | quale stella e /)) return "CIELO_STELLA";
  if (ha(/ (che|quale) costellazione (e|sto guardando) | che costellazioni (sono|vedo) /)) return "CIELO_COST";
  if (nome && ha(/ (dov e|dove sta|dove si trova|dove vedo|trova|trovami|cerca|indicami|mostrami|fammi vedere|portami su) /) && !ha(/ (foto|video|film|google|browser|canzone|musica|volo|ristorante|via|strada) /)) return "CIELO_DOVE:" + nome;
  if (ha(/^ (guarda|leggi|osserva|mostrami|fammi vedere|apri|riconosci) (il cielo|le stelle|le costellazioni|il cielo stellato|il cielo notturno) $/)) return "CIELO";
  if (on) { if (ha(/ (quanto e|quant e|quanto dista|a che distanza) /)) return "CIELO_QUANTO"; if (ha(/ (mito|leggenda|storia) /)) return "CIELO_MITO"; if (ha(/ (senso|significa|significato|astrosofia) /)) return "CIELO_SENSO"; if (ha(/ (un altra|la prossima|quella accanto) /)) return "CIELO_ALTRA"; }
  return null; }
function cieloScritto(t) { const p = cieloComando(t); if (!p) return false; cieloProva(t, p); return true; }

function cieloOcchi(A, o) {
  const comandi = A.querySelector(".oc-comandi"); if (!comandi) return null;
  const tasto = document.createElement("button"); tasto.type = "button"; tasto.className = "oc-ico"; tasto.dataset.oc = "cielo"; tasto.setAttribute("aria-pressed", "false"); tasto.setAttribute("aria-label", "Cielo");
  // l'icona: il Grande Carro e una stella
  tasto.innerHTML = `<i><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M2.6 8.2 7.4 7.4 10.9 10.6 14 13.4 14.6 19.4 21 19.8 21.6 13 14 13.4"/><g fill="currentColor" stroke="none"><circle cx="2.6" cy="8.2" r="1.7"/><circle cx="7.4" cy="7.4" r="1.7"/><circle cx="10.9" cy="10.6" r="1.7"/><circle cx="14" cy="13.4" r="1.7"/><circle cx="14.6" cy="19.4" r="1.7"/><circle cx="21" cy="19.8" r="1.7"/><circle cx="21.6" cy="13" r="1.7"/><path d="M17.4 1.2c.35 2.5 1 3.15 3.5 3.5-2.5.35-3.15 1-3.5 3.5-.35-2.5-1-3.15-3.5-3.5 2.5-.35 3.15-1 3.5-3.5z"/></g></svg></i>CIELO`;
  comandi.appendChild(tasto);
  const box = document.createElement("div"); box.className = "oc-cielo notte"; box.innerHTML = `<canvas class="oc-nt" aria-hidden="true"></canvas><div class="oc-radar"></div><button type="button" class="oc-scheda-a" aria-label="Apri i dati dell'astro"><div class="tre3"><canvas></canvas></div><div class="dati"></div></button>`; A.querySelector(".al-3d").after(box);
  let V = null, gen = 0, scatto = 0; const acceso = () => window.OCCHI_CIELO_ON === true;
  const parla = (t) => { const v = () => $("voceMock"); parlaMock(t, 1500 + t.length * 62); v().classList.toggle("lunga", t.length > 38); }, sotto = (t) => { const s = A.querySelector(".se-testa small"); if (s) s.textContent = t; };
  setTimeout(() => A.isConnected && cieloCarica().catch(() => {}), 1200);   // pronto prima che lo tocchi
  async function accendi(che) {
    const mio = ++gen; o.spegniAltri(); o.dietro(); window.OCCHI_CIELO_ON = true; tasto.setAttribute("aria-pressed", "true"); sotto("CIELO"); window.oraBarra?.(); A.querySelector(".oc-web")?.remove(); box.classList.add("on", "cerca"); box.classList.remove("agg"); o.info([["a", "STELLE · LEGGO IL CIELO…"]]);
    try { await cieloCarica(); } catch { if (mio !== gen) return false; spegni(); o.info([["s", "CIELO NON DISPONIBILE"]]); parla("Non riesco ad aprire il cielo, Sir."); return false; }
    if (mio !== gen || !A.isConnected) return false;
    V ||= window.CIELO_VISTA = window.CieloVista(box, { info: (r) => { if (acceso()) o.info(r); }, zoom: o.zoom, ora: cieloAdesso, attesa, parla, suona, via: () => window.oraBarra?.() });
    return (await V.accendi(che)) && mio === gen; }
  function spegni() { if (!acceso()) return; gen++; window.OCCHI_CIELO_ON = false; V?.spegni(); box.classList.remove("on", "cerca", "agg"); tasto.setAttribute("aria-pressed", "false"); sotto("MANUALE"); window.oraBarra?.(); o.info([["s", "INQUADRI E SCATTI"]]); }
  tasto.addEventListener("click", async () => { if (o.occupato()) return; suona("aTick"); if (acceso()) { spegni(); return; } if (await accendi("")) parla(V.frase()); });
  // le altre icone usano la fotocamera degli Occhi: con CIELO acceso prima lo chiudono, poi fanno la loro cosa (come i raggi X); il selfie anche
  comandi.addEventListener("click", (e) => { const b = e.target.closest(".oc-ico"); if (acceso() && b && b !== tasto) spegni(); }, true);
  A.querySelector('[data-oc="gira"]')?.addEventListener("click", () => { if (!o.occupato()) spegni(); }, true);
  async function comando(p, chiesto = "") {
    const [k, nome] = p.split(":"), C = () => window.CIELO, mio = ++scatto;
    if (k === "CIELO_VIA") { spegni(); return; }
    if (k === "CIELO_OFF") { const era = acceso(); spegni(); parla(era ? "Cielo chiuso, Sir." : "Il cielo è già chiuso, Sir."); return; }
    if (!acceso() || !V?.pronto()) { if (!(await accendi({ CIELO_STELLA: "stella", CIELO_COST: "costellazione" }[k] || "")) || mio !== scatto) return; if (!/^CIELO(_STELLA|_COST)?$/.test(k)) { await attesa(700); if (mio !== scatto || !acceso()) return; } }
    else if (k === "CIELO_STELLA" || k === "CIELO_COST" || k === "CIELO") V.scegli({ CIELO_STELLA: "stella", CIELO_COST: "costellazione" }[k] || "");
    const s = V.agganciato();
    if (k === "CIELO_DOVE") { const a = C().trova(nome || chiesto); if (a) V.cerca(a); else parla("Questo in cielo non lo trovo, Sir."); return; }
    if (k === "CIELO_ALLINEA") { V.allinea(); return; }
    if (k === "CIELO_STANOTTE") { const n = C().stanotte(); V.apriFoglio(n, chiesto, [{ b: "Sereno fino all'alba", s: "NUVOLE 10%" }, ...n.voci], "CALCOLATO PER MILANO · NUVOLE D'ESEMPIO"); parla(n.detto); return; }
    if (k === "CIELO_EVENTI") { const n = C().eventi(); V.apriFoglio(n, chiesto, n.voci, "CALCOLATI PER MILANO, SENZA RETE"); parla(n.detto); return; }
    if (k === "CIELO_ALTRA") { const m = V.altra(); parla(m ? C().detta(m) : "Qui non c'è altro, Sir."); return; }
    if (!s) { parla("Mi porti una stella al centro, Sir."); return; }
    if (k === "CIELO_QUANTO") { parla(C().dettaQuanto(s)); return; }
    if (k === "CIELO_MITO") { const F = V.dettagli(chiesto), m = C().mito(s); V.mostra(F, "MITO"); parla(m); return; }
    if (k === "CIELO_SENSO") { const F = V.dettagli(chiesto), q = C().senso(s); V.mostra(F, q.voce); parla(C().dettaSenso(s)); return; }
    parla(C().detta(s, chiesto)); }
  return { comando, spegni, cambiaOra: (prima) => V?.cambiaOra(prima), frase: () => (V ? V.frase() : "") };
}
