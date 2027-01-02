#!/bin/bash
# TUTTE LE PROVE in un colpo, sul codice vero dell'app e del server, gratis e senza Xcode (circa due minuti):
# sintassi di ogni file Swift · dialogo · voce · nomi · palco · frasi del palco · gesti · tipi ed errori del server · pagina dello Studio · giro di debug · dialoghi delle chiamate · scritta dell'avvio · cielo · contratto fra app e server del Workshop · incroci (ogni frase con ogni sezione davanti) · lampo (sezioni aperte e chiuse al volo) · reattore (lo stesso disegno di prima).
# Le prime sei sono le stesse che GitHub rifà a ogni [compila]. Quello che qui NON si vede: la compilazione vera (tipi di SwiftUI, avvisi), i 120 Hz, i suoni.
#   bash tools/controlli/prepara.sh     (la prima volta)
#   bash tools/controlli/tutto.sh
set -uo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$QUI/../.." && pwd)"
export SW="${SW:-/opt/sw}" BANCO="${BANCO:-$(dirname "$REPO")/banco-jarvis}"
C="$SW/usr/bin/swiftc"; D="$BANCO/prove"; mkdir -p "$D"; cd "$REPO"; A="Untitled Project"; P=.github/prove
"$C" --version >/dev/null 2>&1 && [ -f "$BANCO/finti/libAVFoundation.so" ] || { echo "Prima: bash tools/controlli/prepara.sh"; exit 2; }
F=(-swift-version 5 -parse-as-library -I "$BANCO/finti" -L "$BANCO/finti" -lAVFoundation -Xlinker -rpath -Xlinker "$BANCO/finti")

sintassi() { find . -name '*.swift' -not -path './supabase/*' -not -path "./tools/*" -not -path './.github/*' -print0 | xargs -0 "$C" -frontend -parse -swift-version 5 2>&1 | grep -E 'error' ; [ "${PIPESTATUS[2]}" != 0 ] && fuori && echo "tutti i file si leggono"; }
# i file nella radice li compila anche l'orologio: tutto quello che è solo dell'iPhone deve stare dentro «#if os(iOS)» (26 dic: BrowserPrivato)
fuori()    { python3 -c '
import glob, sys
ko = 0
for f in glob.glob("*.swift"):
    r = open(f, encoding="utf-8").read().rstrip().split("\n")
    if r[0].startswith("#if os(iOS)") and r[-1].strip() != "#endif": print("error: " + f + ": codice dopo la fine di #if os(iOS)"); ko = 1
sys.exit(ko)'; }
dialogo()  { "$C" "${F[@]}" "$A/DialogoVivo.swift" $P/ProvaDialogo.swift -o "$D/dialogo" && "$D/dialogo"; }
voce()     { python3 $P/estrai.py . "$D/voce.swift" && "$C" "${F[@]}" "$A/DialogoVivo.swift" "$D/voce.swift" $P/ProvaVoce.swift -o "$D/voce" && "$D/voce"; }
nomi()     { python3 $P/prova_nomi.py .; }
palco()    { "$C" -swift-version 5 -parse-as-library "$A/FisicaCerchi.swift" $P/ProvaPalco.swift -o "$D/palco" && "$D/palco"; }
frasi()    { python3 $P/estrai_palco.py . "$D/frasi.swift" && "$C" -swift-version 5 -parse-as-library "$D/frasi.swift" "$A/ComandoPalco.swift" $P/ProvaFrasiPalco.swift -o "$D/frasi" && "$D/frasi"; }
gesti()    { bash "$QUI/gesti/prova.sh"; }
server()   { python3 "$QUI/server/prova_server.py"; }
errori()   { local ko=0; for f in supabase/prove/*.ts supabase/prove/*.mjs; do [ -f "$f" ] && { node --experimental-strip-types --no-warnings "$f" || ko=1; }; done; return $ko; }
studio()   { python3 -c "import playwright" 2>/dev/null || { echo "saltata: manca Playwright"; return 0; }; python3 "$QUI/studio/prova_studio.py"; }
giro()     { python3 "$QUI/giro.py"; }
chiamate() { bash "$QUI/chiamate/prova.sh"; }
scritta()  { "$C" -swift-version 5 -parse-as-library "$A/PassiScritta.swift" "$QUI/scritta/ProvaScritta.swift" -o "$D/scritta" && "$D/scritta"; }
# 30 dic: le risposte vere del server del Workshop lette col codice vero dell'app (un campo che cambia nome da una parte sola)
contratto() { python3 "$REPO/tools/workshop/contratto/prova.py"; }
# 1 gen 2027: ogni frase di ogni sezione con ogni altra sezione davanti (chi la prende), e i conflitti già corretti
incroci()  { python3 "$QUI/incroci/prova.py"; }
# 1 gen 2027: le sezioni con fotocamera e microfono chiuse (o mandate dietro) mentre si accendono, traducono, parlano
lampo()    { python3 "$QUI/lampo/prova.py"; }
# 2 gen 2027: il reattore sulla scheda grafica è lo stesso disegno di prima (nelle quattro fasi), e i tipi dei file che girano su un filo loro
reattore() { bash "$QUI/disegno/reattore.sh" && bash "$QUI/disegno/luce.sh" && python3 "$QUI/disegno/tipi.py"; }
# CIELO: il motore (C) si compila una volta sola; la scheda grafica qui non c'è, quella parte la fa il Mac di GitHub
cielo()    { local q="$A/Cielo"; [ "$D/astronomia.o" -nt "$q/astronomy.c" ] || cc -std=gnu17 -O2 -w -c "$q/astronomy.c" -o "$D/astronomia.o" || return 1
             "$C" -swift-version 5 -O -wmo -parse-as-library -import-objc-header "$q/Cielo-Ponte.h" "$q"/Cielo{Conti,Parole,Scena,Luce,Ologramma,Grafica}.swift $P/cielo/*.swift "$D/astronomia.o" -o "$D/cielo" && "$D/cielo" .; }

male=0
esito() { # nome codice
  local riga; riga="$(grep -vE '^\s*$|warning:|note:' "$D/$1.log" | tail -1 | cut -c1-150)"
  if [ "$2" = 0 ]; then echo "✓ $1 · $riga"; elif [ "$1" = giro ] && [ "$2" = 3 ]; then echo "→ $1 · $riga"; grep -E '^    ' "$D/$1.log" | head -25 | cut -c1-240; else male=1; echo "✗ $1 · $riga"; grep -E "error:|✗|KO|ROSS" "$D/$1.log" | sort -u | head -12 | cut -c1-240 | sed 's/^/     /'; echo "     tutto in $D/$1.log"; fi; }
for coppia in "sintassi nomi" "dialogo palco" "voce frasi" "gesti server" "studio errori" "giro chiamate" "scritta cielo" "contratto incroci lampo" "reattore"; do
  declare -A pid=(); for n in $coppia; do $n > "$D/$n.log" 2>&1 & pid[$n]=$!; done
  for n in $coppia; do wait "${pid[$n]}"; esito "$n" $?; done
done
# i punti del giro (→) si leggono uno per uno: sono sospetti, non errori
[ $male = 0 ] && echo "TUTTO VERDE" || { echo "QUALCOSA NON VA"; exit 1; }
