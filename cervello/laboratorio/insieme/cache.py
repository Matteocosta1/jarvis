# con gli organi accesi la parte che Anthropic rilegge dalla memoria (costa un decimo ed è più svelta) resta la stessa da un turno all'altro? Zero dollari
import sys,json,collections; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
T={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True}
M=json.load(open('corte/momenti.json')); I={r[0]:int(r[1].timestamp()*1000) for r in sq("select id, inizio from clone_episodi")}
E=collections.defaultdict(list); [E[x["ep"]].append(x) for x in M]; SC=[l for l in E.values() if len(l)>=4][:14]; N="Ci sono, Sir, una cosa alla volta."
for nome,o in (("JARVIS",{"banco":False}),("tutti accesi",T),("tutti accesi, istruzioni corte",{**T,"corte":True})):
    com=tot=uguali=n=0; con=0; err=0
    for l in SC:
        st=[]; prima=None
        for x in l:
            q=I[x["ep"]]+x["k"]*20000; st.append({"role":"user","content":x["f"],"quando":q})
            r=chiedi({"adesso":q,"al_passato":True,"organi":o,"dispositivo":"iphone","strumenti_client":[],"messaggi":st[-9:],"banco_prova":{"modo":modo_al(q),"copione":["[compagnia, neutro] "+N if o.get("mente") else N]},"a_secco":True},9001)
            R=[z for z in r.get("richieste",[]) if z.get("stream")]; st.append({"role":"assistant","content":N,"quando":q+4000})
            if not R: err+=1; continue
            z=R[0]; B=[json.dumps(z.get("tools"),ensure_ascii=False)]+[json.dumps(b,ensure_ascii=False) for b in (z["system"] if isinstance(z["system"],list) else [z["system"]])]+[json.dumps(m,ensure_ascii=False) for m in z["messages"]]
            con+= "Che cosa vuole: dato" in " ".join(B)
            if prima and prima[0]==z["model"]:
                k=0
                for a,b in zip(prima[1],B):
                    if a==b: k+=1
                    else: break
                n+=1; com+=sum(map(len,B[:k])); tot+=sum(map(len,B)); uguali+= k>=len(prima[1])-1
            prima=(z["model"],B)
    print(f"{nome}: {n} turni di seguito, in comune con quello prima {100*com/tot:.1f} % dei caratteri, tutto tranne l'ultima frase {uguali}/{n}, regola delle due parole presente {con}, errori {err}")
