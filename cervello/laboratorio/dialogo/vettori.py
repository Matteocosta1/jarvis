# carica in memoria i vettori del laboratorio: frasi (domande e frasi vere), fatti, appunti, conversazioni. Solo laboratorio.
import sys, json, re, hashlib, numpy as np; sys.path[:0]=['/home/claude/lab/run']
from sq import sq
def V(l): return np.array([json.loads(x) for x in l],dtype=np.float32)
def n(A): return A/np.linalg.norm(A,axis=1,keepdims=True)
def imp(t,tipo="RETRIEVAL_QUERY"): t=re.sub(r"\s+"," ",t).strip()[:6000]; return hashlib.sha256(f"gemini-embedding-001|{tipo}|768|{t}".encode()).hexdigest()
righe=sq("select impronta, tipo, coalesce(testo,''), vettore::text from clone_vettori"); PER={r[0]:k for k,r in enumerate(righe)}; TIPO=[r[1] for r in righe]; TESTO=[r[2] for r in righe]; W=n(V([r[3] for r in righe]))
fa=sq("select id, fatto, categoria, creata, vettore_g::text from clone_memoria where vettore_g is not null order by id"); FID=[r[0] for r in fa]; FT=[r[1] for r in fa]; FC=[r[2] for r in fa]; FV=n(V([r[4] for r in fa])); FP={i:k for k,i in enumerate(FID)}
if __name__=="__main__":
    import collections; print(len(righe),collections.Counter(TIPO),"fatti",len(fa),FV.shape)
    S=FV@FV.T; np.fill_diagonal(S,np.nan); print("somiglianza media fra fatti:",np.nanmean(S).round(3),"dev",np.nanstd(S).round(3))
    q=[k for k,t in enumerate(TIPO) if "QUERY" in t]; Q=W[q]; X=Q@FV.T; print("frasi",len(q),"media frase-fatto",X.mean().round(3),X.std().round(3)); m=X.mean(0); o=np.argsort(-m)
    print("i fatti vicini a tutto:"); [print("  ",m[k].round(3),FC[k],FT[k][:90]) for k in o[:12]]; print("i più lontani:"); [print("  ",m[k].round(3),FC[k],FT[k][:90]) for k in o[-6:]]
