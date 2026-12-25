# due prove in più: i nomi storpiati dal riconoscimento vocale (la stessa domanda giusta e storpiata) e i seguiti del discorso («e quanto costava?»)
import sys, json, re; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame'); sys.path.insert(0,'/home/claude/lab/sonno')
from chiedi import chiedi
from misura import pezzi, norm
import voto as V
ora=V.ora; S=[l.rstrip("\n").split("|") for l in open('/home/claude/lab/sonno/storpiate.txt') if l.strip()]; G=[l.rstrip("\n").split("|") for l in open('/home/claude/lab/sonno/seguiti.txt') if l.strip()]
MODI={"JARVIS":(9005,{"banco":False}),"banco":(9001,{"banco":True}),"tutti":(9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True}),"clone":(9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True})}
if "--anche" in sys.argv: MODI[sys.argv[sys.argv.index("--anche")+1]]=(9001,{"banco":True,"sonno":"a mano","tempo":True,"sapere":True,**json.loads(sys.argv[sys.argv.index("--anche")+2])})
def chiama(m,msgs):
    p,org=MODI[m]; return chiedi({"a_secco":True,"adesso":ora,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":msgs},p)
def solo(t): return [{"role":"user","content":t,"quando":ora}]
def seguito(g): return [{"role":"user","content":g[1],"quando":ora-90000},{"role":"assistant","content":g[2],"quando":ora-80000},{"role":"user","content":g[3],"quando":ora}]
def ok(m,msgs,chiavi):
    r=chiama(m,msgs)
    if r.get("mancanti"): manc.update(x["testo"] for x in r["mancanti"]); return None
    assert r.get("richieste") and r["valida"],r.get("errore"); nu,tu,_,_=pezzi(r,msgs[-1]["content"]); return any(re.search(k,norm(nu+"\n"+tu)) for k in chiavi)
manc=set(); R={}
for m in MODI: R[m]={"giuste":[ok(m,solo(s[1]),s[3:]) for s in S],"storpiate":[ok(m,solo(s[2]),s[3:]) for s in S],"seguiti":[ok(m,seguito(g),g[4:]) for g in G]}
if manc: json.dump(sorted(manc),open('/home/claude/lab/sonno/mancanti_extra.json','w'),ensure_ascii=False,indent=0); print(len(manc),"testi senza vettore"); sys.exit()
print(f"{'':10}{'nomi giusti':>13}{'storpiati':>12}{'seguiti':>10}"); [print(f"{m:10}{sum(x['giuste']):8} su {len(S)}{sum(x['storpiate']):6} su {len(S)}{sum(x['seguiti']):4} su {len(G)}") for m,x in R.items()]
if "--dettagli" in sys.argv:
    for i,s in enumerate(S):
        if not all(R[m]["storpiate"][i] for m in ("banco","tutti")): print("storpiata",s[2][:70],{m:(R[m]["giuste"][i],R[m]["storpiate"][i]) for m in MODI})
    for i,g in enumerate(G):
        if not all(R[m]["seguiti"][i] for m in ("banco","tutti")): print("seguito",g[1][:50],"→",g[3],{m:R[m]["seguiti"][i] for m in MODI})
