# stesso lavoro, due versioni, a giri alternati: quanti millesimi di database a turno
import sys,json,psycopg,statistics as st; P=[int(x) for x in sys.argv[1].split(",")]; G=int(sys.argv[2]) if len(sys.argv)>2 else 3; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import telefono,chiedi
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor(); X=json.load(open('/home/claude/lab/gen/nuove30.json'))
NOMI=[("rarità delle parole","as df"),("appunti","clone_notte n join"),("significato","as sem from f order|m.vettore_g is not null and|(select $14 as tipo, m.id, m.fatto"),("indice","clone_pezzi p join"),("parole","ts_rank"),("si separa","as s0")]
T={}
for g in range(G):
    for passato in (False,True):
        for p in P:
            for v,o in (("JARVIS",{"banco":False}),("memoria",MEM)):
                if v=="JARVIS" and p!=P[0]: continue
                if g==0: [chiedi(telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x["nome"],secco=True,posto=False,passato=passato),p) for x in X[:5]]
                k.execute("select pg_stat_statements_reset()")
                for x in X: chiedi(telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x["nome"],secco=True,posto=False,passato=passato),p)
                k.execute("select query, total_exec_time/30 from pg_stat_statements where query not ilike '%pg_stat_statements%'"); R=k.fetchall(); c=(p,v,passato); T.setdefault(c,[]).append(sum(r[1] for r in R))
                for n,f in NOMI: T.setdefault((*c,n),[]).append(sum(r[1] for r in R if any(z in r[0].replace("\n"," ") for z in f.split("|"))))
for passato in (False,True):
    for p in P:
        for v in ("JARVIS","memoria"):
            c=(p,v,passato)
            if c in T: print("allora" if passato else "adesso",p,v,"ms a turno, mediana",round(st.median(T[c]),1),[round(x,1) for x in T[c]],{n:round(st.median(T[(*c,n)]),1) for n,_ in NOMI} if v=="memoria" else "")
