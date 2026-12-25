import os,sys; os.chdir('/home/claude/lab'); M=sys.argv[1] if len(sys.argv)>1 else "tutto+cm"; sys.argv=["x"]; sys.path[:0]=['/home/claude/lab/sonno']
import batteria as B
B.fa(M,{}); print(sum(B.fa.ultimo),"su",len(B.fa.ultimo))
for s,q,x in zip(B.fa.sezioni,B.fa.domande,B.fa.ultimo):
    if not x and "dopo" not in s: print("  manca",s,"|","(esame)" if s.startswith("esame") else q)
