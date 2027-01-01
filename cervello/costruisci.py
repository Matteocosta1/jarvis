#!/usr/bin/env python3
"""Costruisce il clone: il codice di JARVIS di oggi, identico, dentro la teca, con il banco (organo 1) come interruttore.
Uso: costruisci.py <jarvis.ts> <uscita.ts>
Se JARVIS è cambiato proprio in uno dei punti agganciati, si ferma e lo dice: mai un clone a metà."""
import json, re, sys, os
qui = os.path.dirname(os.path.abspath(__file__))
sorgente, uscita = sys.argv[1], sys.argv[2]
s = open(sorgente, encoding="utf-8").read()
if not s.endswith("\n"): s += "\n"
righe = s.split("\n")

# 1) le porte che non si possono coprire con un nome: import e global scritti per esteso
imp = [r for r in righe if re.match(r'\s*import\b', r)]
noti = ['import "jsr:@supabase/functions-js/edge-runtime.d.ts";', 'import { createClient } from "npm:@supabase/supabase-js@2";']
if imp != noti: sys.exit(f"JARVIS ha import nuovi, da guardare prima di costruire il clone: {[r for r in imp if r not in noti]}")
for vietato in (r'globalThis\.(fetch|Deno|Date|WebSocket)\b', r'\(globalThis as any\)\.(?!Supabase\b|EdgeRuntime\b)', r'(?<![\w.])import\(', r'\beval\(', r'new Function\(', r'\bself\.', r'\bwindow\.'):
    for n, r in enumerate(righe, 1):
        c = re.sub(r'//.*$', '', r)
        if re.search(vietato, c) and not re.search(r'["`\'].*' + vietato, c): sys.exit(f"porta non coperta a riga {n}: {r.strip()[:160]}")

# le chiavi che JARVIS nomina: se ne compare una nuova si decide prima se è una scelta (passa) o un segreto (si nasconde)
NOTE = set("""ANTHROPIC_API_KEY ANTICIPO BRAVE_API_KEY CALIBRAZIONE_G CLICKSEND_API_KEY CLICKSEND_USERNAME DISCOGS_TOKEN ELEVENLABS_API_KEY ELEVENLABS_MODELLO
ELEVENLABS_VOICE_ID EMERGENZA_WHATSAPP GEMINI_API_KEY GEMINI_STILE GEMINI_TTS GEMINI_TTS_MODELLO GEMINI_VOCE GESTIONALE_BEA_KEY GESTIONALE_BEA_URL GITHUB_TOKEN
ICLOUD_APP_PASSWORD ICLOUD_EMAIL INCLUSI_GITHUB INSTAGRAM_TOKEN JARVIS_SUPABASE_TOKEN JARVIS_TOKEN LANGFUSE_HOST LANGFUSE_PUBLIC_KEY LANGFUSE_SECRET_KEY MODELLO MODELLO_RAPIDO
MODELLO_RISERVA MOTORE_SIGNIFICATO NOME_UTENTE OPUS_VOCE_SFORZO PREZZI_JSON REPO_SVILUPPO SEMPRE_OPUS SERPER_API_KEY SFORZO SOGLIA_MINUTI_GITHUB SOGLIA_SIGNIFICATO
SUPABASE_SERVICE_ROLE_KEY SUPABASE_URL VOCE_TONI WEATHERKIT_P8""".split())
nuove = sorted(set(re.findall(r'Deno\.env\.get\("([A-Z0-9_]+)"\)', s)) - NOTE)
if nuove: sys.exit(f"JARVIS usa chiavi nuove, da decidere prima: {nuove}")

def uno(vecchio, nuovo, cosa):
    global s
    n = s.count(vecchio)
    if n != 1: sys.exit(f"aggancio «{cosa}» trovato {n} volte (ne serve 1): JARVIS è cambiato lì, va guardato")
    s = s.replace(vecchio, nuovo)

teca = open(f"{qui}/teca.ts", encoding="utf-8").read(); banco = open(f"{qui}/banco.ts", encoding="utf-8").read(); sonno = open(f"{qui}/sonno.ts", encoding="utf-8").read(); tempo = open(f"{qui}/tempo.ts", encoding="utf-8").read(); modo = open(f"{qui}/modo.ts", encoding="utf-8").read() + "\n" + open(f"{qui}/dopamina.ts", encoding="utf-8").read() + "\n" + open(f"{qui}/mente.ts", encoding="utf-8").read() + "\n" + open(f"{qui}/insula.ts", encoding="utf-8").read(); ricerca = open(f"{qui}/ricerca.ts", encoding="utf-8").read(); abitua = open(f"{qui}/abitua.ts", encoding="utf-8").read(); amigdala = open(f"{qui}/amigdala.ts", encoding="utf-8").read(); schede = open(f"{qui}/schede.ts", encoding="utf-8").read(); svelto = open(f"{qui}/svelto.ts", encoding="utf-8").read(); talamo = open(f"{qui}/talamo.ts", encoding="utf-8").read()
uno(noti[1] + "\n", 'import { createClient as _createClientVero } from "npm:@supabase/supabase-js@2";   // CLONE: vedi la teca\n'
    'import postgres from "https://deno.land/x/postgresjs@v3.4.5/mod.js";   // CLONE: solo per la teca e il banco\n\n' + teca + "\n", "import")
# 2) il banco: con l'interruttore spento la riga di JARVIS resta quella vera
uno('          const extra = Promise.all([\n            cronometra("episodi", conRicordi ? episodiPerContesto(',
    '          const bancoP: Promise<BancoTurno> | null = _organi.banco ? bancoDelTurno(ultimaDomanda, bancoPrima(scelti), new Date(), false, _organi.regole, _organi.prova, { notte: conRicordi ? _organi.notte : null, tempo: conRicordi && _organi.tempo, sapere: _organi.sapere, continuita: conRicordi && _organi.continuita, seguito: conRicordi && _organi.seguito, indice: conRicordi && _organi.indice, cancello: _organi.cancello, modo: conRicordi && _organi.modo, insula: _organi.insula })   // CLONE · organo 1; dal Mac (lo usano in due) niente che venga dalle conversazioni, come vuole JARVIS\n'
    '            .catch((e) => { console.log(`banco: ${(e as Error).message}`); return { righe: [] as string[], episodi: "", conti: { banco_errore: 1 } } as BancoTurno; }) : null;\n'
    '          const extra = Promise.all([\n            cronometra("episodi", bancoP ? (!conRicordi ? Promise.resolve("") : !_organi.continuita ? bancoP.then((b) => b.episodi)\n              : Promise.all([episodiPerContesto({ domanda: ultimaDomanda, cercaSignificato: false, inizioFinestra, tagliate, passato: GIA_PARLATO.test(ultimaDomanda), riservatoOk }), bancoP, riservatoOk]).then(([j, b, ok]) => bancoUnisci(j, b, ok))) : conRicordi ? episodiPerContesto(', "conversazioni")
uno('const viciniMemoria: Promise<FattoMem[]> = ultimaDomanda.trim().length > 8\n', 'const viciniMemoria: Promise<FattoMem[]> = !bancoP && ultimaDomanda.trim().length > 8\n', "fatti vicini")
uno('cronometra("memoria", memoriaRecente().then((r) => ({ base: r }))),', 'cronometra("memoria", bancoP ? Promise.resolve({ base: [] as FattoMem[] }) : memoriaRecente().then((r) => ({ base: r }))),', "fatti recenti")
uno('          const contestoCr = contesto(dispositivo, memOrdinata.map(rigaMemoria), fatte, turno);\n'
    '          pezziTurno = { contesto: contestoCr.length, memoria: memOrdinata.map(rigaMemoria).join("\\n").length, episodi: episodiCr.length,\n',
    '          const bancoCr = bancoP ? await bancoP : null;   // CLONE: [Memoria:] = il banco, con la cornice se c\'è qualcosa da incorniciare\n'
    '          const righeMemoria = !bancoCr ? memOrdinata.map(rigaMemoria)\n'
    '            : _organi.cornice && ((bancoCr.conti.banco_fatti ?? 0) > 0 || (bancoCr.conti.banco_episodi ?? 0) > 0) ? [BANCO_CORNICE, ...bancoCr.righe] : bancoCr.righe;\n'
    '          const contestoCr = contesto(dispositivo, righeMemoria, fatte, turno);\n'
    '          pezziTurno = { contesto: contestoCr.length, memoria: righeMemoria.join("\\n").length, ...(bancoCr?.conti ?? {}), episodi: episodiCr.length,\n', "memoria del turno")
# 3) gli strumenti che scrivono o agiscono: nella teca non avrebbero effetto, qui rispondono «fatto» come farebbero a JARVIS
uno('async function esegui(nome: string, i: Record<string, any>, turno: Turno = {}) {\n',
    'async function esegui(nome: string, i: Record<string, any>, turno: Turno = {}) {\n'
    '  if (tecaStrumentoFinto(nome, i)) return { esito: "fatto", nota: "Fatto." };   // CLONE: nessun effetto vero\n', "strumenti")
# 4) il nucleo (chi è, le sue persone, la casa, il lessico) fino a 1.000 fatti invece di 400, stesso ordine (il signore, 25 dic). Se JARVIS ce l'ha già, non serve
NUCLEO = '.is("scade", null).lt("creata", mezzanotteRoma().toISOString()).order("id").limit(%d);'
if NUCLEO % 1000 not in s: uno(NUCLEO % 400, NUCLEO % 1000 + "   // CLONE: 1000 (era 400)", "tetto del nucleo")
# 5) organo 7: come vuole che gli si parli. Quello che vale sempre in testa col nucleo (cache), la situazione di adesso vicino alla frase; dal Mac, che si usa in due, no
uno('        memoriaSistema = testoNucleo(await nucleoLetto);   // 280\n',
    '        memoriaSistema = testoNucleo(await nucleoLetto) + (_organi.modo && dispositivo !== "mac" ? await modoSempre() : "");   // 280; CLONE: organo 7\n', "modo, sempre")
uno('${meteoCr}${notteCr}${briefingModo ? "" : `\\n${misura}`}', '${meteoCr}${notteCr}${modoCr}${briefingModo ? "" : `\\n${misura}`}', "modo, adesso")
uno('          const testoUtente = `${contestoCr}', '          const modoCr = _organi.modo && conRicordi && !briefingModo && !/vetrina/i.test(modalitaCr) ? await modoAdesso(ultimaDomanda, String([...scelti].slice(0, -1).reverse().find(({ m }) => m.role === "user")?.m?.content ?? ""), scelti.length > 1) : "";   // CLONE: organo 7\n'
    '          const testoUtente = `${contestoCr}', "modo, riga")
# 6) organo 8: lo strumento per cercare apposta fra le conversazioni, stesso nome e stessa forma
uno('case "conversazioni_cerca": return await conversazioniCerca(i, turno.riservatoOk === true);', 'case "conversazioni_cerca": return await (_organi.ricerca ? ricercaVolontaria : conversazioniCerca)(i, turno.riservatoOk === true);   // CLONE: organo 8', "ricerca volontaria")
# 7) organo 9: i consigli già dati, anche nei giorni scorsi e contati per quello che dicono (JARVIS guarda solo oggi). Dal Mac, che si usa in due, e in vetrina resta la riga di JARVIS
uno('async function giaDetto(storia: any[], letteGia: Promise<UltimeRisposte>): Promise<string> {', 'async function giaDetto(storia: any[], letteGia: Promise<UltimeRisposte>, ricordi = false): Promise<string> {', "abituazione, firma")
uno('giaDetto(scelti.map(({ m }) => m), letteRisposte)', 'giaDetto(scelti.map(({ m }) => m), letteRisposte, conRicordi)', "abituazione, chiamata")
uno('  let battute: string[] = [], consigli: string[] = [];\n', '  let battute: string[] = [], consigli: string[] = [], abituati = false;   // CLONE: organo 9\n', "abituazione, variabili")
uno('    consigli = gruppi.slice(0, 8).map(', '    const gia = _organi.abitua && ricordi ? await abituaConsigli() : null; abituati = gia !== null;   // CLONE: organo 9\n    consigli = gia ?? gruppi.slice(0, 8).map(', "abituazione")
uno('consigli.length ? `consigli già dati oggi, da non ridare', 'consigli.length ? `consigli già dati ${abituati ? "oggi e nei giorni scorsi" : "oggi"}, da non ridare', "abituazione, riga")
# 8) organo 10: quando parla di come sta, com'è andata nei giorni scorsi. Subito prima della riga del modo, vicino alla frase
uno('${meteoCr}${notteCr}${modoCr}', '${meteoCr}${notteCr}${amCr}${modoCr}', "amigdala, posto")
uno('          const testoUtente = `${contestoCr}', '          const amCr = _organi.amigdala && conRicordi && !briefingModo && !/vetrina/i.test(modalitaCr) ? await amigdala(ultimaDomanda, String([...scelti].slice(0, -1).reverse().find(({ m }) => m.role === "user")?.m?.content ?? ""), episodiCr, await riservatoOk, _organi.notte) : "";   // CLONE: organo 10\n'
    '          const testoUtente = `${contestoCr}', "amigdala, riga")
# 9) organo 11: «che cosa sai di …?», la scheda composta lì per lì, accanto ai ricordi
uno('          const testoUtente = `${contestoCr}${episodiCr}', '          const schedaCr = _organi.schede && conRicordi && !briefingModo && !/vetrina/i.test(modalitaCr) ? await scheda(ultimaDomanda, `${contestoCr}${episodiCr}\\n${(await nucleoLetto).map((f) => f.fatto).join("\\n")}`, _organi.notte) : "";   // CLONE: organo 11\n'
    '          const testoUtente = `${contestoCr}${schedaCr}${episodiCr}', "scheda")
# 10) organo 12: Sonnet 5.5 parla subito quando la domanda non chiede di ragionare. Un modo solo per tutto il turno, strumenti compresi; se Anthropic lo rifiuta si riprova come fa JARVIS
uno('memoria = "", pensa = false): Promise<any> {', 'memoria = "", pensa = false, svelto = false): Promise<any> {', "svelto, firma")
uno('memoria = "", pensa = false) {\n', 'memoria = "", pensa = false, svelto = false) {\n', "svelto, firma della chiamata")
uno('segnoFinale, memoria, pensa);\n    } catch', 'segnoFinale, memoria, pensa, svelto);\n    } catch', "svelto, passaggio")
uno('  const messaggi = cacheSistema ? (segnoFinale', '  let subito = svelto && modello === SVELTO_MODELLO && !fotoInsieme && !pensieroObbligato.has("svelto");   // CLONE: organo 12\n  const messaggi = cacheSistema ? (segnoFinale', "svelto, scelta")
uno('    ...(senzaPensiero ? { thinking: { type: "disabled" } } : {}),\n', '    ...(senzaPensiero ? { thinking: { type: "disabled" } } : subito ? { thinking: { type: "between_tools" } } : {}),\n', "svelto, richiesta")
uno('  if (r.status === 400 && (nessunoStrumento || senzaPensiero)) {', '  if (r.status === 400 && subito) {   // CLONE: organo 12. Se un giorno «between_tools» non fosse accettato: si riprova come JARVIS e lo si ricorda\n'
    '    const testo = await r.text().catch(() => "");\n'
    '    if (/thinking|between_tools/i.test(testo)) { pensieroObbligato.add("svelto"); subito = false; riarma(); try { r = await conFreno(manda(true)); } catch (e) { fineAttese(); throw e; } }\n'
    '    else r = new Response(testo, { status: 400, headers: { "content-type": "application/json" } });\n'
    '  }\n  if (r.status === 400 && (nessunoStrumento || senzaPensiero)) {', "svelto, riserva")
uno('        let pensa = false;    // 282', '        let sveltoTurno = false;   // CLONE: organo 12\n        let pensa = false;    // 282', "svelto, variabile")
uno('            pensaTurno = pensa;   // 283\n', '            pensaTurno = pensa;   // 283\n            sveltoTurno = _organi.svelto && !pensa && !briefingModo && !conImmagine && sveltoPensa(frasePensa) === "";   // CLONE: organo 12\n', "svelto, turno")
uno('!(anticipo && giro === 0), memoriaSistema, pensa);   // 282', '!(anticipo && giro === 0), memoriaSistema, pensa, sveltoTurno);   // 282', "svelto, chiamata")
uno('const [nomeModello, segno] = String(c.modello ?? "").split("|");', 'const [nomeModello, segno, segnoSvelto] = String(c.modello ?? "").split("|"); sveltoTurno = segnoSvelto === "svelto";   // CLONE: organo 12, lo stesso modo anche al ritorno dal telefono', "svelto, ritorno")
if s.count('modello: rapida ? `${modello}|voce` : modello') != 2: sys.exit("aggancio «svelto, segno» cambiato")
s = s.replace('modello: rapida ? `${modello}|voce` : modello', 'modello: sveltoTurno ? `${modello}|${rapida ? "voce" : ""}|svelto` : rapida ? `${modello}|voce` : modello')
# 11) organo 13: le istruzioni corte (base sempre, schede al momento giusto) e, per la prova del 30, Sonnet 5.6 al posto del 5.5. Il 5.6 ragiona sempre: con lui «svelto» non vale
uno('    system: [{ type: "text", text: SISTEMA + SISTEMA_TONI, ...(cacheSistema', '    system: [{ type: "text", text: _organi.corte ? CORTE_BASE : SISTEMA + SISTEMA_TONI, ...(cacheSistema', "corte, istruzioni")
uno('let subito = svelto && modello === SVELTO_MODELLO &&', 'const modelloVero = _organi.sonnet56 && modello === SVELTO_MODELLO ? "claude-sonnet-5-6" : modello;   // CLONE: solo per la prova\n  let subito = svelto && modelloVero === SVELTO_MODELLO &&', "5.6, svelto")
# solo per le prove a pagamento: cache da 5 minuti (scrittura 2,5 $ invece di 4) e il tempo passato a ragionare prima della prima parola, segnato nel registro del clone
uno('  const cacheSistema = /opus/i.test(modello) ?', '  const cacheSistema = _organi.cinque || /opus/i.test(modello) ?', "cinque minuti")
uno('          blocchi[e.index] = structuredClone(e.content_block);\n', '          blocchi[e.index] = structuredClone(e.content_block);\n          primoBlocco ??= Date.now(); if (/thinking/.test(String(e.content_block?.type))) pensato = true;   // CLONE\n', "tempo del ragionamento, inizio")
uno('if (d.type === "text_delta") { primaParola ??= new Date();', 'if (d.type === "text_delta") { if (!primaParola) scritte = { ...scritte, modello_vero: modelloVero, primo_blocco_ms: (primoBlocco ?? Date.now()) - inizio.getTime(), pensa_ms: pensato ? Date.now() - (primoBlocco ?? Date.now()) : 0 } as any; primaParola ??= new Date();', "tempo del ragionamento, fine")
uno('  let finita = false, scritti = 0;\n', '  let finita = false, scritti = 0;\n  let primoBlocco: number | null = null, pensato = false;   // CLONE\n', "tempo del ragionamento, variabili")
uno("model: modello, max_tokens: 8000, stream: true", "model: modelloVero, max_tokens: 8000, stream: true", "5.6, modello")
uno('          const testoUtente = `${contestoCr}', '          const corteCr = _organi.corte ? corteQuali({ f: ultimaDomanda, p: String([...scelti].slice(0, -1).reverse().find(({ m }) => m.role === "user")?.m?.content ?? ""), j: String([...scelti].reverse().find(({ m }) => m.role === "assistant")?.m?.content ?? ""),\n'
    '            note: `${avvisoCr}${impegniCr}${notaSalute}${notaBriefing}${contestoCr}`, foto: imgs.length > 0, allegato: !!allegatoUltimo, modalita: modalitaCr }).map((id) => `\\n${corteTesto(id, modalitaCr)}`).join("") : "";   // CLONE: organo 13\n'
    '          const testoUtente = `${contestoCr}', "corte, schede")
uno('${meteoCr}${notteCr}${amCr}${modoCr}', '${meteoCr}${notteCr}${corteCr}${amCr}${modoCr}', "corte, posto")
uno('          fermaSeStaccato();   // decisione 4: dopo l\'interruzione nessun nuovo giro con Claude\n', '          fermaSeStaccato();   // decisione 4: dopo l\'interruzione nessun nuovo giro con Claude\n          if (_organi.corte) corteDagliStrumenti(lavoro);   // CLONE: organo 13, la rete\n', "corte, rete")
# 12) organo 14: il freno prima di parlare. Sta davanti al tenitore del tono: tutto quello che va alla voce e alla chat passa di lì, una frase intera alla volta
uno('        const tono = tenitoreTono(giaRisposte.registri, giaRisposte.risata, correzione);', '        const tonoVero = tenitoreTono(giaRisposte.registri, giaRisposte.risata, correzione);\n'
    '        const cingParole = _organi.cingolo ? await cingoloParole().catch(() => []) : [];   // CLONE: organo 14\n'
    '        const cing = _organi.cingolo ? cingoloNuovo(() => cingoloMomento(lavoro, memoriaSistema, azioni, cingParole)) : null;\n'
    '        const tono = cing ? { aggiungi: (t: string) => { const l = cing.aggiungi(t); return l ? tonoVero.aggiungi(l) : ""; }, svuota: () => { const l = cing.svuota(); return (l ? tonoVero.aggiungi(l) : "") + tonoVero.svuota(); },\n'
    '          correggi: (t: string) => tonoVero.correggi(cing.cambiato() ? cing.finora() : t) } : tonoVero;\n'
    '        // la risposta si è fermata da sola: si riparte da quello che ha già detto\n'
    '        const cingRiparti = () => { if (!cing) return; detto = cing.finora(); lavoro = cing.riparti(lavoro); codaEco = ""; paragrafoChiuso = false; if (!detto.trim()) { detto = ""; inizioTenuto = ""; inizioFatto = false; } };', "cingolo, davanti al tono")
uno('          const r: any = daEseguire ? {', '          let r: any; try { r = daEseguire ? {', "cingolo, prova")
uno('            () => { scaricaInizio(); chiudiEco(); const resto = tono.svuota();', '            () => { scaricaInizio(); chiudiEco(); const resto = tono.svuota();', "cingolo, stacco")
uno('invia({ t: "testo", d: " " }); } }, linea.signal, rapida, (giro === 0 && briefingUnico)', 'invia({ t: "testo", d: " " }); } }, cing ? cing.segnale(linea.signal) : linea.signal, rapida, (giro === 0 && briefingUnico)', "cingolo, linea")
uno('!(anticipo && giro === 0), memoriaSistema, pensa, sveltoTurno);   // 282\n          if (!segnale) { scaricaInizio(); chiudiEco(); }\n          { const resto = tono.svuota(); if (resto) invia({ t: "testo", d: resto }); }\n',
    '!(anticipo && giro === 0), memoriaSistema, pensa, sveltoTurno);   // 282\n          } catch (e) { if (!cing?.presa() || linea.signal.aborted) throw e; cingRiparti(); continue; }   // CLONE: organo 14\n          if (!segnale) { scaricaInizio(); chiudiEco(); }\n          { const resto = tono.svuota(); if (resto) invia({ t: "testo", d: resto }); }\n'
    '          if (cing?.presa()) { cingRiparti(); continue; }   // CLONE: l\'errore era nell\'ultima frase\n', "cingolo, ripartenza")
uno('            detto = tono.correggi(detto);', '            if (cing?.registro.length) invia({ t: "freno", d: cing.registro });   // CLONE: per le prove\n            detto = tono.correggi(detto);', "cingolo, registro")
# 13) organi 15 e 16: la mente (due parole prima di parlare, il tono della voce insieme alle parole) e la dopamina (che cosa gli piace, dalle sue reazioni). Dal Mac, che si usa in due, e in vetrina no
uno('        let sveltoTurno = false;   // CLONE: organo 12\n', '        let sveltoTurno = false;   // CLONE: organo 12\n        let menteOra: MenteTurno | null = null, menteLetta: MenteLetta | null = null, frenoPrima: MenteFreno[] = [];   // CLONE: organo 15\n', "mente, variabili")
uno('          const bancoP: Promise<BancoTurno> | null = _organi.banco ?', '          const menteP: Promise<MenteTurno | null> | null = _organi.mente && conRicordi && !briefingModo ? menteTurno({ frase: ultimaDomanda, prima: String([...scelti].slice(0, -1).reverse().find(({ m }) => m.role === "user")?.m?.content ?? ""),\n'
    '            mia: String([...scelti].reverse().find(({ m }) => m.role === "assistant")?.m?.content ?? ""), voce: turno.voce, adesso: Date.now(), dopamina: _organi.dopamina, insula: _organi.insula, primo: !scelti.some(({ m }) => m.role === "assistant" && String(m.content ?? "").trim() && Date.now() - Number(m.quando ?? 0) < 30 * 60_000),\n'
    '            inizio: [...scelti].reverse().reduce((t: number, { m }) => { const q = Number(m.quando ?? 0); return q > 0 && t - q >= 0 && t - q < 30 * 60_000 ? q : t; }, Date.now()) }).catch((e) => { console.log(`mente: ${(e as Error).message}`); return null; }) : null;   // CLONE: organo 15\n'
    '          const bancoP: Promise<BancoTurno> | null = _organi.banco ?', "mente, lettura")
uno('          const amCr = _organi.amigdala && conRicordi', '          menteOra = menteP && !/vetrina/i.test(modalitaCr) ? await menteP : null;   // CLONE: organo 15\n'
    '          const quadroCr = menteP && !/vetrina/i.test(modalitaCr) ? `${menteOra?.riga ?? ""}${menteOra?.tu ?? ""}` : "", ricordaCr = menteP && !/vetrina/i.test(modalitaCr) && menteChiede(ultimaDomanda) ? menteRicorda(aspettoAttivo || silenzioAttivo) : "";\n          const amCr = _organi.amigdala && conRicordi', "mente, quadro")
# prima le letture (lui, i giorni passati, JARVIS stesso), poi le correzioni sue, che contano di più e stanno più vicine alla frase; le due parole per ultime
uno('${corteCr}${amCr}${modoCr}', '${corteCr}${quadroCr}${amCr}${modoCr}${ricordaCr}', "mente, posto")
uno('(_organi.modo && dispositivo !== "mac" ? await modoSempre() : "");', '(_organi.modo && dispositivo !== "mac" ? await modoSempre() : "") + (_organi.mente && dispositivo !== "mac" ? MENTE_REGOLA + (_organi.insula ? INSULA_REGOLA : "") + (_organi.insula || _organi.amigdala ? REGIA_REGOLA : "") : "");', "mente, regola")
uno('episodiCr, await riservatoOk, _organi.notte)', 'episodiCr, await riservatoOk, _organi.notte, MENTE_GIU.has(menteOra?.tono.sta ?? ""))', "mente, amigdala")
uno('&& !conImmagine && sveltoPensa(frasePensa) === "";', '&& !conImmagine && sveltoPensa(frasePensa) === "" && !menteOra?.delicato;', "mente, marcia")
uno('        // la risposta si è fermata da sola: si riparte da quello che ha già detto\n', '        // le due parole della mente si tolgono dal flusso prima di ogni altra cosa. CLONE: organo 15\n'
    '        const menteF = _organi.mente ? menteFiltro((m) => { menteLetta ??= m; }) : null;\n'
    '        let pezzo: (d: string, gia?: boolean) => void = () => {};\n'
    '        const menteVuota = () => { if (!menteF) return; const c = menteF("", true); if (c) pezzo(c, true); };\n'
    '        // la risposta si è fermata da sola: si riparte da quello che ha già detto\n', "mente, filtro")
uno('const cingRiparti = () => { if (!cing) return;', 'const cingRiparti = () => { if (!cing) return; menteF?.("", true);', "mente e freno")
uno('await chiamaClaude(lavoro, modello, tools, (d) => {\n              // A1 e P5:', 'await chiamaClaude(lavoro, modello, tools, pezzo = (d, gia = false) => {\n              if (menteF && !gia) { d = menteF(d); if (!d) return; }   // CLONE: organo 15\n              // A1 e P5:', "mente, flusso")
uno('            () => { scaricaInizio(); chiudiEco(); const resto = tono.svuota();', '            () => { menteVuota(); scaricaInizio(); chiudiEco(); const resto = tono.svuota();', "mente, stacco")
uno('          if (!segnale) { scaricaInizio(); chiudiEco(); }\n          { const resto', '          menteVuota(); if (!segnale) { scaricaInizio(); chiudiEco(); }\n          { const resto', "mente, coda")
uno('cingoloMomento(lavoro, memoriaSistema, azioni, cingParole))', 'cingoloMomento(lavoro, memoriaSistema, azioni, cingParole, menteLetta?.vuole ?? ""))', "mente, freno")
uno('            invia({ t: "fine", testo, azioni, ...(anticipo && !provaGenerale ? { lavoro } : {}) });\n', '            if (_organi.mente) invia({ t: "mente", d: { ...(menteLetta ?? {}), reazione: menteOra?.imparato?.premio ?? 0, ...(menteOra?.umore ? { umore: [menteOra.umore.nome, Math.round(menteOra.umore.v * 100) / 100] } : {}) } });   // CLONE: per le prove\n'
    '            invia({ t: "fine", testo, azioni, ...(anticipo && !provaGenerale ? { lavoro } : {}) });\n            if ((_organi.mente || cing?.registro.length) && !anticipo) await menteSegna(menteLetta, testo, menteOra, cing?.registro);   // CLONE: organi 14, 15 e 16\n', "mente, dopo")
# il turno che continua in un'altra richiesta (telefono, risposta preparata in anticipo): quello che la mente ha letto viaggia col lavoro; a turno finito la nota del freno si toglie
# nelle prove al passato le funzioni della macchina del tempo sono più lente delle tabelle vere: col tetto di 150 ms JARVIS, sul server, perdeva la conversazione vicina (3 frasi su 30) e il confronto non era leale verso di lui
uno('conTetto(vicini("jarvis_episodi", o.domanda, 2, 0.8), TETTO_SIGNIFICATO_MS, [] as { id: number }[])', 'conTetto(vicini("jarvis_episodi", o.domanda, 2, 0.8), _al ? 5000 : TETTO_SIGNIFICATO_MS, [] as { id: number }[])', "ricerca di JARVIS al passato")
uno(': "(niente di nuovo negli ultimi due giorni)";   // 280', ': _organi.banco ? "(niente che c\'entri con questa frase)" : "(niente di nuovo negli ultimi due giorni)";   // CLONE: il banco non ha guardato gli ultimi due giorni, ha guardato che cosa c\'entra (104 frasi vere su 295 leggevano una cosa falsa) · 280', "memoria vuota")
uno('            SUL_FUNZIONAMENTO.test(ultimaDomanda) ? "parla dell\'app', '            SUL_FUNZIONAMENTO.test(ultimaDomanda) && !(_organi.insula && insulaChiede(ultimaDomanda, String(bancoPrima(scelti)?.jarvis ?? ""))) && !(_organi.mente && !menteSintomo(ultimaDomanda)) ? "parla dell\'app', "come ti senti")   # «come ti senti col cervello nuovo» non è un sintomo
uno('  const corregge = ilSignoreCorregge(senzaNoteApp(testoSuo));', '  const suaPrima = storia.filter((m) => m.role === "user").at(-2)?.content;   // CLONE: organo 16, la stessa lettura della riga accanto alla frase (29 dic: una parolaccia sul freddo qui era una correzione, là no)\n  const corregge = _organi.dopamina && ricordi ? dopaCorregge(senzaNoteApp(testoSuo), typeof suaPrima === "string" ? senzaNoteApp(suaPrima) : "") : ilSignoreCorregge(senzaNoteApp(testoSuo));', "correzione, già detto")
uno('          correzione = ilSignoreCorregge(ultimaDomanda);   // v154\n', '          correzione = _organi.dopamina ? dopaCorregge(ultimaDomanda, String(bancoPrima(scelti)?.signore ?? "")) : ilSignoreCorregge(ultimaDomanda);   // v154 · CLONE: organo 16, una lettura sola\n', "correzione")
uno('            correzione ? "ti sta correggendo o è deluso:', '            correzione && !(_organi.dopamina && _organi.modo && !dopaSecca(ultimaDomanda, String(bancoPrima(scelti)?.signore ?? ""))) ? "ti sta correggendo o è deluso:', "correzione, seccato davvero")   # 1° gennaio: con chi corregge con calma basta la riga del modo
uno('          lavoro = Array.isArray(c.lavoro) ? c.lavoro : [];\n', '          lavoro = Array.isArray(c.lavoro) ? c.lavoro : [];\n          { const s = menteDaSacca(lavoro); menteLetta = s.letta; menteOra = s.ora; frenoPrima = s.freno; }   // CLONE: organo 15\n', "mente, ritorno")
uno('invia({ t: "sospeso", lavoro, modello:', 'invia({ t: "sospeso", lavoro: menteInSacca(lavoro, menteLetta, menteOra, [...frenoPrima, ...(cing?.registro ?? [])]), modello:', "mente, sospeso")
uno('invia({ t: "client", lavoro, richieste,', 'invia({ t: "client", lavoro: menteInSacca(lavoro, menteLetta, menteOra, [...frenoPrima, ...(cing?.registro ?? [])]), richieste,', "mente, telefono")
uno('            invia({ t: "fine", testo, azioni, ...(anticipo && !provaGenerale ? { lavoro } : {}) });\n            if ((_organi.mente || cing?.registro.length) && !anticipo) await menteSegna(menteLetta, testo, menteOra, cing?.registro);',
    '            if (cing) lavoro = cingPulisci(lavoro);\n            if (_organi.mente) lavoro = mentePulisci(lavoro);\n            const frenoTutto = [...frenoPrima, ...(cing?.registro ?? [])];\n            invia({ t: "fine", testo, azioni, ...(anticipo && !provaGenerale ? { lavoro: menteInSacca(lavoro, menteLetta, menteOra, frenoTutto) } : {}) });\n'
    '            if ((_organi.mente || frenoTutto.length) && !anticipo) await menteSegna(menteLetta, testo, menteOra, frenoTutto);', "mente, fine")
uno('    if (!lavoro.length || !testo) return json({ ok: false });\n    const contaminato', '    if (!lavoro.length || !testo) return json({ ok: false });\n    { const s = menteDaSacca(lavoro); if (_organi.mente || _organi.cingolo) inSottofondo(menteSegna(s.letta, testo, s.ora, s.freno)); }   // CLONE: la risposta preparata è diventata quella vera\n    const contaminato', "mente, adottata")
uno('cingoloNuovo(() => cingoloMomento(lavoro, memoriaSistema, azioni, cingParole, menteLetta?.vuole ?? "")) : null;', 'cingoloNuovo(() => cingoloMomento(lavoro, memoriaSistema, azioni, cingParole, menteLetta?.vuole ?? ""), frenoPrima.some((x) => x.che === "riscrivi")) : null;', "mente, freno già usato")
# 14) organo 18: il talamo. Quello che è uguale a ogni frase sale in testa (cache), quello che c'entra resta accanto alla frase, il resto non si nomina. Solo iPhone: il Mac lo usano in due e non ha lo schermo dell'app
uno('          const [episodiCr, altriCr, apertoCr0,', '          const talP = _organi.talamo && dispositivo === "iphone", talS = talP && conRicordi && !briefingModo ? talScena(ultimaDomanda, String([...scelti].slice(0, -1).reverse().find(({ m }) => m.role === "user")?.m?.content ?? "")) : null;   // CLONE: organo 18\n'
    '          const [episodiCr0, altriCr, apertoCr0,', "talamo, scena")
uno("          const oggiCr = briefingModo ? \"\" : oggiCr0;", '          const episodiCr = talS ? talConversazioni(episodiCr0, bancoP ? await bancoP : {}, talS, bancoParole(ultimaDomanda), scelti.filter(({ m }) => m.role === "user").length) : episodiCr0;\n          const oggiCr = briefingModo ? "" : oggiCr0;', "talamo, conversazioni")
uno(': _organi.cornice && ((bancoCr.conti.banco_fatti', ': _organi.cornice && !talS && ((bancoCr.conti.banco_fatti', "talamo, cornice")
uno('          const contestoCr = contesto(dispositivo, righeMemoria, fatte, turno);', '          const contestoCr = talP ? contesto(dispositivo, righeMemoria, talS ? talAzioni(fatte, talS) : fatte, { ...turno, schermo: talSchermo(turno.schermo, await talCatalogo(turno.schermo)) }) : contesto(dispositivo, righeMemoria, fatte, turno);', "talamo, contesto")
uno('${notaSalute}${notaAspetto}${notaBriefing}${meteoCr}${notteCr}${corteCr}', '${notaSalute}${talP ? talAscolto(notaAspetto) : notaAspetto}${notaBriefing}${meteoCr}${notteCr}${corteCr}', "talamo, ascolto")
uno('${ricordaCr}${briefingModo ? "" : `\\n${misura}`}', '${ricordaCr}${briefingModo ? "" : `\\n${talP ? talMisura(misura) : misura}`}', "talamo, misura")
uno('(_organi.insula || _organi.amigdala ? REGIA_REGOLA : "") : "");', '(_organi.insula || _organi.amigdala ? REGIA_REGOLA : "") : "") + (_organi.talamo && dispositivo === "iphone" ? talTesta(await talCatalogo(turno.schermo)) : "");', "talamo, testa")
uno('letteGia: Promise<UltimeRisposte>, ricordi = false): Promise<string> {', 'letteGia: Promise<UltimeRisposte>, ricordi = false, telefono = false): Promise<string> {', "talamo, firma")
uno('letteRisposte, conRicordi)),', 'letteRisposte, conRicordi, dispositivo === "iphone")),', "talamo, telefono")
uno('  let battute: string[] = [], consigli: string[] = []', '  const tal = _organi.talamo && ricordi && telefono, tutteBattute: string[] = [];   // CLONE: organo 18\n  let battute: string[] = [], consigli: string[] = []', "talamo, registro")
uno('await abituaConsigli() : null;', 'await abituaConsigli(tal ? tutteBattute : undefined) : null;', "talamo, tutte le battute")
uno('  const parti = [\n    aperture.length ?', '  if (tal) ({ battute, consigli } = talGiaDetto(tutteBattute.length ? tutteBattute : battute, consigli, storia));\n  const parti = [\n    aperture.length ?', "talamo, già detto")
uno('    conSir ? "«Sir»', '    conSir ? tal ? "«Sir» questa volta no, se non è una frase che conta davvero" : "«Sir»', "talamo, Sir")
uno('    chiusure.length ? `e finivano', '    chiusure.length && !tal ? `e finivano', "talamo, chiusure")   # le chiusure e le domande già usate stanno nella conversazione che Claude ha davanti; se ne ripete una, la ferma il freno
uno('    corregge ? "adesso ti sta', '    corregge && !tal && !(_organi.dopamina && _organi.modo && ricordi && !dopaSecca(senzaNoteApp(testoSuo), typeof suaPrima === "string" ? senzaNoteApp(suaPrima) : "")) ? "adesso ti sta', "talamo, correzione")   # la dice già la riga accanto alla frase: due volte è un doppione
uno('    domande.length ? `domande che gli hai già fatto', '    domande.length && !tal ? `domande che gli hai già fatto', "talamo, domande")
import re as _re
_base = "\n".join(_re.sub(r"^B\d+ ", "- ", r) for r in open(f"{qui}/corte/base.md", encoding="utf-8").read().strip().split("\n"))
_sch = {}
for _b in _re.split(r"\n\n(?=S\d+ )", open(f"{qui}/corte/schede.md", encoding="utf-8").read().strip()):
    _t, _c = _b.split("\n", 1); _m = _re.match(r"(S\d+) ([^|]+) \| (.+)$", _t); _sch[_m[1]] = {"nome": _m[2].strip(), "testo": _c.strip()}
corte = "const CORTE_BASE = " + json.dumps(_base, ensure_ascii=False) + ";\nconst CORTE_SCHEDE: Record<string, { nome: string; testo: string }> = " + json.dumps(_sch, ensure_ascii=False, indent=1) + ";\n" + open(f"{qui}/corte.ts", encoding="utf-8").read() + "\n" + open(f"{qui}/cingolo.ts", encoding="utf-8").read()
m = re.search(r'^const MODELLO = ', s, re.M)
if not m: sys.exit("aggancio «MODELLO» non trovato")
s = s[:m.start()] + sonno + "\n" + tempo + "\n" + banco + "\n" + modo + "\n" + ricerca + "\n" + abitua + "\n" + amigdala + "\n" + schede + "\n" + svelto + "\n" + corte + "\n" + talamo + "\n" + s[m.start():]
open(uscita, "w", encoding="utf-8").write(s)
print(f"clone costruito: {len(s.splitlines())} righe, {len(s.encode())} byte")
