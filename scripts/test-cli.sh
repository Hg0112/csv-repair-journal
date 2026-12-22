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

# Review workflow: only accept trimming, not duplicate removal.
moon run cmd/main -- select "$tmp/journal.json" trim-only "$tmp/selected.json" > "$tmp/selected.report.json"
moon run cmd/main -- apply fixtures/synthetic.csv "$tmp/selected.json" "$tmp/selected.csv"
moon run cmd/main -- undo "$tmp/selected.csv" "$tmp/selected.json" "$tmp/selected.restored.csv"
cmp fixtures/synthetic.csv "$tmp/selected.restored.csv"
if cmp -s "$tmp/clean.csv" "$tmp/selected.csv"; then
  echo 'trim-only selection should retain duplicate rows' >&2; exit 1
fi
if moon run cmd/main -- select "$tmp/journal.json" invalid "$tmp/invalid.json"; then
  echo 'invalid mode unexpectedly succeeded' >&2; exit 1
fi
test ! -e "$tmp/invalid.json"
if moon run cmd/main -- select "$tmp/journal.json" trim-only "$tmp/selected.json"; then
  echo 'selection overwrote existing journal' >&2; exit 1
fi
echo 'Selective repair approval, exact rollback and invalid-mode handling passed.'

# Canonical serialization can grow an exactly 4 MiB input by one byte (LF).
# Neither plan nor select may create journals that the CLI cannot apply/undo.
# Generate synthetic fixtures on demand rather than committing huge data files.
printf 'id,name,count\n1,' > "$tmp/boundary.csv"
head -c $((4194304 - 18)) /dev/zero | tr '\000' 'A' >> "$tmp/boundary.csv"
printf ',1' >> "$tmp/boundary.csv"
test "$(wc -c < "$tmp/boundary.csv")" -eq 4194304
if moon run cmd/main -- plan "$tmp/boundary.csv" fixtures/rules.json "$tmp/toolarge.json" > /dev/null; then
  echo 'oversize repaired output unexpectedly planned' >&2; exit 1
fi
test ! -e "$tmp/toolarge.json"
# One-byte smaller: canonical output reaches the limit exactly, so round trip works.
head -c $((4194304 - 3)) "$tmp/boundary.csv" > "$tmp/fits.csv"
printf ',1' >> "$tmp/fits.csv"
test "$(wc -c < "$tmp/fits.csv")" -eq 4194303
moon run cmd/main -- plan "$tmp/fits.csv" fixtures/rules.json "$tmp/fits.json" > /dev/null
moon run cmd/main -- apply "$tmp/fits.csv" "$tmp/fits.json" "$tmp/fits.cleaned.csv"
test "$(wc -c < "$tmp/fits.cleaned.csv")" -eq 4194304
moon run cmd/main -- undo "$tmp/fits.cleaned.csv" "$tmp/fits.json" "$tmp/fits.restored.csv"
cmp "$tmp/fits.csv" "$tmp/fits.restored.csv"
# Trimming permits this source to fit, but rejecting trimming would exceed the limit.
printf 'id,name,count\n1, ' > "$tmp/trimfits.csv"
head -c $((4194304 - 19)) /dev/zero | tr '\000' 'A' >> "$tmp/trimfits.csv"
printf ',1' >> "$tmp/trimfits.csv"
test "$(wc -c < "$tmp/trimfits.csv")" -eq 4194304
moon run cmd/main -- plan "$tmp/trimfits.csv" fixtures/rules.json "$tmp/trimfits.json" > /dev/null
if moon run cmd/main -- select "$tmp/trimfits.json" neither "$tmp/toolarge-selected.json" > /dev/null; then
  echo 'selection created an oversize-output journal' >&2; exit 1
fi
test ! -e "$tmp/toolarge-selected.json"
echo 'Size boundary checked before plan or selected journal creation; exactly fitting output remains reversible.'
