global.window={};window.Astronomy=require('astronomy-engine');for(const f of ['testi','dati','iss','motore'])require('./sorgenti/'+f+'.js');
const C=window.CIELO;const t0=Date.now();
for(const q of (process.argv.slice(2).length?process.argv.slice(2):['2026-12-29T03:50:00Z','2026-12-29T21:00:00Z'])){
 C.aggiorna(+new Date(q));console.log('\n══════',new Date(q).toLocaleString('it-IT',{timeZone:'Europe/Rome'}),'· Sole',C.S.sole.toFixed(0)+'°');
 const s=C.stanotte();console.log('STANOTTE voce:',s.detto,'\n   testo:',s.testo);s.voci.forEach(v=>console.log('   ▸',v.b,'|',v.s));
 const e=C.eventi();console.log('EVENTI voce:',e.detto);e.voci.forEach(v=>console.log('   ▸',v.b,'|',v.s));
 for(const n of ['Giove','Leone','Betelgeuse','Luna','Saturno','Orione','Stella Polare','Vega','Regolo','Venere','Croce del Sud','stazione spaziale','Scorpione','Cassiopea']){const o=C.trova(n);if(!o){console.log('NON TROVATO',n);continue}const v=C.vettore(o),h=v?C.azAlt(v):{alt:-1,az:0};
  if(h.alt<=0){console.log('—',n,'→',C.assente(o));continue}const k=C.scheda(o);console.log('■',k.titolo,'/',k.sotto,'/',k.righe.map(r=>r.join(' ')).join(' · '));console.log('   voce:',C.detta(o,'che stella è quella'));console.log('   quanto:',C.dettaQuanto(o));console.log('   senso:',C.dettaSenso(o));const f=C.foglio(o);console.log('   foglio:',f.testo,'\n     ',f.voci.map(x=>x[1]+': '+x[0]).join('\n      '))}}
console.log('\ntempo totale',Date.now()-t0,'ms');
