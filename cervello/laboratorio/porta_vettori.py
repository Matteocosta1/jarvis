# porta nel laboratorio i vettori veri calcolati dal clone con la SUA chiave Google (tabella clone_vettori), al posto di quelli finti
import json, re, struct, base64, sys, psycopg
def leggi(p):
    t=json.load(open(p))["result"]; m=re.search(r'<untrusted-data-[0-9a-f-]+>\n', t); o,_=json.JSONDecoder().raw_decode(t[m.end():]); return o[0]["r"]
def vett(b):
    raw=base64.b64decode(b); n=struct.unpack('>hh', raw[:4])[0]; assert n==768; return '['+','.join('%.9g'%x for x in struct.unpack('>%df'%n, raw[4:4+4*n]))+']'
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor(); k.execute("set search_path to public, extensions")
k.execute("delete from clone_vettori where tipo like '%\\_FINTO'"); print("finti tolti:",k.rowcount)
righe=[r for p in sys.argv[1:] for r in leggi(p)]
k.executemany("insert into clone_vettori(impronta,tipo,testo,vettore) values (%s,%s,%s,%s::vector) on conflict (impronta) do update set vettore=excluded.vettore, tipo=excluded.tipo", [(r["i"],r["t"],r["x"],vett(r["v"])) for r in righe])
k.execute("select tipo,count(*) from clone_vettori group by 1"); print("nel laboratorio:",k.fetchall())
k.execute("select count(*) from clone_righe_senza_vettore(100)"); print("righe ancora senza vettore:",k.fetchone()[0])
