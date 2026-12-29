# costruisce cielo/dati.js: stelle fino a 5,3 (più quelle delle figure), linee delle costellazioni, centri delle scritte
import csv,json,math,re
D='node_modules/d3-celestial/data/'
st=[]
for r in csv.DictReader(open('cat/hyg/hyg/CURRENT/hygdata_v41.csv')):
    if r['proper']=='Sol': continue
    m=float(r['mag'])
    if m>6.6: continue
    ra=float(r['ra'])*15; de=float(r['dec']); d=float(r['dist'])
    a,b=math.radians(ra),math.radians(de)
    st.append(dict(ra=ra,de=de,m=m,ci=float(r['ci'] or 0.6),ly=(d*3.26156 if d<99999 else 0),con=r['con'],nome=r['proper'],lum=float(r['lum'] or 0),v=(math.cos(b)*math.cos(a),math.cos(b)*math.sin(a),math.sin(b))))
L=json.load(open(D+'constellations.lines.json'))['features'];C=json.load(open(D+'constellations.json'))['features']
usate={}
def idx(lon,lat):
    a,b=math.radians(lon%360),math.radians(lat);v=(math.cos(b)*math.cos(a),math.cos(b)*math.sin(a),math.sin(b))
    return max(range(len(st)),key=lambda i:st[i]['v'][0]*v[0]+st[i]['v'][1]*v[1]+st[i]['v'][2]*v[2]-4e-7*st[i]['m'])
cache={};linee={}
for f in L:
    for seg in f['geometry']['coordinates']:
        q=[]
        for lon,lat in seg:
            k=(round(lon,3),round(lat,3))
            if k not in cache: cache[k]=idx(lon,lat)
            q.append(cache[k]);usate[cache[k]]=1
        linee.setdefault(f['id'],[]).append(q)
tieni=[i for i,s in enumerate(st) if s['m']<=5.3 or i in usate]
tieni.sort(key=lambda i:st[i]['m']);nuovo={i:k for k,i in enumerate(tieni)}
flat=[]
for i in tieni:
    s=st[i];flat+= [round(s['ra']*1000),round(s['de']*1000),round(s['m']*100),round(s['ci']*100),round(s['ly']) if s['ly']>=100 else round(s['ly'],1)]
nomi={nuovo[i]:st[i]['nome'] for i in tieni if st[i]['nome'] and st[i]['m']<=4.6}
lum={nuovo[i]:round(st[i]['lum'],1) for i in tieni if st[i]['nome'] and st[i]['m']<=4.6}
con={nuovo[i]:st[i]['con'] for i in tieni if st[i]['nome'] and st[i]['m']<=4.6}
ord_=[c['id'] for c in C]
centri={};rango={}
for c in C:
    lon,lat=c['geometry']['coordinates'];centri.setdefault(c['id'],[round((lon%360),2),round(lat,2)]);rango.setdefault(c['id'],int(c['properties']['rank']))
fuori={'s':flat,'l':{k:[[nuovo[i] for i in q] for q in v] for k,v in linee.items()},'n':nomi,'k':con,'u':lum,'c':centri,'r':rango}
t='/* CIELO · stelle, figure e nomi. Stelle: HYG v4.1 di David Nash (CC BY-SA 4.0). Figure e centri: d3-celestial di Olaf Frohn (BSD-3). s = ascensione retta e declinazione J2000 (millesimi di grado), magnitudine e colore (centesimi), anni luce */\nwindow.CIELO_DATI='+json.dumps(fuori,separators=(',',':'),ensure_ascii=False).replace('.0,',',')+';\n'
open('sorgenti/dati.js','w').write(t);print(len(tieni),'stelle ·',len(t)//1024,'KB · nomi',len(nomi),'· costellazioni',len(linee))
print([nomi[k] for k in sorted(nomi)][:80])
