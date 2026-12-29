#!/bin/bash
# costruisce le finte e controlla i file del cielo per iOS (tipi, isolamento, refusi) senza Xcode
set -e
export PATH=/opt/sw/usr/bin:$PATH
Q=/home/claude/cielo/finte; M=$Q/moduli; mkdir -p $M; cd $Q
for m in CoreGraphics Metal QuartzCore CoreText ImageIO AVFoundation UIKit CoreMotion CoreLocation WeatherKit Combine SwiftUI; do
  if [ ! -f $M/$m.swiftmodule ] || [ $m.swift -nt $M/$m.swiftmodule ]; then swiftc -swift-version 5 -emit-module -module-name $m -parse-as-library -I $M $m.swift -o $M/$m.swiftmodule 2>&1 | grep -E "error" | head -20 || true; [ -f $M/$m.swiftmodule ] || { echo "$m non si costruisce"; exit 1; }; fi
done
