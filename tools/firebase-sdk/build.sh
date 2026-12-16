#!/usr/bin/env bash
# Rebuilds app/src/main/assets/www/vendor/firebase.js from the firebase npm package.
# Usage: bash tools/firebase-sdk/build.sh [firebase version]   (needs node + npm)
set -euo pipefail
VER="${1:-13.5.1}"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/../../app/src/main/assets/www/vendor/firebase.js"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp "$HERE/entry.js" "$WORK/"
cd "$WORK"
npm init -y >/dev/null
npm install --no-audit --no-fund --silent "firebase@$VER" esbuild@0.28.2
mkdir -p "$(dirname "$OUT")"
npx esbuild entry.js --bundle --format=iife --global-name=NafasFirebase --platform=browser \
  --target=es2020 --minify --legal-comments=none \
  --banner:js="/* Firebase JS SDK $VER (app, auth, firestore, storage) - Apache License 2.0 - https://github.com/firebase/firebase-js-sdk. Built by tools/firebase-sdk/build.sh */" \
  --outfile="$OUT"
ls -l "$OUT"
