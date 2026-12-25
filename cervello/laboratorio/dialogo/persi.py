# quali risposte perde un modo rispetto a un altro. Uso: persi.py <riferimento> <modo> ['{manopole}']   (dell'esame solo la sezione)
import os,sys,json; A=sys.argv[1:]; os.chdir('/home/claude/lab'); sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/sonno']
import batteria as B
B.fa(A[0],{}); a=B.fa.ultimo; p=json.loads(A[2]) if len(A)>2 else {}; B.fa(A[1],p); b=B.fa.ultimo
print(f"{A[0]} {sum(a)} · {A[1]} {sum(b)} (+{sum(y and not x for x,y in zip(a,b))} −{sum(x and not y for x,y in zip(a,b))})")
for s,q,x,y in zip(B.fa.sezioni,B.fa.domande,a,b):
    if x and not y: print("   persa",s,"|","(esame)" if s.startswith("esame") else q)
