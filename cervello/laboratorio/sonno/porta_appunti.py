# mette gli appunti scritti a mano nella tabella del laboratorio (e prepara il testo compatto per la copia sul server)
import sys, psycopg
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor(); k.execute("set search_path to public, extensions")
CHI={"a":"alessandro","j":"jarvis","i":"insieme"}; R=[l.rstrip("\n").split("|",3) for l in open('/home/claude/lab/sonno/appunti_a_mano.txt') if l.strip()]
k.execute("delete from clone_notte where giro='a mano'")
for ep,chi,testo,parole in R:
    k.execute("insert into clone_notte(giro,episodio,impronta,quando,creata,testo,chi,parole) select 'a mano',e.id,clone_impronta_testo(e.riassunto),e.fine,clone_notte_dopo(e.fine),%s,%s,%s from clone_episodi e where e.id=%s",(testo,CHI[chi],parole,int(ep))); assert k.rowcount==1,(ep,testo)
k.execute("select count(*),count(distinct episodio),min(creata),max(creata) from clone_notte"); print(k.fetchone())
k.execute("select count(*) from clone_notte_al(now(),'a mano')"); print("validi adesso:",k.fetchone()[0])
k.execute("select e.fine at time zone 'Europe/Rome', clone_notte_dopo(e.fine) at time zone 'Europe/Rome' from clone_episodi e where e.id in (3,99,106) order by 1"); print([tuple(str(x) for x in r) for r in k.fetchall()])
