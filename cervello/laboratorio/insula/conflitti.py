# quante righe parlano insieme accanto alla frase, e quali si contraddicono
import json,re,collections,sys
X=json.load(open('/home/claude/lab/run/rivivi_acceso.json'))
D={"battute+":r"rilancia|sta(?:i)? al gioco|battuta nuova|scherzaci|sfott","battute-":r"niente battute|niente scherzi|non scherzare|niente ironia","corto":r"\bcort[oae]\b|una o due frasi|frasi cort|breve\b|in una frase","lungo":r"dilunga|argomenta|con calma e per intero|senza tagliare","consigli-":r"niente consigli|non dar(?:gli|e) consigli|senza consigli|non mandarlo a dormire","consigli+":r"un consiglio (?:piccolo|concreto)|dagli un consiglio","domande-":r"niente domande|senza domande","domande+":r"fagli una domanda|chiedi(?:gli)?\b","passato+":r"collega la frase|com'è andata nei giorni","passato-":r"senza ricordargli|non tirarl[oae] fuori|lo sai e basta","dillo":r"dillo con parole tue|rispondi da persona","nondirlo":r"non si dice|non si annuncia"}
R={k:re.compile(v,re.I) for k,v in D.items()}; N=collections.Counter(); L=collections.Counter(); C=collections.Counter(); es={}; car=collections.defaultdict(list)
for x in X:
    u=x["u"]; righe=[r for r in re.findall(r"(?m)^\[(?!(?:Con lui|Lui|Tu) adesso:? …|Com'è stato …)(?:Con lui adesso|Com'è stato|Cose andate bene|Lui adesso|Tu adesso|Come rispondere adesso|Come parla|Già detto|Comincia con le due)(?!:? …)[^\n]*",u)]
    nomi=[re.match(r"\[([\wÀ-ù' ]{4,22})",r).group(1).strip() for r in righe]; N[len([n for n in nomi if not n.startswith("Comincia")])]+=1
    for n,r in zip(nomi,righe): L[n]+=1; car[n].append(len(r))
    voci=[(k,n) for n,r in zip(nomi,righe) if not n.startswith(("Già detto","Comincia")) for k,rx in R.items() if rx.search(r)]
    for a,b in (("battute+","battute-"),("corto","lungo"),("consigli+","consigli-"),("domande+","domande-"),("passato+","passato-"),("dillo","nondirlo")):
        A,B=[n for k,n in voci if k==a],[n for k,n in voci if k==b]
        for p in A:
            for q in B:
                if p!=q: C[(a,p,q)]+=1; es.setdefault((a,p,q),[]).append(x["i"])
print("righe accanto alla frase",sorted(N.items())); print("chi parla",{k:(v,round(sum(car[k])/len(car[k]))) for k,v in L.most_common()}); 
for k,v in C.most_common(14): print(v,k,es[k][:8])
