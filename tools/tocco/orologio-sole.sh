#!/bin/bash
# Banco dell'orologio (30 dic 2026): una schermata sola, tante volte, con l'app appena partita. Conta quante volte l'app non torna più.
# uso: orologio-sole.sh APP TIPO-DI-OROLOGIO RUNTIME DOVE "SCHERMATE:VARIANTE:VOLTE[:SECONDI-PRIMA] … riavvia …" (es. "vitals:0:12 cuore,vitals:4:12")
APP="$1"; TIPO="$2"; RT="$3"; E="$4"; COSE="$5"; mkdir -p "$E"
exec > >(tee "$E/giro.log") 2>&1
date; W=$(xcrun simctl create "Polso" "com.apple.CoreSimulator.SimDeviceType.$TIPO" "com.apple.CoreSimulator.SimRuntime.$RT") || { echo "questo orologio non si crea: $TIPO $RT"; exit 3; }
echo "$TIPO · $RT · $W"
xcrun simctl boot "$W"; perl -e 'alarm shift; exec @ARGV' 420 xcrun simctl bootstatus "$W" -b | tail -1; date
ID=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Info.plist"); echo "$ID"
xcrun simctl install "$W" "$APP" || { echo "non si installa"; xcrun simctl delete "$W"; exit 4; }
for P in all location microphone; do xcrun simctl privacy "$W" grant $P "$ID" 2>&1 | tail -1; done
xcrun simctl location "$W" set 45.4642,9.19 2>&1 | tail -1
sleep 30
D="$(xcrun simctl get_app_container "$W" "$ID" data)/Documents"; mkdir -p "$D"
via() { pkill -9 -f "JarvisOrologio Watch App.app/" 2>/dev/null; for i in 1 2 3 4 5 6 7 8 9 10; do pgrep -f "JarvisOrologio Watch App.app/" > /dev/null || break; sleep 0.3; done; }
for C in $COSE; do
  # l'errore di Apple (FB21077151) si vede soprattutto appena riacceso l'orologio
  if [ "$C" = riavvia ]; then via; xcrun simctl shutdown "$W"; sleep 2; xcrun simctl boot "$W"; perl -e 'alarm shift; exec @ARGV' 300 xcrun simctl bootstatus "$W" -b > /dev/null 2>&1; sleep 12; D="$(xcrun simctl get_app_container "$W" "$ID" data)/Documents"; echo "-- riacceso $(date +%T)"; continue; fi
  IFS=: read -r S V N Q <<< "$C"; Q="${Q:-5}"; FERME=0; CAMPIONI=0; NOME="$(echo "$S" | tr ',' '-')-v$V$([ "$Q" = 5 ] || echo "-dopo$Q")"
  for k in $(seq 1 "$N"); do
    via; rm -f "$D/fatto.txt" "$D/registro.txt" "$D/foto.txt"; U="/tmp/uscita-$NOME-$k.txt"; rm -f "$U"
    # con un terminale finto le righe di SwiftUI escono subito, anche se l'app si ferma
    SIMCTL_CHILD_POLSO=1 SIMCTL_CHILD_POLSO_SOLE="$S" SIMCTL_CHILD_POLSO_VARIANTE="$V" SIMCTL_CHILD_POLSO_ATTESA="$Q" xcrun simctl launch --console-pty "$W" "$ID" > "$U" 2>&1 < /dev/null &
    T0=$(date +%s); ESITO=""; A=""
    while [ $(( $(date +%s) - T0 )) -lt $((50 + Q)) ]; do
      [ -f "$D/fatto.txt" ] && { ESITO="torna $(cat "$D/fatto.txt") ms"; break; }
      if grep -q "apro " "$D/registro.txt" 2>/dev/null; then
        [ -n "$A" ] || A=$(date +%s)
        if [ $(( $(date +%s) - A )) -ge 8 ]; then
          ESITO="FERMA"; FERME=$((FERME+1)); P=$(pgrep -f "JarvisOrologio Watch App.app/" | head -1)
          if [ "$CAMPIONI" -lt 1 ]; then CAMPIONI=1; sample "$P" 2 -mayDie -file "$E/campione-$NOME.txt" > /dev/null 2>&1; xcrun simctl io "$W" screenshot --type=jpeg "$E/ferma-$NOME.jpg" > /dev/null 2>&1; fi
          for i in $(seq 1 3); do [ -f "$D/fatto.txt" ] && { ESITO="FERMA, poi torna: $(cat "$D/fatto.txt") ms"; break; }; sleep 1; done
          break
        fi
      fi
      sleep 0.2
    done
    [ -n "$ESITO" ] || ESITO="mai partita ($(tail -1 "$D/registro.txt" 2>/dev/null))"
    [ "$k" -eq 1 ] && [ "$CAMPIONI" -eq 0 ] && xcrun simctl io "$W" screenshot --type=jpeg "$E/$NOME.jpg" > /dev/null 2>&1
    echo "$NOME $k: $ESITO · righe di SwiftUI $(grep -c "changed" "$U" 2>/dev/null) · $(tr -d '\r' < "$U" 2>/dev/null | grep "changed" | sort | uniq -c | sort -rn | head -6 | awk '{$1=$1; print}' | tr '\n' '|' | cut -c1-420)"
    tr -d '\r' < "$U" 2>/dev/null | head -c 30000 > "$E/uscita-$NOME-$k.txt"
  done
  echo "== $NOME: ferma $FERME su $N · $(date +%T)"
done
for f in ~/Library/Logs/DiagnosticReports/*rologio*; do [ -f "$f" ] && { echo "CADUTA: $f"; head -c 80000 "$f" > "$E/crash-$(basename "$f").txt"; rm -f "$f"; }; done
via; xcrun simctl shutdown "$W"; xcrun simctl delete "$W"; date
exit 0
