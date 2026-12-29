// i passaggi visibili della Stazione spaziale da Milano, un punto ogni 10 secondi (dati dell'orbita del 22 dicembre)
const S=require('satellite.js'),A=require('astronomy-engine'),fs=require('fs');
const r=S.twoline2satrec('1 25544U 98067A   26356.73675628  .00005924  00000-0  11184-3 0  9994','2 25544  51.6327  86.8760 0006764 156.4419 203.6881 15.49958811600986');
const la=45.4642,lo=9.19,h=.12,ob={latitude:la*Math.PI/180,longitude:lo*Math.PI/180,height:h},obs=new A.Observer(la,lo,120);let p=null,out=[];
for(let t=Date.parse('2026-12-29T00:00:00Z');t<Date.parse('2027-01-20T00:00:00Z');t+=10000){const d=new Date(t),pv=S.propagate(r,d);const g=S.gstime(d),l=S.ecfToLookAngles(ob,S.eciToEcf(pv.position,g)),al=l.elevation*180/Math.PI;
 if(al<10){if(p){out.push(p);p=null}continue}
 const T=new A.AstroTime(d),se=A.Equator('Sun',T,obs,true,true),sh=A.Horizon(T,obs,se.ra,se.dec,null).altitude,sv=A.GeoVector('Sun',T,true),m=Math.hypot(sv.x,sv.y,sv.z),q=pv.position,k=(q.x*sv.x+q.y*sv.y+q.z*sv.z)/m,perp=Math.sqrt(q.x**2+q.y**2+q.z**2-k*k);
 if(sh<-6&&(k>0||perp>6378.14)){const az=(l.azimuth*180/Math.PI+360)%360;if(!p)p={t,max:0,p:[]};p.p.push([+az.toFixed(1),+al.toFixed(1)]);p.max=Math.max(p.max,Math.round(al))}else if(p){out.push(p);p=null}}
const buoni=out.filter(x=>x.p.length>=6&&x.max>=15);
fs.writeFileSync('sorgenti/iss.js','/* CIELO · i passaggi visibili della Stazione spaziale da Milano: azimut e altezza ogni 10 secondi. Orbita del 22 dicembre 2026 (Space-Track), conto SGP4; nell\'app i dati sono di giornata */\nwindow.CIELO_ISS='+JSON.stringify(buoni)+';\n');
console.log(buoni.map(x=>new Date(x.t).toLocaleString('it-IT',{timeZone:'Europe/Rome'})+' max '+x.max+'° per '+(x.p.length-1)*10+' s').join('\n'));
