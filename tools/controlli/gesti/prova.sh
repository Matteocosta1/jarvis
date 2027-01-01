#!/bin/bash
# Il banco dei gesti: dita finte sul palco VERO della MARK XVI (icone, ruota, cinque cerchi, rullo, bordi delle tab), con SwiftUI e UIKit finte.
# Prende i file dell'app così come sono, toglie solo quello che su Linux non esiste, e ci gioca: tocchi, pizzichi, swipe, dita perse,
# 120.000 passi a caso (anche con fotogrammi irregolari). Dice «TUTTE VERDI n» oppure quali prove no.
#   bash tools/controlli/gesti/prova.sh
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$QUI/../../.." && pwd)"
SW="${SW:-/opt/sw}"; BANCO="${BANCO:-$(dirname "$REPO")/banco-jarvis}"
A="$REPO/Untitled Project"; D="$BANCO/gesti"; mkdir -p "$D/src"; find "$D/src" -name '*.swift' -delete
pulisci() { sed -e 's/#if os(iOS)/#if true/' -e 's/#selector(\([^)]*\)(_:))/"\1"/' -e 's/@objc private func/func/' -e 's/@objc func/func/' -e 's/@objc //' \
  -e 's/: NSObject, UIGesture/: UIGesture/' -e 's/: NSObject, ObservableObject/: ObservableObject/' -e 's/class PalcoIcone: NSObject/class PalcoIcone/' \
  -e 's/^import \(SwiftUI\|UIKit\|Combine\|QuartzCore\)$//' -e 's/^private final class/final class/' "$1"; }
for f in ComandoPalco LenteDock TabDaParte PalcoIcone RuotaCorona DisegnoPalco FisicaCerchi IconeVive PartiVive; do pulisci "$A/$f.swift" > "$D/src/$f.swift"; done
# di GestoFasce serve solo la parte delle dita, non la misura dei fotogrammi
sed '/^\/\/ MARK: - La misura dei fotogrammi/,$d' "$A/GestoFasce.swift" > "$D/fasce.swift"
pulisci "$D/fasce.swift" | sed 's/private var dito/var dito/; s/private var finestra/var finestra/; s/private weak var finestra/weak var finestra/' > "$D/src/GestoFasce.swift"
# di NavigaSezioni il riconoscitore dei due bordi (la sezione accanto)
sed -n '/^final class GestoLatiSezioni/,/^}/p' "$A/NavigaSezioni.swift" > "$D/lati.swift"; [ -s "$D/lati.swift" ] || { echo "GestoLatiSezioni non c'è più in NavigaSezioni.swift: si aggiorna il banco"; exit 1; }
{ echo "import Foundation"; pulisci "$D/lati.swift"; } > "$D/src/GestoLati.swift"
# di ProveOlo la mano che gira gli ologrammi (il dito dentro una pagina che scorre)
sed -n '/^final class ManoOlo/,/^}/p' "$A/ProveOlo.swift" > "$D/mano.swift"; [ -s "$D/mano.swift" ] || { echo "ManoOlo non c'è più in ProveOlo.swift: si aggiorna il banco"; exit 1; }
{ echo "import Foundation"; echo "@MainActor"; cat "$D/mano.swift"; } > "$D/src/ManoOlo.swift"
python3 "$REPO/.github/prove/estrai_palco.py" "$REPO" "$D/src/ComandoTab.swift" >/dev/null
sed -i 's/^\(final class \|enum \|struct \|private struct \|    private struct \|extension Suoni\)/@MainActor \1/; s/^extension PalcoIcone/@MainActor extension PalcoIcone/' \
  "$D/src/PalcoIcone.swift" "$D/src/RuotaCorona.swift" "$D/src/LenteDock.swift" "$D/src/TabDaParte.swift" "$D/src/GestoFasce.swift" "$D/src/GestoLati.swift"
sed -e 's/^@_exported import Foundation/import Foundation/' -e 's/^import \(SwiftUI\|UIKit\|Combine\|QuartzCore\)$//' "$QUI/finta/SwiftUI.swift" > "$D/src/S_SwiftUI.swift"
sed -e 's/^import \(SwiftUI\|UIKit\|Combine\|QuartzCore\)$//' -e '/^enum GestoFascia/d' -e '/^final class Fotogrammi/d' -e '/^typealias CFTimeInterval/d' "$QUI/finta/piu.swift" > "$D/src/S_piu.swift"
cp "$QUI"/*.swift "$D/src/"
if ! "$SW/usr/bin/swiftc" -swift-version 5 -Onone "$D"/src/*.swift -o "$D/gesti" > "$D/compila.log" 2>&1; then
  echo "il banco non compila (un pezzo dell'app ha cambiato forma: si aggiorna la finta, non l'app):"; grep -E "error" "$D/compila.log" | sort -u | head -20; exit 1
fi
"$D/gesti" | tee "$D/esito.log" | tail -15
grep -q "^TUTTE VERDI" "$D/esito.log"
