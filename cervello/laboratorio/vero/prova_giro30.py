# il giro del 30 per intero, in laboratorio: una finta pg_net prende le richieste, il cervello del laboratorio risponde, l'SQL continua. python3 run/prova_giro30.py [ndjson]
import sys,json,io,contextlib; ND="ndjson" in sys.argv; sys.argv=["x","--vuoto","--telefono"]; sys.path[:0]=['/home/claude/lab/dialogo','/home/claude/lab/run']
import prova30 as P, psycopg
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor(); k.execute("set search_path to public, extensions")
k.execute("create schema if not exists net; drop table if exists net._http_response; drop table if exists net._r; create table net._http_response(id bigint, content text, status_code int default 200); create table net._r(id bigserial, body jsonb); create or replace function net.http_post(url text, headers jsonb, body jsonb, timeout_milliseconds int) returns bigint language sql as $$ insert into net._r(body) values (body) returning id $$; create or replace function public.intestazioni_interne() returns jsonb language sql as $$ select '{}'::jsonb $$")
k.execute("delete from clone_consumi where riga->>'tipo' like 'prova30%'")
def stampa(f,*a):
    b=io.StringIO()
    with contextlib.redirect_stdout(b): f(*a)
    return b.getvalue()
for i in range(len(P.dati())): k.execute(stampa(P.sql_dati,i))
def manda():
    k.execute("select id, body from net._r where id not in (select id from net._http_response) order by id")
    for i,b in k.fetchall():
        r=P.chiedi(b,9001); assert "eventi" in r,(str(r)[:300]); c="\n".join(e if isinstance(e,str) else json.dumps(e,ensure_ascii=False) for e in r["eventi"]) if ND else json.dumps(r,ensure_ascii=False,separators=(",",":")); k.execute("insert into net._http_response(id,content) values (%s,%s)",(i,c))
for n in (0,1): k.execute(stampa(P.sql,str(n))); manda()
for g in range(3): k.execute(stampa(P.sql,"continua")); manda()
k.execute(stampa(P.sql,"esito")); print(k.fetchall()[:20])
k.execute(stampa(P.sql,"leggi")); L=k.fetchone()[0]
for g in L["giri"]: print(g["e"],g["passo"],[ (e.get("t"),(e.get("testo") or e.get("d") or [x["name"] for x in e.get("richieste",[])])) for e in g["eventi"] if e.get("t") in("fine","client","testo")])
