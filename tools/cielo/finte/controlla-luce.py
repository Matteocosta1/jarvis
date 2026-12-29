import subprocess,os,glob
# la prova della scheda grafica (.github/prove/cielo) coi file dell'app: i tipi, comprese le funzioni che esistono due volte (quella che aspetta e quella che no)
C="/home/claude/jarvis/Untitled Project/Cielo/"
f=[C+"Cielo"+n+".swift" for n in ["Conti","Parole","Scena","Luce","Ologramma","Grafica"]]+sorted(glob.glob("/home/claude/jarvis/.github/prove/cielo/*.swift"))
c=["/opt/sw/usr/bin/swiftc","-swift-version","5","-parse-as-library","-typecheck","-import-objc-header",C+"Cielo-Ponte.h","-I","/home/claude/cielo/finte/moduli"]+f
r=subprocess.run(c,capture_output=True,text=True); t=r.stdout+r.stderr
v=list(dict.fromkeys(x for x in t.split("\n") if ": error:" in x or ": warning:" in x))
print("\n".join(v[:60]) or "nessun errore, nessun avviso"); print("righe",len(v)); open("/tmp/controllo-luce.txt","w").write(t)
