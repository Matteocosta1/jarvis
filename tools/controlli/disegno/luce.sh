#!/bin/bash
# I PROGRAMMI VERI DELLA SCHEDA GRAFICA (LuceReattore) girano qui, tradotti in C++, sui triangoli veri di ScenaReattore, e il loro reattore si confronta con quello
# di prima nelle quattro fasi. Prima passa reattore.sh, che fa i conti delle scene.
#   bash tools/controlli/disegno/luce.sh      → $BANCO/reattore/luce.png
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$QUI/../../.." && pwd)"
export BANCO="${BANCO:-$(dirname "$REPO")/banco-jarvis}"; D="$BANCO/reattore"
python3 -c "import skia, numpy" 2>/dev/null || { echo "salto: manca skia-python"; exit 0; }
command -v clang++ >/dev/null || { echo "salto: manca clang++"; exit 0; }
[ -f "$D/reattore.json" ] || { echo "Prima: bash tools/controlli/disegno/reattore.sh"; exit 1; }
python3 "$QUI/luce.py" "$QUI" "$REPO" "$D"
