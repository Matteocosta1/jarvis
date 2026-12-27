#!/bin/bash
# Compila l'app minuscola per il simulatore dell'iPhone: monta.sh <repository> → stampa il percorso di Scritta.app
set -euo pipefail
QUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; D=/tmp/scritta; rm -rf $D; mkdir -p $D/Scritta.app
python3 "$QUI/estrai.py" "$1" $D > $D/estrai.log
xcrun -sdk iphonesimulator swiftc -swift-version 5 -default-isolation MainActor -enable-upcoming-feature MemberImportVisibility -parse-as-library -O \
  -target arm64-apple-ios17.6-simulator $D/PassiScritta.swift $D/iphone.swift $D/polso.swift "$QUI/Banco.swift" -o $D/Scritta.app/Scritta 2>&1 | tee $D/compila.log >&2
cat > $D/Scritta.app/Info.plist <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>banco.scritta</string><key>CFBundleExecutable</key><string>Scritta</string><key>CFBundleName</key><string>Scritta</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleVersion</key><string>1</string><key>LSRequiresIPhoneOS</key><true/>
<key>MinimumOSVersion</key><string>17.6</string><key>UILaunchScreen</key><dict/><key>UIDeviceFamily</key><array><integer>1</integer></array><key>CADisableMinimumFrameDurationOnPhone</key><true/></dict></plist>
P
codesign -s - --force $D/Scritta.app >&2 2>&1 || true
echo $D/Scritta.app
