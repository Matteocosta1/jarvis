# etichette delle righe sulle 90 frasi mai usate (26 dicembre), date leggendo l'unione delle righe in ordine casuale, senza sapere quale versione le avesse messe. 1 = serve alla risposta, 2 = regola di dialogo che lì vale davvero, tutto il resto non c'entra.
import json
SI={0:[5],6:[0,1,2,4],26:[1],27:[3,4,5,7],37:[2,3,5],42:[5,16],43:[1],50:[6,9],51:[0],52:[3,5,7,8],57:[0],59:[6],64:[18],65:[0],70:[2,3,6],71:[27],76:[0,3,4,10],77:[8],87:[7]}
REGOLE={10:[1],12:[0],14:[1],15:[0],25:[1],28:[7],33:[0],39:[1,2],49:[0],60:[1],62:[8],64:[11],65:[2],67:[0],69:[1],71:[3],80:[3],89:[9]}
def etichette():
    E={}
    for x in json.load(open('/home/claude/lab/run/novanta_ordine.json')):
        for k,t in enumerate(x["righe"]): E[(x["i"],t)]="avviso" if t.startswith("(nessun ricordo forte") else 1 if k in SI.get(x["i"],[]) else 2 if k in REGOLE.get(x["i"],[]) else 0
    return E
if __name__=="__main__":
    E=etichette(); R=json.load(open('/home/claude/lab/run/novanta.json')); import random
    T={}
    for v in ("v28","v29"):
        c={0:0,1:0,2:0,"avviso":0}; car=0; senza=0
        for r in R:
            for t in r[v]["righe"]: c[E[(r["i"],t)]]+=1; car+=len(t)
            car+=len(r[v]["episodi"]); senza+=not r[v]["righe"]
        T[v]=c; print(v,"| servono",c[1],"+ regole",c[2],"| non c'entrano",c[0],"| avvisi",c["avviso"],"| conversazioni",sum(len(r[v]["conv"]) for r in R),"| caratteri a frase",round(car/90),"| frasi senza righe",senza)
    print("\nperse da v28 a v29 (utili o regole):")
    for r in R:
        for t in r["v28"]["righe"]:
            if E[(r["i"],t)] in (1,2) and t not in r["v29"]["righe"]: print("  ",r["i"],E[(r["i"],t)],r["frase"][:60],"←",t[:120])
    print("\nrumori rimasti in v29:")
    for r in R:
        for t in r["v29"]["righe"]:
            if E[(r["i"],t)]==0: print("  ",r["i"],r["frase"][:50],"←",t[:110])
    # incertezza: ricampiono le frasi
    g=random.Random(1); D=[(sum(E[(r["i"],t)]==0 for t in r["v28"]["righe"]),sum(E[(r["i"],t)]==0 for t in r["v29"]["righe"])) for r in R]; q=[]
    for _ in range(4000):
        s=[D[g.randrange(90)] for _ in D]; a,b=sum(x for x,_ in s),sum(y for _,y in s); q.append(1-b/a)
    q.sort(); print("\nrumore in meno:",round(1-sum(y for _,y in D)/sum(x for x,_ in D),3),"(95%:",round(q[100],2),"–",round(q[-100],2),")")
