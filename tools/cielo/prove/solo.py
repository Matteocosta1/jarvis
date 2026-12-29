# una parte sola della prova fissa del mockup: python3 solo.py index.html xray avvio_olo …
import sys,asyncio
pag,parti=sys.argv[1],sys.argv[2:]; sys.argv=["prova",pag]
F="/home/claude/jarvis/tools/prova_mockup.py"; src=open(F,encoding="utf-8").read(); i=src.rindex("asyncio.run(main())"); g={"__file__":F,"__name__":"prova"}; exec(compile(src[:i],F,"exec"),g)
from playwright.async_api import async_playwright
async def v():
    async with async_playwright() as pw:
        for q in parti: await g[q](pw)
asyncio.run(v()); print(sum(g["esiti"]),"su",len(g["esiti"]))
