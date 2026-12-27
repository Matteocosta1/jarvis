# riga dell'originale -> dove è finita (B base, S scheda, T descrizione dello strumento, X = da togliere solo col suo sì, con la voce dell'elenco)
M="""1:B1 3-4:B3 B7 B8 B18 B19 5:B10 6:B10 B11 B38 B40 B41 S1 7:B12 B13 B55 8:B14 B15 B18 X1 9-17:B17 X2 18:B27 19:B35 20:B35 21:B35 S23 22:B35
24-25:B1 26:B2 27:B6 B49 28:B6 B73 29:B3 B8 30:B20 S14 31:B4 32:B24 33:B32 34:B27 X2 35:B28 X6 36:B56 B74 37:B18 B24 S3 38:B23 39:B25 B26 40:B29 41:B21 B59 42:B57 B28 X5 43:B47 B57 C4 44:B55 X2 45:B21 46:B31 47:B19 B20 B21 48:B12 49:B33 50:B16 51:B49 B54 52:B9 B42 53:B17 X2
55-56:B18 B19 B22 B49 57:S3 X1 58:S3 X1 59:B17 B18 X2 60:B20 B29 C1 X2 62-63:B15 B16 B48 X1 64:B16 65:B16 X1 66:B16 X1 67:B14 68:B13 B68 X1 70:B29 71:B29 72:B29 B72 73:B29 B72 74:B29 75:B17 B72 X1 76:B16 B29 77:B17 B72 X2
79-80:B30 X1 81:B30 X1 83-84:B5 85:B35 B37 B38 X1 86:B35 B36 B37 B38 X1 87:B39 88:B2 89:B5 90:B55 91:B42 B45 92:B58 93:B42 B43 X2 94:B58 95:B37 96:B40 97:B42 98:X2 99:B43 X1 100:B38 101:B39 102:B12
104-105:B58 106:B53 107:B63 B65 108:B66 109:B24 B31 B55 110:B31 S9 111:B53 112:B24 B53 B67 B68 113:B40 B38 114:B53 116-117:B50 C2 118:B46 X2 119:B52 T 120:B50 C2 122-131:B51 B52 T 132:B51 X1 133:B52 134:B52 136-141:S6 143-144:S7 146-154:S8 B34 B26 X1 156-165:B61 S9 C3 C6 167-168:S10 170-171:S11 173-183:S12 S13 185:B63 186:B63 187:B64 X1
189-190:B48 191:B45 X1 192:S19 193:S20 T 194:S20 T 195:B48 196:S7 B48 T 197:S18 198:B44 199:S18 200:S16 C7 201:S15 202:S17 T 203:S24 204:S24 T 205:S24 T C8 206:S24 T 207:S24 T 208:S15 209:S21 210:S22 T 211:S22 T X3 212:S14 T 213:S14 214:S18 215:S14 216:S14 217:S14 X4 218:S14 220-222:S14 224-226:S23 T 227:S23 T 228:S23 T
230-231:B43 232:B50 X1 233:B51 234:B41 235:B54 236:B54 X1 237:B43 X1 238:S15 X1 239:B26 B55 241-245:B60 S26 X1 246:B62 S27 X1 247:S27 X1 248:S27 249:S27 250:S27 251:S27 X1 252:S27 253:S27 254-255:S25 257-258:B67 259:B67 X4 260:B68 261:B69 262:B70 B15 263:B71"""
import re
righe=open('/home/claude/lab/run/sistema_vero.txt').read().split("\n"); cop={}
cur=None
for t in M.split():
    m=re.match(r'^(\d+)(?:-(\d+))?:(.+)$',t)
    if m:
        cur=range(int(m[1]),int(m[2] or m[1])+1); d=m[3]
    else: d=t
    for r in cur: cop.setdefault(r,[]).append(d)
manc=[i for i,l in enumerate(righe,1) if l.strip() and i not in cop]
b=open('/home/claude/lab/corte/base.md').read(); s=open('/home/claude/lab/corte/schede.md').read()
ids=set(re.findall(r'^(B\d+)',b,re.M))|set(re.findall(r'^(S\d+)',s,re.M)); us={d for v in cop.values() for d in v}
print("righe senza destinazione:",manc,"| destinazioni inesistenti:",sorted(x for x in us if x[0] in "BS" and x not in ids),"| pezzi della corta senza origine:",sorted(ids-us))
if __name__=="__main__":
    from collections import Counter
    print(Counter(d[0] for v in cop.values() for d in v))
