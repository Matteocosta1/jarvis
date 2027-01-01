# pile dei fermi sopra N ms fra due tempi: pile.py LOG MIN [da a] : nostre righe e cima
import sys,subprocess
f=sys.argv[1]; minimo=float(sys.argv[2]); da=float(sys.argv[3]) if len(sys.argv)>3 else 0; a=float(sys.argv[4]) if len(sys.argv)>4 else 1e9
B=[]
for r in open(f,encoding='utf-8',errors='replace'):
    p=r.rstrip('\n').split(' ',2)
    if len(p)<3 or p[1]!='B': continue
    try: t=float(p[0])
    except: continue
    ms,x=p[2].split(' ',1)
    if float(ms)>=minimo and da<=t<=a: B.append((t,float(ms),x))
nomi=sorted(set(n.split('`',1)[1] for _,_,x in B for n in x.split(' < ') if '`' in n))
d=dict(zip(nomi,subprocess.run(['/opt/sw/usr/libexec/swift/bin/swift-demangle','-simplified','-compact'],input='\n'.join(nomi),capture_output=True,text=True).stdout.split('\n')))
for t,ms,x in B:
    v=[(n.split('`',1)[0],d.get((n.split('`',1)+[''])[1],'')) for n in x.split(' < ')]
    mie=[s[:110] for l,s in v if 'Untitled' in l and 'JarvisApp' not in s and '__debug_main' not in s]
    cima=' < '.join(f"{l[:14]}`{s[:60]}" for l,s in v[:int(sys.argv[5]) if len(sys.argv)>5 else 5])
    print(f"{t:9.2f} {ms:6.0f} ms · nostro: {' < '.join(mie[:4]) or '—'} · cima: {cima}")
