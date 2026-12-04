#!/usr/bin/env bash
# No debug stub in release builds (ADR-003 §2, must-change 3; LIO-65 item 8).
#
# Builds the APK twice with the same flags: once from lib/main_dev.dart
# (positive control: the marker MUST be found) and once from lib/main.dart
# (the store build: the marker MUST NOT be found). Searches every
# lib/*/libapp.so inside each APK for the marker string.
#
# Run from the repo root on a dev machine or in CI (Oto wires it up).
# Written by Vera; ask Vera before changing it.
set -euo pipefail

MARKER='LIORA_DEV_STUB'
FLAGS=(--release --split-debug-info=build/symbols)
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

build() { # $1 = entry point, $2 = name
  flutter build apk "${FLAGS[@]}" -t "$1"
  cp build/app/outputs/flutter-apk/app-release.apk "$OUT/$2.apk"
}

extract() { # $1 = apk, $2 = folder
  mkdir -p "$2"
  if command -v unzip >/dev/null 2>&1; then
    unzip -q -o "$1" 'lib/*' -d "$2" || true
  else
    python3 -c 'import sys, zipfile; z = zipfile.ZipFile(sys.argv[1]); z.extractall(sys.argv[2], [n for n in z.namelist() if n.startswith("lib/")])' "$1" "$2"
  fi
}

count_marker() { # $1 = apk; prints how many lib/*/libapp.so files contain the marker
  local apk="$1" dir n=0 found=0
  dir="$(mktemp -d)"
  extract "$apk" "$dir"
  for so in "$dir"/lib/*/libapp.so; do
    [ -f "$so" ] || continue
    found=$((found + 1))
    if LC_ALL=C grep -a -q -F "$MARKER" "$so"; then
      n=$((n + 1))
    fi
  done
  rm -rf "$dir"
  if [ "$found" -eq 0 ]; then
    echo "no lib/*/libapp.so in $apk" >&2
    exit 2
  fi
  echo "$n"
}

build lib/main_dev.dart dev
build lib/main.dart release

dev_hits=$(count_marker "$OUT/dev.apk")
rel_hits=$(count_marker "$OUT/release.apk")
echo "marker in dev build: $dev_hits libapp.so file(s); in release build: $rel_hits"

if [ "$dev_hits" -eq 0 ]; then
  echo "FAIL: positive control. The marker was not found in the main_dev.dart build," >&2
  echo "so this check cannot see the stub. Fix the check before trusting it." >&2
  exit 1
fi
if [ "$rel_hits" -ne 0 ]; then
  echo "FAIL: the debug stub ($MARKER) is in the main.dart release build." >&2
  exit 1
fi
echo "OK: stub present in the dev build only."
