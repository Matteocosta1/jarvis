# la batteria della memoria (487 domande) su due versioni del clone, stesse domande: quante risposte davanti a Claude, quali perse e quali prese, quanti caratteri di memoria. Gratis
# uso: due_porte.py modo portaA portaB     (non stampa le domande dell'esame, solo il loro numero)
import sys,os,json; A=sys.argv[1:]; sys.path[:0]=['/home/claude/lab/sonno','/home/claude/lab','/home/claude/lab/esame','/home/claude/lab/run']; sys.argv=['x']
import batteria as B
os.environ['GIORNI_DOPO']='0'; B.F=[]      # solo le 487 domande
R={}
for p in A[1:]:
    os.environ['PORTA']=p; o,car,_=B.fa(A[0],{}); R[p]=(list(B.fa.ultimo),car,o); print(p,sum(B.fa.ultimo),"su",len(B.fa.ultimo),f"| memoria {car:.0f} caratteri |",{k:f"{v[0]}/{v[1]}" for k,v in o.items()},flush=True)
a,b=A[1:3]; S,D=B.fa.sezioni,B.fa.domande
for nome,L in (("perse",[i for i,(x,y) in enumerate(zip(R[a][0],R[b][0])) if x and not y]),("prese",[i for i,(x,y) in enumerate(zip(R[a][0],R[b][0])) if y and not x])):
    print(nome,len(L),[(S[i],"(esame)" if S[i].startswith("esame") else D[i][:90]) for i in L])
