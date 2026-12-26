# prova sulle 90 frasi mai usate (congelate il 25 dicembre): che cosa arriva davanti a Claude con JARVIS, col clone di prima (v28) e col clone v29. Le etichette si danno alla cieca.
# Uso: novanta.py raccogli   → run/novanta.json (chiuso: dice chi ha messo che cosa) e run/novanta_da_leggere.txt (solo frasi e righe, in ordine casuale)
import sys,re,json,random; sys.path[:0]=['/home/claude/lab','/home/claude/lab/run','/home/claude/lab/dialogo']; from chiedi import chiedi
from modo_nel_tempo import modo_al
F='/home/claude/lab/dialogo/frasi_nuove.json'; O={"banco":True,"sonno":"a mano","tempo":True,"sapere":True,"continuita":True,"seguito":True,"indice":True}
V={"v28":O,"v29":{**O,"cancello":True,"modo":True,"ricerca":True}}
def banco(x,org): return chiedi({"solo_banco":True,"adesso":x["adesso"],"al_passato":True,"messaggi":x["messaggi"],"organi":org,**({"banco_prova":{"modo":modo_al(x["adesso"])}} if org.get("modo") else {})},9001)
if __name__=="__main__" and sys.argv[1]=="raccogli":
    S=json.load(open(F)); out=[]; manc=0
    for i,x in enumerate(S):
        r={"i":i,"ep":x["ep"],"frase":x["messaggi"][-1]["content"],"prima":x["messaggi"][0]["content"] if len(x["messaggi"])>1 else ""}
        for k,org in V.items():
            b=banco(x,org); manc+=len(b.get("mancanti") or []); assert b.get("valida"),b
            r[k]={"righe":b["righe"],"episodi":b["episodi"],"modo":b.get("modo"),"conv":[c["id"] for c in b["candidati"] if c["tipo"]=="episodio" and c["dentro"]]}
        out.append(r)
    json.dump(out,open('/home/claude/lab/run/novanta.json','w'),ensure_ascii=False)
    print("vettori mancanti",manc,{k:(sum(len(r[k]["righe"]) for r in out),sum(len(r[k]["conv"]) for r in out),sum(1 for r in out if r[k]["modo"])) for k in V})
