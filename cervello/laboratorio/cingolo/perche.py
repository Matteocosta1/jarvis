# a quale mancanza risponde ogni correzione di Sir su come parla JARVIS (lette una per una, 28 dic). Solo numeri di riga: il testo resta in clone_memoria
import sys,collections; sys.path.insert(0,'/home/claude/lab/run'); from sq import sq
CAPIRE=[14,27,29,80,99,100,120,145,197,208,312,313,320,388,408,415,450,495,519]           # che cosa vuole, che momento è, se parla davvero con lui
FRENO_RIPETE=[97,190,275,315,338,357,387,479,505,523,565,566,575]                          # l'aveva già detto
FRENO_FALSO=[146,276,335,514,556]                                                          # cosa non vera, non controllata o promessa impossibile
FRENO_FORMA=[105,368,486,525]                                                              # tu, femminile, frase che non si capisce
ids=[r[0] for r in sq("select id from clone_memoria where categoria='preferenze' and (fatto ilike '%jarvis%' or fatto ilike '%non dire%' or fatto ilike '%correzion%') order by id")]
for n,L in (("capire cosa vuole",CAPIRE),("si ripete",FRENO_RIPETE),("cosa falsa o non controllata",FRENO_FALSO),("forma",FRENO_FORMA)): assert set(L)<=set(ids),set(L)-set(ids); print(n,len(L))
f=len(FRENO_RIPETE+FRENO_FALSO+FRENO_FORMA); print("capire",len(CAPIRE),"| freno",f,"| altro (gusti, stile, funzioni)",len(ids)-len(CAPIRE)-f,"| in tutto",len(ids))
# errori di dialogo segnati con ✗ nelle prove vere del registro (numero progressivo dell'elenco)
# corretto il 28 dic: tolte tre righe che erano istruzioni di prova (40, 45, 48) e una smentita dal registro stesso (9)
N=dict(capire=[8,10,11,16,52,54.1,55],freno_falso=[12,15,17,30,39,53,54.2,56,58,59,64,67],freno_ripete=[20,21,50,63],freno_forma=[13,35,36,37,60,61,66],complimenti=[22,23,24,26])
print("prove vere:",{k:len(v) for k,v in N.items()},"in tutto",sum(map(len,N.values())))
