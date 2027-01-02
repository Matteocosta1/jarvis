# il giro della notte nel laboratorio, con risposte già pronte al posto del modello: gratis
import sys, json; sys.path.insert(0,'/home/claude/lab'); sys.path.insert(0,'/home/claude/lab/run')
from chiedi import chiedi
from sq import sq
P=json.load(open('/home/claude/lab/sonno/privati.json'))   # gli esempi veri restano nel laboratorio
def giro(**o): return chiedi({"sonno":o})
def ep21(): return [r for r in chiedi({"solo_banco":True,"adesso":1797800400000,"organi":{"sonno":"prova 1"},"messaggi":[{"role":"user","content":P["domanda_ep21"]}]})["righe"] if any(p in r for p in P["parole_ep21"])]
CHI={"a":"alessandro","j":"jarvis","i":"insieme"}; R={}
for l in open('/home/claude/lab/sonno/appunti_a_mano.txt'):
    if l.strip(): e,c,t,p=l.rstrip("\n").split("|",3); R.setdefault(e,[]).append({"testo":t,"chi":CHI[c],"parole":p})
ep=[r[0] for r in sq("select id from clone_episodi where id>0 and id<1000000 and not banale and riservato is null order by id")]
sq("delete from clone_notte where giro like 'prova%'"); sq("delete from clone_notte_letti where giro like 'prova%'"); ok=[]
def v(nome,cond,extra=""): ok.append(bool(cond)); print(("ok        " if cond else "SBAGLIATO ")+nome,extra)
# 1) tutto a secco: prepara le richieste, non salva niente
a=giro(giro="prova 1",episodi=ep,max=200,dettagli=False); v("a secco: richieste pronte, niente salvato",len(a["richieste"])==98 and a["grezze"]==2 and a["secco"] and sq("select count(*) from clone_notte where giro='prova 1'")[0][0]==0,f"{len(a['richieste'])} richieste, {a['grezze']} grezze saltate")
json.dump(a["richieste"],open('/home/claude/lab/run/richieste_notte.json','w'),ensure_ascii=False)
# 2) con i miei appunti al posto delle risposte: gli stessi 278
b=giro(giro="prova 1",episodi=ep,max=200,salva=True,risposte={str(e):{"appunti":R.get(str(e),[])} for e in ep},richieste=False,dettagli=False)
x=set(sq("select episodio,testo from clone_notte where giro='prova 1' and stato='valido'")); y=set(sq("select episodio,testo from clone_notte where giro='a mano' and stato='valido'"))
v("con i miei appunti: solo quelli del giro a mano, tolti i pochi che il controllo più severo del 2 gennaio ferma",x<=y and len(x)>=250,f"validi {b.get('validi')}, scartati {b.get('scartati')} {b.get('motivi')} {b.get('errore','')}"); v("la notte in cui nascono è la stessa",sq("select count(*) from clone_notte a join clone_notte b on a.giro='prova 1' and b.giro='a mano' and a.episodio=b.episodio and a.testo=b.testo where a.creata<>b.creata or abs(extract(epoch from a.quando-b.quando))>0.01")[0][0]==0)
# 3) rifatto: niente da rileggere
c=giro(giro="prova 1",episodi=ep,max=200,salva=True,richieste=False); v("la seconda volta non rilegge niente",c["conversazioni"]==0,str(c["conversazioni"]))
v("da pubblica invece si vedono",len(ep21())>=1)
# 4) un riassunto che cambia si rilegge e i vecchi appunti si ritirano; una conversazione che diventa privata li perde
vecchio=sq("select riassunto from clone_episodi where id=20")[0][0].replace("'","''"); sq("update clone_episodi set riassunto=riassunto||' Nota aggiunta.' where id=20")
d1=giro(giro="prova 1",episodi=ep,max=200,salva=True,risposte={"20":{"appunti":R["20"][:1]}},richieste=False); v("riassunto cambiato: riletto",d1["conversazioni"]==1 and sq("select count(*) filter (where stato='valido'), count(*) filter (where stato='ritirato') from clone_notte where giro='prova 1' and episodio=20")[0] in ((1,2),),str(sq("select stato,count(*) from clone_notte where giro='prova 1' and episodio=20 group by 1")))
sq(f"update clone_episodi set riassunto='{vecchio}' where id=20"); sq("update clone_episodi set riservato='prova' where id=21")
prima=len(ep21()); e=giro(giro="prova 1",episodi=ep,max=200,salva=True,richieste=False); v("diventata privata: gli appunti si ritirano",sq("select count(*) from clone_notte where giro='prova 1' and episodio=21 and stato='valido'")[0][0]==0 and e["ritirati"]>=2,f"ritirati {e['ritirati']}")
v("e non si vedevano già prima della pulizia",prima==0,f"righe {prima}"); sq("update clone_episodi set riservato=null where id=21")
# 5) risposte storte
storte=P["storte"]
f=giro(giro="prova 2",episodi=[3,4,5,7,11,13],salva=True,risposte=storte,richieste=False); va=sq("select episodio,testo from clone_notte where giro='prova 2' and stato='valido'"); v("risposte storte: passa solo l'appunto giusto, una volta",va==[tuple(P["giusto"])],f"{va} | senza risposta {f['senza_risposta']}, scartati {f['scartati']}")
v("quelle senza risposta si ritentano la notte dopo",sorted(r[0] for r in sq("select episodio from clone_notte_letti where giro='prova 2'"))==[5,7,11,13])
# 6) a pagamento con il portafoglio chiuso: non esce niente
g=giro(giro="prova 3",episodi=[20,21],paga=True,salva=True); v("a pagamento, portafoglio chiuso: fermo, 0 $",g.get("fermato") is not None and g.get("dollari")==0 and g.get("chiamate")==0 or "uso" in str(g.get("errore","")),str({k:g.get(k) for k in("fermato","dollari","chiamate","errore")}))
sq("delete from clone_notte where giro like 'prova%'"); sq("delete from clone_notte_letti where giro like 'prova%'")
print(f"{sum(ok)} su {len(ok)}")
