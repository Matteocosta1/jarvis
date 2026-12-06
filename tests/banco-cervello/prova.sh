#!/bin/sh
# Il banco del cervello: prima di ogni pubblicazione. Gratis, qualche secondo.
cd "$(dirname "$0")" && python3 -I estrai.py && rm -f mod.js && tsc --target es2022 --module commonjs --skipLibCheck --lib es2022 mod.ts && node prova.js
