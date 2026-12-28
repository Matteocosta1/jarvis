# la matrice delle interferenze: si spegne un organo alla volta e si guarda quali righe DEGLI ALTRI cambiano accanto alla frase. Un organo che muove una riga non sua è un legame nascosto. Zero dollari
import sys,json,re,random,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo','/home/claude/lab/mente']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True}
M=json.load(open('/home/claude/lab/corte/momenti.json')); I={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
random.seed(9); S=sorted(set(random.sample(range(len(M)),70))|{62,81,84,106,117,128,182,197,209,253,271,272,275}); NEUTRA="Ci sono, Sir, e la seguo con calma fino in fondo, una cosa alla volta."
VITA=[{"premio":2,"mosse":["battuta"],"momento":"su","minuti":120},{"premio":-1,"mosse":["consiglio"],"momento":"giu","minuti":900},{"premio":-2,"mosse":["consiglio"],"momento":"giu","minuti":2900},{"premio":-1,"mosse":["consiglio"],"momento":"giu","minuti":4900},{"vuole":"ascolto","sta":"stanco","mosse":["corta"],"momento":"giu","minuti":40}]
CAT=[("fatti",r"(?m)^- \((?!ricordi che|nessun|dalla conv|poi,)[^\n]*"),("appunti",r"(?m)^- \((?:dalla conv|poi,)[^\n]*"),("avviso",r"\(nessun ricordo forte[^\n]*"),("conversazioni",r"\[Conversazioni prec[^\n]*"),("riservato",r"\[Riservato[^\n]*"),("giornata",r"\[Inizio giorn[^\n]*"),("già detto",r"\[Già detto[^\n]*"),("com'è stato",r"\[(?:Com'è stato in|Cose andate)[^\n]*"),("scheda",r"\[Quello che sai di[^\n]*"),("con lui",r"\[Con lui adesso, [^\n]*"),("lui",r"\[Lui adesso, [^\n]*"),("tu",r"\[Tu adesso[:,](?! …)[^\n]*"),("adesso",r"\[Adesso: [^\n]*"),("due parole",r"\[Comincia con le due[^\n]*")]
def foto(i,org):
    x=M[i]; q=I[x["ep"]]+x["k"]*45000; st=[]
    if i and M[i-1]["ep"]==x["ep"]: y=M[i-1]; st=[{"role":"user","content":y["f"],"quando":I[x["ep"]]+y["k"]*45000},{"role":"assistant","content":NEUTRA,"quando":I[x["ep"]]+y["k"]*45000+4000}]
    r=chiedi({"adesso":q,"al_passato":True,"organi":org,"dispositivo":"iphone","strumenti_client":[],"messaggi":st+[{"role":"user","content":x["f"],"quando":q}],"banco_prova":{"modo":modo_al(q),"mente":VITA,"copione":[NEUTRA]},"a_secco":True},9001)
    R=[z for z in r["richieste"] if z.get("stream")][0]; u=R["messages"][-1]["content"]; u=u if isinstance(u,str) else "\n".join(b.get("text","") for b in u); u=u[max(0,u.rfind("[Contesto")):]
    return {**{n:"\n".join(re.findall(p,u)) for n,p in CAT},"modello":R["model"],"pensa":json.dumps(R.get("thinking"))}
B={i:foto(i,O) for i in S}; N=[n for n,_ in CAT]+["modello","pensa"]; print("frasi",len(S)); print("riga presente:",{n:sum(bool(B[i][n]) for i in S) for n in N[:-2]}); print("\n"+"spento".ljust(11)+" ".join(n[:7].rjust(7) for n in N)); ES={}
for k in [x for x in O if x!="banco"]:
    C=collections.Counter()
    for i in S:
        a=foto(i,{**O,k:False})
        for n in N:
            if a[n]!=B[i][n]: C[n]+=1; ES.setdefault((k,n),[]).append(i)
    print(k.ljust(11)+" ".join((str(C[n]) if C[n] else "·").rjust(7) for n in N),flush=True)
json.dump({f"{a}|{b}":v for (a,b),v in ES.items()},open('/home/claude/lab/run/interferenze.json','w'))
