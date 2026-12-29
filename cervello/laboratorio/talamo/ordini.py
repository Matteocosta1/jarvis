# tutti gli ordini che stanno accanto alla frase, ridotti a stampo e contati: per trovare doppioni e contrari
import json,re,sys,collections
E=json.load(open(f"/home/claude/lab/vero/esito_{sys.argv[1]}.json")); C=collections.Counter(); es={}; CO=collections.Counter()
def vicino(u): return u[max(0,u.rfind("\n[Contesto:")):] if "[Contesto:" in u else u
def stampo(s): s=re.sub(r"«[^»]*»","«…»",s); s=re.sub(r"\d+([.,]\d+)?","N",s); return re.sub(r"\s+"," ",s).strip()
for x in E:
    u=vicino(x["u"]); righe=set()
    for m in re.finditer(r"\n\[(Già detto|Come rispondere adesso|Con lui adesso[^:]*|Lui adesso[^:]*|Tu adesso[^:]*|Com'è stato[^:]*|Attento[^:]*|Quello che sai[^:]*|Ascolto[^:]*|Se rispondi[^:\]]*|[^:\]\n]{3,60}):? ?([^\n]*)",u):
        nome=m.group(1)[:30]; corpo=m.group(2).rstrip("]")
        if nome.startswith(("Contesto","A due passi","Memoria","Azioni","Conversazioni","Riservato","Inizio","Briefing","Schermo","Prima della")): continue
        for p in re.split(r"; (?=[a-zà«è])|: (?=niente|calmo)",corpo):
            t=f"{nome} · {stampo(p)[:150]}"; righe.add(t)
    for t in righe: C[t]+=1; es.setdefault(t,x["n"])
for t,n in C.most_common(int(sys.argv[2]) if len(sys.argv)>2 else 90): print(f"{n:4d} {t}   [{es[t]}]")
