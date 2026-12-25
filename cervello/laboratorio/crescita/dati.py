# i vettori veri del laboratorio, normalizzati, con le domande dell'esame e i ricordi che contengono la risposta
import sys, re, json, numpy as np, psycopg
sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/esame')
from domande import E
K=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres").cursor(); K.execute("set search_path to public, extensions")
def q(s,*a): K.execute(s,a); return K.fetchall()
norm=lambda t: re.sub(r'\s+',' ',t or '').strip()
def V(rs): v=np.array([json.loads(r) for r in rs],dtype=np.float64); return v/np.linalg.norm(v,axis=1,keepdims=True)
F=q("select id,fatto,categoria,creata,scade,vettore_g::text from clone_memoria where id>0 and id<1000000 order by id"); VF=V([r[5] for r in F])
C=q("select id,riassunto,banale,riservato,inizio,fine,dispositivi,umore,creato,vettore_g::text from clone_episodi where id>0 and id<1000000 order by id"); VC=V([r[9] for r in C if r[9]]); C=[r for r in C if r[9]]
R=q("select id,testo,tipo,persona,luogo,quando,avvisato,fatto,creato,vettore_g::text from clone_ricordi where id>0 and id<1000000 order by id"); VR=V([r[9] for r in R])
Q={t:np.array(json.loads(v)) for t,v in q("select testo, vettore::text from clone_vettori where tipo='RETRIEVAL_QUERY'")}; Q={t:v/np.linalg.norm(v) for t,v in Q.items()}
def giusto(e,t): return any(re.search(k,norm(t)) for k in e["chiavi"])
