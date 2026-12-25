# il clone completo (con cancello e modo) e poi UNA ricerca con la frase com'è detta: con lo strumento di JARVIS e con quello nuovo; e la migliore possibile
import os,sys,json,re; os.chdir('/home/claude/lab'); sys.path[:0]=['/home/claude/lab/sonno']
src=open('/home/claude/lab/sonno/strumento_jarvis.py').read().split("for modo in (\"JARVIS\",\"clone\"")[0]; sys.argv=["x"]; exec(src)
NUOVO={"banco":True,"sonno":"a mano","tempo":True,"indice":True,"seguito":True,"ricerca":True}
@lru_cache(maxsize=None)
def nuovo(q): return norm(json.dumps(chiedi({"strumento":"conversazioni_cerca","dati":{"cerca":q[:200]},"adesso":ora,"organi":NUOVO},9001).get("esito"),ensure_ascii=False).replace('\\"','"'))
def giro(modo):
    def una3(a):
        sez,b,u,ch,mi,ve,altre=a; t,_=testo(modo,b,u); f=lambda t:sum(1 for k in ch if re.search(k,t.lower() if ve else t))>=mi
        if f(t): return 0
        q=u if sez!="seguiti" else altre[1]
        if trova(ch,mi,ve,[q],30): return 1
        if f(nuovo(q)): return 2
        tutte=[u,*altre]; ps=list(dict.fromkeys(p for x in tutte for p in parole(x)))
        if trova(ch,mi,ve,[*tutte,*ps,*[" ".join(c) for c in itertools.combinations(ps[:7],2)]],60): return 3
        return 4
    with ThreadPoolExecutor(2) as px: R=list(px.map(una3,lavori(modo)))
    print(modo,"davanti",sum(x==0 for x in R),"· una ricerca, strumento di JARVIS",sum(x<=1 for x in R),"· una ricerca, strumento nuovo in più",sum(x<=2 for x in R),"· la migliore possibile",sum(x<=3 for x in R),"su",len(R),flush=True)
for m in sys.argv[1:] or ("tutto+cm","JARVIS"): giro(m)
