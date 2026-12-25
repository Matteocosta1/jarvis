import os, json, sys, urllib.request, urllib.error, time
def chiedi(corpo, porta=9001, chiave="lab"):
    if os.environ.get('BANCO_PROVA') and porta==9001: corpo={**corpo,'banco_prova':{**json.loads(os.environ['BANCO_PROVA']),**corpo.get('banco_prova',{})}}   # manopole diverse per tutte le prove
    r=urllib.request.Request(f"http://127.0.0.1:{porta}/", data=json.dumps(corpo).encode(), headers={"content-type":"application/json","x-chiave-interna":chiave})
    op=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with op.open(r, timeout=120) as f: return json.loads(f.read())
    except urllib.error.HTTPError as e:
        try: return json.loads(e.read())
        except ValueError: raise e
if __name__=="__main__":
    ora=1798106400000  # 24/12/2026 11:00 Roma
    for banco in (True, False):
        t=time.time(); d=chiedi({"a_secco":True,"adesso":ora,"organi":{"banco":banco},"dispositivo":"iphone","strumenti_client":[],"messaggi":[{"role":"user","content":sys.argv[1],"quando":ora}]})
        print("=== banco", banco, "stato", d.get("stato"), "valida", d.get("valida"), "richieste", len(d.get("richieste",[])), "mancanti", d.get("mancanti"), f"{time.time()-t:.2f}s", d.get("errore",""))
        from collections import Counter
        print(Counter((r["porta"],r["esito"]) for r in d.get("registro",[])))
        print([r for r in d.get("registro",[]) if r["esito"]=="BLOCCATO"][:14])
        for q in d.get("richieste",[])[:1]:
            print("modello", q.get("model"), "| chiavi", list(q.keys()), "| strumenti", len(q.get("tools",[])))
            sis=q.get("system"); print("system:", type(sis).__name__, [len(x.get("text","")) for x in sis] if isinstance(sis,list) else len(sis or ""))
            for m in q["messages"]:
                c=m["content"]; print(m["role"], "→", (c if isinstance(c,str) else json.dumps(c,ensure_ascii=False))[:1800])
        print("eventi", d.get("eventi",[])[:4])
