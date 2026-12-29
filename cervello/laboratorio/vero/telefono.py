# La richiesta com'è davvero: gli stessi campi che manda l'app 16.0 (1) (Jarvis 2.swift, «lanciaAnticipo» e «turno»), coi 25 strumenti veri dell'iPhone, la riga dello schermo, la posizione, l'ascolto libero.
# E il telefono finto: quando il cervello chiede uno strumento del telefono, risponde come risponderebbe l'app e il turno continua («continua»), con lo stesso protocollo.
import sys,json,re,os; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']
from chiedi import chiedi; from sq import sq; from modo_nel_tempo import modo_al
_v=sq("select valore from jarvis_cache where chiave='strumenti_iphone'")[0][0]; _v=json.loads(_v) if isinstance(_v,str) else _v
NOMI,DEF=_v["nomi"],_v["descritti"]; SCHERMO=open('/home/claude/lab/vero/schermo.txt').read()
_p=sq("select lat,lon,precisione from jarvis_posizione where dispositivo='iphone'"); POS=dict(lat=float(_p[0][0]),lon=float(_p[0][1]),precisione=float(_p[0][2] or 12)) if _p else None
PAROLE=[{"situazione":"parola","testo":t,"peso":p} for t,p in sq("select testo, peso from clone_modo where situazione='parola'")]
SPENTO={"banco":False}
TUTTO={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True,"cancello":True,"modo":True,"ricerca":True,"abitua":True,"amigdala":True,"schede":True,"svelto":True,"cingolo":True,"mente":True,"dopamina":True,"insula":True,"talamo":True}
def telefono(messaggi,adesso,org,*,nome=False,dopo=3.2,anticipo=False,dopo_aspetto=False,schermo=SCHERMO,voce=None,copione=None,mente=None,segna=False,vita=None,altro=None,etichetta=None,secco=True,passato=True,modo=True,posto=True):
    c={"messaggi":messaggi,"dispositivo":"iphone","strumenti_client":NOMI,"strumenti_client_def":DEF,"a_voce":True,"capisce_silenzio":True,"schermo":schermo,"adesso":adesso,"organi":org}
    if POS and posto: c["posizione"]=POS
    if passato: c["al_passato"]=True
    if anticipo: c["anticipo"]=True
    c["dopo_aspetto" if dopo_aspetto else "capisce_aspetto"]=True
    if not nome:
        c["ascolto_libero"]=True
        if dopo is not None: c["dopo_risposta_s"]=dopo
    if voce: c["voce_come"]=voce
    if secco: c["a_secco"]=True
    if etichetta: c["etichetta"]=etichetta
    b={}
    if org.get("banco",True) is not False and modo: b["modo"]=modo_al(adesso)+PAROLE
    if copione is not None: b["copione"]=copione
    if mente is not None: b["mente"]=mente
    if segna: b["segna"]=True
    if vita is not None: b["vita"]=vita
    if b: c["banco_prova"]=b
    if altro: c.update(altro)
    return c
ESITI={"regia":"Fatto. Davanti: JARVIS (la schermata principale).","musica_riproduci":"In riproduzione su Apple Music.","messaggio":"Bozza pronta sullo schermo: la manda lui.","invia_messaggio":"Messaggio aperto sullo schermo, da mandare.","naviga":"Navigazione aperta.","foto_cerca":"Trovate 3 foto, sono sullo schermo.","calendario_leggi":"Nessun evento.","salute_riepilogo":"Sonno: 5 ore e 40. Passi: 3.210. Battito a riposo: 62.","meteo_qui":"Adesso: 6 °C, percepiti 3 °C, coperto, vento 9 km/h. Pioggia nelle prossime ore: 10%."}
def eventi(r): return [json.loads(e) if isinstance(e,str) else e for e in r.get("eventi",[])]
def giro(c,porta=9001,massimo=6):
    # il turno intero, con il telefono finto che risponde. Torna (testo finale, segnale, richieste a Claude, eventi, passaggi al telefono)
    R=[];E=[];passi=[]; corpo=c
    for _ in range(massimo):
        r=chiedi(corpo,porta); ev=eventi(r); R+=[q for q in r.get("richieste",[])]; E+=ev; ult=r
        s=next((e["t"] for e in ev if e.get("t") in ("aspetto","silenzio")),None)
        if s: return dict(testo="",segnale=s,richieste=R,eventi=E,passi=passi,ultimo=r)
        f=next((e for e in ev if e.get("t")=="fine"),None); sosp=next((e for e in ev if e.get("t") in ("client","sospeso")),None)
        if f and not sosp: return dict(testo=f.get("testo",""),segnale=None,richieste=R,eventi=E,passi=passi,ultimo=r,fine=f)
        if not sosp: return dict(testo="",segnale=None,richieste=R,eventi=E,passi=passi,ultimo=r,errore=next((e for e in ev if e.get("t")=="errore"),{"d":"niente fine né telefono: "+str(ev[:3])[:300]}))
        k={"lavoro":sosp["lavoro"],"modello":sosp.get("modello",""),"azioni":sosp.get("azioni",[]),"detto":sosp.get("detto","")}
        if sosp["t"]=="sospeso": k["esegui"]=True
        else: k["risultati"]=list(sosp.get("risultati_server") or [])+[{"tool_use_id":x["id"],"content":ESITI.get(x["name"],"Fatto.")} for x in sosp["richieste"]]; passi+=[x["name"] for x in sosp["richieste"]]
        corpo={**{z:c[z] for z in ("dispositivo","strumenti_client","strumenti_client_def","adesso","organi","al_passato","a_secco","banco_prova","posizione","etichetta") if z in c},"messaggi":[],"continua":k}
        if "banco_prova" in corpo and isinstance(corpo["banco_prova"].get("copione"),list): corpo["banco_prova"]={**corpo["banco_prova"],"copione":corpo["banco_prova"]["copione"][sum(1 for q in R if q.get("stream")):]}
    return dict(testo="",segnale=None,richieste=R,eventi=E,passi=passi,ultimo=ult,errore="troppi giri")
def utente(r):
    # quello che Claude legge accanto alla frase, nell'ultima richiesta di chiacchiera
    q=[z for z in r["richieste"] if z.get("stream")]; u=q[0]["messages"][-1]["content"] if q else ""
    return u if isinstance(u,str) else "\n".join(b.get("text","") for b in u)
