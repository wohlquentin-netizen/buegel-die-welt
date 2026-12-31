#!/usr/bin/env bash
# Importiert das Projekt und exportiert die Windows-EXE mit eingebettetem PCK.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
GODOT_BIN="${GODOT_BIN:-godot}"
export GODOT_BIN
bash "$ROOT/tools/fetch_fonts.sh"
mkdir -p "$ROOT/build/windows"
echo "== Godot-Import =="
"$GODOT_BIN" --headless --path "$ROOT" --import
echo "== Windows-Export =="
"$GODOT_BIN" --headless --path "$ROOT" --export-release "Windows Desktop" "$ROOT/build/windows/BuegelDieWelt.exe"
if [ ! -s "$ROOT/build/windows/BuegelDieWelt.exe" ]; then
  echo "FEHLER: Windows-EXE wurde nicht erzeugt." >&2
  exit 1
fi
ls -lh "$ROOT/build/windows/BuegelDieWelt.exe"
