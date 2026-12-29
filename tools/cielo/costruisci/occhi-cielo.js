/* ── 29 dic · CIELO negli OCCHI (il signore: «quindi cielo notturno, costellazioni, eventi celesti, e anche un po di astrosofia», «in cielo metti la
   classica icona tonda che so con delle stelle, e rispetta il layout attuale»; poi, dopo la prima prova: «togli il radar iniziale», «cerca di creare un
   interfaccia per i comandi touch», «non voglio suoni pesanti»). Il tasto, i comandi a voce e la prova; i conti, le parole, il disegno e i tasti stanno in
   cielo/cielo.js, caricato quando serve. Nell'app la direzione la danno la bussola e l'inclinazione del telefono; qui un telefono finto, e il dito ── */
const VOCI_CIELO = [
  ["Jarvis, guarda il cielo", "CIELO"], ["Jarvis, che stella è quella?", "CIELO_STELLA"], ["Jarvis, che pianeta è quello?", "CIELO_PIANETA"], ["Jarvis, che costellazione è?", "CIELO_COST"], ["Jarvis, che satellite è quello?", "CIELO_SATELLITE"],
  ["Jarvis, mostrami le stelle più luminose", "CIELO_ELENCO:stelle"], ["Jarvis, che pianeti si vedono?", "CIELO_ELENCO:pianeti"], ["Jarvis, che satelliti passano?", "CIELO_ELENCO:satelliti"], ["Jarvis, che costellazioni ci sono?", "CIELO_ELENCO:costellazioni"],
  ["Jarvis, cosa si vede stanotte?", "CIELO_STANOTTE"], ["Jarvis, che eventi ci sono in cielo?", "CIELO_EVENTI"], ["Jarvis, quando passa la Stazione spaziale?", "CIELO_PASSA:Stazione spaziale"],
  ["Jarvis, dov'è Giove?", "CIELO_DOVE:Giove"], ["Jarvis, trovami Orione", "CIELO_DOVE:Orione"], ["Jarvis, dov'è la Stella Polare?", "CIELO_DOVE:Stella Polare"],
  ["Jarvis, quando tramonta?", "CIELO_POSIZIONE"], ["Jarvis, quanto è lontana?", "CIELO_QUANTO"], ["Jarvis, raccontami il mito", "CIELO_MITO"], ["Jarvis, che senso ha?", "CIELO_SENSO"],
  ["Jarvis, aggancia un'altra stella", "CIELO_ALTRA"], ["Jarvis, segui il telefono", "CIELO_SEGUI"], ["Jarvis, allinea il cielo", "CIELO_ALLINEA"], ["Jarvis, spegni il cielo", "CIELO_OFF"],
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
// le frasi sul cielo, dette o scritte: le stesse dell'app (CieloVoce.swift, riga per riga). A cielo spento valgono solo quelle che parlano chiaramente
// del cielo; a cielo acceso anche quelle corte. «Scansiona il cielo» resta di AEREO, «com'è il cielo» resta del Meteo
const CIELO_PROPRI = "stazione spaziale cinese|stazione cinese|stazione spaziale|iss|tiangong|stella polare|polare|pleiadi|grande carro|piccolo carro|orsa maggiore|orsa minore|cane maggiore|cane minore|orione|cassiopea|cefeo|ofiuco|auriga|boote|eridano|sirio|betelgeuse|aldebaran|altair|antares|arturo|rigel|procione|polluce|regolo|deneb|fomalhaut|algol|mizar|alcor|bellatrix|alnilam|alnitak|mintaka|dubhe|merak|alcione|albireo|vega|capella|castore|spica|saturno|giove|marte|venere|mercurio|urano|nettuno|luna|sole".split("|");
const CIELO_COMUNI = "cigno|lira|aquila|leone|toro|gemelli|vergine|scorpione|sagittario|bilancia|cancro|ariete|capricorno|acquario|pesci|pegaso|andromeda|perseo|ercole|dragone|balena|idra|corvo|lepre|delfino|unicorno|triangolo".split("|"), CIELO_NOMI = [...CIELO_PROPRI, ...CIELO_COMUNI].sort((a, b) => b.length - a.length);
const CIELO_ALTRO = new Set("foto|fotografia|immagine|immagini|video|film|serie|google|youtube|spotify|netflix|wikipedia|instagram|internet|web|browser|canzone|canzoni|musica|disco|dischi|album|volo|ristorante|hotel|negozio|bar|via|viale|piazza|strada|mail|messaggio|messaggi|numero|telefono|chiamata|appuntamento|impegno|nota|documento|file|prezzo|comprare".split("|"));
const CIELO_CONTORNO = new Set("la|il|lo|l|i|gli|le|un|una|di|del|dello|della|dell|dei|delle|a|ad|al|alla|da|in|nel|con|e|ma|ora|adesso|qui|li|su|lassu|questa|questo|quella|quello|quel|quelle|quelli|queste|questi|sua|suo|mi|me|per|favore|sir|stella|stelle|costellazione|pianeta|satellite|cielo|dimmi|raccontami|racconta|leggimi|parlami|sai|puoi|vorrei|sapere|stanotte|stasera|allora|invece|poi|ok|bene|grazie|noi|terra|dalla|qual|quale|che|esattamente".split("|"));
function cieloComando(frase, on = window.OCCHI_CIELO_ON === true) {
  let w = frase.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim().split(" ").filter(Boolean); while (["ehi", "ok", "hey", "jarvis", "giarvis", "jervis"].includes(w[0])) w.shift(); if (!w.length || w.length > 11) return null;
  const nudo = w.join(" "), t = ` ${nudo} `, ha = (...v) => v.some((x) => t.includes(` ${x} `)), uno = (...v) => v.includes(nudo), astro = (x) => CIELO_NOMI.find((n) => x.includes(` ${n} `)) || null, contorno = (x) => x.split(" ").filter(Boolean).every((p) => CIELO_CONTORNO.has(p));
  // la frase è tutta qui: il nucleo e solo parole di contorno (o il nome di un astro)
  const tutta = (...nuclei) => nuclei.some((n) => { if (!t.includes(` ${n} `)) return false; let r = t.replace(` ${n} `, " "); const a = astro(r); if (a) r = r.replaceAll(` ${a} `, " "); return contorno(r); });
  const nome = astro(t), chiaro = ha("cielo", "costellazione", "costellazioni", "stella", "stelle", "pianeta", "pianeti", "astro", "stanotte", "stasera"), di = (k) => (nome ? k + ":" + nome : k);
  if (uno("spegni il cielo", "chiudi il cielo", "togli il cielo", "basta cielo", "basta col cielo", "basta con il cielo", "spegni cielo", "chiudi cielo", "spegni le stelle", "chiudi le stelle", "togli le stelle", "basta stelle", "basta con le stelle", "spegni le costellazioni", "togli le costellazioni", "chiudi le costellazioni", "esci dal cielo")) return "CIELO_OFF";
  if (uno("allinea il cielo", "allinea cielo", "calibra il cielo", "raddrizza il cielo", "allinea le stelle", "calibra la bussola") || (on && uno("allinea", "allineati", "allineali", "calibra"))) return "CIELO_ALLINEA";
  if (on && uno("segui il telefono", "segui", "torna al telefono", "segui la bussola", "seguimi", "torna a seguire il telefono")) return "CIELO_SEGUI";
  if (on && uno("chiudi l elenco", "chiudi la lista", "chiudi i tasti", "chiudi la scheda", "chiudi la posizione", "chiudi il mito", "chiudi gli eventi", "chiudi il pannello")) return "CIELO_CHIUDI";
  if (w.some((x) => CIELO_ALTRO.has(x))) return null;
  if (ha("passa la stazione", "passa la iss", "passa iss", "passa l iss", "passa tiangong", "passa la tiangong", "passa la stazione spaziale") && ha("quando", "a che ora", "ora", "stasera", "stanotte", "dimmi quando")) return ha("treno", "autobus", "metro", "bus") ? null : "CIELO_PASSA:" + (ha("cinese", "tiangong") ? "Tiangong" : "Stazione spaziale");
  if (ha("eventi in cielo", "eventi nel cielo", "eventi del cielo", "eventi ci sono in cielo", "eventi ci sono nel cielo", "eventi celesti", "eventi astronomici", "prossima eclissi", "prossime eclissi", "prossime stelle cadenti", "prossima pioggia di stelle")) return "CIELO_EVENTI";
  if (on && uno("eventi", "prossimi eventi", "i prossimi eventi", "che eventi ci sono", "quali eventi ci sono", "mostrami gli eventi", "apri gli eventi", "cosa succede nei prossimi giorni")) return "CIELO_EVENTI";
  // gli elenchi: come i quattro tasti
  const q = ["stelle", "pianeti", "satelliti", "costellazioni"].find((x) => ha(x)); if (q) { const coi = [`le ${q}`, `i ${q}`];
    const domanda = ["che", "quali", "quante", "quanti"].some((d) => ["ci sono", "si vedono", "vedo", "passano", "sono visibili", "posso vedere", "c e", "si vede"].some((v) => t.includes(` ${d} ${q} ${v} `))), ordine = ["mostrami", "fammi vedere", "elencami", "dimmi"].some((m) => coi.some((x) => ["", " in cielo", " di stanotte"].some((f) => nudo === `${m} ${x}${f}`)));
    const corta = on && [q, ...coi].some((x) => nudo === x || nudo === `apri ${x}`), luminose = q === "stelle" && ha("stelle piu luminose", "stelle piu brillanti"), certo = on || q === "pianeti" || q === "costellazioni" || ha("in cielo", "di stanotte"); if (luminose || corta || domanda || (ordine && certo)) return "CIELO_ELENCO:" + q; }
  if (((ha("in cielo", "nel cielo") || on) && ha("stanotte", "stasera", "questa notte")) || ha("si vede in cielo", "c e in cielo", "vedo in cielo", "succede in cielo")) if (ha("cosa", "che", "dimmi", "mostrami") && !ha("tempo", "piove", "nuvole", "meteo", "pioggia", "faccio", "facciamo", "fai", "fate", "mangio", "mangiamo", "cucino", "devo", "ho", "guardo in televisione", "televisione", "tv", "cena")) return "CIELO_STANOTTE";
  if (uno("cosa si vede stanotte", "cosa si vede stasera", "cosa si vede questa notte", "cosa vedo stanotte", "che si vede stanotte", "cosa c e da vedere stanotte") || (on && uno("stanotte", "cosa c e stanotte", "cosa succede stanotte", "e stanotte", "stasera", "cosa c e stasera"))) return "CIELO_STANOTTE";
  if (tutta("che stella e", "quale stella e", "che stelle sono", "quali stelle sono", "come si chiama quella stella", "come si chiama questa stella", "che stella sto guardando", "quale stella sto guardando", "che stelle sto guardando")) return "CIELO_STELLA";
  if (tutta("che pianeta e", "quale pianeta e", "come si chiama quel pianeta", "che pianeta sto guardando", "quale pianeta sto guardando")) return "CIELO_PIANETA";
  if (tutta("che satellite e", "quale satellite e", "che satellite sto guardando", "quale satellite sto guardando")) return "CIELO_SATELLITE";
  if (tutta("che costellazione e", "quale costellazione e", "che costellazione sto guardando", "che costellazioni sono", "che costellazione vedo", "come si chiama quella costellazione", "quale costellazione sto guardando", "quale costellazione vedo", "quali costellazioni sono", "che costellazioni sto guardando")) return "CIELO_COST";
  if (on && uno("cos e", "cos e quella", "cos e quello", "cos e questa", "cos e questo", "che cos e", "che cos e quella", "che cos e quello", "che cos e questa", "che cos e questo", "cosa sto guardando", "cosa vedi", "cosa e quella", "cosa e quello", "dimmi cos e", "chi e quella", "e quella", "e quello")) return "CIELO_STELLA";
  if (on) { if (tutta("quanto e lontana", "quanto e lontano", "quanto lontana e", "quant e lontana", "quant e lontano", "quanto dista", "a che distanza e", "a che distanza si trova", "distanza")) return di("CIELO_QUANTO");
    if (tutta("mito", "leggenda", "storia", "mitologia")) return di("CIELO_MITO"); if (tutta("senso ha", "senso", "cosa significa", "cosa vuol dire", "significato", "astrosofia", "che significa")) return di("CIELO_SENSO");
    if (tutta("quando sorge", "quando tramonta", "a che ora sorge", "a che ora tramonta", "posizione", "quanto e alta", "quanto e alto", "fino a quando si vede", "quando si vede")) return di("CIELO_POSIZIONE"); if (!nome && tutta("dov e", "dove sta", "dove si trova")) return "CIELO_POSIZIONE";
    if (tutta("un altra", "un altro", "la prossima", "quella accanto", "quello accanto", "aggancia un altra", "aggancia un altro", "mostrami un altra", "prendi un altra")) return "CIELO_ALTRA"; }
  if (nome) { const V = ["dov e", "dove sta", "dove si trova", "dove vedo", "dove posso vedere", "trovami", "trova", "indicami", "mostrami", "fammi vedere", "portami su", "vai su", "punta", "inquadra"]; let r = t.replaceAll(` ${nome} `, " "); for (const x of [...V, "cerca", "cercami"]) r = r.replaceAll(` ${x} `, " ");
    if (contorno(r) && (CIELO_PROPRI.includes(nome) || chiaro || on) && (ha(...V) || (ha("cerca", "cercami") && (on || chiaro)) || (on && w.length <= 4))) return "CIELO_DOVE:" + nome; }
  if (["guarda", "guardiamo", "leggi", "osserva", "osserviamo", "mostrami", "fammi vedere", "apri", "riconosci", "accendi", "attiva"].some((v) => ["il cielo", "cielo", "le stelle", "le costellazioni", "il cielo stellato", "il cielo notturno", "il cielo di stanotte", "la volta celeste"].some((x) => nudo === `${v} ${x}`))) return "CIELO";
  if (uno("modalita cielo", "occhi cielo", "occhi al cielo", "guarda le stelle con me", "leggi le stelle", "che cielo c e stanotte")) return "CIELO";
  return null; }
function cieloScritto(t) { const p = cieloComando(t); if (!p) return false; cieloProva(t, p); return true; }

function cieloOcchi(A, o) {
  const comandi = A.querySelector(".oc-comandi"); if (!comandi) return null;
  const tasto = document.createElement("button"); tasto.type = "button"; tasto.className = "oc-ico"; tasto.dataset.oc = "cielo"; tasto.setAttribute("aria-pressed", "false"); tasto.setAttribute("aria-label", "Cielo");
  // l'icona: il Grande Carro e una stella
  tasto.innerHTML = `<i><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M2.6 8.2 7.4 7.4 10.9 10.6 14 13.4 14.6 19.4 21 19.8 21.6 13 14 13.4"/><g fill="currentColor" stroke="none"><circle cx="2.6" cy="8.2" r="1.7"/><circle cx="7.4" cy="7.4" r="1.7"/><circle cx="10.9" cy="10.6" r="1.7"/><circle cx="14" cy="13.4" r="1.7"/><circle cx="14.6" cy="19.4" r="1.7"/><circle cx="21" cy="19.8" r="1.7"/><circle cx="21.6" cy="13" r="1.7"/><path d="M17.4 1.2c.35 2.5 1 3.15 3.5 3.5-2.5.35-3.15 1-3.5 3.5-.35-2.5-1-3.15-3.5-3.5 2.5-.35 3.15-1 3.5-3.5z"/></g></svg></i>CIELO`;
  comandi.appendChild(tasto);
  const box = document.createElement("div"); box.className = "oc-cielo notte"; box.innerHTML = `<canvas class="oc-nt" aria-hidden="true"></canvas><button type="button" class="oc-scheda-a" aria-label="Apri i dati dell'astro"><div class="tre3"><canvas></canvas></div><div class="dati"></div></button>`; A.querySelector(".al-3d").after(box);
  const giu = A.querySelector(".oc-giu"), pan = document.createElement("div"); pan.className = "xr-pannello ci-pannello"; pan.hidden = true; comandi.before(pan);
  const segui = document.createElement("button"); segui.type = "button"; segui.className = "ci-segui"; segui.hidden = true; segui.setAttribute("aria-label", "Torna a seguire il telefono");
  segui.innerHTML = `<i><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"><path d="M20.5 3.5 3.8 10.6l6.9 2.7 2.7 6.9z"/></svg></i>SEGUI`; giu.append(segui);
  let V = null, P = null, gen = 0, scatto = 0; const acceso = () => window.OCCHI_CIELO_ON === true;
  const parla = (t) => { const v = () => $("voceMock"); parlaMock(t, 1500 + t.length * 62); v().classList.add("cielo"); }, sotto = (t) => { const s = A.querySelector(".se-testa small"); if (s) s.textContent = t; };
  setTimeout(() => A.isConnected && cieloCarica().catch(() => {}), 1200);   // pronto prima che lo tocchi
  // la carta aperta non copre mai la scheda a sinistra: sugli schermi bassi è più corta
  const misura = () => { const H = box.offsetHeight; if (H) giu.style.setProperty("--ci-max", Math.max(104, H - 26 - 48 - 14 - 91 - 346) + "px"); };
  async function accendi(che) {
    const mio = ++gen; o.spegniAltri(); o.dietro(); window.OCCHI_CIELO_ON = true; tasto.setAttribute("aria-pressed", "true"); sotto("CIELO"); window.oraBarra?.(); A.querySelector(".oc-web")?.remove(); A.classList.add("cielo-on"); box.classList.add("on"); box.classList.remove("agg"); o.info([["a", "CIELO"]]);
    try { await cieloCarica(); } catch { if (mio !== gen) return false; spegni(); o.info([["s", "CIELO NON DISPONIBILE"]]); parla("Non riesco ad aprire il cielo, Sir."); return false; }
    if (mio !== gen || !A.isConnected) return false; misura();
    V ||= window.CIELO_VISTA = window.CieloVista(box, { info: (r) => { if (acceso()) o.info(r); }, zoom: o.zoom, zoomA: o.zoomA, ora: cieloAdesso, attesa, parla, suona, sfuma, via: () => window.oraBarra?.(), scelto: () => P?.scelto(), dati: () => { suona("aTick"); P.aperto() === "posizione" ? P.chiudi() : P.apri("posizione"); }, tocco: () => P?.aperto() && P.aperto() !== "posizione" && P.aperto() !== "mito" && P.chiudi(),
      mano: (si) => { segui.hidden = !si; }, basso: () => giu.offsetTop - 10 });
    P ||= window.CIELO_PANNELLO = window.CieloPannello(pan, { suona, agganciato: () => V.agganciato(), scegli: () => V.scegli(""), filtra: (s) => V.filtra(s), tieni: (b) => V.tieni(b), vai: (a) => a && V.cerca(a, true) });
    P.mostra(true); return (await V.accendi(che)) && mio === gen; }
  function spegni() { if (!acceso()) return; gen++; window.OCCHI_CIELO_ON = false; o.zoomA?.(null); V?.spegni(); P?.mostra(false); segui.hidden = true; A.classList.remove("cielo-on"); box.classList.remove("on", "agg"); tasto.setAttribute("aria-pressed", "false"); sotto("MANUALE"); window.oraBarra?.(); o.info([["s", "INQUADRI E SCATTI"]]); }
  segui.addEventListener("click", () => { suona("aTick"); V?.segui(); });
  tasto.addEventListener("click", async () => { if (o.occupato()) return; suona("aTick"); if (acceso()) { spegni(); return; } if (await accendi("")) parla(V.frase()); });
  // le altre icone usano la fotocamera degli Occhi: con CIELO acceso prima lo chiudono, poi fanno la loro cosa (come i raggi X); il selfie anche
  comandi.addEventListener("click", (e) => { const b = e.target.closest(".oc-ico"); if (acceso() && b && b !== tasto) spegni(); }, true);
  A.querySelector('[data-oc="gira"]')?.addEventListener("click", () => { if (!o.occupato()) spegni(); }, true);
  const SCELTE = { CIELO: "", CIELO_STELLA: "stella", CIELO_PIANETA: "pianeta", CIELO_SATELLITE: "satellite", CIELO_COST: "costellazione" };
  async function comando(p, chiesto = "") {
    const [k, nome] = p.split(":"), C = () => window.CIELO, mio = ++scatto;
    if (k === "CIELO_VIA") { spegni(); return; }
    if (k === "CIELO_OFF") { const era = acceso(); spegni(); parla(era ? "Cielo chiuso, Sir." : "Il cielo è già chiuso, Sir."); return; }
    if (!acceso() || !V?.pronto()) { const ok = await accendi(k === "CIELO_STELLA" || k === "CIELO_COST" ? SCELTE[k] : ""); if (!acceso() || mio !== scatto) return; if (!ok && k in SCELTE && !V.agganciato()) { parla(V.frase()); return; } if (!(k in SCELTE)) { await attesa(260); if (mio !== scatto || !acceso()) return; } }
    if (k in SCELTE) { P.chiudi(); const s = V.scegli(SCELTE[k]); parla(s ? C().detta(s, chiesto) : k === "CIELO_PIANETA" ? "Qui non c'è un pianeta, Sir." : k === "CIELO_SATELLITE" ? "Qui non passa niente adesso, Sir." : "Mi porti una stella al centro, Sir."); return; }
    if (k === "CIELO_DOVE") { const a = C().trova(nome || chiesto); P.chiudi(); if (a) V.cerca(a); else parla("Questo in cielo non lo trovo, Sir."); return; }
    if (k === "CIELO_PASSA") { const a = C().trova(nome), qui = a && C().vettore(a); P.chiudi(); parla(C().dettaPassaggio(a.id)); if (qui) V.cerca(a, true); return; }
    if (k === "CIELO_ELENCO") { P.apri(nome); parla(C().dettaElenco(nome)); return; }
    if (k === "CIELO_STANOTTE" || k === "CIELO_EVENTI") { const s = k === "CIELO_STANOTTE"; P.apri("eventi", s ? "stanotte" : "prossimi"); parla((s ? C().stanotte() : C().eventi()).detto); return; }
    if (k === "CIELO_ALLINEA") { P.chiudi(); V.allinea(); return; }
    if (k === "CIELO_SEGUI") { const era = V.aMano(); P.chiudi(); V.segui(); parla(era ? "Seguo il telefono, Sir." : "Lo sto già seguendo, Sir."); return; }
    if (k === "CIELO_CHIUDI") { P.chiudi(); return; }
    if (k === "CIELO_ALTRA") { const m = V.altra(); parla(m ? C().detta(m) : "Qui non c'è altro, Sir."); return; }
    if (nome) { const a = C().trova(nome); if (!a) { parla("Questo in cielo non lo trovo, Sir."); return; } parla(k === "CIELO_POSIZIONE" ? C().dettaPosizione(a) : k === "CIELO_QUANTO" ? C().dettaQuanto(a) : k === "CIELO_MITO" ? C().mito(a) : C().dettaSenso(a)); return; }
    const s = V.agganciato() || V.scegli(""); if (!s) { parla("Mi porti una stella al centro, Sir."); return; }
    if (k === "CIELO_POSIZIONE") { P.apri("posizione"); parla(C().dettaPosizione(s)); return; }
    if (k === "CIELO_QUANTO") { P.apri("posizione"); parla(C().dettaQuanto(s)); return; }
    if (k === "CIELO_MITO") { P.apri("mito", "mito"); parla(C().mito(s)); return; }
    if (k === "CIELO_SENSO") { P.apri("mito", "senso"); parla(C().dettaSenso(s)); return; }
    parla(C().detta(s, chiesto)); }
  return { comando, spegni, cambiaOra: (prima) => V?.cambiaOra(prima), frase: () => (V ? V.frase() : "") };
}
