# i nomi non devono saltare mentre la mano trema: si contano i cambi di posto in 10 secondi, in più direzioni e zoom
import asyncio,sys
sys.path.insert(0,'/home/claude/cielo')
from vedi import serve,pronta
from playwright.async_api import async_playwright
CONTA="""(ms)=>new Promise(r=>{const V=window.CIELO_VISTA,u={},c={},ac={};let n=0;const t0=performance.now();(function f(){n++;for(const [k,i,a] of V.nomi()){if(a>.5&&u[k]!==undefined&&u[k]!==i)c[k]=(c[k]||0)+1;if(a>.5)u[k]=i;const s=a>.5;if(ac[k]!==undefined&&ac[k]!==s)c['~'+k]=(c['~'+k]||0)+1;ac[k]=s}if(performance.now()-t0<ms)requestAnimationFrame(f);else r({giri:n,nomi:V.nomi().filter(e=>e[2]>.5).length,cambi:c})})()})"""
async def main():
    P=serve('/home/claude/avvio')
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--use-gl=swiftshader","--enable-unsafe-swiftshader"]); cx=await b.new_context(viewport={"width":393,"height":852},locale="it-IT",timezone_id="Europe/Rome",has_touch=True)
        pg=await cx.new_page(); err=[]; pg.on("pageerror",lambda e:err.append(str(e)[:300])); await pg.clock.set_system_time("2026-12-29T21:00:00Z"); await pg.goto(f"http://127.0.0.1:{P}/index.html"); await pronta(pg)
        await pg.evaluate("voce22('Jarvis, leggi le stelle','Occhi','CIELO')"); await pg.wait_for_timeout(7000)
        for z in ("0.5","1","2"):
            await pg.evaluate(f"document.querySelector('[data-z=\"{z}\"]').click()"); await pg.wait_for_timeout(900)
            for az,al in ((150,48),(90,30),(300,60),(20,40),(240,25),(190,75)):
                await pg.evaluate(f"window.CIELO_VISTA.punta({az},{al})"); await pg.wait_for_timeout(1500); r=await pg.evaluate(CONTA,6000); print(f"zoom {z} · {az}°/{al}° · nomi {r['nomi']} · giri {r['giri']} · cambi in 6 s: {r['cambi']}")
        print("errori",err[:4]); await b.close()
asyncio.run(main())
