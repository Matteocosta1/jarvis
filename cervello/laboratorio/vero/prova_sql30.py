# l'SQL dei blocchi costruisce davvero la stessa richiesta che costruisce il laboratorio? (qui senza spedirla)
import sys,json,io,contextlib; sys.argv=["x"]+[a for a in sys.argv[1:]]; sys.path[:0]=['/home/claude/lab/dialogo','/home/claude/lab/run']
import prova30 as P, psycopg
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor(); k.execute("set search_path to public, extensions")
k.execute("delete from clone_consumi where riga->>'tipo' like 'prova30%'")
def stampa(f,*a):
    b=io.StringIO()
    with contextlib.redirect_stdout(b): f(*a)
    return b.getvalue()
for i in range(len(P.dati())): k.execute(stampa(P.sql_dati,i).replace("%","%%") if False else stampa(P.sql_dati,i))
ok=0; tot=0
for n,b in enumerate(P.blocchi()):
    s=P.riempi(P.DOMANDE,",".join(f"('{e}')" for e,_,_,_ in b)).replace(P.POSTA,"corpo").replace(P.POSTA.replace("corpo","corpo "),"corpo"); s=s[:s.index(", s as (insert")]; k.execute(s+" select e, id from p")
    R=dict(k.fetchall()); R={e:(json.loads(z) if isinstance(z,str) else z) for e,z in R.items()}
    for e,x,v,o in b:
        tot+=1; a=json.loads(json.dumps(P.corpo(x,o,P.VUOTO,v))); c=R[e]
        for z in (a,c):
            for r in (z.get("banco_prova") or {}).get("mente") or []: r["minuti"]=round(float(r["minuti"]),1)
        if a==c: ok+=1
        else: print(e,[q for q in set(a)|set(c) if a.get(q)!=c.get(q)],[ (str(a.get(q))[:200],str(c.get(q))[:200]) for q in set(a)|set(c) if a.get(q)!=c.get(q)][:2])
print("corpi uguali",ok,"su",tot)
