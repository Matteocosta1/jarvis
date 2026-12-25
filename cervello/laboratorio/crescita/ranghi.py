# con la memoria cresciuta: a che posto finiscono i ricordi giusti, per significato (esatto) e nell'indice veloce del database
import sys, re, json, numpy as np
from dati import *
rF=q("select id,fatto,vettore_g::text,categoria,creata from clone_memoria order by id"); X=V([r[2] for r in rF]); idF=[r[0] for r in rF]; pos={i:n for n,i in enumerate(idF)}
rC=q("select id,riassunto,vettore_g::text,banale,riservato from clone_episodi where vettore_g is not null order by id"); Y=V([r[2] for r in rC])
nuc={r[0] for r in rF if r[3] in ('profilo','persone','casa','lessico')}
if __name__=="__main__":
    perso=0; tot=0
    for e in E:
        if not e["chiavi"] or e["meta"]!="aperta" or e["ora"]<"2026-12-20": continue
        v=Q[norm(e["domanda"])]; s=X@v; o=np.argsort(-s); rg=np.empty(len(s),int); rg[o]=np.arange(1,len(s)+1)
        c=Y@v; oc=np.argsort(-c); rc=np.empty(len(c),int); rc[oc]=np.arange(1,len(c)+1)
        K.execute("select id from clone_significato_g('clone_memoria', (select vettore from clone_vettori where testo=%s and tipo='RETRIEVAL_QUERY'), 12, 0.0)",(norm(e["domanda"]),)); idx={r[0] for r in K.fetchall()}; esatti={idF[i] for i in o[:12]}; perso+=len(esatti-idx); tot+=12
        out=[]
        for k in e["chiavi"]:
            f=[(int(rg[n]),round(float(s[n]),3),"N" if idF[n] in nuc else "") for n,r in enumerate(rF) if re.search(k,norm(r[1]))]; g=[(int(rc[n]),round(float(c[n]),3)) for n,r in enumerate(rC) if re.search(k,norm(r[1]))]
            out.append(("fatti",sorted(f)[:2],"conv",sorted(g)[:2]))
        print("#%d %-6s min %d «%s» sopra 0,65: %d"%(e["n"],e["tipo"][:6],e["minimo"],e["domanda"][:60],(s>=.65).sum())); [print("      ",x) for x in out]
    print("persi dall'indice veloce fra i primi 12:",perso,"su",tot)
