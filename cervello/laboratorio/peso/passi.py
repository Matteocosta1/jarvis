# i pezzi uno alla volta dentro JARVIS: quante risposte davanti e quante con UNA ricerca (la frase com'è detta), sulle 487 domande. Gratis, solo totali
#   0 JARVIS com'è · 1 + la ricerca nuova · 2 + la memoria che torna da sola · 3 + l'indice delle frasi
import os,sys,json,re; os.chdir('/home/claude/lab'); PO=int(os.environ.get('PORTA') or 9007); os.environ['PORTA']=str(PO); OUT=sys.argv[1] if len(sys.argv)>1 else 'run/passi.json'
src=open('/home/claude/lab/sonno/strumento_jarvis.py').read().split('for modo in ("JARVIS","clone"')[0].replace("9005",str(PO)); sys.path[:0]=['/home/claude/lab/sonno']; exec(src)
import voto as V0
vera=V.richiesta
B2={"banco":True,"tempo":True,"sapere":True,"continuita":True,"cancello":True,"ricerca":True}; B3={**B2,"indice":True}
def r2(e,modo):
    if modo.startswith("JARVIS"): return vera(e,modo)
    b=vera(e,"tutto"); b["organi"]={**(B2 if modo=="senza indice" else B3)}; return b
V.richiesta=r2
@lru_cache(maxsize=None)
def nuovo(q,indice):
    es=chiedi({"strumento":"conversazioni_cerca","dati":{"cerca":q[:200]},"adesso":ora,"organi":{"banco":False,"ricerca":True,"indice":indice}},PO).get("esito") or {}
    return norm(json.dumps(es,ensure_ascii=False).replace('\\"','"')+" ".join(RIS.get(str(e.get("riassunto")),"") for e in es.get("conversazioni",[])))
R={}
def una(modo):
    def f(a):
        sez,b,u,ch,mi,ve,altre=a; t,_=testo(modo,b,u); return sez,sum(1 for k in ch if re.search(k,t.lower() if ve else t))>=mi
    with ThreadPoolExecutor(2) as px: return list(px.map(f,lavori(modo)))
for m in ("JARVIS","senza indice","con indice"): R[m]=una(m); print(m,"davanti",sum(x for _,x in R[m]),flush=True)
def cerca(a):
    sez,b,u,ch,mi,ve,altre=a; q=u if sez!="seguiti" else altre[1]; ok=lambda t: sum(1 for k in ch if re.search(k,t.lower() if ve else t))>=mi
    altri=any(ok(strum(n,q[:200],30)) for n in ("memoria_cerca","ricordi_cerca")); vec=ok(strum("conversazioni_cerca",q[:200],30)) or ok(privata(q))
    return altri or vec, altri or ok(nuovo(q,False)) or ok(privata(q)), altri or ok(nuovo(q,True)) or ok(privata(q)), ok(strum("conversazioni_cerca",q[:200],30)), ok(nuovo(q,False)), ok(nuovo(q,True))
with ThreadPoolExecutor(2) as px: C=list(px.map(cerca,lavori("JARVIS")))
S=[z for z,_ in R["JARVIS"]]; n=len(S); d={m:[x for _,x in R[m]] for m in R}
P={"0 JARVIS com'è":(d["JARVIS"],[c[0] for c in C]),"1 + ricerca nuova":(d["JARVIS"],[c[1] for c in C]),"2 + memoria che torna da sola":(d["senza indice"],[c[1] for c in C]),"3 + indice delle frasi":(d["con indice"],[c[2] for c in C])}
print("lo strumento da solo, su",n,": JARVIS",sum(c[3] for c in C),"· nuovo",sum(c[4] for c in C),"· nuovo con l'indice",sum(c[5] for c in C))
for k,(a,b) in P.items(): print(f"{k:32} davanti {sum(a):3} · con una ricerca {sum(x or y for x,y in zip(a,b)):3}")
v=lambda a,b:(sum(x and not y for x,y in zip(a,b)),sum(y and not x for x,y in zip(a,b)))
K=list(P); print("davanti, ogni passo contro quello prima:",[v(P[K[i]][0],P[K[i-1]][0]) for i in (2,3)],"| con una ricerca:",[v([x or y for x,y in zip(*P[K[i]])],[x or y for x,y in zip(*P[K[i-1]])]) for i in (1,2,3)])
json.dump({"sezioni":S,"davanti":d,"cerca":C},open(OUT,'w'))
