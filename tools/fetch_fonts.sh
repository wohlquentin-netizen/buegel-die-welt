#!/usr/bin/env bash
# Lädt die beiden freien Schriften (SIL Open Font License) für den Build.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/assets/fonts"
mkdir -p "$DEST"
if [ ! -s "$DEST/Bangers-Regular.ttf" ]; then
  curl -fsSL -o "$DEST/Bangers-Regular.ttf" "https://raw.githubusercontent.com/google/fonts/main/ofl/bangers/Bangers-Regular.ttf"
fi
if [ ! -s "$DEST/VarelaRound-Regular.ttf" ]; then
  curl -fsSL -o "$DEST/VarelaRound-Regular.ttf" "https://raw.githubusercontent.com/google/fonts/main/ofl/varelaround/VarelaRound-Regular.ttf"
fi
if [ ! -s "$DEST/OFL-Bangers.txt" ]; then
  curl -fsSL -o "$DEST/OFL-Bangers.txt" "https://raw.githubusercontent.com/google/fonts/main/ofl/bangers/OFL.txt"
fi
if [ ! -s "$DEST/OFL-VarelaRound.txt" ]; then
  curl -fsSL -o "$DEST/OFL-VarelaRound.txt" "https://raw.githubusercontent.com/google/fonts/main/ofl/varelaround/OFL.txt"
fi
echo "Schriften bereit in $DEST"
