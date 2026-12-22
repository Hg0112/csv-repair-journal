#!/usr/bin/env bash
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
moon run cmd/main -- plan fixtures/synthetic.csv fixtures/rules.json "$tmp/journal.json" > "$tmp/report.json"
moon run cmd/main -- apply fixtures/synthetic.csv "$tmp/journal.json" "$tmp/clean.csv"
moon run cmd/main -- undo "$tmp/clean.csv" "$tmp/journal.json" "$tmp/restored.csv"
cmp fixtures/synthetic.csv "$tmp/restored.csv"
printf '\357\273\277id,name,count\r\n1, A ,2\r\n1,A,2' > "$tmp/bom.csv"
moon run cmd/main -- plan "$tmp/bom.csv" fixtures/rules.json "$tmp/bom.json" > /dev/null
moon run cmd/main -- apply "$tmp/bom.csv" "$tmp/bom.json" "$tmp/bom.cleaned.csv"
moon run cmd/main -- undo "$tmp/bom.cleaned.csv" "$tmp/bom.json" "$tmp/bom.restored.csv"
cmp "$tmp/bom.csv" "$tmp/bom.restored.csv"
if moon run cmd/main -- apply "$tmp/clean.csv" "$tmp/journal.json" "$tmp/stale.csv"; then
  echo 'stale input unexpectedly succeeded' >&2; exit 1
fi
test ! -e "$tmp/stale.csv"
cp "$tmp/clean.csv" "$tmp/overwritten.csv"
if moon run cmd/main -- apply fixtures/synthetic.csv "$tmp/journal.json" "$tmp/overwritten.csv"; then
  echo 'existing target unexpectedly overwritten' >&2; exit 1
fi
cmp "$tmp/clean.csv" "$tmp/overwritten.csv"
echo 'CLI byte restoration, BOM preservation, stale-source rejection and existing-output protection passed.'
