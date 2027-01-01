import sys,json,re,subprocess
f=sys.argv[1]; minimo=float(sys.argv[2]) if len(sys.argv)>2 else 300
righe=open(f,encoding='utf-8',errors='replace').read().split('\n')
ev=[]; B=[]; C=[]
for r in righe:
    p=r.split(' ',2)
    if len(p)<3: continue
    try: t=float(p[0])
    except: continue
    if p[1]=='B': ms,x=p[2].split(' ',1); B.append((t,float(ms),x))
    elif p[1]=='E' and '"apertura"' in p[2]: ev.append((t,json.loads(p[2])))
nomi=set(n.split('`',1)[1] for _,_,x in B for n in x.split(' < ') if '`' in n)
d=dict(zip(sorted(nomi),subprocess.run(['/opt/sw/usr/libexec/swift/bin/swift-demangle','-simplified','-compact'],input='\n'.join(sorted(nomi)),capture_output=True,text=True).stdout.split('\n')))
prima=0
for t,e in ev:
    bb=[b for b in B if prima<b[0]<=t]
    print(f"== {e['sez']} · 1ª max {e['prima-max']} tot {e['prima-tot']} · 2ª max {e['poi-max']} tot {e['poi-tot']}")
    ultimo=None
    for b in bb:
        if b[1]<minimo: continue
        v=[(n.split('`',1)[0],d.get((n.split('`',1)+[''])[1],'')) for n in b[2].split(' < ')]
        mie=[s[:100] for l,s in v if 'Untitled' in l and 'JarvisApp' not in s and '__debug_main' not in s]
        cima=' < '.join(f"{l[:16]}`{s[:46]}" for l,s in v[:4])
        print(f"   {b[1]:5.0f} ms @{b[0]-t:+6.1f} · nostro: {' < '.join(mie[:4]) or '—'} · cima: {cima}")
    prima=t
