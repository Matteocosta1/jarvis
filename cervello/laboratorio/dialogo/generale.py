# La prova generale: copie di Claude comprese nel piano fanno la parte del modello dentro JARVIS, con le istruzioni vere di JARVIS (stesso testo per tutti) e davanti i ricordi di JARVIS o quelli del clone.
# Non è la prova vera (altro modello, niente strumenti): serve a trovare i difetti prima di spendere e a un primo giudizio alla cieca. Tutto resta nel laboratorio (gen/).
#   prepara GIRO frasi.json   scrive istruzioni, strumenti e una conversazione per file con un codice neutro; la chiave sta a parte e resta chiusa
#   leggi GIRO                raccoglie le risposte scritte dalle copie
import sys,re,json,random,hashlib,datetime,os,glob
sys.path[:0]=['/home/claude/lab','/home/claude/lab/dialogo']; from chiedi import chiedi; from modo_nel_tempo import modo_al
G='/home/claude/lab/gen/'; PER=4
CLONE={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True}; JARVIS={"banco":False}
# quali due versioni si confrontano: di base JARVIS e il clone; un giro che si chiama «stato…» confronta il clone senza e con l'amigdala
versioni=lambda giro: (("senza",{**CLONE,"amigdala":False}),("con",CLONE)) if giro.startswith("stato") else (("JARVIS",JARVIS),("clone",CLONE))
def richiesta(x,org):
    r=chiedi({"a_secco":True,"adesso":x["adesso"],"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":x["messaggi"],**({"banco_prova":{"modo":modo_al(x["adesso"])}} if org.get("modo") else {})},9001)
    assert not r.get("mancanti"),(x["n"],"vettori mancanti",r["mancanti"][:2]); return next(q for q in r["richieste"] if q.get("stream"))
def testo(m): return "\n".join(b.get("text","") for b in m["content"]) if isinstance(m["content"],list) else m["content"]
def scrivi(q):
    out=["(La conversazione come arriva al modello. Quello fra parentesi quadre è contesto messo dal sistema: lui non l'ha detto e non lo vede.)"]; M=q["messages"]
    for i,m in enumerate(M): out.append(f"\n===== {'LUI, ADESSO: rispondi a questo' if i==len(M)-1 else 'LUI' if m['role']=='user' else 'TU, prima'} =====\n{testo(m)}")
    return "\n".join(out)
def prepara(giro,f):
    X=json.load(open(f)); d=f"{G}{giro}/"; os.makedirs(d,exist_ok=True); righe=[]; sis=set(); seme=int(hashlib.sha256((giro+json.dumps([x["n"] for x in X])).encode()).hexdigest()[:8],16); R=random.Random(seme)
    for nome,org in versioni(giro):
        for x in X:
            q=richiesta(x,org); s="\n\n".join(b["text"] for b in q["system"]); sis.add(hashlib.md5((s+json.dumps(q["tools"])).encode()).hexdigest()); righe.append({"n":x["n"],"modo":nome,"t":scrivi(q)})
    assert len(sis)==1,"istruzioni diverse fra le due versioni"
    p=s.split("\n"); meta=0; k=0
    while meta<len(s)*.36: meta+=len(p[k])+1; k+=1
    k2=k; 
    while meta<len(s)*.70: meta+=len(p[k2])+1; k2+=1
    for i,(a,b) in enumerate(((0,k),(k,k2),(k2,len(p)))): open(f"{d}istruzioni_{i+1}.md","w").write("\n".join(p[a:b]))
    open(d+"strumenti.md","w").write("\n".join(f"- {t['name']}: {re.sub(r'\\s+',' ',t.get('description',''))[:160]}" for t in q["tools"]))
    # gruppi da PER conversazioni della STESSA versione, frasi diverse: nessuna copia vede le due versioni della stessa frase, né sa che ce ne sono due
    cod=[f"c{i+1:02d}" for i in range(len(righe))]; R.shuffle(cod); gruppi=[]
    for nome,_ in versioni(giro):
        L=[r for r in righe if r["modo"]==nome]; R.shuffle(L); gruppi+=[L[i:i+PER] for i in range(0,len(L),PER)]
    R.shuffle(gruppi); chiave={}; g=[]
    for L in gruppi:
        c=[]
        for r in L: k=cod.pop(); chiave[k]={"n":r["n"],"modo":r["modo"]}; open(f"{d}{k}.md","w").write(r["t"]); c.append(k)
        g.append(sorted(c))
    os.makedirs("/home/claude/lab/chiavi",exist_ok=True); json.dump(chiave,open(f"/home/claude/lab/chiavi/{giro}.json","w")); json.dump(g,open(d+"gruppi.json","w")); print("conversazioni",len(righe),"gruppi",g,"| caratteri di istruzioni",len(s),"| conversazione media",sum(len(r["t"]) for r in righe)//len(righe))
def leggi(giro):
    d=f"{G}{giro}/"; ch=json.load(open(f"/home/claude/lab/chiavi/{giro}.json")); R={}
    for f in sorted(glob.glob(d+"risposte_*.json")): R.update(json.load(open(f)))
    print("risposte",len(R),"su",len(ch),"mancano",[k for k in ch if k not in R]); return ch,R
if __name__=="__main__":
    if sys.argv[1]=="prepara": prepara(sys.argv[2],sys.argv[3])
    else: leggi(sys.argv[2])
