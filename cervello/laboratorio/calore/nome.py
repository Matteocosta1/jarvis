# quanto gonfia la somiglianza il solo nome di JARVIS: per ogni frase vera, la media su tutti i fatti che lo nominano meno la media sugli altri. Gratis, solo dal laboratorio
import sys,json,re,statistics as st; sys.path[:0]=['/home/claude/lab/run']
from sq import sq
G=json.load(open('/home/claude/lab/calore/g_ora.json'))['frasi']; F=sorted({x['f'].strip() for x in G.values()})
R=sq("""select v.testo, avg(1-(v.vettore <=> m.vettore_g)) filter (where m.fatto ~* 'jarvis') as con, avg(1-(v.vettore <=> m.vettore_g)) filter (where m.fatto !~* 'jarvis') as senza, count(*) filter (where m.fatto ~* 'jarvis'), count(*) filter (where m.fatto !~* 'jarvis')
 from clone_vettori v, clone_memoria m where v.tipo='RETRIEVAL_QUERY' and m.vettore_g is not null group by v.testo""")
D={a.strip():(float(b),float(c)) for a,b,c,_,_ in R}; print("frasi con vettore",len(D),"| fatti con il nome",R[0][3],"senza",R[0][4])
con=[D[f][0]-D[f][1] for f in F if f in D and re.search(r"(?i)\b(?:jarvis|jay)\b",f)]; senza=[D[f][0]-D[f][1] for f in F if f in D and not re.search(r"(?i)\b(?:jarvis|jay)\b",f)]
print(f"frasi che lo chiamano: {len(con)}, differenza media {st.mean(con):+.4f} (sd {st.pstdev(con):.4f}) | le altre: {len(senza)}, {st.mean(senza):+.4f} (sd {st.pstdev(senza):.4f})")
for n,L in (("corte (fino a 8 parole)",lambda f:len(f.split())<=8),("medie (9-20)",lambda f:8<len(f.split())<=20),("lunghe",lambda f:len(f.split())>20)):
    a=[D[f][0]-D[f][1] for f in F if f in D and L(f) and re.search(r"(?i)\b(?:jarvis|jay)\b",f)]; b=[D[f][0]-D[f][1] for f in F if f in D and L(f) and not re.search(r"(?i)\b(?:jarvis|jay)\b",f)]
    if a and b: print(f"  {n}: lo chiama {len(a)} {st.mean(a):+.4f} | no {len(b)} {st.mean(b):+.4f} | scarto {st.mean(a)-st.mean(b):+.4f}")
