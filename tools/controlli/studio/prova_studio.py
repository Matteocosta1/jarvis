#!/usr/bin/env python3
"""La pagina VERA dello Studio (Studio3D/markx.html coi copioni di StudioWeb.swift) in un Chromium, con l'app finta intorno (gratis, senza rete).
Apre lo Studio, chiede un pezzo a voce e fa rispondere il server con un errore: controlla che la pagina si apra senza errori e che la frase
a schermo sia quella giusta. Serve Playwright.   python3 tools/controlli/studio/prova_studio.py"""
import asyncio, functools, http.server, json, os, shutil, sys, threading
from playwright.async_api import async_playwright
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
BANCO = os.environ.get("BANCO") or os.path.join(os.path.dirname(REPO), "banco-jarvis")
APP, DOVE = os.path.join(REPO, "Untitled Project"), os.path.join(BANCO, "studio"); os.makedirs(DOVE, exist_ok=True)


class Muto(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass


servizio = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Muto, directory=DOVE))
threading.Thread(target=servizio.serve_forever, daemon=True).start()
BASE = f"http://127.0.0.1:{servizio.server_address[1]}/"
for f in ("three.module.min.js", "replicad_single.js", "replicad_single.wasm"): shutil.copy(os.path.join(APP, "Studio3D", f), DOVE)
pagina = open(os.path.join(APP, "Studio3D", "markx.html"), encoding="utf-8").read().replace("jarvis3d://app/", BASE)
swift = open(os.path.join(APP, "StudioWeb.swift"), encoding="utf-8").read()
i = swift.index("static func copioneInizio"); a = swift.index('"""', i) + 3
inizio = swift[a:swift.index('"""', a)].replace("\\(iniziale)", "{}").replace("\\\\", "\\")
CASI = [("credito finito", "cervello: Your credit balance is too low to access the Anthropic API. Please go to Plans & Billing to upgrade or purchase credits.", "credito Anthropic è finito"),
        ("errore qualsiasi", "cervello: il modello non risponde (400)", "in un altro modo")]


async def main():
    ko = 0
    async with async_playwright() as pw:
        b = await pw.chromium.launch(args=["--use-gl=swiftshader", "--enable-webgl", "--ignore-gpu-blocklist"])
        for k, (nome, errore, attesa) in enumerate(CASI):
            app = """window.__msg=[];window.webkit={messageHandlers:{jarvis:{postMessage:function(o){window.__msg.push(o);
              if(o&&o.tipo==='cervello'){setTimeout(function(){window.__jarvisRisposta(o.id,false,%s)},200)}
              else if(o&&o.id&&o.tipo!=='ls'){setTimeout(function(){window.__jarvisRisposta&&window.__jarvisRisposta(o.id,false,'prova')},50)}}}}};""" % json.dumps(errore)
            t = pagina.index("<head>") + 6
            open(os.path.join(DOVE, f"p{k}.html"), "w", encoding="utf-8").write(pagina[:t] + "<script>" + app + inizio + "</script>" + pagina[t:])
            c = await b.new_context(viewport={"width": 393, "height": 852}, has_touch=True, is_mobile=True)
            p = await c.new_page(); guasti = []
            p.on("pageerror", lambda e: guasti.append(str(e)[:200]))
            await p.goto(f"{BASE}p{k}.html"); await p.wait_for_timeout(1500)
            await p.evaluate("document.documentElement.style.visibility='visible'; apriSezione('Studio')")
            for _ in range(60):
                await p.wait_for_timeout(500)
                if await p.evaluate("!!window.STUDIO_ATTIVO"): break
            await p.wait_for_timeout(1500)
            await p.evaluate("STUDIO_ATTIVO.voce('Crea un drago che dorme')")
            testo = ""
            for _ in range(30):
                await p.wait_for_timeout(500)
                testo = await p.evaluate("(document.body.innerText.match(/[^\\n]*(credito|altro modo)[^\\n]*/i)||[''])[0]")
                if testo: break
            ok = attesa in testo and not guasti
            ko += not ok
            print("✓" if ok else "✗", nome, "→", testo or "(niente a schermo)", *guasti[:2])
            await c.close()
        await b.close()
    print("TUTTE VERDI" if not ko else f"{ko} ROSSE")
    sys.exit(1 if ko else 0)

asyncio.run(main())
