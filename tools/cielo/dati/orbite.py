# scrive sorgenti/orbite.js: gli elementi orbitali per il mockup. Stazione e Tiangong del 27 dicembre 2026, gli altri (i più luminosi) del 31 agosto:
# bastano a provare; nell'app si scaricano una volta al giorno da CelesTrak (gruppo «visual», in CSV)
import json,datetime,re
B='/home/claude/cielo/tle/'
def leggi(p):
    r=[l.rstrip('\n') for l in open(B+p,encoding='utf-8',errors='ignore')];out=[]
    for i in range(0,len(r)-2,3):
        n,a,b=r[i].strip(),r[i+1],r[i+2]
        if a[:2]!='1 ' or b[:2]!='2 ': continue
        y=int(a[18:20]);y+=2000 if y<57 else 1900;g=float(a[20:32]);ep=datetime.datetime(y,1,1,tzinfo=datetime.timezone.utc)+datetime.timedelta(days=g-1)
        def esp(s): s=s.strip();m=re.match(r'([ +-]?)(\d+)([+-]\d)$',s);return (-1 if m.group(1)=='-' else 1)*float('0.'+m.group(2))*10**int(m.group(3)) if m else 0.0
        ly=int(a[9:11]);ly+=2000 if ly<57 else 1900
        out.append([int(a[2:7]),n,ly,float(b[52:63]),float('0.'+b[26:33]),float(b[8:16]),float(b[17:25]),float(b[34:42]),float(b[43:51]),float('%.6g'%esp(a[53:61])),round(ep.timestamp()*1000)])
    return out
nuovi={x[0]:x for x in leggi('auto/AutoTLE.txt') if x[0] in(25544,48274)}
v=[nuovi.get(x[0],x) for x in leggi('gods/data/tle/visual.txt')]
v=[x for x in v if x[3]>6.4 and x[0] not in(20580,)]        # solo orbite basse; Hubble da qui resta sotto i 6 gradi
v.sort(key=lambda x:(x[0] not in nuovi,x[0]))
open('/home/claude/cielo/sorgenti/orbite.js','w').write('/* CIELO · orbite per la prova: [numero, nome, anno di lancio, giri al giorno, eccentricità, inclinazione, nodo, perigeo, anomalia, attrito, epoca] */\nwindow.CIELO_ORBITE='+json.dumps(v,ensure_ascii=False,separators=(',',':'))+';\n')
print(len(v),v[0],v[1])
