#!/bin/bash
# Banco dell'orologio (29 dic 2026, sera): installa l'app su un Apple Watch simulato, la fa partire con POLSO=1 e la fotografa quando lo chiede lei.
# uso: orologio.sh CARTELLA-DELL-APP.app TIPO-DI-OROLOGIO RUNTIME DOVE-VANNO-GLI-ESITI
APP="$1"; TIPO="$2"; RT="$3"; E="$4"; mkdir -p "$E"
exec > >(tee "$E/giro.log") 2>&1
date; W=$(xcrun simctl create "Polso" "com.apple.CoreSimulator.SimDeviceType.$TIPO" "com.apple.CoreSimulator.SimRuntime.$RT") || { echo "questo orologio non si crea: $TIPO $RT"; exit 3; }
echo "$TIPO · $RT · $W"
xcrun simctl boot "$W"; perl -e 'alarm shift; exec @ARGV' 420 xcrun simctl bootstatus "$W" -b | tail -2; date
ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist"); echo "$ID"
xcrun simctl install "$W" "$APP" || { echo "non si installa"; xcrun simctl delete "$W"; exit 4; }
xcrun simctl privacy "$W" grant all "$ID" 2>&1 | tail -1; xcrun simctl privacy "$W" grant location "$ID" 2>&1 | tail -1; xcrun simctl privacy "$W" grant microphone "$ID" 2>&1 | tail -1
xcrun simctl location "$W" set 45.4642,9.19 2>&1 | tail -1
sleep 45                                                                 # appena acceso il Mac è tutto preso: l'avvio si vedrebbe a scatti
xcrun simctl io "$W" screenshot --type=jpeg "$E/00-prima.jpg" > /dev/null 2>&1
xcrun simctl io "$W" recordVideo --codec=h264 --force "$E/avvio.mp4" > /tmp/film.log 2>&1 & REC=$!; sleep 3
printf '%s\n' "$MESSAGGIO" | grep -q "^lab:" && export SIMCTL_CHILD_POLSO_LAB=1      # 31 dic: solo il Workshop, in ogni momento di un lavoro
SIMCTL_CHILD_POLSO=1 xcrun simctl launch "$W" "$ID"; T0=$(python3 -c 'import time; print(time.time())')
D="$(xcrun simctl get_app_container "$W" "$ID" data)/Documents"; echo "$D"
# l'avvio è un filmato: si guarda dopo, fotogramma per fotogramma
(sleep 30; kill -INT $REC) > /dev/null 2>&1 &
FINE=$(( $(date +%s) + 1500 )); ULTIMA=$(date +%s)
while [ "$(date +%s)" -lt "$FINE" ]; do
  if [ -f "$D/foto.txt" ]; then
    N=$(cat "$D/foto.txt"); xcrun simctl io "$W" screenshot --type=jpeg "$E/$N.jpg" > /dev/null 2>&1 || echo "foto non riuscita: $N"
    rm -f "$D/foto.txt"; ULTIMA=$(date +%s)
  fi
  [ -f "$D/fine.txt" ] && { echo "finito"; break; }
  FERMA=$(( $(date +%s) - ULTIMA ))
  if [ "$FERMA" -gt 50 ] && [ ! -f "$E/campione.txt" ]; then
    P=$(pgrep -f "JarvisOrologio Watch App.app/" | head -1); echo "da $FERMA secondi non chiede niente: guardo cosa fanno i suoi fili ($P)"; date
    sample "$P" 3 -mayDie -file "$E/campione.txt" > /dev/null 2>&1; xcrun simctl io "$W" screenshot --type=jpeg "$E/ferma.jpg" > /dev/null 2>&1; tail -3 "$D/registro.txt"
  fi
  if [ "$FERMA" -gt 200 ]; then echo "da 200 secondi non chiede niente: mi fermo"; break; fi
  if ! pgrep -f "JarvisOrologio Watch App.app/" > /dev/null; then sleep 1; pgrep -f "JarvisOrologio Watch App.app/" > /dev/null || { echo "L'APP NON C'È PIÙ"; break; }; fi
  sleep 0.15
done
cp "$D/registro.txt" "$E/" 2>/dev/null; cat "$E/registro.txt" 2>/dev/null
perl -e 'alarm shift; exec @ARGV' 200 xcrun simctl spawn "$W" log show --last 40m --style compact --predicate 'process CONTAINS "Orologio" AND (messageType == error OR messageType == fault OR eventMessage CONTAINS[c] "times per frame" OR eventMessage CONTAINS[c] "cycle detected" OR eventMessage CONTAINS[c] "within view updates" OR eventMessage CONTAINS[c] "Modifying state during" OR eventMessage CONTAINS[c] "Publishing changes")' 2>/dev/null | cut -c1-360 | tail -1500 > "$E/lamentele.txt"
for f in ~/Library/Logs/DiagnosticReports/*rologio*; do [ -f "$f" ] && head -c 80000 "$f" > "$E/crash-$(basename "$f").txt" && rm -f "$f"; done
ls "$E" | wc -l; xcrun simctl shutdown "$W"; xcrun simctl delete "$W"; date
exit 0
