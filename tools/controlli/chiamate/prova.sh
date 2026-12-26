#!/bin/bash
# I dialoghi interi delle chiamate a voce: l'app vera col server vero, su un database finto (dialoghi.ts). Gratis.
#   bash tools/controlli/chiamate/prova.sh [scrivi]
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$QUI/../../.." && pwd)"
SW="${SW:-/opt/sw}"; D="${BANCO:-$(dirname "$REPO")/banco-jarvis}/prove"; mkdir -p "$D"
# lo stesso file dell'app, con l'orologio fermo al posto di Date()
{ sed 's/Date()/OraFinta.adesso/g' "$REPO/Untitled Project/ComandoChiamata.swift"; cat "$QUI/banco.swift"; } > "$D/chiamate.swift"
"$SW/usr/bin/swiftc" -swift-version 5 -parse-as-library "$D/chiamate.swift" -o "$D/chiamate"
node --experimental-strip-types --no-warnings "$QUI/dialoghi.ts" "$D/chiamate" "$QUI/dialoghi.txt" "${1:-}"
