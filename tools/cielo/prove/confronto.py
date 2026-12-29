# Le posizioni calcolate da Astronomy Engine contro PyEphem (un'altra libreria, un altro autore)
import ephem,subprocess,json,math
js='''const A=require('astronomy-engine');const obs=new A.Observer(45.4642,9.19,120);const out={};
for(const t of ['2026-12-29T03:45:00Z','2026-12-29T21:00:00Z','2027-01-03T18:00:00Z','2027-06-21T22:00:00Z']){const T=new A.AstroTime(new Date(t));const o=out[t]={};
for(const b of ['Sun','Moon','Mercury','Venus','Mars','Jupiter','Saturn']){const e=A.Equator(b,T,obs,true,true),h=A.Horizon(T,obs,e.ra,e.dec,null);const i=A.Illumination(b,T);o[b]=[h.azimuth,h.altitude,i.phase_fraction,i.mag,A.Constellation(...(q=>[q.ra,q.dec])(A.Equator(b,T,obs,false,true))).symbol]}
const R=A.Rotation_EQJ_HOR(T,obs);for(const [n,ra,de] of [['Betelgeuse',88.7929,7.4071],['Rigel',78.6345,-8.2016],['Sirius',101.2872,-16.7161],['Regulus',152.0929,11.9672],['Arcturus',213.9153,19.1824],['Vega',279.2347,38.7837],['Polaris',37.9546,89.2641]]){const v=A.RotateVector(R,A.VectorFromSphere(new A.Spherical(de,ra,1),T));o[n]=[(360-Math.atan2(v.y,v.x)*180/Math.PI)%360,Math.asin(v.z)*180/Math.PI]}}
console.log(JSON.stringify(out))'''
o=json.loads(subprocess.run(['node','-e',js],capture_output=True,text=True).stdout)
worst=0
for t,q in o.items():
    ob=ephem.Observer();ob.lat,ob.lon,ob.elevation='45.4642','9.19',120;ob.pressure=0;ob.date=t.replace('T',' ').replace('-','/').rstrip('Z')
    for n,v in q.items():
        if n in('Sun','Moon','Mercury','Venus','Mars','Jupiter','Saturn'): b=getattr(ephem,n)()
        else: b=ephem.star(n)
        b.compute(ob);az,al=math.degrees(b.az),math.degrees(b.alt)
        d=math.degrees(math.acos(min(1,math.sin(math.radians(al))*math.sin(math.radians(v[1]))+math.cos(math.radians(al))*math.cos(math.radians(v[1]))*math.cos(math.radians(az-v[0])))))
        worst=max(worst,d)
        if t.startswith('2026-12-29T03') or d>.05: print(t[:16],f"{n:11}",f"JARVIS az {v[0]:6.2f} alt {v[1]:6.2f}",f"PyEphem az {az:6.2f} alt {al:6.2f}",f"scarto {d:.4f}°", (f"fase {v[2]*100:.0f}% (Ephem {b.phase:.0f}%) mag {v[3]:.1f} in {v[4]}" if len(v)>2 else ''))
print('scarto più grande su',sum(len(q) for q in o.values()),'posizioni:',round(worst,4),'gradi')
