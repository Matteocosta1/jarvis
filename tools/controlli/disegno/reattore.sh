#!/bin/bash
# IL REATTORE DI PRIMA E QUELLO SULLA SCHEDA GRAFICA, vicini: il codice vero che lo disegnava sul filo dello schermo (ReattoreHUD, Sintesi, AnelliHUD) gira con
# la SwiftUI finta, quello nuovo (ScenaReattore) fa i suoi conti negli stessi istanti, e lo stesso rasterizzatore li mette uno accanto all'altro nelle quattro
# fasi. Serve a chi tocca uno dei due: il reattore è quello scelto dal signore e non deve cambiare.
#   bash tools/controlli/disegno/reattore.sh      → $BANCO/reattore/reattore.png   (serve skia: pip install skia-python)
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$QUI/../../.." && pwd)"
SW="${SW:-/opt/sw}"; export BANCO="${BANCO:-$(dirname "$REPO")/banco-jarvis}"; D="$BANCO/reattore"; mkdir -p "$D/modulo"
python3 -c "import skia" 2>/dev/null || { echo "salto: manca skia-python"; exit 0; }
(cd "$D/modulo" && "$SW/usr/bin/swiftc" -swift-version 5 -emit-module -emit-library -module-name SwiftUI "$QUI/../gesti/finta/SwiftUI.swift" -o libSwiftUI.so 2>/dev/null)
python3 "$QUI/estrai_reattore.py" "$REPO" "$D/Vero.swift" >/dev/null
"$SW/usr/bin/swiftc" -O -swift-version 5 -parse-as-library -I "$D/modulo" -L "$D/modulo" -lSwiftUI -Xlinker -rpath -Xlinker "$D/modulo" \
  "$REPO/Untitled Project/Sintesi.swift" "$REPO/Untitled Project/ScenaReattore.swift" "$D/Vero.swift" "$QUI/Reattore.swift" -o "$D/reattore" > "$D/compila.log" 2>&1 \
  || { grep error "$D/compila.log" | sort -u | head -20; exit 1; }
"$D/reattore" "$D/reattore.json"
python3 "$QUI/reattore.py" "$D"
