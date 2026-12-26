#!/bin/bash
# LA FOTO DEL PALCO senza Xcode: il codice vero che disegna le icone, la ruota e i cinque cerchi (DisegnoPalco, FisicaCerchi, IconeVive, PartiVive)
# gira con una SwiftUI finta che registra ogni tratto; un Chromium lo ridisegna. Serve a guardare un cambio di grafica prima della build.
# Dodici scene in un'immagine sola: fermo · ruota ferma · ruota che gira · ghiera che cresce / tuffo · verso i cerchi · cerchi · si apre /
# aperto · scelta viva · due aperti · le 27 icone vive. I vetri veri, i 120 Hz e i caratteri si vedono solo sull'iPhone.
#   bash tools/controlli/disegno/foto.sh      → $BANCO/disegno/palco.png
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; REPO="$(cd "$QUI/../../.." && pwd)"
SW="${SW:-/opt/sw}"; export BANCO="${BANCO:-$(dirname "$REPO")/banco-jarvis}"
A="$REPO/Untitled Project"; D="$BANCO/disegno"; mkdir -p "$D/modulo"
[ -f "$D/modulo/libSwiftUI.so" ] || (cd "$D/modulo" && "$SW/usr/bin/swiftc" -swift-version 5 -emit-module -emit-library -module-name SwiftUI "$QUI/../gesti/finta/SwiftUI.swift" -o libSwiftUI.so 2>/dev/null)
"$SW/usr/bin/swiftc" -swift-version 5 -parse-as-library -I "$D/modulo" -L "$D/modulo" -lSwiftUI -Xlinker -rpath -Xlinker "$D/modulo" \
  "$A/FisicaCerchi.swift" "$A/IconeVive.swift" "$A/PartiVive.swift" "$A/DisegnoPalco.swift" "$QUI/scene.swift" -o "$D/scene" > "$D/compila.log" 2>&1 \
  || { grep error "$D/compila.log" | sort -u | head -20; exit 1; }
"$D/scene" "$D/scene.js" >/dev/null
cp "$QUI/lettore.html" "$D/"
python3 - <<'P'
import asyncio, os, sys
from playwright.async_api import async_playwright
D = os.environ["BANCO"] + "/disegno/"
async def foto():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(args=["--allow-file-access-from-files"])
        p = await b.new_page(viewport={"width": 393 * 4, "height": 500 * 3}); guasti = []
        p.on("pageerror", lambda e: guasti.append(str(e)[:200]))
        await p.goto("file://" + D + "lettore.html"); await p.add_script_tag(path=D + "scene.js")
        await p.evaluate("vai(SCENE,393,500);0"); await p.screenshot(path=D + "palco.png"); await b.close()
        print("guasti:", guasti) if guasti else print(D + "palco.png")
        sys.exit(1 if guasti else 0)
asyncio.run(foto())
P
