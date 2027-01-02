# quanto lavora il database per un turno: JARVIS com'è e clone tutto acceso. Nel laboratorio, a vuoto. «allora» = con la memoria di quel giorno (come nelle prove), «adesso» = con le tabelle vere (come nella vita)
import sys,os,json,psycopg; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/vero','/home/claude/lab','/home/claude/lab/dialogo']
from telefono import telefono,chiedi,TUTTO
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor(); X=json.load(open('/home/claude/lab/gen/nuove30.json')); PQ=int(os.environ.get("PORTA","9005"))
for passato in (True,False):
    for v,o in (("base",{"banco":False}),("tutto",TUTTO)):
        def gira(L):
            for x in L: chiedi(telefono(x["messaggi"],x["adesso"],{**o,"cinque":True},nome=x["nome"],mente=x["mente"] if o.get("mente") else None,secco=True,posto=False,passato=passato),PQ)
        gira(X[:4]); k.execute("select pg_stat_statements_reset()"); gira(X)
        k.execute("select sum(total_exec_time)/30, sum(calls)/30.0, sum(shared_blks_hit+shared_blks_read)/30*8/1024.0 from pg_stat_statements where query not ilike '%pg_stat_statements%'"); t,c,m=k.fetchone()
        print(f"\n== {'allora' if passato else 'adesso'} · {v}: {t:.0f} ms di lavoro a turno, {c:.0f} richieste, {m:.0f} MB toccati")
        k.execute("select total_exec_time/30 t, calls/30.0 c, (shared_blks_hit+shared_blks_read)/30*8/1024.0 mb, regexp_replace(query,'\\s+',' ','g') q from pg_stat_statements where query not ilike '%pg_stat_statements%' order by 1 desc limit 7")
        for t,c,m,q in k.fetchall(): print(f"   {t:6.1f} ms  {c:4.1f} volte  {m:6.1f} MB  {q[:170]}")
