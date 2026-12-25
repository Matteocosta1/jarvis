# in quali prove il clone perde contro JARVIS (dell'esame solo quante, mai quali)
import sys, json; ARG=sys.argv[1:]; sys.argv=["x"]; sys.path.insert(0,'/home/claude/lab/sonno')
import batteria as B
vecchia=B.V.richiesta; R={}
for m in ["JARVIS"]+ARG[0].split(","):
    o,_,_=B.fa(m,{}); sez=[]; 
    for s,(a,n) in o.items(): pass
    R[m]=(o,B.fa.ultimo,B.fa.sezioni)
for m in ARG[0].split(","):
    per={}
    for s,u,a,b in zip(R["JARVIS"][2],B.fa.domande,R[m][1],R["JARVIS"][1]):
        if b and not a: per.setdefault(s,[]).append(u)
    print(m,"perse contro JARVIS:",{s:(len(x) if s.startswith("esame") else x) for s,x in per.items()})
