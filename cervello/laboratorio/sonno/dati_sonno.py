# conversazioni, fatti, appunti e domande con i vettori veri
import sys, os, json, re, numpy as np
sys.path.insert(0,'/home/claude/lab/run'); from sq import sq
norm=lambda t: re.sub(r'\s+',' ',t or '').strip()
def V(rs): v=np.array([json.loads(r) for r in rs],dtype=np.float64); return v/np.linalg.norm(v,axis=1,keepdims=True)
F=sq("select id,fatto,categoria,vettore_g::text from clone_memoria where id>0 and id<1000000 and vettore_g is not null order by id"); VF=V([r[3] for r in F])
C=sq("select id,riassunto,vettore_g::text,fine from clone_episodi where id>0 and id<1000000 and not banale and riservato is null and vettore_g is not null order by id"); VC=V([r[2] for r in C]); IC=np.array([r[0] for r in C])
A=sq("select id,episodio,testo,chi,vettore_g::text from clone_notte_al(now(),'%s') order by id"%(os.environ.get('GIRO') or 'a mano').replace("'","")); VA=V([r[4] for r in A]); EA=np.array([r[1] for r in A])
QT={t:np.array(json.loads(v)) for t,v in sq("select testo, vettore::text from clone_vettori where tipo='RETRIEVAL_QUERY'")}; QT={t:v/np.linalg.norm(v) for t,v in QT.items()}
D=json.load(open('/home/claude/lab/sonno/domande.json')); VQ=np.array([QT[norm(d["domanda"])] for d in D])
def giusto(d,t): return any(re.search(k,norm(t)) for k in d["chiavi"])
