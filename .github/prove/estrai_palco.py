"""Prende da FiloMedia.swift il pezzo puro (solo testo) con cui l'app pulisce una frase, per provare ComandoPalco.swift da solo.
Uso: python3 .github/prove/estrai_palco.py <cartella del repo> <file da scrivere>. Se un pezzo ha cambiato nome si ferma e lo dice."""
import sys

radice, uscita = sys.argv[1], sys.argv[2]
testo = open(f"{radice}/Untitled Project/FiloMedia.swift", encoding="utf-8").read()
inizio, fine = "nonisolated enum QualeTab", "    /// Senza «Jarvis» vale solo quando la tab di cui parla"
if testo.count(inizio) != 1 or testo.count(fine) != 1:
    sys.exit("estrai_palco.py: non trovo ComandoTab in FiloMedia.swift")
open(uscita, "w", encoding="utf-8").write("import Foundation\n" + testo[testo.index(inizio):testo.index(fine)] + "}\n")
print("estrai_palco.py: ComandoTab preso dal codice")
