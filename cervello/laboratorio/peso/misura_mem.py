# quanto lavora il database per un turno con la SOLA memoria nuova. Nel laboratorio, a vuoto
import sys,os,json,psycopg; DET="--dettaglio" in sys.argv; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import telefono,chiedi
MEM={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"ricerca":True}
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor(); X=json.load(open('/home/claude/lab/gen/nuove30.json')); PQ=int(os.environ.get("PORTA","9005"))
for passato in (False,True):
    for v,o in (("base",{"banco":False}),("memoria",MEM)):
        def gira(L):
            for x in L: chiedi(telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x["nome"],secco=True,posto=False,passato=passato),PQ)
        gira(X[:6]); k.execute("select pg_stat_statements_reset()"); gira(X)
        k.execute("select sum(total_exec_time)/30, sum(calls)/30.0, sum(shared_blks_hit+shared_blks_read)/30*8/1024.0, sum(total_plan_time)/30 from pg_stat_statements where query not ilike '%pg_stat_statements%'"); t,c,m,pl=k.fetchone()
        print(f"\n== {'allora' if passato else 'adesso'} · {v}: {t:.1f} ms di lavoro a turno, {c:.1f} richieste, {m:.0f} MB toccati")
        k.execute("select total_exec_time/30 t, calls/30.0 c, (shared_blks_hit+shared_blks_read)/30*8/1024.0 mb, regexp_replace(query,'\\s+',' ','g') q from pg_stat_statements where query not ilike '%pg_stat_statements%' order by 1 desc limit 9")
        for t,c,m,q in k.fetchall(): print(f"   {t:6.1f} ms  {c:4.1f} volte  {m:6.1f} MB  {q[:150 if not DET else 900]}")
