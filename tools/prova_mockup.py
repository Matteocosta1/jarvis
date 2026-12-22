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
    # ogni progetto: i cinque fogli e «‹ Workshop»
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
        for k in ["MODIFICA", "VERSIONI", "PUBBLICA", "CODICE"]:
            await dock(k); await pg.wait_for_timeout(700)
            fogli.append((await giu()).startswith("SU"))
            await velo(); await pg.wait_for_timeout(500)
        prova(all(fogli) and not errori, f"{nome}: MODIFICA, VERSIONI, PUBBLICA, CODICE si aprono {errori[:2]}")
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
    await velo(); await pg.wait_for_timeout(200)
    prova("Ci lavoro" in await giu(), "MODIFICA: mentre lavora il velo non chiude")
    await pg.wait_for_timeout(1000)
    g = await giu()
    prova("Fatto: tasti rossi. È la versione" in g and ".." not in g, f"MODIFICA: {g[9:70]}")
    await pg.wait_for_timeout(2200)
    prova((await giu()).startswith("GIU"), "MODIFICA: finita, il foglio si chiude da solo")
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
    await swipe("king-rusto", 130)
    prova("La tolgo anche da internet." in await esito(), "online (King Rusto): «La tolgo anche da internet.»")
    await pg.click("#axEsitoEl"); await pg.wait_for_timeout(400)
    await pg.wait_for_timeout(15000)                        # la nuova finisce di costruirsi, poi tutti via e gli ologrammi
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
    prova(s == [True, 4], f"CHIAMATA: Impostazioni scorre fino a CHIAMATE, 4 voci {s}")
    prova(not errori, f"CHIAMATA: nessun errore della pagina {errori[:2]}")
    await b.close()

async def main():
    async with async_playwright() as pw:
        await asyncio.gather(sezioni(pw), workshop(pw), tab(pw), elimina(pw), errori_jarvis(pw), selfie(pw))
        await obiettivi(pw)                 # 21 dic
        await chiamata(pw)                  # 21 dic, MARK XVI
        await xray(pw)                      # da sola: WebGL e il modello 3D pesano
        await avvio_olo(pw)                 # da sola: misura tempi veri, con gli altri browser insieme sballano (2 processori)
    sbagliate = esiti.count(False)
    print(f"\n{len(esiti) - sbagliate} prove su {len(esiti)} superate." if sbagliate else f"\nTutte le {len(esiti)} prove del mockup superate.")
    sys.exit(1 if sbagliate else 0)

asyncio.run(main())
