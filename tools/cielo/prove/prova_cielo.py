# le prove di CIELO nel mockup: ogni comando, i tasti accanto, il dito, l'ora, i bordi, su telefono, iPad e computer
import asyncio,sys
CHI=sys.argv[1] if len(sys.argv)>1 else 'tutti'
sys.path.insert(0,'/home/claude/cielo')
from vedi import serve,pronta
from playwright.async_api import async_playwright
OK=[];NO=[]
def v(n,c,q=""):
    (OK if c else NO).append(n); print(("  ok  " if c else "  NO  ")+n+(f"  → {q}" if q!="" and not c else ""))
STATO="""()=>{const b=document.querySelector('.oc-cielo.notte'),t=document.querySelector('.oc-ico[data-oc=cielo]');return {on:!!b?.classList.contains('on'),agg:!!b?.classList.contains('agg'),cerca:!!b?.classList.contains('cerca'),premuto:t?.getAttribute('aria-pressed'),titolo:b?.querySelector('.dati b')?.textContent||'',info:document.getElementById('ocInfo')?.innerText||'',voce:document.querySelector('.voce-mock.su')?.textContent||'',foglio:document.querySelector('.oc-web')?.innerText||'',sotto:document.querySelector('.se-testa small')?.textContent||'',flag:window.OCCHI_CIELO_ON,aereo:window.OCCHI_AEREO_ON,xray:window.OCCHI_XRAY_ON,dentro:document.getElementById('sezione')?.classList.contains('su')}}"""
async def una(b,nome,w,h,tocco,scala):
    P=serve('/home/claude/avvio'); cx=await b.new_context(viewport={"width":w,"height":h},device_scale_factor=scala,locale="it-IT",timezone_id="Europe/Rome",has_touch=tocco)
    pg=await cx.new_page(); err=[]; pg.on("pageerror",lambda e:err.append(str(e)[:300]))
    print("══",nome,w,h); await pg.clock.set_system_time("2026-12-29T21:00:00Z"); await pg.goto(f"http://127.0.0.1:{P}/index.html"); await pronta(pg)
    st=lambda:pg.evaluate(STATO)
    async def voce(f,p,ms): await pg.evaluate("([f,p])=>{voce22(f,'Occhi',p)}",[f,p]); await pg.wait_for_timeout(ms); return await st()
    async def finche(js,ms=12000):
        for _ in range(ms//150):
            if await pg.evaluate(js): return True
            await pg.wait_for_timeout(150)
        return False
    colonna=await pg.evaluate("[...document.querySelectorAll('#scelte .fila')].map(f=>f.innerText.replace(/\\s+/g,' '))"); v("la colonna delle prove ha CIELO e ORA",any('CIELO' in c for c in colonna) or tocco,colonna)
    v("le prove di prima ci sono ancora",await pg.evaluate("['CARICA','NOMI','GHIERA','ICONE','CERCHI','AVVIO'].every(t=>[...document.querySelectorAll('#scelte button')].some(b=>b.textContent.replace(' ','')===t))"))
    # il tasto STELLA della prova, da JARVIS aperto
    await pg.evaluate("[...document.querySelectorAll('#scelte [data-c]')][0].click()"); v("STELLA apre gli Occhi sul cielo",await finche("document.querySelector('.oc-cielo.notte.agg')!==null",20000)); s=await st()
    v("il tasto CIELO è acceso e la scritta dice CIELO",s["premuto"]=="true" and s["sotto"]=="CIELO",s); await pg.wait_for_timeout(900); s=await st(); v("JARVIS dice cosa vede",len(s["voce"])>12,s["voce"]); print("      ",s["titolo"],"·",s["voce"])
    ic=await pg.evaluate("[...document.querySelectorAll('.oc-comandi .oc-ico')].map(e=>{const r=e.getBoundingClientRect(),i=e.querySelector('i').getBoundingClientRect();const g=document.createRange();g.selectNodeContents(e);const t=[...e.childNodes].find(n=>n.nodeType===3);g.selectNode(t);const q=g.getBoundingClientRect();return {n:e.innerText.trim(),x0:r.left,x1:r.right,t0:q.left,t1:q.right,lato:i.width}})")
    tel=await pg.evaluate("(()=>{const r=document.querySelector('#cornice .telefono').getBoundingClientRect();return [r.left,r.right,r.width/393]})()")
    v("otto icone, CIELO l'ultima a destra",[i["n"] for i in ic]==["FLASH","ETICHETTE","OLOGRAMMA","CERCA","STUDIO","AEREO","X-RAY","CIELO"],[i["n"] for i in ic]); v("nessuna icona fuori dal telefono",ic[0]["x0"]>=tel[0]+8 and ic[-1]["x1"]<=tel[1]-8); v("le scritte non si toccano",all(ic[i+1]["t0"]-ic[i]["t1"]>1.5*tel[2] for i in range(7)),[round(ic[i+1]["t0"]-ic[i]["t1"],1) for i in range(7)]); v("i cerchi restano da 34 (più il bordo), come prima",all(abs(i["lato"]/tel[2]-36)<.6 for i in ic),[round(i["lato"]/tel[2],1) for i in ic])
    # i comandi, uno per uno
    s=await voce("Jarvis, che costellazione è?","CIELO_COST",2600); v("che costellazione è",s["agg"] and "Sir" in s["voce"],s["voce"]); print("      ",s["voce"])
    s=await voce("Jarvis, quanto è lontana?","CIELO_QUANTO",2400); v("quanto è lontana",bool(s["voce"]) and not s["foglio"],s["voce"]); print("      ",s["voce"])
    s=await voce("Jarvis, raccontami il mito","CIELO_MITO",2400); v("il mito apre il foglio","MITO" in s["foglio"],s["foglio"][:80]); print("      ",s["voce"])
    vis=await pg.evaluate("(()=>{const f=document.querySelector('.oc-web'),l=[...f.querySelectorAll('li')].find(e=>e.innerText.includes('MITO')).getBoundingClientRect(),r=f.getBoundingClientRect();return l.top>=r.top-1&&l.bottom<=r.bottom+1})()"); v("il mito si vede senza scorrere",vis)
    s=await voce("Jarvis, che senso ha?","CIELO_SENSO",2400); v("il senso, nel foglio e a voce",("ASTROSOFIA" in s["foglio"] or "SENSO" in s["foglio"]) and bool(s["voce"]),s); print("      ",s["voce"])
    s=await voce("Jarvis, cosa si vede stanotte?","CIELO_STANOTTE",2600); v("stanotte","STANOTTE" in s["foglio"] and s["foglio"].count("\n")>6,s["foglio"][:120]); print("      ",s["voce"])
    bordi=await pg.evaluate("(()=>{const f=document.querySelector('.oc-web').getBoundingClientRect(),t=document.querySelector('#cornice .telefono').getBoundingClientRect();return [f.left>=t.left,f.right<=t.right,f.bottom<=t.bottom,f.top>=t.top+t.height*.3]})()"); v("il foglio sta dentro il telefono",all(bordi),bordi)
    # una voce del foglio toccata porta all'astro
    r=await pg.evaluate("(()=>{const l=[...document.querySelectorAll('.oc-web li[data-i]')].find(e=>/Giove/.test(e.innerText));if(!l)return null;l.click();return l.innerText})()"); await pg.wait_for_timeout(500); s=await st(); v("toccato Giove nel foglio, parte la freccia","GIOVE" in s["info"] and not s["foglio"],s["info"]); v("arriva da sola su Giove",await finche("/AGGANCIO · GIOVE/.test(document.getElementById('ocInfo').innerText)")); s=await st(); print("      ",s["voce"])
    s=await voce("Jarvis, che eventi ci sono in cielo?","CIELO_EVENTI",2800); v("eventi","EVENTI" in s["foglio"] and "Quadrantidi" in s["foglio"],s["foglio"][:160]); print("      ",s["voce"])
    await pg.evaluate("document.querySelector('.oc-web .testa button').click()"); await pg.wait_for_timeout(300); s=await st(); v("la ✕ chiude il foglio e resta il cielo",not s["foglio"] and s["on"])
    s=await voce("Jarvis, aggancia un'altra stella","CIELO_ALTRA",2600); v("un'altra",s["agg"] and "GIOVE" not in s["info"],s["info"]); print("      ",s["voce"])
    s=await voce("Jarvis, dov'è Venere?","CIELO_DOVE:Venere",2600); v("un astro sotto l'orizzonte: dice quando sorge","sorge" in s["voce"],s["voce"]); print("      ",s["voce"])
    s=await voce("Jarvis, allinea il cielo","CIELO_ALLINEA",1800); print("      ",s["voce"]); v("allinea",await finche("/Allineato/.test(document.querySelector('.voce-mock')?.textContent||'')",14000)); s=await st(); print("      ",s["voce"])
    # il dito: trascina, poi tocca
    await pg.wait_for_timeout(500); prima=(await st())["info"]; bx=await pg.evaluate("(()=>{const r=document.querySelector('.oc-nt').getBoundingClientRect();return [r.left,r.top,r.width,r.height]})()"); X,Y=bx[0]+bx[2]*.6,bx[1]+bx[3]*.5
    await pg.mouse.move(X,Y); await pg.mouse.down(); 
    for i in range(12): await pg.mouse.move(X-i*bx[2]*.045,Y+i*3); await pg.wait_for_timeout(16)
    await pg.mouse.up(); await pg.wait_for_timeout(1500); dopo=(await st())["info"]; v("il dito gira il cielo",prima!=dopo,(prima,dopo)); s=await st(); v("la sezione resta aperta dopo il trascinamento",s["dentro"] and s["on"])
    # le altre icone chiudono CIELO e fanno la loro cosa
    await pg.evaluate("document.querySelector('.oc-ico[data-oc=eti]').click()"); await pg.wait_for_timeout(500); s=await st(); v("ETICHETTE chiude CIELO e si accende",not s["on"] and s["premuto"]=="false" and await pg.evaluate("document.querySelector('.oc-ico[data-oc=eti]').getAttribute('aria-pressed')")=="true",s); v("torna MANUALE",s["sotto"]=="MANUALE",s["sotto"])
    await pg.evaluate("document.querySelector('.oc-ico[data-oc=cielo]').click()"); v("il tasto CIELO riaccende",await finche("document.querySelector('.oc-cielo.notte.agg')!==null")); 
    await pg.evaluate("document.querySelector('.oc-ico[data-oc=aereo]').click()"); await pg.wait_for_timeout(600); s=await st(); v("AEREO chiude CIELO",s["aereo"] and not s["on"] and s["premuto"]=="false",s); await pg.wait_for_timeout(3200); s=await st(); v("AEREO funziona come prima","VOLO" in s["foglio"],s["foglio"][:60])
    await pg.evaluate("document.querySelector('.oc-ico[data-oc=cielo]').click()"); await pg.wait_for_timeout(500); s=await st(); v("CIELO chiude AEREO",s["on"] and not s["aereo"] and not s["foglio"] and await pg.evaluate("!document.querySelector('.oc-cielo:not(.notte)').classList.contains('on')"),s); await finche("document.querySelector('.oc-cielo.notte.agg')!==null")
    s=await voce("Jarvis, che aereo è quello?","AEREO",1700); v("«che aereo è quello?» a voce chiude CIELO",s["aereo"] and not s["on"],s); await voce("Jarvis, spegni gli aerei","AEREO_OFF",1200)
    s=await voce("Jarvis, dov'è Orione?","CIELO_DOVE:Orione",3000); v("a voce, dal cielo chiuso, si apre e cerca",s["on"],s); v("trova Orione",await finche("/AGGANCIO · ORIONE/.test(document.getElementById('ocInfo').innerText)",14000))
    # l'ora
    q=await pg.evaluate("document.querySelector('.oc-cielo.notte .dati')?.innerText"); await pg.evaluate("[...document.querySelectorAll('#scelte [data-r=ora] button')].find(b=>b.dataset.v==='5').click()"); await pg.wait_for_timeout(1900); ora=await pg.evaluate("window.oraBarra()"); v("ORA 5: il cielo gira e l'orologio segna le 5",ora.startswith("05:0"),ora); v("l'ora scelta resta accesa nella colonna",await pg.evaluate("document.querySelector('#scelte [data-r=ora] [data-v=\"5\"]').getAttribute('aria-pressed')")=="true")
    s=await voce("Jarvis, spegni il cielo","CIELO_OFF",1500); v("spegni il cielo",not s["on"] and "chiuso" in s["voce"].lower(),s["voce"]); s=await voce("Jarvis, spegni il cielo","CIELO_OFF",1500); v("spento due volte, lo dice","già" in s["voce"],s["voce"])
    # lo scatto col cielo acceso
    await voce("Jarvis, leggi le stelle","CIELO",800); await finche("document.querySelector('.oc-cielo.notte.agg')!==null"); await pg.evaluate("document.querySelector('.oc-scatto').click()"); await pg.wait_for_timeout(3600); t=await pg.evaluate("[...document.querySelectorAll('#cornice .msg .txt')].slice(-2).map(e=>e.textContent)"); v("lo scatto risponde sul cielo",len(t)==2 and "cielo" in t[0] and "Sir" in t[1] and "esempio" not in t[1],t); print("      ",t)
    v("chiusi gli Occhi l'orologio torna all'ora vera",(await pg.evaluate("window.oraBarra()")).startswith("22:"),await pg.evaluate("window.oraBarra()"))
    # scritto nella chat, con la tastiera
    await pg.wait_for_timeout(1200); await pg.evaluate("(()=>{window.TASTIERA_MAIN.apri()})()"); await pg.wait_for_timeout(700); await pg.evaluate("(async()=>{for(const c of \"dov'è vega\"){window.TASTIERA_MAIN.tasto(c)}})()"); await pg.wait_for_timeout(300); await pg.evaluate("window.TASTIERA_MAIN.invia()"); s0=await finche("window.OCCHI_CIELO_ON===true",9000); v("scritto in chat «dov'è vega» apre il cielo",s0); v("e trova Vega o dice quando sorge",await finche("/AGGANCIO · VEGA/.test(document.getElementById('ocInfo')?.innerText||'')||/sorge/.test(document.querySelector('.voce-mock.su')?.textContent||'')",14000)); print("      ",(await st())["voce"])
    v("nessun errore",not err,err[:5]); await cx.close()
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required","--use-gl=swiftshader","--enable-unsafe-swiftshader"])
        chi=CHI
        for n,w,h,t,s in (("telefono",393,852,True,1),("telefono piccolo",375,667,True,1),("iPad",820,1180,True,1),("computer",1300,900,False,1),("pannello di Claude",540,750,False,1)):
            if chi in ("tutti",n.split()[0]): await una(b,n,w,h,t,s)
        await b.close()
    print("\nVERDI",len(OK),"· ROSSE",len(NO),NO)
asyncio.run(main())
