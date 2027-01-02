"""14 dic 2026 (il signore: «fai le prime due»): il mockup cliccato da un programma a ogni modifica, prima di pubblicarlo.
Gira dove c'è Playwright (la sessione di Claude), gratis: niente modelli, niente minuti di GitHub.
  python3 tools/prova_mockup.py <percorso di index.html del mockup>
Controlla:
  1. tutte le sezioni (apriSezione) su telefono, iPad e computer: si aprono senza errori della pagina e niente esce dai bordi;
  2. il Workshop col dito: le tessere STATO/IDEE/COSTI (IDEE si paga una volta al giorno), i tre ologrammi, ogni progetto con i
     cinque fogli del dock, «‹ Workshop», VOCE su una pagina da leggere e su un programma (le frasi dell'app);
  3. i fogli e i tempi (come AppAperta): VOCE chiusa mentre ascolta non fa niente e non chiude il foglio aperto dopo; VOCE e
     MODIFICA finite chiudono solo il loro foglio; mentre JARVIS lavora il velo non chiude;
  4. la tab: «CREA A VOCE» crea il progetto e poi dice «Pronta»;
  5. ELIMINA con lo swipe (14 dic): corto non fa niente; oltre la soglia JARVIS chiede (CONFERMA 3 secondi, poi ELIMINA), il
     progetto non si apre, CONFERMA lo toglie; tolti tutti, gli ologrammi restano interi;
  6. gli errori nel riquadro JARVIS (15.0 (20), arancione): il Meteo che non risponde mostra il riquadro al posto dei pannelli, il
     Radar resta in testa; il radar in errore mette il riquadro dove va l'avviso e nel pannello RADAR niente righe; niente esce dai
     bordi; riaperto normale il Meteo torna com'è;
  7. l'avvio olografico (15.0 (21), il signore: «la prima icona… la voglio come le altre»): ogni ologramma resta in alto lo stesso
     tempo (il primo non più 1,1 s contro 0,6) e la percentuale fa il primo tratto alla stessa velocità degli altri.
  8. il selfie (15.0 (23), issue 47): «Jarvis, guardami» con gli Occhi chiusi dice «Guardo.», li apre sulla frontale (AUTOMATICO,
     niente zoom), scatta da solo e la foto va in chat come «📷 Guardami» con la risposta; con gli Occhi aperti «fai un selfie» è il
     tasto Selfie, come l'app (gira la fotocamera, in silenzio).
  9. gli X-RAY (proposta del 15 dic): «Jarvis, X-ray» apre gli Occhi sulla frontale coi raggi X e il pannello (STRATI, ASPETTO,
     REALTÀ, MISURE), disegna testa e nomi, niente esce dai bordi; il tasto SELFIE/CORPO e «X-ray del corpo» passano al corpo intero
     con la fotocamera dietro; «spegni i raggi X» li spegne; da chiusi lo dice e non apre niente. Il pannello parte chiuso (una
     scheda lo apre); il SELFIE da vicino è testa e spalle, da lontano la persona intera (CORPO AGGANCIATO).
     Questa prova usa un piccolo server (il modello 3D si legge con fetch) e three.js dal file del repository.
  10. il LABORATORIO del Workshop (30 dic): un'app nasce storta, si corregge e arriva a tutte le prove; quella non finita si apre lo stesso
     e dice cosa non va; CORREGGI, METTI, PUBBLICA che chiede; la modifica che rompe lascia la versione di prima; GitHub fermo; le
     automazioni col giro di prova e gli orari nuovi; le leve degli avvisi; l'isola e la telefonata fuori da JARVIS; la voce; il polso;
     niente esce dai bordi su telefono, iPad e computer.
  11. lo sfondo quasi fermo, il RULLO che è un menù, SISTEMI in vetro e l'avvio di sempre (2 gen 2027): il rullo si prende, gira sotto il
     dito, prosegue con lo slancio, ai capi tira e torna; preso al volo si ferma e basta; il dito che scende non apre niente; un nome
     toccato apre la sua sezione; non chiama mai fuori la tab del bordo; col mouse resta aperto finché c'è sopra. L'avvio ha gli
     stessi tempi di sempre (il signore: «deve essere uguale ad oggi») e nessuna versione corta.
  python3 tools/prova_mockup.py <index.html> laboratorio   → solo quelle (o il nome di un'altra funzione)
Esce con 1 se una prova non passa. Gli errori delle risorse da internet (font di Google) e dei file audio aperti da disco non
contano: nell'artifact vero ci sono."""
import asyncio
import sys
from playwright.async_api import async_playwright

PAGINA = "file://" + (sys.argv[1] if len(sys.argv) > 1 else "/home/claude/mk14b/index.html")
SCHERMI = [("telefono", 375, 667), ("ipad", 820, 1180), ("computer", 1200, 1000)]
esiti = []


def prova(ok, nome):
    esiti.append(ok)
    print(("✓ " if ok else "✗ ") + nome)


def da_contare(testo):
    return not any(x in testo for x in ("ERR_TUNNEL", "fonts.g", "URL scheme", ".wav", "ERR_FILE_NOT_FOUND", "net::ERR"))


async def pagina(pw, w, h):
    b = await pw.chromium.launch()
    ctx = await b.new_context(viewport={"width": w, "height": h}, device_scale_factor=1, has_touch=w < 900, is_mobile=w < 900)
    pg = await ctx.new_page()
    errori = []
    pg.on("pageerror", lambda e: errori.append("pagina: " + str(e)[:200]))
    pg.on("console", lambda m: errori.append("console: " + m.text[:200]) if m.type == "error" and da_contare(m.text) else None)
    await pg.goto(PAGINA)
    await pg.wait_for_timeout(1500)
    c = await pg.query_selector(".pulito-avvio")
    if c:
        await c.click(timeout=15000)
    await pg.wait_for_timeout(1000)
    return b, pg, errori


FUORI = """(() => { const s = window.sezione; if (!s) return ['nessuna sezione aperta']; const r = s.getBoundingClientRect(); const f = [];
  s.querySelectorAll('*').forEach((e) => { const q = e.getBoundingClientRect(); if (!q.width || !q.height) return;
    const st = getComputedStyle(e); if (st.visibility === 'hidden' || st.display === 'none') return;
    let p = e.parentElement, scorre = false; while (p && p !== s) { const o = getComputedStyle(p).overflowX; if (o === 'auto' || o === 'scroll' || o === 'hidden') { scorre = true; break; } p = p.parentElement; }
    if (!scorre && (q.right > r.right + 1 || q.left < r.left - 1)) f.push((e.id || e.className || e.tagName).toString().slice(0, 30)); });
  return f.slice(0, 5); })()"""


async def sezioni(pw):
    for nome, w, h in SCHERMI:
        b, pg, errori = await pagina(pw, w, h)
        elenco = await pg.evaluate("Object.keys(CONTENUTI)")
        for s in elenco:
            errori.clear()
            await pg.evaluate(f"apriSezione({s!r})")
            await pg.wait_for_timeout(1300)
            fuori = await pg.evaluate(FUORI)
            aperta = await pg.evaluate("window.sezione && window.sezione._nome")
            prova(aperta == s and not errori and not fuori,
                  f"{nome} · {s}" + (f" (aperta: {aperta})" if aperta != s else "") + (f" errori {errori[:2]}" if errori else "")
                  + (f" fuori dai bordi {fuori}" if fuori else ""))
            await pg.evaluate("document.getElementById('chiudiSez')?.click()")
            await pg.wait_for_timeout(700)
        await b.close()


async def workshop(pw):
    b, pg, errori = await pagina(pw, 1200, 1000)
    await pg.evaluate("apriSezione('Workshop')")
    await pg.wait_for_timeout(2000)
    esito = lambda: pg.evaluate("(() => { const e = document.getElementById('axEsito'); return e && !e.hidden ? e.innerText.replace(/\\s+/g, ' ') : ''; })()")
    giu = lambda: pg.evaluate("(() => { const g = document.getElementById('axGiu'); return (g.classList.contains('su') ? 'SU ' : 'GIU ') + g.innerText.replace(/\\s+/g, ' ').slice(0, 120); })()")
    hud = lambda k: pg.evaluate(f"document.querySelector('#axHud [data-hud=\"{k}\"]').click()")
    dock = lambda k: pg.evaluate(f"[...document.querySelectorAll('#axDock button')].find((x) => x.textContent.trim().startsWith({k!r})).click()")
    velo = lambda: pg.evaluate("document.getElementById('axVelo').click()")
    torna = lambda: pg.evaluate("document.getElementById('axChiudi').click()")

    async def apri(nome):
        ok = await pg.evaluate(f"""(() => {{ const e = [...window.sezione.querySelectorAll('button')].find((x) => x.offsetParent && x.textContent.trim().startsWith({nome!r}));
          if (!e) return false; e.scrollIntoView(); e.click(); return true; }})()""")
        await pg.wait_for_timeout(1100)
        return ok

    # le tessere
    for k, parola in [("stato", "Online"), ("costi", "Dicembre"), ("idee", "Tre idee")]:
        await hud(k)
        await pg.wait_for_timeout(600)
        t = await esito()
        prova(parola in t, f"tessera {k.upper()}: {t[:70]}")
        await hud(k)
        await pg.wait_for_timeout(300)
    await hud("idee"); await pg.wait_for_timeout(500)
    prova("0,001 $" not in await esito(), "IDEE la seconda volta è gratis (le idee salvate)")
    await hud("idee"); await pg.wait_for_timeout(300)
    # gli ologrammi
    for k in ["FUCINA", "ESPLOSO", "ORBITA"]:
        await pg.evaluate(f"[...window.sezione.querySelectorAll('button')].find((x) => x.textContent.trim() === {k!r}).click()")
        await pg.wait_for_timeout(900)
    prova(not errori, f"ologrammi ORBITA, FUCINA, ESPLOSO senza errori {errori[:2]}")
    # ogni progetto: i sei fogli e «‹ Workshop»
    # i progetti come sullo schermo: il nome e il gruppo (APP, SITI, NEGOZI, PORTFOLIO, PROGRAMMI)
    progetti = await pg.evaluate("""(() => { let g = ''; const r = [];
      for (const e of document.getElementById('axLista').children) {
        if (e.classList.contains('ax-gr')) g = e.querySelector('b').textContent.trim();
        else { const b = e.dataset.apri ? e : e.querySelector('[data-apri]'); if (b) r.push([b.querySelector('b').textContent.trim(), g]); } }
      return r; })()""")
    prova(len(progetti) > 0, f"Workshop: {len(progetti)} progetti nell'elenco")
    for nome, gruppo in progetti:
        if not await apri(nome):
            prova(False, f"{nome}: non trovo la riga")
            continue
        pronta = await pg.evaluate("document.getElementById('axF').classList.contains('su')")
        if not pronta:
            prova(True, f"{nome}: non pronta, JARVIS dice a che punto è")
            continue
        fogli = []
        for k in ["MODIFICA", "PROVE", "VERSIONI", "PUBBLICA", "CODICE"]:
            await dock(k); await pg.wait_for_timeout(700)
            fogli.append((await giu()).startswith("SU"))
            await velo(); await pg.wait_for_timeout(500)
        prova(all(fogli) and not errori, f"{nome}: MODIFICA, PROVE, VERSIONI, PUBBLICA, CODICE si aprono {errori[:2]}")
        if gruppo in ("SITI", "PORTFOLIO", "PROGRAMMI"):
            await dock("VOCE"); await pg.wait_for_timeout(600)
            atteso = "È un programma, Sir" if gruppo == "PROGRAMMI" else "Questa è una pagina da leggere"
            g = await giu()
            prova(atteso in g, f"{nome}: VOCE dice «{atteso}…»")
            await velo(); await pg.wait_for_timeout(500)
        await torna(); await pg.wait_for_timeout(900)
        chiusa = not await pg.evaluate("document.getElementById('axF').classList.contains('su')")
        prova(chiusa, f"{nome}: «‹ Workshop» torna all'elenco")
    # i fogli e i tempi, su Lavori (ha la voce simulata)
    await apri("Lavori")
    await dock("VOCE"); await pg.wait_for_timeout(300); await velo(); await pg.wait_for_timeout(400)
    await dock("MODIFICA"); await pg.wait_for_timeout(4500)
    prova((await giu()).startswith("SU MODIFICA"), "VOCE chiusa mentre ascolta: MODIFICA aperta dopo resta aperta")
    await velo(); await pg.wait_for_timeout(500)
    async def attendi(cosa, ms=8000):
        """Aspetta che il foglio dica `cosa` (le frasi si scrivono una parola alla volta: niente tempi fissi)."""
        for _ in range(ms // 50):
            if cosa in await giu():
                return True
            await pg.wait_for_timeout(50)
        return False

    await dock("VOCE")
    prova(await attendi("CI PENSO"), "VOCE: «CI PENSO» mentre JARVIS lavora")
    await velo(); await pg.wait_for_timeout(100)
    prova((await giu()).startswith("SU"), "VOCE: mentre JARVIS lavora il velo non chiude")
    prova(await attendi("JARVIS · 0,001 $"), "VOCE: la risposta col costo")
    prova(await attendi("GIU"), "VOCE: finita, il foglio si chiude da solo")
    await dock("VOCE"); await attendi("JARVIS · 0,001 $"); await velo(); await pg.wait_for_timeout(300)
    await dock("VERSIONI"); await pg.wait_for_timeout(3500)
    prova((await giu()).startswith("SU VERSIONI"), "VOCE chiusa dopo la risposta: VERSIONI aperta dopo resta aperta")
    await velo(); await pg.wait_for_timeout(500)
    await dock("MODIFICA"); await pg.wait_for_timeout(500)
    await pg.fill("#axModT", "tasti rossi"); await pg.click("#axModSi"); await pg.wait_for_timeout(300)
    # 30 dic: il lavoro va avanti sul server coi suoi passi; il foglio dice a che punto è
    g = await giu()
    prova("Ci lavoro" in g and "CODICE" in g and "PROVA" in g, f"MODIFICA: al lavoro, coi passi ({g[3:80]})")
    prova(await attendi("Fatto: tasti rossi. È la versione 3. 11 prove su 11.", 12000) and ".." not in await giu(), f"MODIFICA: {(await giu())[12:80]}")
    prova(await attendi("GIU", 5000), "MODIFICA: finita, il foglio si chiude da solo")
    await torna(); await pg.wait_for_timeout(800)
    prova(not errori, f"Workshop col dito senza errori della pagina {errori[:2]}")
    await b.close()


async def tab(pw):
    b, pg, errori = await pagina(pw, 1200, 1400)
    await pg.evaluate("apriSezione('Workshop')")
    await pg.wait_for_timeout(1500)
    testo = lambda: pg.evaluate("document.getElementById('axTab3v').innerText.replace(/\\s+/g, ' ')")
    await pg.evaluate("document.querySelector('#axTab3v [data-v3=\"voce\"]').click()")

    async def attendi(cosa, secondi):                       # la frase si scrive una parola alla volta: niente tempi fissi
        for _ in range(secondi * 4):
            if cosa in await testo():
                return True
            await pg.wait_for_timeout(250)
        return False
    prova(await attendi("Ci lavoro, Sir: la vede qui sopra.", 20), "tab: CREA A VOCE crea il progetto")
    prova(await attendi("Pronta:", 180) and not errori, f"tab: poi dice «Pronta» {errori[:2]}")
    await b.close()


async def elimina(pw):
    b, pg, errori = await pagina(pw, 1200, 1000)
    await pg.evaluate("apriSezione('Workshop')")
    await pg.wait_for_timeout(2000)
    esito = lambda: pg.evaluate("(() => { const e = document.getElementById('axEsito'); return e && !e.hidden ? e.innerText.replace(/\\s+/g, ' ') : ''; })()")
    tasto = lambda: pg.evaluate("(() => { const e = document.getElementById('axEsitoEl'); return e.hidden ? '' : e.textContent.trim(); })()")
    aperta = lambda: pg.evaluate("document.getElementById('axF').classList.contains('su')")
    righe = lambda: pg.evaluate("[...document.querySelectorAll('#axLista [data-apri]')].map((e) => e.dataset.apri)")

    async def swipe(id, quanto):
        el = await pg.query_selector(f'#axLista [data-apri="{id}"]')
        await el.scroll_into_view_if_needed()
        r = await el.bounding_box()
        x, y = r["x"] + r["width"] * 0.6, r["y"] + r["height"] / 2
        await pg.mouse.move(x, y); await pg.mouse.down()
        await pg.mouse.move(x - quanto, y + 4, steps=10)
        await pg.mouse.up()
        await pg.wait_for_timeout(500)

    await swipe("dispensa", 40)
    prova("Elimino" not in await esito() and not await aperta(), "swipe corto: niente domanda, il progetto non si apre")
    await swipe("dispensa", 130)
    t = await esito()
    prova("Elimino «Dispensa», Sir? Codice, versioni e dati vanno persi per sempre." in t and await tasto() == "CONFERMA" and not await aperta(),
          f"swipe lungo: JARVIS chiede ({t[7:80]}…), tasto CONFERMA, il progetto non si apre")
    await pg.wait_for_timeout(3200)
    prova(await tasto() == "ELIMINA", "dopo 3 secondi CONFERMA torna ELIMINA")
    await pg.click("#axEsitoEl"); await pg.wait_for_timeout(200)
    prova(await tasto() == "CONFERMA", "ELIMINA toccato: CONFERMA")
    await pg.click("#axEsitoEl"); await pg.wait_for_timeout(500)
    prova("«Dispensa» eliminata, Sir." in await esito() and "dispensa" not in await righe(), "CONFERMA: Dispensa eliminata, via dall'elenco")
    # un progetto in costruzione non si elimina: JARVIS lo dice, senza CONFERMA
    await pg.fill("#axDesc", "un sito per la mostra di marzo"); await pg.click("#axCrea"); await pg.wait_for_timeout(800)
    nuova = await pg.evaluate("document.querySelector('#axLista [data-apri] .cant')?.closest('[data-apri]').dataset.apri || ''")
    if nuova:
        await swipe(nuova, 130)
        prova("La sto costruendo, Sir: la elimino quando ha finito." in await esito() and await tasto() == "", "in costruzione: «La sto costruendo», niente CONFERMA")
    else:
        prova(False, "CREA non ha messo un progetto in costruzione")
    # la nuova finisce di costruirsi (31 dic: si aspetta davvero): se finisce mentre JARVIS chiede, il riquadro dice «Pronta» e la domanda se ne va
    await pg.wait_for_function("!WS.APP.some((a) => a.stato === 'costruzione' || a.lavora)", timeout=180000); await pg.wait_for_timeout(1200)
    await swipe("king-rusto", 130)
    prova("La tolgo anche da internet." in await esito(), "online (King Rusto): «La tolgo anche da internet.»")
    await pg.click("#axEsitoEl"); await pg.wait_for_timeout(400)
    # tutti via, poi gli ologrammi
    for id in await righe():
        await swipe(id, 130)
        await pg.click("#axEsitoEl"); await pg.wait_for_timeout(400)
    prova(not await righe(), "tolti tutti i progetti")
    for k in ["FUCINA", "ESPLOSO", "ORBITA"]:
        await pg.evaluate(f"[...window.sezione.querySelectorAll('button')].find((x) => x.textContent.trim() === {k!r}).click()")
        await pg.wait_for_timeout(900)
    prova(not errori, f"senza progetti: ORBITA, FUCINA, ESPLOSO senza errori {errori[:2]}")
    await b.close()


async def errori_jarvis(pw):
    b, pg, errori = await pagina(pw, 375, 667)
    stato = """(() => { const r = document.getElementById('radarBox'); if (!r || !r.isConnected) return null; const d = r.parentElement;
      const a = d.querySelector('[data-prova-errore]'); const vis = [...d.children].filter((x) => !x.hidden && x !== r && x !== a).length;
      const ra = r.querySelector('.avviso-m'); const righe = r.querySelectorAll('.pannello .r').length;
      return { c: a ? a.className : '', t: a ? a.textContent : '', altri: vis, radarPrima: a ? r.nextElementSibling === a : false,
               rc: ra ? ra.className : '', rt: ra ? ra.textContent : '', righe }; })()"""
    await pg.evaluate("""document.querySelector('[data-n20="meteo"]').click()""")
    await pg.wait_for_timeout(2200)
    s = await pg.evaluate(stato)
    prova(bool(s) and s["c"] == "avviso-m errore" and s["t"] == "JARVIS · AVVISOApple Meteo non risponde, Sir: riprovi tra poco." and s["altri"] == 0
          and s["radarPrima"], f"METEO · ERRORE: il riquadro arancione al posto dei pannelli, il Radar in testa {s}")
    fuori = await pg.evaluate(FUORI)
    prova(not fuori, f"METEO · ERRORE: niente esce dai bordi {fuori[:2]}")
    await pg.evaluate("""document.querySelector('[data-n20="radar"]').click()""")
    await pg.wait_for_timeout(4500)                          # «Controllo il radar…», poi la risposta
    s = await pg.evaluate(stato)
    prova(bool(s) and s["rc"] == "avviso-m errore" and "Il radar non risponde, Sir" in s["rt"] and s["c"] == "" and s["altri"] > 0,
          f"RADAR · ERRORE: il riquadro arancione dove va l'avviso, il resto del Meteo c'è {s}")
    fuori = await pg.evaluate(FUORI)
    prova(not fuori, f"RADAR · ERRORE: niente esce dai bordi {fuori[:2]}")
    await pg.evaluate("(async () => { APERTE.chiudiAttiva(); sezione.classList.remove('su'); await attesa(500); apriSezione('Meteo'); })()")
    await pg.wait_for_timeout(4500)
    s = await pg.evaluate(stato)
    prova(bool(s) and s["c"] == "" and "errore" not in s["rc"] and s["altri"] > 0, f"Meteo riaperto normale: niente riquadri d'errore {s}")
    prova(not errori, f"errori nel riquadro: nessun errore della pagina {errori[:2]}")
    await b.close()

AVVIO_OLO = """(async () => {
  const ico = [...document.querySelectorAll('#cornice .telefono header .icona.testa')];
  const t0 = performance.now() / 1000, ora = () => performance.now() / 1000 - t0 + 9.9;   // la traccia parte da 9,9 s
  const nati = {}, posati = {}; let primoNonZero = null;
  const os = new MutationObserver((ms) => { const a = ora();
    for (const m of ms) {
      m.addedNodes.forEach((n) => { if (n.classList?.contains('olo4-ico')) nati[n.dataset.j] = a; });
      m.removedNodes.forEach((n) => { if (n.classList?.contains('olo4-ico')) posati[n.dataset.j] = a; });
      if (primoNonZero === null && m.target.closest?.('.olo4-sotto') && !/^0%/.test(m.target.closest('.olo4-sotto').textContent)) primoNonZero = a;
    } });
  os.observe(document.querySelector('#cornice .telefono'), { childList: true, subtree: true, characterData: true });
  const id = ++gen;
  const fatto = olo3Avvia(id, ico, 0, ora, TESTA_VOCE, () => {});
  await new Promise((r) => setTimeout(r, 6200));
  os.disconnect(); gen++;
  return { fatto, n: ico.length, resta: ico.map((_, j) => posati[j] != null && nati[j] != null ? +(posati[j] - nati[j]).toFixed(3) : null),
           primoTratto: primoNonZero != null && posati[0] != null ? +(posati[0] - primoNonZero).toFixed(3) : null,
           altroTratto: +(TESTA_VOCE[2] - TESTA_VOCE[1]).toFixed(3) };
})()"""


OCCHI_ORA = """(() => { const A = document.querySelector('.allen.occhi'); if (!A || !A.isConnected) return null;
  return { nome: window.sezione && window.sezione._nome, gira: A.querySelector('[data-oc="gira"]').getAttribute('aria-label'),
           zoom: getComputedStyle(A.querySelector('.oc-zoom')).visibility, modo: A.querySelector('.se-testa small')?.textContent || '' }; })()"""


async def selfie(pw):
    b, pg, errori = await pagina(pw, 375, 667)
    await pg.evaluate("window.__detti = []; { const o = parlaMock; parlaMock = (t, ms) => { window.__detti.push(t); return o(t, ms); }; } 0")       # 0: se l'ultimo valore è una funzione, Playwright la chiama
    await pg.evaluate("voce22('Jarvis, guardami', 'Occhi', 'SELFIE')")
    try:
        await pg.wait_for_function("document.querySelector('.allen.occhi .se-testa small')?.textContent === 'AUTOMATICO'", timeout=8000)
    except Exception:
        pass
    s = await pg.evaluate(OCCHI_ORA)
    detti = await pg.evaluate("window.__detti")
    prova(bool(s) and s["nome"] == "Occhi" and s["gira"] == "Fotocamera posteriore" and s["zoom"] == "hidden" and s["modo"] == "AUTOMATICO"
          and detti == ["Guardo."], f"selfie: «guardami» dice «Guardo.» e apre gli Occhi sulla frontale, AUTOMATICO, senza zoom {s} {detti}")
    ultimi = """(() => { const m = [...scorri.children].slice(-2).map((d) => [d.className, d.querySelector('.txt')?.textContent || '']);
      return m; })()"""
    try:
        await pg.wait_for_function("""(() => { const m = [...scorri.children].slice(-2);
          return m.length === 2 && m[0].querySelector('.txt')?.textContent === '📷 Guardami' && m[1].classList.contains('jarvis'); })()""", timeout=45000)
    except Exception:
        pass
    m = await pg.evaluate(ultimi)
    chiusi = await pg.evaluate(OCCHI_ORA)
    prova(len(m) == 2 and m[0][1] == "📷 Guardami" and "jarvis" in m[1][0] and chiusi is None,
          f"selfie: scatta da solo, gli Occhi si chiudono, in chat «📷 Guardami» e la risposta {m}")
    await pg.wait_for_timeout(3500)
    await pg.evaluate("apriSezione('Occhi')")
    await pg.wait_for_timeout(1800)
    prima = (await pg.evaluate(OCCHI_ORA) or {}).get("gira")
    n = len(await pg.evaluate("window.__detti"))
    await pg.evaluate("voce22('Jarvis, fai un selfie', 'Occhi', 'SELFIE')")
    await pg.wait_for_timeout(2500)
    dopo = await pg.evaluate(OCCHI_ORA)
    await pg.evaluate("voce22('Jarvis, fai un selfie', 'Occhi', 'SELFIE')")
    await pg.wait_for_timeout(2500)
    ancora = await pg.evaluate(OCCHI_ORA)
    detti = (await pg.evaluate("window.__detti"))[n:]
    # 15.0 (23), giro di debug: detto due volte resta davanti (prima la seconda volta la girava dietro)
    prova(prima == "Selfie" and bool(dopo) and dopo["gira"] == "Fotocamera posteriore" and dopo["zoom"] == "hidden" and dopo["modo"] == "MANUALE"
          and bool(ancora) and ancora["gira"] == "Fotocamera posteriore" and not detti,
          f"selfie: con gli Occhi aperti «fai un selfie» passa alla fotocamera davanti in silenzio e, detto ancora, resta lì ({prima} → {dopo and dopo['gira']} → {ancora and ancora['gira']}, detto {detti})")
    prova(not errori, f"selfie: nessun errore della pagina {errori[:2]}")
    await b.close()


async def xray(pw):
    import functools, http.server, os, threading
    cartella = os.path.dirname(PAGINA.replace("file://", ""))
    class Zitto(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Zitto, directory=cartella))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    tre = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Untitled Project", "Studio3D", "three.module.min.js")
    b = await pw.chromium.launch(args=["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
    ctx = await b.new_context(viewport={"width": 375, "height": 667}, device_scale_factor=1, has_touch=True, is_mobile=True)
    pg = await ctx.new_page()
    errori = []
    pg.on("pageerror", lambda e: errori.append("pagina: " + str(e)[:200]))
    pg.on("console", lambda m: errori.append("console: " + m.text[:200]) if m.type == "error" and da_contare(m.text) and "404" not in m.text else None)
    await pg.route("https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.min.js",
                   lambda r: r.fulfill(path=tre, content_type="text/javascript", headers={"Access-Control-Allow-Origin": "*"}))
    await pg.goto(f"http://127.0.0.1:{srv.server_address[1]}/" + os.path.basename(PAGINA))
    await pg.wait_for_timeout(1500)
    c = await pg.query_selector(".pulito-avvio")
    if c: await c.click(timeout=15000)
    await pg.wait_for_timeout(1000)
    await pg.evaluate("window.__detti = []; { const o = parlaMock; parlaMock = (t, ms) => { window.__detti.push(t); return o(t, ms); }; } 0")
    stato = """(() => { const A = document.querySelector('.allen.occhi'); if (!A || !A.isConnected) return null; const e = A.querySelector('.xr-etichette');
      let nomi = 0; if (e && e.width) { const d = e.getContext('2d').getImageData(0, 0, e.width, e.height).data; for (let i = 3; i < d.length; i += 16) if (d[i]) nomi++; }
      return { xr: A.classList.contains('xr-on'), tela: !!A.querySelector('.xr-tela'), pannello: !!A.querySelector('.xr-pannello:not([hidden])'),
        gira: A.querySelector('[data-oc="gira"]').getAttribute('aria-label'), modo: A.querySelector('.se-testa small')?.textContent || '',
        info: document.getElementById('ocInfo')?.textContent || '', nomi }; })()"""
    # 15.0 (30) (il signore, 17 dic: «clicco x ray e la prima fotocamera in uso deve essere quella posteriore, sia come comando fisico
    # che vocale. quando attivi x ray prima passa a corpo poi se vuoi puoi selezionare selfie»)
    await pg.evaluate("voce22('Jarvis, X-ray', 'Occhi', 'XRAY_ON')")
    try:
        await pg.wait_for_function("(document.getElementById('ocInfo')?.textContent || '').includes('PERSONE AGGANCIATE')", timeout=20000)
    except Exception:
        pass
    await pg.wait_for_timeout(1200)
    s = await pg.evaluate(stato)
    modo = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    detti = await pg.evaluate("window.__detti")
    prova(bool(s) and s["xr"] and s["tela"] and s["pannello"] and s["gira"] == "Selfie" and modo == "Corpo" and s["modo"] == "RAGGI X"
          and "PERSONE AGGANCIATE" in s["info"] and s["nomi"] > 50 and detti == ["Raggi X, Sir."],
          f"X-RAY: «Jarvis, X-ray» apre gli Occhi sul CORPO (fotocamera dietro) coi raggi X, il pannello e i nomi {modo} {s and {k: v for k, v in s.items() if k != 'info'}} {detti}")
    fuori = await pg.evaluate(FUORI)
    prova(not fuori, f"X-RAY: niente esce dai bordi (pannello, sei icone) {fuori[:2]}")
    # 15 dic sera (il signore: «parte chiuso»; «agganci la persona e la mostri tutta, con entrambe le fotocamere»): il pannello parte
    # chiuso e una scheda toccata lo apre; il SELFIE da vicino è testa e spalle, da lontano (dagli 11 ai 22,5 s) la persona intera
    chiuso = await pg.evaluate("""(() => { const P = document.querySelector('.xr-pannello'); return [P.querySelector('.xr-corpo')?.hidden,
      P.querySelector('[data-apri]')?.getAttribute('aria-expanded')]; })()""")
    await pg.evaluate("document.querySelector('[data-modo]').click()")   # 15.0 (30): dal CORPO al SELFIE col tasto del pannello
    await pg.wait_for_timeout(1500)
    sf = await pg.evaluate(stato); modo_sf = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    prova(bool(sf) and sf["xr"] and sf["gira"] == "Fotocamera posteriore" and modo_sf == "Selfie",
          f"X-RAY: dal CORPO il tasto del pannello passa al SELFIE (fotocamera davanti) {modo_sf} {sf and sf['gira']}")
    await pg.evaluate("window.XR_ORA = 6"); await pg.wait_for_timeout(700)
    vicino = await pg.evaluate(stato)
    await pg.evaluate("window.XR_ORA = 16"); await pg.wait_for_timeout(700)
    lontano = await pg.evaluate(stato)
    fuori = await pg.evaluate(FUORI)
    await pg.evaluate("delete window.XR_ORA"); await pg.wait_for_timeout(300)
    prova(chiuso == [True, "false"], f"X-RAY: il pannello parte chiuso (si vede la persona) {chiuso}")
    prova(bool(vicino) and "TESTA AGGANCIATA" in vicino["info"] and "CORPO AGGANCIATO" not in vicino["info"] and bool(lontano)
          and "TESTA AGGANCIATA" in lontano["info"] and "CORPO AGGANCIATO" in lontano["info"] and lontano["nomi"] > 50 and not fuori,
          f"X-RAY SELFIE: da vicino testa e spalle, da lontano la persona intera (CORPO AGGANCIATO, i nomi del corpo) «{vicino and vicino['info']}» «{lontano and lontano['info']}» {fuori[:1]}")
    # 16 dic (15.0 (26)): da vicino la mano alzata, completa, col braccio che la segue (nell'app la vede Vision)
    prova(bool(vicino) and "MANO AGGANCIATA" in vicino["info"] and "PERSONE" not in vicino["info"],
          f"X-RAY SELFIE: la mano alzata accanto al viso, col braccio (MANO AGGANCIATA) «{vicino and vicino['info']}»")
    aperto = await pg.evaluate("""(async () => { document.querySelector('[data-scheda="strati"]').click(); await new Promise((f) => setTimeout(f, 200));
      const P = document.querySelector('.xr-pannello'); return [P.querySelector('.xr-corpo')?.hidden, P.querySelector('[data-apri]')?.getAttribute('aria-expanded')]; })()""")
    prova(aperto == [False, "true"], f"X-RAY: una scheda toccata apre il pannello {aperto}")
    schede = await pg.evaluate("""(async () => { const q = (x) => document.querySelector(x), r = {};
      for (const k of ['strati', 'aspetto', 'realta', 'misure']) { q(`[data-scheda="${k}"]`).click(); await new Promise((f) => setTimeout(f, 150));
        r[k] = [q('[data-preset]') ? 'preset' : '', document.querySelectorAll('.xr-strato').length, document.querySelectorAll('[data-aspetto]').length,
                document.querySelectorAll('[data-vista]').length, document.querySelectorAll('.xr-cur').length, q('[data-azzera]') ? 'azzera' : ''].join(' '); }
      q('[data-scheda="aspetto"]').click(); await new Promise((f) => setTimeout(f, 100)); q('[data-aspetto="solido"]').click();
      await new Promise((f) => setTimeout(f, 400)); r.solido = q('[data-aspetto="solido"]').getAttribute('aria-pressed');
      q('[data-scheda="realta"]').click(); await new Promise((f) => setTimeout(f, 100)); q('[data-vista="lente"]').click();
      await new Promise((f) => setTimeout(f, 400)); r.lente = q('[data-vista="lente"]').getAttribute('aria-pressed'); return r; })()""")
    prova(schede == {"strati": "preset 10 0 0 0 ", "aspetto": " 0 2 0 1 ", "realta": " 0 0 4 2 ", "misure": " 0 0 0 7 azzera", "solido": "true", "lente": "true"},
          f"X-RAY: le schede STRATI (10), ASPETTO (X-RAY, SOLIDO, Luce), REALTÀ (Volto, Sfumatura, 4 viste), MISURE (7 e AZZERA) {schede}")
    await pg.evaluate("document.querySelector('[data-modo]').click()")
    try:
        await pg.wait_for_function("(document.getElementById('ocInfo')?.textContent || '').includes('PERSONE AGGANCIATE')", timeout=8000)
    except Exception:
        pass
    s = await pg.evaluate(stato)
    modo = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    # 16 dic (15.0 (26), il signore: «anche le altre persone»): nel CORPO c'è anche un'altra persona, la riga le conta
    prova(bool(s) and s["xr"] and s["gira"] == "Selfie" and modo == "Corpo" and "RAGGI X · 2 PERSONE AGGANCIATE" in s["info"] and s["nomi"] > 50,
          f"X-RAY: il tasto CORPO passa al corpo intero con la fotocamera dietro, con l'altra persona {modo} {s and s['gira']} «{s and s['info']}»")
    # 16 dic: le mani complete (la scorciatoia Organi ha anche la Mano); i nomi della mano alzata nel SELFIE si provano sotto
    organi = await pg.evaluate("""(async () => { const P = document.querySelector('.xr-pannello'); P.querySelector('[data-scheda="strati"]').click();
      await new Promise((f) => setTimeout(f, 120)); P.querySelector('[data-preset="organi"]').click(); await new Promise((f) => setTimeout(f, 150));
      const r = ['organi', 'vasi', 'scheletro', 'mano', 'contorno', 'muscoli'].map((k) => P.querySelector(`[data-strato="${k}"]`)?.getAttribute('aria-pressed'));
      P.querySelector('[data-preset="tutto"]').click(); await new Promise((f) => setTimeout(f, 120)); return r.join(' '); })()""")
    prova(organi == "true true true true true false", f"X-RAY: la scorciatoia Organi accende anche la Mano (le sue ossa, come lo scheletro) «{organi}»")
    fuori = await pg.evaluate(FUORI)
    prova(not fuori, f"X-RAY CORPO: niente esce dai bordi {fuori[:2]}")
    n = len(await pg.evaluate("window.__detti"))
    await pg.evaluate("voce22('Jarvis, X-ray selfie', 'Occhi', 'XRAY_SELFIE')")
    await pg.wait_for_timeout(2500)
    s = await pg.evaluate(stato); modo = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("voce22('Jarvis, X-ray', 'Occhi', 'XRAY_ON')")
    await pg.wait_for_timeout(2500)
    s2 = await pg.evaluate(stato); modo2 = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("voce22('Jarvis, X-ray del corpo', 'Occhi', 'XRAY_CORPO')")
    await pg.wait_for_timeout(1500)
    s3 = await pg.evaluate(stato); modo3 = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    detti = (await pg.evaluate("window.__detti"))[n:]
    prova(bool(s) and s["gira"] == "Fotocamera posteriore" and modo == "Selfie" and bool(s2) and s2["gira"] == "Selfie" and modo2 == "Corpo"
          and bool(s3) and modo3 == "Corpo" and detti == ["Raggi X sul selfie, Sir.", "Raggi X, Sir.", "Raggi X, Sir."],
          f"X-RAY: a voce «X-ray selfie» va al selfie, «X-ray» e «X-ray del corpo» al corpo {modo} {modo2} {modo3} {detti}")
    n = len(await pg.evaluate("window.__detti"))
    await pg.evaluate("voce22('Jarvis, spegni i raggi X', 'Occhi', 'XRAY_OFF')")
    await pg.wait_for_timeout(2500)
    s = await pg.evaluate(stato)
    detti = (await pg.evaluate("window.__detti"))[n:]
    prova(bool(s) and not s["xr"] and not s["tela"] and not s["pannello"] and s["modo"] == "MANUALE" and detti == ["Raggi X spenti, Sir."],
          f"X-RAY: «spegni i raggi X» li spegne, gli Occhi restano {s and {k: v for k, v in s.items() if k != 'info'}} {detti}")
    # 15.0 (30), come l'app: dall'icona si riaccendono sul CORPO (fotocamera dietro); il pannello passa al SELFIE, torna al CORPO e
    # «guardami» va al SELFIE (non gira a caso); un'altra icona (ETICHETTE) usa la fotocamera degli Occhi: prima spegne i raggi X
    await pg.evaluate("document.querySelector('[data-oc=\"xray\"]').click()")
    await pg.wait_for_timeout(2500)
    s = await pg.evaluate(stato); modo = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("document.querySelector('[data-modo]').click()")
    await pg.wait_for_timeout(1200)
    selfie = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("document.querySelector('[data-modo]').click()")
    await pg.wait_for_timeout(1200)
    corpo = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("voce22('Jarvis, guardami', 'Occhi', 'SELFIE')")
    await pg.wait_for_timeout(1500)
    await pg.evaluate("voce22('Jarvis, guardami', 'Occhi', 'SELFIE')")
    await pg.wait_for_timeout(1500)
    s2 = await pg.evaluate(stato); modo2 = await pg.evaluate("document.querySelector('[data-modo] b')?.textContent")
    await pg.evaluate("document.querySelector('[data-oc=\"eti\"]').click()")
    await pg.wait_for_timeout(800)
    s3 = await pg.evaluate(stato); eti = await pg.evaluate("document.querySelector('[data-oc=\"eti\"]').getAttribute('aria-pressed')")
    prova(bool(s) and s["xr"] and s["gira"] == "Selfie" and modo == "Corpo" and selfie == "Selfie" and corpo == "Corpo" and bool(s2) and s2["xr"]
          and modo2 == "Selfie" and bool(s3) and not s3["xr"] and not s3["pannello"] and s3["modo"] == "MANUALE" and eti == "true",
          f"X-RAY: l'icona li accende sul CORPO (dietro), il pannello va al selfie e torna, dal corpo «guardami» (due volte) va e resta sul selfie, ETICHETTE prima li spegne {modo} {selfie} {corpo} {modo2} {s3 and s3['xr']} {eti}")
    # 15.0 (23), secondo giro: Occhi aperti e raggi X già spenti, «spegni i raggi X» dice «già spenti» (come a Occhi chiusi)
    n = len(await pg.evaluate("window.__detti"))
    await pg.evaluate("voce22('Jarvis, spegni i raggi X', 'Occhi', 'XRAY_OFF')")
    await pg.wait_for_timeout(1500)
    s = await pg.evaluate(stato)
    detti = (await pg.evaluate("window.__detti"))[n:]
    prova(bool(s) and not s["xr"] and s["modo"] == "MANUALE" and detti == ["I raggi X sono già spenti, Sir."],
          f"X-RAY: Occhi aperti e raggi X spenti, «spegni» dice «già spenti» e gli Occhi restano {s and s['modo']} {detti}")
    await pg.evaluate("document.querySelector('[data-oc=\"eti\"]').click()")
    await pg.wait_for_timeout(400)
    await pg.evaluate("document.getElementById('chiudiSez')?.click()")
    await pg.wait_for_timeout(1200)
    await pg.evaluate("voce22('Jarvis, spegni i raggi X', 'Occhi', 'XRAY_OFF')")
    await pg.wait_for_timeout(2200)
    detti = (await pg.evaluate("window.__detti"))[-1:]
    prova(await pg.evaluate(stato) is None and detti == ["I raggi X sono già spenti, Sir."], f"X-RAY: da chiusi «spegni» lo dice e non apre gli Occhi {detti}")
    # 16 dic (il signore: «vorrei che si resettasse e lo potessi settare io ogni volta»): una scelta cambiata (CERVELLO spento,
    # ASPETTO solido) non resta: chiusi e riaperti gli Occhi, i raggi X ripartono da quelle di base
    async def scelte():
        return await pg.evaluate("""(async () => { const P = document.querySelector('.xr-pannello'); if (!P) return null;
          P.querySelector('[data-scheda="strati"]')?.click(); await new Promise((f) => setTimeout(f, 150));
          return P.querySelector('[data-strato="cervello"]')?.getAttribute('aria-pressed'); })()""")
    await pg.evaluate("voce22('Jarvis, X-ray', 'Occhi', 'XRAY_ON')")
    await pg.wait_for_timeout(4000)
    prima = await scelte()
    await pg.evaluate("document.querySelector('.xr-pannello [data-strato=\"cervello\"]')?.click()")
    await pg.wait_for_timeout(300)
    cambiata = await scelte()
    await pg.evaluate("document.getElementById('chiudiSez')?.click()")
    await pg.wait_for_timeout(1500)
    await pg.evaluate("voce22('Jarvis, X-ray', 'Occhi', 'XRAY_ON')")
    await pg.wait_for_timeout(4000)
    dopo = await scelte()
    prova(prima == "true" and cambiata == "false" and dopo == "true", f"X-RAY: le scelte ripartono da quelle di base a ogni apertura degli Occhi {prima} {cambiata} {dopo}")
    await pg.evaluate("document.getElementById('chiudiSez')?.click()")
    await pg.wait_for_timeout(1200)
    prova(not errori, f"X-RAY: nessun errore della pagina {errori[:2]}")
    await b.close(); srv.shutdown()


async def avvio_olo(pw):
    b, pg, errori = await pagina(pw, 375, 667)
    r = await pg.evaluate(AVVIO_OLO)
    resta = [x for x in r["resta"] if x is not None]
    prova(r["fatto"] and len(resta) == r["n"] == 8 and max(resta) - min(resta) < 0.15,
          f"avvio: ogni ologramma resta in alto lo stesso tempo (secondi {r['resta']})")
    prova(r["primoTratto"] is not None and abs(r["primoTratto"] - r["altroTratto"]) < 0.15,
          f"avvio: il primo tratto della percentuale come gli altri ({r['primoTratto']} s contro {r['altroTratto']} s)")
    prova(not errori, f"avvio: nessun errore della pagina {errori[:2]}")
    await b.close()



async def obiettivi(pw):
    """21 dic: OBIETTIVI, la sezione con l'icona in alto (tra Workshop e Social), i 3 ologrammi e la pagina di un obiettivo."""
    b, pg, errori = await pagina(pw, 393, 852)
    await pg.wait_for_timeout(9000)                                   # l'avvio: le icone in alto arrivano
    ico = await pg.evaluate("[...document.querySelectorAll('#cornice .telefono header .icona.testa')].map(e => e.getAttribute('aria-label'))")
    prova(ico[:3] == ["Workshop", "Obiettivi", "Social"], f"OBIETTIVI: l'icona in alto tra Workshop e Social {ico}")
    geo = await pg.evaluate("""(() => { const H = document.querySelector('#cornice .telefono header'), k = H.getBoundingClientRect().width / H.offsetWidth;
      const m = H.querySelector('.marchio b'), R = document.createRange(); R.selectNodeContents(m); const t = R.getBoundingClientRect().right;
      const a = H.querySelector('.icona.testa svg').getBoundingClientRect().left; return (a - t) / k; })()""")
    prova(geo > 3, f"OBIETTIVI: il titolo non tocca la prima icona ({geo:.1f} punti)")
    await pg.evaluate("apriSezione('Obiettivi')")
    await pg.wait_for_timeout(2500)
    prove = await pg.evaluate("[...document.querySelectorAll('#obProve button')].map(b => b.textContent)")
    prova(prove == ["RADAR", "FILTRO", "GIRI"], f"OBIETTIVI: i 3 ologrammi come tutte le sezioni {prove}")
    for i in (1, 2, 0):
        await pg.evaluate(f"document.querySelectorAll('#obProve button')[{i}].click()")
        await pg.wait_for_timeout(1500)
        z = await pg.evaluate("window.__oloMano.zone.length")
        prova(z > 0, f"OBIETTIVI: {prove[i] if i < len(prove) else i} disegnato e toccabile ({z} zone)")
    info = await pg.evaluate("(() => { const c = document.getElementById('obOlo').getBoundingClientRect(); const z = window.__oloMano.zone.find((q) => q[3] === 'olotti-mac'); return z ? [c.x + z[0], c.y + z[1]] : null; })()")
    if info:
        for _ in range(2):
            await pg.mouse.click(info[0], info[1])
            await pg.wait_for_timeout(500)
    aperta = await pg.evaluate("!!document.getElementById('obF') && document.getElementById('obF').classList.contains('su')")
    prova(aperta, "OBIETTIVI: RADAR, toccato due volte un obiettivo si apre la sua pagina")
    fuori = await pg.evaluate(FUORI)
    prova(not fuori, f"OBIETTIVI: niente esce dai bordi {fuori[:2]}")
    prova(not errori, f"OBIETTIVI: nessun errore della pagina {errori[:2]}")
    await b.close()


async def chiamata(pw):
    """21 dic, MARK XVI: JARVIS che chiama al telefono (schermata di iOS imitata, notifica se non risponde, Bea chiamata + notifica)."""
    b, pg, errori = await pagina(pw, 393, 852)
    await pg.wait_for_timeout(9000)
    CL = "document.getElementById('chiamata').className"
    NOT = "[document.getElementById('notifica').classList.contains('su'), document.getElementById('notificaT').textContent]"
    clic = lambda sel: pg.evaluate(f"document.querySelector({sel!r}).click()")
    n = await pg.evaluate("document.querySelectorAll('.ch-pan button').length")
    prova(n == 10, f"CHIAMATA: la prova sotto il telefono, visibile ({n} tasti)")
    await clic('[data-ch-arriva="pioggia"]'); await pg.wait_for_timeout(800)
    prova(await pg.evaluate(CL) == "chiamata piena", "CHIAMATA: iPhone bloccato, squilla a tutto schermo")
    await clic('#chiamata [data-ch="accetta"]'); await pg.wait_for_timeout(1600)
    v = await pg.evaluate("[document.getElementById('chiamata').className, !document.getElementById('chVoce').hidden, document.getElementById('chVoce').textContent]")
    prova(v[0] == "chiamata parla" and v[1] and "pioggia" in v[2], f"CHIAMATA: risposto, JARVIS dice il messaggio {v[2][:40]!r}")
    await pg.wait_for_timeout(6000)
    await clic('[data-ch-dico="1"]'); await pg.wait_for_timeout(3600)
    prova(await pg.evaluate(CL) == "chiamata", "CHIAMATA: «Grazie, Jarvis, a dopo» → «A dopo, Sir.» e chiude")
    await clic('[data-ch-blocca="0"]'); await clic('[data-ch-arriva="briefing"]'); await pg.wait_for_timeout(800)
    prova(await pg.evaluate(CL) == "chiamata banner", "CHIAMATA: iPhone in mano, il riquadro in alto")
    await clic('#chiamata [data-ch="rifiuta"]'); await pg.wait_for_timeout(600)
    k = await pg.evaluate(NOT)
    prova(k[0] and k[1].startswith("Buongiorno, Sir"), f"CHIAMATA: Rifiuta → la notifica di sempre {k[1][:30]!r}")
    await pg.evaluate("document.getElementById('notifica').classList.remove('su')"); await pg.wait_for_timeout(400)
    await clic('[data-ch-arriva="bea"]'); await pg.wait_for_timeout(800)
    k = await pg.evaluate(NOT)
    prova(await pg.evaluate(CL) == "chiamata banner" and not k[0], "CHIAMATA: Bea, squilla e la notifica non copre il riquadro")
    await clic('#chiamata [data-ch="rifiuta"]'); await pg.wait_for_timeout(600)
    k = await pg.evaluate(NOT)
    prova(k[0] and "Bea ha bisogno di lei" in k[1], "CHIAMATA: Bea, finita la chiamata c'è la notifica")
    await pg.evaluate("document.getElementById('notifica').classList.remove('su')")
    await clic('[data-ch-arriva="obiettivi"]'); await pg.wait_for_timeout(5200)
    prova(await pg.evaluate(CL) == "chiamata banner", "CHIAMATA: Lotti Mac trova una buona nuova, squilla")
    await clic('#chiamata [data-ch="accetta"]'); await pg.wait_for_timeout(700)
    prova(await pg.evaluate(CL) == "chiamata pillola", "CHIAMATA: risposto dal riquadro, la pillola verde in alto")
    await clic('#chiamata'); await pg.wait_for_timeout(500); await clic('#chiamata [data-ch="fine"]'); await pg.wait_for_timeout(2500)
    o = await pg.evaluate("[document.getElementById('chiamata').className, !!document.getElementById('obF') && document.getElementById('obF').classList.contains('su')]")
    prova(o == ["chiamata", True], f"CHIAMATA: chiusa, si apre la pagina dell'obiettivo {o}")
    await clic('[data-ch-voce="1"]'); await pg.wait_for_timeout(4000)
    l = await pg.evaluate("document.getElementById('chLista').textContent")
    prova("8:00" in l and "riunione" in l, f"CHIAMATA: «chiamami alle 8 per la riunione» in programma {l[:40]!r}")
    await clic('[data-ch-voce="2"]'); await pg.wait_for_timeout(4000)
    l = await pg.evaluate("document.getElementById('chLista').textContent")
    prova("8:00" not in l, f"CHIAMATA: «annulla la chiamata delle 8» {l[:40]!r}")
    await pg.evaluate("document.querySelector('[data-ch=\"pioggia\"]').click()")
    await clic('[data-ch-arriva="pioggia"]'); await pg.wait_for_timeout(800)
    k = await pg.evaluate(NOT)
    prova(await pg.evaluate(CL) == "chiamata" and k[0] and "pioggia" in k[1], "CHIAMATA: pioggia spenta in Impostazioni → solo la notifica")
    await pg.evaluate("document.querySelector('[data-ch=\"pioggia\"]').click()")
    await pg.evaluate("document.getElementById('obF')?.classList.remove('su')")
    await pg.evaluate("document.getElementById('rotella').click()"); await pg.wait_for_timeout(1800)
    s = await pg.evaluate("""(() => { const h = [...document.querySelectorAll('h5.testa-i')].find((x) => x.textContent === 'CHIAMATE'), s = document.querySelector('#impostazioni > .impo');
      s.scrollTop += h.getBoundingClientRect().top - s.getBoundingClientRect().top - 80; const T = document.querySelector('#cornice .telefono').getBoundingClientRect(), r = h.getBoundingClientRect();
      return [r.top > T.top && r.bottom < T.bottom, document.querySelectorAll('#impostazioni [data-ch]').length]; })()""")
    prova(s == [True, 5], f"CHIAMATA: Impostazioni scorre fino a CHIAMATE, 5 voci {s}")
    prova(not errori, f"CHIAMATA: nessun errore della pagina {errori[:2]}")
    await b.close()

FUORI_TEL = """(() => { const s = document.querySelector('#cornice .telefono'), r = s.getBoundingClientRect(), f = [];
  s.querySelectorAll('#axF *, #sezione *').forEach((e) => { const q = e.getBoundingClientRect(); if (!q.width || !q.height || q.bottom < r.top || q.top > r.bottom) return; const st = getComputedStyle(e); if (st.visibility === 'hidden' || +st.opacity === 0) return;
    let p = e.parentElement, scorre = false; while (p && p !== s) { const o = getComputedStyle(p).overflowX; if (o === 'auto' || o === 'scroll' || o === 'hidden') { scorre = true; break; } p = p.parentElement; }
    if (!scorre && (q.right > r.right + 1 || q.left < r.left - 1)) f.push((e.id || e.className || e.tagName).toString().slice(0, 30)); });
  return f.slice(0, 5); })()"""
# un testo tagliato: solo i sottotitoli dell'elenco e le note delle versioni possono finire coi puntini
TAGLIATI = """[...document.querySelectorAll('#axGiu *, #axDock *, #axEsito *, #axSotto')].filter((e) => !e.children.length && e.scrollWidth > e.clientWidth + 1 && getComputedStyle(e).overflow !== 'visible' && !e.closest('.lab-nota, textarea') && e.getBoundingClientRect().width).map((e) => e.textContent.slice(0, 40))"""


async def laboratorio(pw):
    """30 dic · IL LABORATORIO DEL WORKSHOP: le prove vere, le correzioni, gli avvisi, le automazioni (workshop/officina.js)."""
    b, pg, errori = await pagina(pw, 393, 852)
    J = pg.evaluate
    app = lambda n: J(f"(() => {{ const a = WS.APP.find((x) => x.id === '{n}'); return a ? {{ stato: a.stato, fase: a.fase, passo: a.passo, pct: a.pct, v: a.cur + 1, quante: a.vers.length, prove: a.prove && [a.prove.ok, a.prove.tot], manca: a.prove && a.prove.manca, lavora: a.lavora && a.lavora.fase }} : null; }})()")
    detto = lambda: J("document.getElementById('axEsito').hidden ? '' : document.getElementById('axEsitoT').innerText")
    giu = lambda: J("(() => { const g = document.getElementById('axGiu'); return g && g.classList.contains('su') ? g.innerText.replace(/\\s+/g, ' ') : ''; })()")
    tocca = lambda q: J(f"document.querySelector({q!r}).click()")
    dock = lambda k: tocca(f'#axDock [data-az="{k}"]')
    riga = lambda n: J(f"document.querySelector('[data-apri=\"{n}\"]')?.innerText.replace(/\\s+/g, ' ') ?? ''")
    aspetta = lambda js, ms=25000: pg.wait_for_function(js, timeout=ms)
    lavora = lambda n: aspetta(f"!WS.APP.find((x) => x.id === '{n}').lavora")
    ora = pg.wait_for_timeout
    tasto = lambda t: J(f"[...document.querySelectorAll('#axTasti button')].find((x) => !x.hidden && x.textContent.trim() === {t!r}).click()")
    cornice = lambda: next(f for f in pg.frames if f.parent_frame == pg.main_frame)

    # 1. nasce storta, si corregge, passa tutte le prove
    await J("LAB.scena('nasce')")
    visti, righe = [], []
    for _ in range(400):
        a = await app("magazzino")
        if a:
            k = f"{a['passo']}"
            if not visti or visti[-1] != k:
                visti.append(k); righe.append(await riga("magazzino"))
            if a["stato"] not in ("costruzione",):
                break
        await ora(60)
    prova(visti == ["Capisco", "Progetto", "Codice", "Prova", "Correggo 1 di 3", "Prova", "Pronta"], f"LABORATORIO: i passi veri {' › '.join(visti)}")
    prova(any("CORREGGO 1 DI 3" in r.upper() for r in righe) and any("%" in r for r in righe), "LABORATORIO: la riga dice il passo e la percentuale")
    await ora(500)
    d = await detto()
    prova(d == "Pronta: Magazzino. 12 prove su 12. La apro, Sir?", f"LABORATORIO: JARVIS nella sezione: {d}")
    prova(not await J("document.getElementById('notifica').classList.contains('su') || !!CH_STATO.viva"), "LABORATORIO: sta guardando, niente notifica né telefonata")
    await tasto("APRI"); await ora(1300)
    f = cornice()
    for n, q, z in (("Cinghia dentata", "12", "8,50"), ("Cuscinetto", "300", "2")):
        await f.fill("#i1", n); await f.fill("#i2", q); await f.fill("#i3", z); await f.click("#f button")
    prova(await f.inner_text("#q2") == "702 €", f"LABORATORIO: Magazzino si usa davvero, totale {await f.inner_text('#q2')}")
    await f.click("[data-k='0']"); prova(await f.inner_text("#q2") == "102 €", "LABORATORIO: tolto un pezzo il totale torna")
    await dock("prove"); await ora(500); g = await giu()
    prova("PROVE 12 SU 12" in g and "GIRI 2" in g and "SOMMA DUE PEZZI" in g.upper() and "CORREGGI" not in g.upper().replace("CORREGGO", ""), f"PROVE: {g[:60]}")
    muti = await J("""(async () => { const v = []; for (const n of [...document.querySelectorAll('[data-lab-si]')].map((x) => x.dataset.labSi)) { document.querySelector(`[data-lab-si="${CSS.escape(n)}"]`).click(); const c = document.querySelector('.lab-cosa'); if (!c || c.textContent.length < 12) v.push(n); } return v; })()""")
    prova(not muti, f"PROVE: ogni prova toccata dice cosa guarda {muti}")
    prova(not await J(TAGLIATI) and not await J(FUORI_TEL), f"PROVE: niente tagliato né fuori dai bordi {await J(TAGLIATI)} {await J(FUORI_TEL)}")
    await tocca("#axVelo"); await ora(300); await tocca("#axChiudi"); await ora(600)

    # 2. quella non finita si apre lo stesso, dice perché, si corregge
    r = await riga("mostra"); prova("NON FINITA · SCHERMO, CONTATTI" in r.upper() and "5 SU 7" in r.upper(), f"NON FINITA: la riga dice {r}")
    await tocca('[data-apri="mostra"]'); await ora(1300)
    prova(await J("document.getElementById('axF').classList.contains('su')") and (await J("document.getElementById('axSotto').textContent")) == "v1 · non finita · 5 su 7", "NON FINITA: si apre lo stesso, con scritto «non finita · 5 su 7»")
    prova(await cornice().evaluate("document.documentElement.scrollWidth > innerWidth + 40"), "NON FINITA: il difetto si vede (il menu esce dallo schermo)")
    await dock("pubblica"); await ora(500); g = await giu()
    prova("2 prove non passano: «SCHERMO» e «CONTATTI». La metto online lo stesso, Sir?" in g, f"PUBBLICA: chiede prima ({g[10:90]})")
    await tocca("#axPubNo"); await ora(300)
    await dock("prove"); await ora(400); await tocca("[data-lab-correggi]"); await aspetta("WS.APP.find((x) => x.id === 'mostra').lavora?.fase === 'correggo'"); await ora(300)
    g = await giu(); prova("La correggo, Sir." in g and "CORREGGO" in g and "5 SU 7" in g and "stima 0,03 $" in g, f"CORREGGI: al lavoro coi passi ({g[:90]})")
    await lavora("mostra"); await ora(900); a = await app("mostra"); g = await giu()
    prova(a["prove"] == [7, 7] and a["v"] == 2 and a["stato"] == "pronta" and "Manca mail" in g, f"CORREGGI: 7 su 7, versione 2, manca la mail {a['prove']} {a['manca']}")
    prova(not await cornice().evaluate("document.documentElement.scrollWidth > innerWidth + 1") and "esempio.it" not in await cornice().inner_text("body"), "CORREGGI: il menu sta nello schermo, la mail finta non c'è più")
    await tocca("[data-lab-metti]"); await ora(400); prova(await J("document.getElementById('axModT').value") == "Metti la mail: ", "METTI: apre MODIFICA già scritta")
    await J("(() => { const t = document.getElementById('axModT'); t.value += 'ciao@mostratracce.it'; document.getElementById('axModSi').click(); })()"); await ora(300); await lavora("mostra"); await ora(500)
    a = await app("mostra"); g = await giu()
    prova("Fatto: messa la mail. È la versione 3. 7 prove su 7." in g and not a["manca"], f"METTI: {g[9:90]}")
    prova("ciao@mostratracce.it" in await cornice().inner_text("body"), "METTI: la mail vera è nella pagina")
    await ora(2700); await dock("pubblica"); await ora(300); await tocca("#axPubSi"); await ora(1700); g1 = await giu(); await ora(2600); g2 = await giu()
    prova("CONTROLLO" in g1 and "CONTROLLATA" in g2 and "matteocosta1.github.io/mostra" in g2, "PUBBLICA: online, poi «CONTROLLATA»")
    await tocca("#axVelo"); await tocca("#axChiudi"); await ora(500)

    # 3. la modifica che rompe: resta la versione di prima, quella nuova sta fra le VERSIONI
    await J("LAB.scena('rompe')"); await aspetta("WS.APP.find((x) => x.id === 'lavori').lavora"); prova("La sto già cambiando" in await J("LAB.fai('correggi', 'lavori')") or "Ci sto già lavorando" in await J("LAB.fai('prova', 'lavori')"), "MODIFICA: una alla volta")
    await lavora("lavori"); await ora(300); g = await giu(); a = await app("lavori")
    prova("Non ci sono riuscito, Sir: la modifica rompe «SCHERMO»: resta la versione di prima." in g and a["v"] == 2 and a["quante"] == 3 and a["prove"] == [11, 11], f"ROMPE: {g[9:120]}")
    await ora(3900); await dock("versioni"); await ora(400); g = await giu()
    prova("v3 testi giganti 10 SU 11 TORNA" in g and "11 SU 11 QUESTA" in g, f"VERSIONI: ognuna col suo esito ({g[:80]})")
    await tocca('[data-torna="2"]'); await ora(900); a = await app("lavori"); prova(a["v"] == 3 and a["stato"] == "parziale", "VERSIONI: tornando a quella rotta è NON FINITA")
    await dock("versioni"); await ora(300); await tocca('[data-torna="1"]'); await ora(500); a = await app("lavori"); prova(a["v"] == 2 and a["stato"] == "pronta", "VERSIONI: tornando a quella buona è pronta")
    # il foglio chiuso mentre lavora: si usa la versione di prima, e alla fine lo dice
    await dock("modifica"); await ora(300); await J("(() => { const t = document.getElementById('axModT'); t.value = 'fondo chiaro'; document.getElementById('axModSi').click(); })()"); await ora(500)
    await tocca("#axVelo"); await ora(300); prova(await giu() == "" and (await app("lavori"))["lavora"], "MODIFICA: il foglio si chiude e il lavoro va avanti")
    await lavora("lavori"); await ora(500); n = await J("document.getElementById('notificaT').innerText.replace(/\\s+/g, ' ')")
    prova("Lavori: fondo chiaro. 11 prove su 11. La apro, Sir?" in n and (await app("lavori"))["v"] == 4, f"MODIFICA: finita, lo dice ({n})")
    await tocca("#axChiudi"); await ora(500)

    # 4. GitHub fermo: si apre, è da provare, si prova dalla riga
    await J("LAB.scena('github')"); await aspetta("WS.APP.find((x) => x.id === 'scorte')?.stato === 'parziale'"); await ora(300)
    prova(await detto() == "Scorte è scritta ma non l'ho provata, Sir: GitHub non è partito. Si apre lo stesso.", f"DA PROVARE: {await detto()}")
    r = await riga("scorte"); prova("DA PROVARE" in r.upper() and "PROVA" in r.upper().replace("DA PROVARE", ""), f"DA PROVARE: la riga ha il tasto PROVA ({r})")
    await tocca("[data-lab-riga='scorte']"); await ora(400); prova("Provo Scorte, Sir." in await detto(), "DA PROVARE: PROVA dalla riga"); await lavora("scorte"); await ora(300)
    a = await app("scorte"); prova(a["stato"] == "pronta" and a["prove"][0] == a["prove"][1], f"DA PROVARE: provata, {a['prove']}")

    # 5. le automazioni: il giro di prova, la notifica che arriva, le prossime tre volte
    await J("LAB.scena('auto')"); await aspetta("WS.AUTO[0].id.length > 8"); await ora(500); d = await detto(); t = await J("document.getElementById('axLab').innerText.replace(/\\s+/g, ' ')")
    prova("Fatta, Sir: parte ogni lunedì e giovedì alle 9:00, la prima volta" in d and "0,001 $" in d, f"AUTOMAZIONE: {d}")
    prova("NOTIFICA Ordini nuovi su Denim" in t and t.count("9:00") == 3 and all(x in t for x in ("ORARIO", "PASSI", "AVVISO", "SILENZIO")), f"AUTOMAZIONE: la notifica e le prossime tre volte ({t})")
    await tasto("PROVA"); await ora(1900); prova("4 prove su 4, Sir." in await detto(), f"AUTOMAZIONE: PROVA ({await detto()})"); prova((await J("WS.AUTO[0].nome")) == "Ordini", f"AUTOMAZIONE: il nome è la cosa, non il giorno ({await J('WS.AUTO[0].nome')})")
    crea = lambda t: J(f"(() => {{ const c = document.getElementById('axDesc'); c.value = {t!r}; c.dispatchEvent(new Event('input', {{ bubbles: true }})); document.getElementById('axCrea').click(); }})()")
    await crea("ogni ora controlla se denim.it risponde e avvisami"); await ora(2300); d = await detto()
    prova("L'ho scritta ma resta spenta, Sir: denim.it non risponde (404)." in d and not await J("WS.AUTO[0].on"), f"AUTOMAZIONE: quella che non va resta spenta ({d})")
    await crea("dal lunedì al venerdì alle 8 chiamami con i numeri di Lavori"); await ora(2300); t = await J("document.getElementById('axLab').innerText.replace(/\\s+/g, ' ')")
    prova("CHIAMATA" in t and "da lunedì a venerdì" in (await detto()).replace("dal", "da").replace(" al ", " a "), f"AUTOMAZIONE: «chiamami» è una telefonata ({await detto()})")
    await crea("ogni 5 minuti guarda il sito"); await ora(400); prova("«ogni 5 minuti» non lo so ancora fare, Sir" in await detto(), "AUTOMAZIONE: quello che non si può lo dice prima di spendere")
    for frase, quando in (("ogni giorno alle 9", "ogni giorno 9:00"), ("ogni domenica alle 3", "ogni dom 3:00"), ("ogni ora", "ogni ora"), ("ogni 2 ore", "ogni 2 ore"), ("ogni lunedì e giovedì alle 9", "ogni lun e gio 9:00"), ("dal lunedì al venerdì alle 8", "lun-ven 8:00"),
                          ("ogni giorno alle 9 e alle 18", "ogni giorno 9:00 e 18:00"), ("ogni 15 del mese alle 10", "ogni 15 del mese 10:00"), ("tutte le sere alle 8", "ogni giorno 20:00"), ("nel weekend alle 10", "ogni sab e dom 10:00")):
        o = await J(f"LAB.orarioDi({frase!r})"); v = await J(f"LAB.prossime({frase!r})")
        prova(o["quando"] == quando and len(set(v)) == 3, f"ORARI: «{frase}» → {o['quando']}, {o['prossima']} (poi {', '.join(v[1:])})")
    await J("OBI_GIRO && 0"); await J("WS.lista()")

    # 6. gli avvisi: le stesse leve nella sezione e nelle Impostazioni
    leve = lambda: J("[...document.querySelectorAll('[data-lab-leva]')].map((x) => x.getAttribute('aria-pressed')).join() + ' ' + document.querySelector('#impostazioni [data-ch=\"workshop\"]').checked")
    prova(await leve() == "true,true true", f"AVVISI: accese tutte e due ({await leve()})")
    await tocca("[data-lab-leva='chiamata']"); prova(await leve() == "true,false false", "AVVISI: Chiamata spenta anche in Impostazioni")
    await J("document.querySelector('#impostazioni [data-ch=\"workshop\"]').click()"); prova(await leve() == "true,true true", "AVVISI: riaccesa dalle Impostazioni, anche nella sezione")

    # 7. fuori da JARVIS: l'isola coi passi, la telefonata, la notifica se non risponde; spente, silenzio
    dentro = lambda: J("document.querySelector('.di').innerText.replace(/\\s+/g, ' ')")
    await J("LAB.scena('fuori')"); await aspetta("DI.fuori() && WS.APP.find((x) => x.id === 'magazzino')?.fase === 'codice'"); await ora(900)
    stretta = await J("document.querySelector('.di-c-box').innerText.trim()"); prova(stretta == "CODICE" and await J("DI.stato()") == "workshop", f"ISOLA: stretta dice il passo ({stretta})")
    await tocca(".di"); await ora(400); prova("WORKSHOP · CODICE" in await dentro() and "Magazzino · scrivo il codice" in await dentro() and "%" not in await dentro(), f"ISOLA: aperta, {await dentro()}")
    passi = lambda: J("[...document.querySelectorAll('.di-e-box .lab-passi span')].map((x) => x.textContent + ':' + x.className).join(' ')")
    prova(await passi() == "CAPISCO:ok PROGETTO:ok CODICE:fa PROVA: PRONTA:", f"ISOLA: i cinque passi ({await passi()})")
    await aspetta("CH_STATO.viva"); await ora(300); prova(await J("document.getElementById('chiamata').className") == "chiamata piena", "CHIAMATA: finito il lavoro squilla")
    alto = await J("(() => { const r = document.querySelector('.ch-in [data-ch=\"accetta\"]').getBoundingClientRect(), e = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return !!e.closest('#chiamata'); })()")
    prova(alto, "CHIAMATA: sopra la Home, si tocca"); await tocca('.ch-in [data-ch="rifiuta"]'); await ora(500)
    n = await J("[document.getElementById('notifica').classList.contains('su'), document.getElementById('notificaT').innerText.replace(/\\s+/g, ' ')]"); prova(n[0] and "Pronta: Magazzino. 12 prove su 12." in n[1], f"CHIAMATA: rifiutata, resta la notifica ({n[1]})")
    await tocca("#notifica"); await ora(1300); prova(await J("!DI.fuori() && WS.aperta()?.id === 'magazzino'"), "NOTIFICA: toccata, apre il progetto"); await tocca("#axChiudi"); await ora(400)
    await J("LAB.scena('fuori')"); await aspetta("CH_STATO.viva"); await tocca('.ch-in [data-ch="accetta"]'); await ora(1300)
    v = await J("document.getElementById('chVoce').innerText.trim()"); prova(v == "«Sir, Magazzino è pronta: 12 prove su 12.»", f"CHIAMATA: JARVIS dice {v}")
    await tocca('.ch-tasti [data-ch="fine"]'); await ora(1200); prova(await J("!DI.fuori() && WS.aperta()?.id === 'magazzino'"), "CHIAMATA: chiusa, apre il progetto"); await tocca("#axChiudi"); await ora(400)
    await J("document.getElementById('notifica').classList.remove('su')"); await tocca("[data-lab-leva='chiamata']"); await tocca("[data-lab-leva='notifiche']")
    await J("LAB.scena('fuori')"); await aspetta("DI.fuori()"); await ora(700); prova(await J("DI.stato()") is None, "AVVISI spenti: niente isola"); await aspetta("WS.APP.find((x) => x.id === 'magazzino')?.stato === 'pronta'"); await ora(500)
    prova(not await J("!!CH_STATO.viva || document.getElementById('notifica').classList.contains('su')"), "AVVISI spenti: né telefonata né notifica"); await J("DI.dentro()")
    await tocca("[data-lab-leva='notifiche']"); await tocca("[data-lab-leva='chiamata']"); await ora(300)

    # 7 bis. una modifica che rompe, fuori da JARVIS: l'isola non dice «pronta», dice che resta com'era
    await J("(() => { const a = WS.APP.find((x) => x.id === 'magazzino'); LAB.modifica(a, 'scritte giganti'); DI.fuoriOra(); })()"); await aspetta("!WS.APP.find((x) => x.id === 'magazzino').lavora"); await ora(300)
    prova("COM'ERA" in await dentro() and "resta la versione di prima" in await dentro() and "PRONTA:" in await passi() and "PROVA:" not in await passi(), f"ISOLA: la modifica rompe, {await dentro()} · {await passi()}")
    await aspetta("CH_STATO.viva"); await tocca('.ch-in [data-ch="rifiuta"]'); await ora(400); await J("document.getElementById('notifica').classList.remove('su'); DI.dentro()"); await ora(300)

    # 8. a voce (le stesse azioni che può chiamare un gesto)
    for k, atteso in (("stato", "Magazzino è pronta, Sir: 12 prove su 12."), ("stato:mostra", "Mostra è pronta, Sir: 7 prove su 7."), ("correggi:mostra", "Mostra è a posto, Sir: 7 prove su 7."), ("zitto", "Va bene, Sir: niente telefonate dal Workshop. Le mando la notifica."), ("chiama", "D'accordo, Sir: la chiamo a ogni lavoro finito.")):
        await J(f"LAB.aVoce({(k if ':' in k or k in ('zitto', 'chiama') else k + ':magazzino')!r})"); await ora(250); prova(await detto() == atteso, f"VOCE «{k}»: {await detto()}")
    await J("LAB.aVoce('prova:denim')"); await ora(400); prova("Provo Denim, Sir." in await detto() and "PROVA" in await J("document.getElementById('axLab').innerText"), "VOCE: «prova Denim» parte e mostra i passi")
    await J("document.querySelector('#axHud [data-hud=stato]').click()"); await ora(200); prova("Denim è al" in await detto() and "la sto provando" in await detto(), f"STATO: {await detto()}")
    await lavora("denim"); await ora(400); prova("Denim: 10 prove su 10, Sir." in await detto(), f"VOCE: finita, {await detto()}")
    await J("document.querySelector('#axHud [data-hud=costi]').click()"); await ora(200); prova("giri su GitHub" in await detto() and "dentro i gratis" in await detto(), f"COSTI: {(await detto())[-60:]}")

    # 9. gli ologrammi con una non finita, in ogni momento del lavoro
    await J("(() => { const a = WS.APP.find((x) => x.id === 'mostra'); a.cur = 0; a.prove = a.vers[0].prove; a.stato = 'parziale'; a.fase = 'nonfinita'; WS.lista(); })()")
    for k in (0, 1, 2):
        await J(f"document.querySelectorAll('#apProve button')[{k}].click()"); await ora(700)
    await J("document.querySelectorAll('#apProve button')[1].click()"); await J("LAB.scena('nasce')"); await aspetta("WS.APP.find((x) => x.id === 'magazzino')?.stato === 'costruzione'"); await aspetta("WS.APP.find((x) => x.id === 'magazzino')?.stato === 'pronta'"); await ora(400)
    prova(not errori, f"OLOGRAMMI: ORBITA, FUCINA, ESPLOSO in ogni momento senza errori {errori[:2]}")

    # 10. il polso e la scheda della 3V
    await J("LAB.scena('polso')"); await ora(2300); t = await J("document.getElementById('axWl').innerText.replace(/\\s+/g, ' ')")
    prova("Mostra 5 su 7 Non finita · schermo" in t, f"POLSO: {t[:90]}")
    q = await J("(() => { const r = document.querySelector('#orologioMock .cassa-c').getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth && r.top >= 0 && r.bottom <= innerHeight; })()"); prova(q, "POLSO: l'orologio intero nella pagina")
    await J("LAB.scena('polso')"); await ora(300)
    prova(not errori, f"LABORATORIO: nessun errore della pagina {errori[:2]}")
    await b.close()
    # 11. gli altri schermi: il riquadro dell'automazione, il foglio PROVE, il dock coi sei tasti, il polso
    for nome, w, h in SCHERMI:
        b, pg, errori = await pagina(pw, w, h); J = pg.evaluate
        await J("LAB.scena('auto')"); await pg.wait_for_function("WS.AUTO[0].id.length > 8", timeout=20000); await pg.wait_for_timeout(700); f1 = await J(FUORI_TEL)
        await J("WS.apri(WS.APP.find((x) => x.id === 'mostra'))"); await pg.wait_for_timeout(1200); await J("document.querySelector('#axDock [data-az=\"prove\"]').click()"); await pg.wait_for_timeout(600); f2 = await J(FUORI_TEL); tg = await J(TAGLIATI)
        await J("LAB.scena('polso')"); await pg.wait_for_timeout(1200)
        q = await J("(() => { const r = document.querySelector('#orologioMock .cassa-c').getBoundingClientRect(), p = document.getElementById('scelte').getBoundingClientRect(); return r.left >= 0 && r.top >= 0 && r.bottom <= innerHeight && (r.right <= p.left || r.bottom <= p.top); })()")
        prova(not f1 and not f2 and not tg and q and not errori, f"LABORATORIO su {nome}: niente fuori dai bordi né tagliato {f1} {f2} {tg} polso {q} {errori[:1]}")
        await b.close()


STATO_RULLO = """(() => { const t = document.querySelector('#cornice .telefono').getBoundingClientRect(), k = t.width / 393, r = document.querySelector('#rulloPresa').getBoundingClientRect();
  return { aperto: NOMI_DOCK.aperto, u: NOMI_DOCK.u, x: r.left + r.width / 2, y: r.top + r.height * .6, k, tab: TABVERE.S.v3Su, sez: document.querySelector('#sezione.su')?.textContent.slice(0, 60) || '',
    sist: !document.querySelector('#menuSist').hidden, grande: [...document.querySelectorAll('.icona.testa')].map((b) => parseFloat(getComputedStyle(b).scale) || 1),
    icone: [...document.querySelectorAll('.icona.testa')].map((b) => { const q = b.getBoundingClientRect(); return [q.left + q.width / 2, q.top + q.height / 2]; }) }; })()"""


async def gennaio(pw):
    import functools, http.server, os, threading, time
    class Zitto(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Zitto, directory=os.path.dirname(PAGINA[7:])))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    casa = f"http://127.0.0.1:{srv.server_port}/{os.path.basename(PAGINA[7:])}"
    for nome, w, h in [("telefono", 375, 667), ("computer", 1200, 1000)]:
        b = await pw.chromium.launch(args=["--autoplay-policy=no-user-gesture-required"])
        col_dito = w < 900
        ctx = await b.new_context(viewport={"width": w, "height": h}, device_scale_factor=1, has_touch=col_dito, is_mobile=col_dito)
        pg = await ctx.new_page(); errori = []
        pg.on("pageerror", lambda e: errori.append(str(e)[:200]))
        await pg.goto(casa); await pg.wait_for_timeout(1500)
        # l'avvio è quello di sempre (il signore, 2 gen: «deve essere uguale ad oggi»): stessa traccia, stessi istanti, nessuna versione corta
        await pg.evaluate("""() => { const V = window.__V = { t0: 0 }, tel = document.querySelector('#cornice .telefono'); let scena = false;
          const o = () => (performance.now() - V.t0) / 1000, giro = () => { if (V.t0) {
            if (!V.corona && tel.querySelectorAll('.sez.accesa').length >= 27) V.corona = o();
            if (!V.icone && tel.querySelectorAll('header .icona.testa.arriva').length === 8) V.icone = o();
            const an = [...tel.querySelectorAll('.olo4-anello')]; if (an.length) { scena = true; if (!V.nasce && an.some((e) => +getComputedStyle(e).opacity > .05)) V.nasce = o(); } else if (scena && !V.scena) V.scena = o();
            if (!V.chat && !document.querySelector('.hud') && !/stampa|nascosta/.test(document.getElementById('scorri').className) && o() > 1.5) V.chat = o(); } requestAnimationFrame(giro); }; giro(); }""")
        await pg.evaluate("__V.t0 = performance.now(); document.querySelector('#cornice .pulito-avvio').click()")
        await pg.wait_for_timeout(19000)
        v = await pg.evaluate("__V"); corto = await pg.evaluate("!!document.querySelector('[data-r=\"avvio\"]') || typeof AVVIO_TOLTI !== 'undefined'")
        prova(not corto and all(v.get(x) for x in ("corona", "icone", "chat", "scena", "nasce")) and v["icone"] - v["nasce"] > 4.5 and 15 < v["icone"] < 17.5 and v["chat"] < v["nasce"],
              f"avvio di sempre su {nome}: corona {v.get('corona', 0):.1f} · chat {v.get('chat', 0):.1f} · ologrammi da {v.get('nasce', 0):.1f} · icone in alto {v.get('icone', 0):.1f} s")
        # lo sfondo quasi fermo
        dur = await pg.evaluate("[...document.querySelectorAll('#cornice .telefono .sfv .corre canvas')].map((c) => parseFloat(getComputedStyle(c).animationDuration))")
        prova(dur and all(38 / d < 1 for d in dur if d), f"sfondo su {nome}: un quadretto ogni {min(d for d in dur if d):.0f} secondi (meno di un punto al secondo)")
        # il rullo
        cdp = await ctx.new_cdp_session(pg)
        async def giu(x, y, ora=None):
            if col_dito: await cdp.send("Input.dispatchTouchEvent", {"type": "touchStart", "touchPoints": [{"x": x, "y": y}], **({"timestamp": ora} if ora else {})})
            else: await pg.mouse.move(x, y); await pg.mouse.down()
        async def va(x, y, ora=None):
            if col_dito: await cdp.send("Input.dispatchTouchEvent", {"type": "touchMove", "touchPoints": [{"x": x, "y": y}], **({"timestamp": ora} if ora else {})})
            else: await pg.mouse.move(x, y)
        async def su(ora=None):
            if col_dito: await cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": [], **({"timestamp": ora} if ora else {})})
            else: await pg.mouse.up()
        stato = lambda: pg.evaluate(STATO_RULLO)
        async def apri(i):                              # dal telefono un tocco su un'icona, dal computer il puntatore sopra
            s = await stato()
            if col_dito: await giu(*s["icone"][i]); await pg.wait_for_timeout(50); await su()
            else: await pg.mouse.move(*s["icone"][i]); await pg.mouse.move(s["icone"][i][0] + 1, s["icone"][i][1])
            await pg.wait_for_timeout(500); return await stato()
        async def scorri(dx, passi=12, fermo=False, ms=12, da=0):
            s = await stato(); t = time.time(); await giu(s["x"] + da * s["k"], s["y"], t)
            for i in range(1, passi + 1): await va(s["x"] + (da + dx * i / passi) * s["k"], s["y"], t + .008 * i); await pg.wait_for_timeout(ms if fermo else 0)
            return t + .008 * (passi + 1)
        s = await apri(3); prova(s["aperto"] and round(s["u"]) == 3, f"rullo su {nome}: si apre da MUSICA")
        t = await scorri(-60, 20, True, da=30); await pg.wait_for_timeout(120); m = await stato()
        prova(3.4 < m["u"] < 4.2 and max(m["grande"]) > 1.2, f"rullo su {nome}: gira sotto il dito e le icone lo seguono ({m['u']:.2f})")
        await su(t + .5); await pg.wait_for_timeout(700); f = await stato(); prova(f["aperto"] and abs(f["u"] - 4) < .01 and not f["sez"], f"rullo su {nome}: lasciato si ferma su un nome e non apre niente")
        if col_dito:
            t = await scorri(-80, 5, da=50); await su(t); await pg.wait_for_timeout(900); f = await stato(); prova(f["u"] >= 5.99, f"rullo su {nome}: un colpo svelto lo fa correre ({f['u']:.1f})")
        for _ in range(2):
            t = await scorri(-140, 14, True, 8, 70); e = await stato(); await su(t + .5); await pg.wait_for_timeout(600)
        f = await stato(); prova(7 < e["u"] < 7.5 and abs(f["u"] - 7) < .01, f"rullo su {nome}: all'ultimo nome tira e torna ({e['u']:.2f} → {f['u']:.2f})")
        prova(not f["tab"], f"rullo su {nome}: la tab del bordo non esce")
        if col_dito:
            t = await scorri(60, 4, da=-40); await su(t); await pg.wait_for_timeout(40); s = await stato(); await giu(s["x"], s["y"]); a = await stato(); await pg.wait_for_timeout(150); z = await stato(); await su(); await pg.wait_for_timeout(600); f = await stato()
            prova(abs(a["u"] - z["u"]) < .02 and f["aperto"] and not f["sez"], f"rullo su {nome}: preso al volo si ferma e non apre")
            s = await stato(); await giu(s["x"], s["y"])
            for i in range(1, 9): await va(s["x"], s["y"] + 6 * i)
            await su(); await pg.wait_for_timeout(400); f = await stato(); prova(f["aperto"] and not f["sez"], f"rullo su {nome}: il dito che scende non è un tocco")
            await pg.wait_for_timeout(2800); f = await stato(); prova(not f["aperto"], f"rullo su {nome}: lasciato, dopo 2,5 secondi si richiude")
        else:
            s = await stato(); await pg.mouse.move(s["x"], s["y"]); await pg.wait_for_timeout(3200); f = await stato(); prova(f["aperto"], "rullo su computer: col puntatore sopra resta aperto")
            await pg.mouse.move(s["x"], s["y"] + 300); await pg.wait_for_timeout(700); f = await stato(); prova(not f["aperto"], "rullo su computer: tolto il puntatore si richiude")
        # un nome davanti e uno di lato: ognuno apre la sua sezione
        s = await apri(3); await giu(s["x"], s["y"]); await pg.wait_for_timeout(60); await su(); await pg.wait_for_timeout(1400); f = await stato()
        prova("MUSICA" in f["sez"] and not f["aperto"], f"rullo su {nome}: toccato MUSICA si apre MUSICA")
        await pg.evaluate("document.querySelector('#sezione.su .chiudi, #sezione.su [data-chiudi]')?.click()"); await pg.wait_for_timeout(1200)
        if (await stato())["sez"]: await pg.evaluate("chiudiSezione?.()"); await pg.wait_for_timeout(1200)
        s = await apri(4); await giu(s["x"] + 62 * s["k"], s["y"]); await pg.wait_for_timeout(60); await su(); await pg.wait_for_timeout(700); f = await stato()
        prova(f["sist"], f"rullo su {nome}: toccato SISTEMI di lato si apre il menù")
        g = await pg.evaluate("""(() => { const m = document.querySelector('#menuSist'), t = document.querySelector('#cornice .telefono').getBoundingClientRect(), r = m.getBoundingClientRect(), i = document.querySelector('header .icona.testa').getBoundingClientRect(), c = getComputedStyle(m);
          return { dentro: r.left >= t.left && r.right <= t.right, sotto: r.top >= i.bottom, tondo: parseFloat(c.borderTopLeftRadius), ang: !!m.querySelector('.ang'), voci: [...m.querySelectorAll('button span')].map((x) => x.firstChild.textContent.trim()), tagli: [...m.querySelectorAll('em')].filter((e) => e.scrollWidth > e.clientWidth + 1).length }; })()""")
        prova(g["dentro"] and g["sotto"] and g["tondo"] == 0 and g["ang"] and len(g["voci"]) == 5 and not g["tagli"], f"SISTEMI su {nome}: vetro delle tab, sotto le icone, cinque voci intere {g['voci']}")
        await pg.evaluate("document.querySelector('#menuSist button').click()"); await pg.wait_for_timeout(1200); f = await stato(); prova("GITHUB" in f["sez"].upper() and not f["sist"], f"SISTEMI su {nome}: GitHub si apre e il menù si chiude")
        prova(not errori, f"2 gennaio su {nome}: nessun errore della pagina {errori[:2]}")
        await b.close()


async def main():
    async with async_playwright() as pw:
        if len(sys.argv) > 2:                                # solo le prove chieste per nome
            for n in sys.argv[2:]:
                await globals()[n](pw)
            print(f"\n{len(esiti) - esiti.count(False)} su {len(esiti)}"); sys.exit(1 if False in esiti else 0)
        await asyncio.gather(sezioni(pw), workshop(pw), tab(pw), elimina(pw), errori_jarvis(pw), selfie(pw))
        await obiettivi(pw)                 # 21 dic
        await chiamata(pw)                  # 21 dic, MARK XVI
        await laboratorio(pw)               # 30 dic
        await xray(pw)                      # da sola: WebGL e il modello 3D pesano
        await avvio_olo(pw)                 # da sola: misura tempi veri, con gli altri browser insieme sballano (2 processori)
        await gennaio(pw)                   # 2 gen 2027: sfondo, rullo, SISTEMI e avvio di sempre (tempi veri anche qui)
    sbagliate = esiti.count(False)
    print(f"\n{len(esiti) - sbagliate} prove su {len(esiti)} superate." if sbagliate else f"\nTutte le {len(esiti)} prove del mockup superate.")
    sys.exit(1 if sbagliate else 0)

asyncio.run(main())
