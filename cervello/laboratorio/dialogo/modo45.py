# organo 7 sulle 45 frasi vere: quale situazione scatta, e quanto pesa. Atteso = etichette mie
import sys, json, re; sys.path[:0]=['/home/claude/lab']; from chiedi import chiedi
F=json.load(open('/home/claude/lab/dati/frasi45.json')); O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True}
ATTESE={3:{"stanco"},6:{"parere","opere"},7:{"parere"},25:{"parere"},39:{"parere"},35:{"parere"},10:{"carica"},21:{"scherzo"},28:{"opere"},32:{"opere","parere"},31:{"complimento"},33:{"racconta"},24:{"lavoro"}}
import subprocess
T={l.split("|")[2]:l.split("|")[0] for l in open('/home/claude/lab/dialogo/modo_testi.txt')}
ok=0; giuste=0; mancate=0; torto=0
for i,f in enumerate(F):
    c=f["corpo"]; r=chiedi({"a_secco":True,"adesso":c["prova_quando"],"al_passato":True,"organi":O,"dispositivo":"iphone","strumenti_client":[],"messaggi":c["messaggi"]},9001); q=r["richieste"][0]
    u=q["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(x.get("text","") for x in u); m=re.search(r"\[Con lui adesso, correzioni sue: (.*?)\]\n",u); s={T[x] for x in m.group(1).split(" · ")} if m else set(); a=ATTESE.get(i,set())
    giuste+=len(s&a); mancate+=len(a-s); torto+=len(s-a)
    if s or a: print(f"#{i:2} {'=' if s==a else '≠'} scatta {sorted(s)} attese {sorted(a)} | {c['messaggi'][-1]['content'][:70]}")
primo=q["messages"][0]["content"]; primo=primo if isinstance(primo,str) else "\n".join(x.get("text","") for x in primo); tutto=json.dumps(q,ensure_ascii=False)
print("giuste",giuste,"mancate",mancate,"a torto",torto,"| «sempre» presente:", "correzioni sue che valgono sempre" in tutto)
