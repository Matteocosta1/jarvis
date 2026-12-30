#!/bin/bash
# Banco dell'orologio (30 dic 2026): apre una schermata e tocca davvero una riga dentro la pagina (DitoPolso.m), su un Apple Watch simulato.
# uso: orologio-dito.sh APP TIPO-DI-OROLOGIO RUNTIME DOVE "schermata|testo|variante;schermata|testo|variante;…"
APP="$1"; TIPO="$2"; RT="$3"; E="$4"; STRADE="$5"; mkdir -p "$E"; QUI="$(cd "$(dirname "$0")" && pwd)"
exec > >(tee "$E/giro.log") 2>&1
date; W=$(xcrun simctl create "Dito" "com.apple.CoreSimulator.SimDeviceType.$TIPO" "com.apple.CoreSimulator.SimRuntime.$RT") || { echo "questo orologio non si crea: $TIPO $RT"; exit 3; }
echo "$TIPO · $RT · $W"; xcrun simctl boot "$W"
rm -rf /tmp/polso; mkdir -p /tmp/polso robotPolso; printf '%s\n' "$STRADE" | tr ';' '\n' > /tmp/polso/strade.txt; cat /tmp/polso/strade.txt
ruby -e 'require "xcodeproj"' 2>/dev/null || sudo gem install xcodeproj --no-document
ruby "$QUI/progetto-polso.rb" robotPolso
perl -e 'alarm shift; exec @ARGV' 420 xcrun simctl bootstatus "$W" -b | tail -1; date
xcodebuild build-for-testing -project robotPolso/DitoPolso.xcodeproj -scheme DitoPolso -destination "id=$W" -derivedDataPath ddPolso > "$E/robot-build.log" 2>&1 || { grep -E "error:|warning:" "$E/robot-build.log" | head -30; tail -20 "$E/robot-build.log"; exit 1; }
grep -E "TEST BUILD" "$E/robot-build.log"
ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist")
xcrun simctl install "$W" "$APP" || { echo "non si installa"; exit 4; }
for P in all location microphone; do xcrun simctl privacy "$W" grant $P "$ID" 2>&1 | tail -1; done
xcrun simctl location "$W" set 45.4642,9.19 2>&1 | tail -1
xcodebuild test-without-building -project robotPolso/DitoPolso.xcodeproj -scheme DitoPolso -destination "id=$W" -derivedDataPath ddPolso > "$E/robot-prova.log" 2>&1 & P=$!
FINE=$(( $(date +%s) + 1800 ))
while kill -0 $P 2>/dev/null && [ "$(date +%s)" -lt "$FINE" ]; do
  if [ -s /tmp/polso/foto.txt ]; then N=$(tr -d '?' < /tmp/polso/foto.txt); xcrun simctl io "$W" screenshot --type=jpeg "$E/$N.jpg" > /dev/null 2>&1; rm -f /tmp/polso/foto.txt; fi
  # l'app è ferma da più di 0,7 secondi: si fotografa cosa sta facendo il suo filo principale
  A=$(cut -d' ' -f2 /tmp/polso/fermo.txt 2>/dev/null)
  if [ "${A:-0}" -gt 700 ] 2>/dev/null && [ "${K:-0}" -lt 12 ]; then
    P2=$(pgrep -f "Watch App.app/JarvisOrologio" | head -1); K=$(( ${K:-0} + 1 ))
    [ -n "$P2" ] && sample "$P2" 1 -mayDie -file "$E/campione-$K-$A.txt" > /dev/null 2>&1
  fi
  sleep 0.1
done
for f in ~/Library/Logs/DiagnosticReports/*rologio*; do [ -f "$f" ] && { echo "CADUTA: $f"; head -c 80000 "$f" > "$E/crash-$(basename "$f").txt"; rm -f "$f"; }; done
# chi ha mandato via l'app, secondo watchOS (Carousel è la sua schermata dei quadranti e delle app)
perl -e 'alarm shift; exec @ARGV' 150 xcrun simctl spawn "$W" log show --last 9m --style compact --predicate '(process == "Carousel" OR process == "runningboardd" OR process == "backboardd") AND (eventMessage CONTAINS[c] "discosizer" OR eventMessage CONTAINS[c] "return to clock" OR eventMessage CONTAINS[c] "clockface" OR eventMessage CONTAINS[c] "inactivity" OR eventMessage CONTAINS[c] "wrist")' 2>/dev/null | cut -c1-420 | tail -900 > "$E/quadrante.txt"; wc -l "$E/quadrante.txt"
kill $P 2>/dev/null; cp /tmp/polso/robot.log "$E/" 2>/dev/null; cat "$E/robot.log" 2>/dev/null; tail -4 "$E/robot-prova.log"
xcrun simctl shutdown "$W"; xcrun simctl delete "$W"; date
exit 0
