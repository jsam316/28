#!/bin/bash
# Plays the same seeded games through the original engine and the Swift one and
# fails at the first difference. Needs Node and Swift, after `npm ci`.
set -euo pipefail
cd "$(dirname "$0")/.."
GAMES=${1:-120}
ROUNDS=${2:-12}
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

# npx runs in the workspace folder, so give it the whole path.
npx tsx "$PWD/parity/trace.ts" "$GAMES" "$ROUNDS" > "$OUT/original.txt"
swift run -c release trace "$GAMES" "$ROUNDS" > "$OUT/swift.txt"
if ! cmp "$OUT/original.txt" "$OUT/swift.txt"; then
  diff "$OUT/original.txt" "$OUT/swift.txt" | head -20
  exit 1
fi
echo "Same $(wc -l < "$OUT/swift.txt" | tr -d ' ') lines over $GAMES games of $ROUNDS rounds."
