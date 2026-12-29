#!/bin/bash
# Prepara una sessione di Claude (Linux, senza Xcode) a controllare il codice di JARVIS prima di spendere un [compila]:
#   1. il compilatore Swift 6.1.3 di Ubuntu 26.04: due pacchetti aperti in /opt/sw, niente installazione di sistema
#      (557 MB da scaricare, 2,4 GB su disco, uno o due minuti);
#   2. la finta di AVFoundation: serve a compilare DialogoVivo.swift, che la usa;
#   3. i pacchetti npm dei controlli (tipi del server, nomi dei simboli di Apple, gli astri degli avvisi del cielo).
# Si può rilanciare quando si vuole: fa solo quello che manca. Tutto fuori dal repository.
#   bash tools/controlli/prepara.sh
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SW="${SW:-/opt/sw}"                       # il compilatore: SEMPRE col percorso intero ($SW/usr/bin/swiftc), mai nel PATH
BANCO="${BANCO:-$(cd "$QUI/../../.." && pwd)/banco-jarvis}"   # accanto al repository: tutto quello che si costruisce: programmi di prova, registri, pacchetti
mkdir -p "$SW" "$BANCO"

if ! "$SW/usr/bin/swiftc" --version >/dev/null 2>&1; then
  echo "Scarico il compilatore Swift (557 MB)…"
  da=http://archive.ubuntu.com/ubuntu/pool/universe/s/swiftlang
  prendi() {  # nome impronta
    curl -fsS --retry 3 -o "$BANCO/$1" "$da/$1"
    echo "$2  $BANCO/$1" | sha256sum -c --quiet
    dpkg-deb -x "$BANCO/$1" "$SW"
    rm -f "$BANCO/$1"
  }
  prendi swiftlang_6.1.3-4build1_amd64.deb    81d4ffe288df114d909c8165e9aa2211b37b24863ca533300caa18a0fc979d67
  prendi libswiftlang_6.1.3-4build1_amd64.deb e85011e34b631bba28b7358176c3721435eeb310ec088330da5b3e21daaf7b31
fi
echo "✓ $("$SW/usr/bin/swiftc" --version 2>&1 | head -1)"

if [ ! -f "$BANCO/finti/libAVFoundation.so" ]; then
  mkdir -p "$BANCO/finti"
  (cd "$BANCO/finti" && "$SW/usr/bin/swiftc" -swift-version 5 -emit-module -emit-library -module-name AVFoundation \
    "$QUI/finti/AVFoundation.swift" -o libAVFoundation.so)
fi
echo "✓ finta di AVFoundation"

if [ ! -d "$BANCO/npm/node_modules/typescript" ] || [ ! -d "$BANCO/npm/node_modules/sf-symbols-typescript" ] || [ ! -d "$BANCO/npm/node_modules/astronomy-engine" ]; then
  mkdir -p "$BANCO/npm"
  (cd "$BANCO/npm" && npm init -y >/dev/null && npm install --silent --no-audit --no-fund typescript@7 sf-symbols-typescript@2.2.0 astronomy-engine@2.1.19)
fi
echo "✓ pacchetti npm (typescript, sf-symbols-typescript, astronomy-engine)"

if python3 -c "import playwright" 2>/dev/null; then echo "✓ Playwright (pagina dello Studio e mockup)"
else echo "· Playwright non c'è: la prova della pagina dello Studio e quella del mockup si saltano (pip install --break-system-packages playwright)"; fi
echo "Pronto: bash tools/controlli/tutto.sh"
