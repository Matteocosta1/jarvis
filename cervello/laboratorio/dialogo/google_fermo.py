# simulazione del 10 dicembre: Google non risponde e la frase resta senza vettore. Quante risposte restano davanti a Claude? Nel laboratorio si nascondono i vettori delle frasi, poi si rimettono
import os,sys,re,json,subprocess; os.chdir('/home/claude/lab'); modi=sys.argv[1:] or ["JARVIS","tutto+cm"]; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab/run','/home/claude/lab']
import psycopg, batteria as T, voto as V
from chiedi import chiedi
def testo(modo,b,ultima):
    r=chiedi(b,9005 if modo=="JARVIS" else 9001); assert r.get("richieste"),(ultima,str(r)[:300]); nu,tu,mem,_=T.pezzi(r,ultima); return T.norm(nu+"\n"+tu),mem
T.testo=testo; T.F=[]
k=psycopg.connect("host=127.0.0.1 port=55432 user=postgres dbname=postgres",autocommit=True).cursor(); k.execute("set search_path to public, extensions")
def nascondi(si): k.execute("update clone_vettori set impronta = case when %s then 'fermo:'||impronta else substr(impronta,7) end where tipo='RETRIEVAL_QUERY' and (impronta like 'fermo:%%') <> %s",(si,si)); return k.rowcount
ris={}
try:
    print("vettori nascosti",nascondi(True),flush=True)
    for m in modi:
        o,car,_=T.fa(m,{}); ris[m]=T.fa.ultimo; print(m,"· Google fermo:",sum(T.fa.ultimo),"su",len(T.fa.ultimo),"|"," ".join(f"{c} {a}/{b}" for c,(a,b) in o.items()),flush=True)
finally: print("rimessi",nascondi(False))
json.dump({"sez":T.fa.sezioni,**ris},open('run/google_fermo.json','w'))
