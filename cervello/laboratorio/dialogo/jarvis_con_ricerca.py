# e se in JARVIS cambiasse solo lo strumento di ricerca? Davanti com'è adesso; se la risposta non c'è, UNA ricerca con la frase com'è detta (coi tre strumenti della memoria)
import os,sys,json,re; os.chdir('/home/claude/lab'); sys.path[:0]=['/home/claude/lab/sonno']
src=open('/home/claude/lab/sonno/strumento_jarvis.py').read().split("for modo in (\"JARVIS\",\"clone\"")[0]; sys.argv=["x"]; exec(src)
NUOVO={"banco":True,"sonno":None,"tempo":True,"indice":True,"ricerca":True}
@lru_cache(maxsize=None)
def nuovo(q): return norm(json.dumps(chiedi({"strumento":"conversazioni_cerca","dati":{"cerca":q[:200]},"adesso":ora,"organi":NUOVO},9001).get("esito"),ensure_ascii=False).replace('\\"','"'))
def una2(a):
    sez,b,u,ch,mi,ve,altre=a; t,_=testo("JARVIS",b,u); f=lambda t:sum(1 for k in ch if re.search(k,t.lower() if ve else t))>=mi
    if f(t): return 0
    q=u if sez!="seguiti" else altre[1]
    if trova(ch,mi,ve,[q],30): return 1
    if f(nuovo(q)): return 2
    return 3
with ThreadPoolExecutor(2) as px: R=list(px.map(una2,lavori("JARVIS")))
print("JARVIS davanti",sum(x==0 for x in R),"· con una ricerca dei suoi strumenti",sum(x<=1 for x in R),"· con una ricerca, strumento nuovo",sum(x<=2 for x in R),"su",len(R))
