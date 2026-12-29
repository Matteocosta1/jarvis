# apre il mockup e guarda CIELO: python3 vedi.py nome larghezza altezza "2026-12-29T03:50:00Z" passo[;passo…]
# passo: PROT|frase|millisecondi di attesa|nomefoto   oppure  js:codice|ms|nomefoto
import asyncio,sys,json
sys.path.insert(0,'/home/claude/cielo')
sys.argv,arg=[sys.argv[0]],sys.argv[1:]
import importlib.util
from playwright.async_api import async_playwright
import threading,http.server,functools
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self,*a): pass
def serve(cart):
    s=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(H,directory=cart)); threading.Thread(target=s.serve_forever,daemon=True).start(); return s.server_address[1]
async def pronta(pg):
    await pg.wait_for_timeout(2500); await pg.evaluate("document.querySelector('#cornice .pulito-avvio')?.click()")
    for _ in range(60):
        await pg.wait_for_timeout(500)
        if await pg.evaluate("/ASCOLTO/.test(document.querySelector('#cornice .telefono')?.innerText||'')"): break
    await pg.wait_for_timeout(1200)
async def main(nome,w,h,ora,passi,scala=1):
    P=serve('/home/claude/avvio')
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required","--use-gl=swiftshader","--enable-unsafe-swiftshader"])
        cx=await b.new_context(viewport={"width":w,"height":h},device_scale_factor=scala,locale="it-IT",timezone_id="Europe/Rome",has_touch=w<500)
        pg=await cx.new_page(); err=[]; pg.on("pageerror",lambda e:err.append(str(e)[:300])); pg.on("console",lambda m:err.append("C:"+m.text[:200]) if m.type=="error" and "ERR_" not in m.text and "Failed to load" not in m.text else None)
        if ora: await pg.clock.set_system_time(ora)
        await pg.goto(f"http://127.0.0.1:{P}/index.html"); await pronta(pg)
        for s in passi:
            q=s.split("|")
            if q[0].startswith("js:"): r=await pg.evaluate(q[0][3:]); ms,foto=int(q[1]),q[2] if len(q)>2 else ""; 
            else: r=await pg.evaluate("([f,p])=>{voce22(f,'Occhi',p)}",[q[1],q[0]]); ms,foto=int(q[2]),q[3] if len(q)>3 else ""
            if r is not None: print("  →",json.dumps(r,ensure_ascii=False)[:900])
            await pg.wait_for_timeout(ms)
            if foto: await pg.screenshot(path=f"/home/claude/cielo/foto/{nome}-{foto}.png"); print("foto",foto)
        print(nome,"errori",err[:8]); await b.close()
if __name__=="__main__":
    asyncio.run(main(arg[0],int(arg[1]),int(arg[2]),arg[3],arg[4].split(";;"),float(arg[5]) if len(arg)>5 else 1))
