#!/usr/bin/env python3
"""24 dic 2026: una sezione, un nome solo. Il Workshop si chiamava «App» nel contenitore delle sezioni e «Workshop» nella regia: a voce
non si trovava e la sua carta era senza miniatura. Qui si legge il codice vero e si controlla che ogni sezione abbia lo stesso nome nel
contenitore (Sezione.nome), nella regia (Destinazione), dove si presenta (.regia, .schedaTab) e che abbia la sua miniatura.
Uso: python3 prova_nomi.py <cartella del repository>"""
import glob
import os
import re
import sys

radice = sys.argv[1] if len(sys.argv) > 1 else "."
cod = os.path.join(radice, "Untitled Project")
leggi = lambda n: open(os.path.join(cod, n), encoding="utf-8").read()
errori, provate = [], 0


def prova(ok, testo):
    global provate
    provate += 1
    if not ok:
        errori.append(testo)


strato = leggi("StratoSezioni.swift")
corpo = strato[strato.index("enum Sezione: Hashable"):]
corpo = corpo[corpo.index("var nome: String"):corpo.index("var inPausaDietro")]
fuori, dentro = corpo.split("case .scheda(let s):", 1)
nomi = dict(re.findall(r'case \.(\w+): return "([^"]+)"', fuori))
suoi = dict(re.findall(r'case \.(\w+): return "([^"]+)"', dentro))
scheda = leggi("ContentView 2.swift")
scheda = scheda[scheda.index("enum SchedaApp: String"):]
scheda = scheda[:scheda.index("var id: String")]
for riga in re.findall(r"^\s*case ([^/\n]+)", scheda, re.M):
    for c in [x.strip() for x in riga.split(",") if x.strip()]:
        nomi["scheda." + c] = suoi.get(c, c[0].upper() + c[1:])
nomi["pagina.studio"], nomi["pagina.social"] = "Studio", "Social"
prova(len(nomi) >= 36, f"sezioni lette dal codice: solo {len(nomi)}")

regia = leggi("Regia.swift")
destinazioni = set(re.findall(r'Destinazione\(nome: "([^"]+)"', regia))
prova(len(destinazioni) >= 30, f"destinazioni lette dal codice: solo {len(destinazioni)}")
for c, n in sorted(nomi.items()):
    prova(n in destinazioni, f"{c}: nel contenitore si chiama «{n}», la regia non ha una sezione con questo nome")
    cartella = os.path.join(cod, "Assets.xcassets", "Miniature", f"Miniatura-{n.lower()}.imageset")
    prova(os.path.isdir(cartella), f"{n}: manca la miniatura della sua carta (Miniatura-{n.lower()})")

tutti = set(nomi.values()) | {"Cucina"}                                # gli Occhi aperti per la cucina si presentano come Cucina
for file in sorted(glob.glob(os.path.join(cod, "*.swift"))):
    testo = open(file, encoding="utf-8").read()
    for modo in ("regia", "schedaTab"):
        for n in re.findall(r"(?<!func )\." + modo + r'\("([^"\\]+)"', testo):
            prova(n in tutti, f"{os.path.basename(file)}: si presenta come «{n}» (.{modo}), nel contenitore quel nome non c'è")

voce = leggi("ComandiVocali.swift")                                   # «chiudi il …»: il nome detto deve essere quello del contenitore
voce = voce[voce.index("static func nomeSezione"):]
detti = set(re.findall(r'return "([^"]+)"', voce[:voce.index("default: return nil")]))
prova(len(detti) >= 30, f"nomi a voce letti dal codice: solo {len(detti)}")
for n in sorted(detti):
    prova(n in tutti, f"a voce «chiudi …» cerca «{n}», nel contenitore quel nome non c'è")

abitudini = leggi("Abitudini.swift")                                 # «Le apro …, come sempre a quest'ora?»: ogni sezione ha la sua forma detta
abitudini = abitudini[abitudini.index("static func detta"):]
forme = set(re.findall(r'"([^"]+)": "', abitudini[:abitudini.index("return nomi")]))
for n in sorted(set(nomi.values())):
    prova(n in forme, f"{n}: manca come si dice in una frase (Abitudini.detta)")

# 25 dic: le carte che scorrono all'avvio. Obiettivi (nata il 21 dic) era rimasta fuori: ogni sezione nuova ci deve essere, una volta sola,
# con la sua miniatura e il suo simbolo (Travel e Cucina hanno la carta anche se si aprono da Satellite e dagli Occhi)
pagine = leggi("TabPagine.swift")


def elenco(nome):
    pezzo = pagine[pagine.index("static let " + nome):]
    return pezzo[:pezzo.index("\n    ]")]


carte = re.findall(r'"([^"]+)"', elenco("carteAvvio"))
simboli = dict(re.findall(r'"([^"]+)": "([^"]+)"', elenco("iconeAvvio")))
hud = leggi("ContentView 2.swift")
anello = hud[hud.index("private var scorciatoie:"):]
anello = anello[:anello.index("\n        ]")]
intelligenza = hud[hud.index("private var intelligence:"):]
intelligenza = intelligenza[:intelligenza.index("\n        ]")]
nellaCorona = set(re.findall(r'\("[A-Z]+", "[^"]+", "([^"]+)"', anello)) | set(re.findall(r'\("[^"]+", "([^"]+)", \{', intelligenza))
prova(len(nellaCorona) >= 27, f"icone della corona lette dal codice: solo {len(nellaCorona)}")
prova(len(carte) == 38, f"le carte dell'avvio sono {len(carte)}, non 38")
prova(len(set(carte)) == len(carte), "una carta dell'avvio c'è due volte")
for n in sorted(set(nomi.values()) - {"Impostazioni"}):
    prova(n in carte, f"{n}: manca fra le carte dell'avvio (Pagine.carteAvvio)")
for n in carte:
    prova(n in tutti | {"Travel"}, f"carta dell'avvio «{n}»: nessuna sezione ha questo nome")
    prova(os.path.isdir(os.path.join(cod, "Assets.xcassets", "Miniature", f"Miniatura-{n.lower()}.imageset")), f"carta dell'avvio «{n}»: manca la miniatura")
    prova(n in nellaCorona or n in simboli, f"carta dell'avvio «{n}»: manca il simbolo (Pagine.iconeAvvio)")

print(f"Prova dei nomi: {provate} controlli, {len(errori)} errori")
for e in errori:
    print("  ✗", e)
sys.exit(1 if errori else 0)
