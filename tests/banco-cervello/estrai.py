# Banco del cervello (6 dic, cervello 291): prende le funzioni VERE da supabase/functions/jarvis/index.ts e le mette in mod.ts,
# con un database finto. Nessuna rete, nessun credito. Uso: sh prova.sh
import pathlib, sys
radice = pathlib.Path(__file__).resolve().parents[2]
src = (radice / "supabase/functions/jarvis/index.ts").read_text(encoding="utf-8")
def pezzo(inizio, fine, compresa=False):
    a = src.index(inizio); b = src.index(fine, a)
    return src[a:b + (len(fine) if compresa else 0)]
def riga(inizio):
    a = src.index(inizio); return src[a:src.index("\n", a) + 1]
testa = '''let STATO: any = null; let AGG: string = new Date().toISOString();
const inSottofondo = (p: any) => p;
const Deno: any = { env: { get: (_: string) => undefined } };
const MODELLO = "claude-opus-5-5"; const MODELLO_RISERVA = "claude-sonnet-5-5";
const db: any = { from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: STATO === null ? null : { valore: STATO, aggiornato: AGG } }) }) }), upsert: (_x: any) => Promise.resolve({}) }) };
'''
corpo = (riga("const ASSENSO = ") + riga("const senzaRichiamo = ") + riga("const NON_MEMORIZZARE = ")
  + pezzo("const MODALITA_NOMI", "/// 286 (6 dic, correzione 1)")
  + pezzo("/// 291 (6 dic, il signore: «tienile", "\n}\n", True)
  + pezzo("const INIZIO_CORRETTO", "function segnaleIniziale")
  + pezzo("function scegliModello(", '].join("|"));', True))
coda = '\nexport { modalitaDetta, riservatoPermesso, senzaEco, senzaEcoDentro, scegliModello };\nexport function stato(s: any, agg?: string) { STATO = s; AGG = agg ?? new Date().toISOString(); }\n'
(pathlib.Path(__file__).parent / "mod.ts").write_text(testa + corpo + coda, encoding="utf-8")
print("estratto:", len(corpo), "caratteri")
