# monta CIELO nel mockup: cielo/cielo.js (motore, dati, vista) e i punti di index.html. Parte sempre dalla copia di prima: si può rilanciare
import re,sys,hashlib,os
B='/home/claude/cielo/';PRIMA=B+'salva/index-prima-del-cielo.html';FUORI='/home/claude/avvio/index.html'
t=open(PRIMA,encoding='utf-8').read()
assert hashlib.sha256(t.encode()).hexdigest()=='ed1b6142e59e6dd810ca6f559d7170d7e12386963bbbc38132fce8c0a85292e1','la copia di partenza non è quella in linea'
def cambia(a,b,quante=1):
    global t
    n=t.count(a); assert n==quante,(n,'volte',a[:110]); t=t.replace(a,b)

# ── il file del cielo ──
TESTA='''/* CIELO, negli Occhi di JARVIS (29 dic 2026).
   Conti: Astronomy Engine 2.1.19, © Don Cross, licenza MIT (github.com/cosinekitty/astronomy).
   Stelle: catalogo HYG 4.1, © David Nash, CC BY-SA 4.0 (codeberg.org/astronexus/hyg), ridotto alle 2.327 stelle che servono.
   Figure delle costellazioni: d3-celestial, © 2015 Olaf Frohn, licenza BSD a 3 clausole (github.com/ofrohn/d3-celestial).
   Stazione spaziale: passaggi calcolati con satellite.js (MIT) dall'orbita del 22 dic 2026 (CelesTrak). */
'''
pezzi=[B+'node_modules/astronomy-engine/astronomy.browser.min.js']+[B+'sorgenti/'+f+'.js' for f in('testi','dati','iss','motore','vista')]
os.makedirs('/home/claude/avvio/cielo',exist_ok=True)
js=TESTA+'\n;\n'.join(open(p,encoding='utf-8').read() for p in pezzi)+'\n'
open('/home/claude/avvio/cielo/cielo.js','w',encoding='utf-8').write(js)

# ── gli stili, sotto quelli di AEREO ──
cambia('''.oc-ico.nuova { animation: ocNuova .45s cubic-bezier(.3,1.4,.5,1) both; }''',open(B+'costruisci/cielo.css',encoding='utf-8').read().rstrip()+'''
.oc-ico.nuova { animation: ocNuova .45s cubic-bezier(.3,1.4,.5,1) both; }''')

# ── la riga delle icone: FLASH la prima a sinistra, come nell'app dal 4 dicembre (nel mockup mancava) ──
cambia('''<div class="oc-giu"><div class="oc-comandi">
      <button type="button" class="oc-ico" data-oc="eti"''','''<div class="oc-giu"><div class="oc-comandi">
      <button type="button" class="oc-ico" data-oc="flash" aria-pressed="false" aria-label="Flash"><i><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"><path d="M13 2 4 14h6l-1 8 9-12h-6z"/></svg></i>FLASH</button>
      <button type="button" class="oc-ico" data-oc="eti"''')
cambia('''  A.querySelector('[data-oc="eti"]').addEventListener("click", () => { if (occupato) return; suona("aTick"); mettiEti(!eti); });''','''  A.querySelector('[data-oc="eti"]').addEventListener("click", () => { if (occupato) return; suona("aTick"); mettiEti(!eti); });
  A.querySelector('[data-oc="flash"]').addEventListener("click", (e) => { if (occupato) return; suona("aTick"); const b = e.currentTarget; b.setAttribute("aria-pressed", String(b.getAttribute("aria-pressed") !== "true")); });''')

# ── dentro occhi() ──
cambia('st.textContent = window.OCCHI_XRAY_ON ? "RAGGI X" : ini?.selfie','st.textContent = window.OCCHI_CIELO_ON ? "CIELO" : window.OCCHI_XRAY_ON ? "RAGGI X" : ini?.selfie')
cambia('window.OCCHI_AEREO_ON = window.OCCHI_XRAY_ON = false;\n','window.OCCHI_AEREO_ON = window.OCCHI_XRAY_ON = window.OCCHI_CIELO_ON = false;\n')
cambia('''    const testo = RISPOSTE_OCCHI[nomeScena] ?? "Fatto, Sir.";''','''    const alto = window.OCCHI_CIELO_ON && CIE?.frase(), testo = alto || (RISPOSTE_OCCHI[nomeScena] ?? "Fatto, Sir.");   // 29 dic · CIELO acceso: la foto è del cielo''')
cambia('''chatAggiungi("io", giro ? "🎥 Giro di 5 secondi" : "📷 " + (ini?.selfie || "Cosa sto guardando?"));''','''chatAggiungi("io", giro ? "🎥 Giro di 5 secondi" : "📷 " + (alto ? "Cosa c'è in cielo?" : ini?.selfie || "Cosa sto guardando?"));''')
cambia('chatAggiungi("jarvis", testo + " (risposta d\'esempio)"); faseMain("PARLO"); await attesa(3200);','chatAggiungi("jarvis", testo + (alto ? "" : " (risposta d\'esempio)")); faseMain("PARLO"); await attesa(3200);')
cambia('errore: () => { senzaScena = true; if (!window.OCCHI_XRAY_ON) stato(','errore: () => { senzaScena = true; if (!window.OCCHI_XRAY_ON && !window.OCCHI_CIELO_ON) stato(')
cambia('performance.now() < ferma || window.OCCHI_AEREO_ON || window.OCCHI_XRAY_ON) return;','performance.now() < ferma || window.OCCHI_AEREO_ON || window.OCCHI_XRAY_ON || window.OCCHI_CIELO_ON) return;')
cambia('''  const XR = xrayOcchi(A, { info, frontale: (v) => { frontale = v; mostraLato(); } });   // proposta 15 dic: «Jarvis, X-ray»''','''  const XR = xrayOcchi(A, { info, frontale: (v) => { frontale = v; mostraLato(); } });   // proposta 15 dic: «Jarvis, X-ray»
  CIE = cieloOcchi(A, { info, zoom: () => zoom, occupato: () => occupato, dietro: () => { frontale = false; mostraLato(); }, spegniAltri: () => { if (window.OCCHI_AEREO_ON) AER?.spegni(); if (window.OCCHI_XRAY_ON) XR?.spegni(); metti(false); mettiEti(false); } });   // 29 dic · CIELO''')
cambia('  let frontale = false, zoom = 1, occupato = false, vivo = null,','  let CIE = null, frontale = false, zoom = 1, occupato = false, vivo = null,')
cambia('aereo: (p = "AEREO", f) => AER?.comando(p, f), pronta:','aereo: (p = "AEREO", f) => AER?.comando(p, f), cielo: (p = "CIELO", f) => CIE?.comando(p, f), cieloOra: (prima) => CIE?.cambiaOra(prima), pronta:')
cambia('''  if (ini?.aereo) setTimeout(() => AER?.comando(ini.aereo, ini.frase), 700);''','''  if (ini?.aereo) setTimeout(() => AER?.comando(ini.aereo, ini.frase), 700);
  if (ini?.cielo) setTimeout(() => CIE?.comando(ini.cielo, ini.frase), 450);''')

# ── CIELO: il tasto, i comandi, la voce ──
cambia('''  ["Jarvis, aggancia l'altro aereo", "AEREO_ALTRO"], ["Jarvis, spegni gli aerei", "AEREO_OFF"],
];
''','''  ["Jarvis, aggancia l'altro aereo", "AEREO_ALTRO"], ["Jarvis, spegni gli aerei", "AEREO_OFF"],
];
'''+open(B+'costruisci/occhi-cielo.js',encoding='utf-8').read().rstrip()+'\n')
cambia('''\nwindow.OCCHI_AEREO_ON = false;''','''\nwindow.OCCHI_AEREO_ON = false; window.OCCHI_CIELO_ON = false;''')

# l'orologio in alto segna l'ora del cielo, finché CIELO è acceso
cambia('''const ora = () => (s.firstChild.textContent = new Date().toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" })); ora(); setInterval(ora, 5000);''','''const ora = window.oraBarra = () => (s.firstChild.textContent = new Date(window.OCCHI_CIELO_ON && OCCHI_ATTIVI?.vivo() ? cieloAdesso() : Date.now()).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" })); ora(); setInterval(ora, 5000);''')

# ── la voce ──
cambia('''  if (sez === "Occhi" && dentro && OCCHI_ATTIVI?.vivo() && /^AEREO/.test(prot || "")) {''','''  // 29 dic · CIELO: i suoi comandi restano qui; un comando di un'altra modalità prima lo chiude
  if (sez === "Occhi" && dentro && OCCHI_ATTIVI?.vivo() && /^CIELO/.test(prot || "")) { try { navigator.vibrate && navigator.vibrate(25); } catch {} OCCHI_ATTIVI.cielo?.(prot, detta.replace(/^./, (c) => c.toLowerCase())); return; }
  if (sez === "Occhi" && prot === "CIELO_OFF") { parlaMock("Il cielo è già chiuso, Sir.", 2000); return; }
  if (sez === "Occhi" && dentro && OCCHI_ATTIVI?.vivo() && window.OCCHI_CIELO_ON && prot) OCCHI_ATTIVI.cielo?.("CIELO_VIA");
  if (sez === "Occhi" && dentro && OCCHI_ATTIVI?.vivo() && /^AEREO/.test(prot || "")) {''')
cambia('''(/^AEREO/.test(prot || "") ? "Cerco l'aereo, Sir." : "Gli occhi, Sir."));''','''(/^AEREO/.test(prot || "") ? "Cerco l'aereo, Sir." : /^CIELO/.test(prot || "") ? "Guardo il cielo, Sir." : "Gli occhi, Sir."));''')
cambia('''prot !== "AEREO_OFF" ? prot : null, frase:''','''prot !== "AEREO_OFF" ? prot : null, cielo: /^CIELO/.test(prot || "") ? prot : null, frase:''')
cambia('''  ...VOCI_AEREO.map(([f, p]) => [f, "Occhi", p]));''','''  ...VOCI_AEREO.map(([f, p]) => [f, "Occhi", p]), ...VOCI_CIELO.map(([f, p]) => [f, "Occhi", p]));''')
# scritto nella chat: «dov'è Saturno?», «che stella è quella?», come a voce
cambia('''    chatAggiungi("io", t); if (window.DOC && window.DOC.scritto(t, mio)) return;''','''    chatAggiungi("io", t); if (!conFoto && cieloScritto(t)) return; if (window.DOC && window.DOC.scritto(t, mio)) return;''')

# ── la colonna delle prove ──
cambia('''  const RIGHE = [["scritta", "SCRITTA",''','''  scelta.ora = cieloOraPrima();   // 29 dic · CIELO: di giorno la prova parte dalle 22, di notte da adesso
  const PROVE_CIELO = [["STELLA", "Jarvis, che stella è quella?", "CIELO_STELLA"], ["GIOVE", "Jarvis, dov'è Giove?", "CIELO_DOVE:Giove"], ["STANOTTE", "Jarvis, cosa si vede stanotte?", "CIELO_STANOTTE"], ["EVENTI", "Jarvis, che eventi ci sono in cielo?", "CIELO_EVENTI"], ["MITO", "Jarvis, raccontami il mito", "CIELO_MITO"], ["SENSO", "Jarvis, che senso ha?", "CIELO_SENSO"]];
  const RIGHE = [["ora", "ORA", ["ADESSO", "19", "22", "0", "3", "5"], (v) => { scelta.ora = v; cieloOraScelta(v); }], ["scritta", "SCRITTA",''')
cambia('''pan.id = "scelte"; pan.innerHTML = RIGHE.map(''','''pan.id = "scelte"; pan.innerHTML = `<div class="fila"><span>CIELO</span><div>${PROVE_CIELO.map(([n], i) => `<button type="button" data-c="${i}">${n}</button>`).join("")}</div></div>` + RIGHE.map(''')
cambia('''suona("aTick"); if (b.dataset.f) { const f = b.dataset.f;''','''suona("aTick"); if (b.dataset.c) { document.getElementById("foglioVive")?.remove(); const [, f, p] = PROVE_CIELO[+b.dataset.c]; cieloProva(f, p); return; } if (b.dataset.f) { const f = b.dataset.f;''')
open(FUORI,'w',encoding='utf-8').write(t)
print('index.html',len(t.encode()),'· cielo.js',len(js.encode()))
