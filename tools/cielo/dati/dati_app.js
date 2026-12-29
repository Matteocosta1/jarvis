// scrive i dati dell'app: Cielo.json (stelle, figure, parole), dagli stessi file del mockup
global.window=global;const fs=require('fs'),B='/home/claude/cielo/';for(const f of ['testi','dati'])(0,eval)(fs.readFileSync(B+'sorgenti/'+f+'.js','utf8'));
const D=CIELO_DATI,T=CIELO_TESTI,s=D.s.slice(),nomeIt=(n)=>T.NOMI[n]??n;const nomi=[];for(const i of Object.keys(D.n).map(Number).sort((a,b)=>a-b)){const n=nomeIt(D.n[i]);if(n)nomi.push([i,n,D.k[i],D.u[i]??0]);}
// la cintura di Orione: la distanza dell'associazione (Hipparcos la misura male)
for(const [i,n] of nomi)if(['Alnilam','Alnitak','Mintaka'].includes(n))s[i*5+4]=1200;
const fig=Object.keys(D.l).map((k)=>[k,...T.COST[k],D.r[k],...D.c[k],D.l[k]]);
const src=fs.readFileSync(B+'sorgenti/motore.js','utf8'),MITI=new Function('return '+src.match(/const MITI = (\{.*?\});/s)[1])();
const pian={};for(const b in T.PIAN)pian[b]=[...T.PIAN[b],MITI[b]];
const o={nota:"Stelle: catalogo HYG 4.1, © David Nash, CC BY-SA 4.0. Figure: d3-celestial, © 2015 Olaf Frohn, licenza BSD a 3 clausole.",s,nomi,fig,zod:T.ZOD,pian,stelle:T.STELLE};
fs.writeFileSync(process.argv[2],JSON.stringify(o));console.log(fs.statSync(process.argv[2]).size,'byte ·',s.length/5,'stelle ·',nomi.length,'nomi ·',fig.length,'figure');
