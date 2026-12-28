# quanto dura nel database ogni ricerca del clone, a frase (laboratorio, al presente). python3 run/durata_sql.py [giri]
import sys,psycopg,re,collections,time,os; G=int(sys.argv[1]) if len(sys.argv)>1 else 1; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/dialogo']
import prova30 as P
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres", autocommit=True).cursor()
k.execute("alter system set log_min_duration_statement=0"); k.execute("select pg_reload_conf()"); time.sleep(.5)
L='/tmp/pg_lab.log'; da=os.path.getsize(L); X=P.frasi(); n=0; ms=[]
for _ in range(G):
    for x in X:
        b=P.corpo(x,P.TUTTO,True); b["al_passato"]=False; ms.append(P.chiedi(b,9001)["ms"]["claude"][0]); n+=1
k.execute("alter system reset log_min_duration_statement"); k.execute("select pg_reload_conf()"); time.sleep(.3)
t=open(L,'rb').read()[da:].decode('utf8','ignore'); D=collections.defaultdict(list)
for r in re.split(r"\n(?=\d{4}-\d\d-\d\d )",t):
    m=re.match(r"\S+ \S+ \S+ \[(\d+)\] (\S+) LOG:  duration: ([\d.]+) ms  (parse|bind|execute|statement)[^:]*:\s*(.*)",r,re.S)
    if m and m[2]=="postgres": D[re.sub(r"\s+"," ",m[5])[:150]].append((m[4],float(m[3])))
tot=sorted(((sum(a for _,a in v)/n,sum(1 for q,_ in v if q=="execute")/n,max(a for _,a in v),kk) for kk,v in D.items()),reverse=True)
ms.sort(); print("prima di Claude: mediana",ms[len(ms)//2],"p90",ms[int(len(ms)*.9)],"| totale database a frase",round(sum(x[0] for x in tot),1),"ms")
for s,c,mx,kk in tot[:14]: print(f"{s:6.2f} ms a frase ({c:3.1f} volte, massimo {mx:5.1f}) | {kk}")
