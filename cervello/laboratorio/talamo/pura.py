# prepara le costanti vere di JARVIS e lancia le prove del talamo da solo
import re,subprocess,sys
s=open('/home/claude/lab/clone_new.ts',encoding='utf-8').read(); out=[]
for nome in ("NOTA_ASPETTO","NOTA_SILENZIO","MISURA_TURNO","GIA_PARLATO"):
    m=re.search(rf"^const {nome} = .*?;[ \t]*(?://[^\n]*)?$",s,re.M|re.S); out.append(m.group(0))
pezzi="".join(open(f'/home/claude/jarvis/cervello/{f}.ts',encoding='utf-8').read()+"\n" for f in ("banco","modo","dopamina","abitua","amigdala","mente","insula","talamo"))
testa='const _organi: any = {}; const _DateVera = Date; const tecaSql: any = async () => []; const _fetchVero: any = async () => new Response(""); const TECA_URL = ""; const _intestazioni: any = () => ({}); const _servizio: any = () => ({}); let _prova: any = null, _al: any = null; const db: any = null; const mezzanotteRoma = () => new Date(); const strumentiDelTurno = (_l: any[]) => 0; const utenteVero = (m: any) => m.role === "user"; const senzaNoteApp = (t: string) => t; const senzaContesto = (t: string) => t;\n'
open('/home/claude/lab/talamo/_p.ts','w',encoding='utf-8').write(testa+"\n".join(out)+"\n"+pezzi+open('/home/claude/lab/talamo/unita.ts',encoding='utf-8').read())
r=subprocess.run(['./deno/node_modules/.bin/deno','run','--no-check','--no-lock','-A','talamo/_p.ts'],capture_output=True,text=True,cwd='/home/claude/lab'); print("\n".join(l for l in (r.stdout+r.stderr).split("\n") if not re.search("agent-proxy|dl.deno|Allowed|Don't|network|Read tool|If a host|If you know",l)))
