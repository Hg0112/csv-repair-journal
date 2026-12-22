# CSV Repair Journal

A reversible CSV cleanup experiment for **local files**, implemented in MoonBit.
Traditional validation finds bad rows. This workflow separates inspection,
confirmation, execution and rollback, so cleanup never silently overwrites the
only copy of a dataset. This is a working engineering prototype, not an accepted
competition project or a claim that the package is unique in the ecosystem.

## Install / verify locally

The prototype was developed with moon 0.1.20261207 and moonc 1.0.0-rc2.
Get the official compiler from <https://www.moonbitlang.com/download/> and
check its SHA-256 per the official download instructions. Then:

```bash
moon check --target native --deny-warn
moon test --target native
moon build --target native
bash scripts/test-cli.sh
```

No external MoonBit module dependency. Linux native was tested; other OSes
and backends have not been verified. The public Mooncakes release is
[0.1.0](https://mooncakes.io/docs/Hg0112/csv-repair-journal@0.1.0).

**Module name**: `Hg0112/csv-repair-journal`. Source repository:
<https://github.com/Hg0112/csv-repair-journal>. The source is made available
under the MIT license (see [LICENSE](LICENSE)).

Public registry installation was independently tested in an isolated Linux
installation directory:

```bash
moon install Hg0112/csv-repair-journal/cmd/main@0.1.0 --bin ./bin
./bin/main plan fixtures/synthetic.csv fixtures/rules.json example.journal.json
./bin/main apply fixtures/synthetic.csv example.journal.json example.cleaned.csv
./bin/main undo example.cleaned.csv example.journal.json example.restored.csv
cmp fixtures/synthetic.csv example.restored.csv
```

The downloaded module built successfully; the restored file was byte-identical
to the original synthetic fixture. The [GitHub CI run](https://github.com/Hg0112/csv-repair-journal/actions/runs/51100622130)
completed successfully (16 unit tests and CLI integration checks). These are
technical verification results, not competition acceptance.

The selection feature below is in the 0.2.0 development source; it is not in
the published 0.1.0 package. The 0.2.0 source passed 19 local unit tests and
CLI integration checks; it has not been published to Mooncakes.

## Workflow

```bash
moon run cmd/main -- check fixtures/synthetic.csv fixtures/rules.json
moon run cmd/main -- plan fixtures/synthetic.csv fixtures/rules.json example.journal.json
# Review the printed structured issue/change log and the journal locally first.
moon run cmd/main -- apply fixtures/synthetic.csv example.journal.json example.cleaned.csv
moon run cmd/main -- undo example.cleaned.csv example.journal.json example.restored.csv
cmp fixtures/synthetic.csv example.restored.csv
```

### Optional: approve repair types after review

A reviewer can keep only selected repair categories from an already verified
journal, without editing the rules or trusting hand-edited audit records:

```bash
moon run cmd/main -- select example.journal.json trim-only approved.journal.json
moon run cmd/main -- apply fixtures/synthetic.csv approved.journal.json approved.cleaned.csv
moon run cmd/main -- undo approved.cleaned.csv approved.journal.json approved.restored.csv
cmp fixtures/synthetic.csv approved.restored.csv
```

Modes: `trim-only`, `deduplicate-only`, `all`, `neither`. The command verifies the
original journal, restricts (never expands) its allowed repair types, recalculates
from the original CSV and writes a new independently verified journal. For example,
if two rows only become duplicates after trimming, choosing deduplication alone
will **not** remove them. Validation rules remain active. Review the new journal
before applying it; even `neither` can canonicalize CSV syntax and line endings.
Selection is by entire repair type, not by individual row or cell. Use the actual
selected journal for undo, not the original plan containing different repairs.

Every output path must be new (exclusive file creation). `check` returns 2
if findings exist, 0 if clean, and 1 on error; `plan` returns 0 when a
journal is produced, even if unresolved findings remain. The only repairs
currently supported are **explicitly selected whitespace trimming and
optional exact-row deduplication after trimming**, plus canonical CSV
serialization; missing values, integer problems and irregular-width rows are
reported and retained. The first equivalent row is kept. It cannot infer
business values, normalize IDs, fix malformed CSV syntax or silently discard
width-mismatched rows. Row references are original physical start lines,
including rows containing newlines. Signed ASCII integers are lexical checks,
not number conversion or range validation.

Rules JSON flags:
- `required`: nonblank columns.
- `integer`: ASCII decimal digits with optional leading +/-; empty values
  are allowed unless also marked required.
- `trim`: columns eligible for whitespace trim.
- `deduplicate`: whether to remove duplicate rows (after selected trims).

The parser accepts UTF-8 BOM, quote escaping, embedded comma and line
breaks, CR/LF/CRLF, trailing fields, and Unicode. It rejects malformed quoting
and NUL. Output is canonical CSV with LF separators; originals are preserved
in the journal exactly, so undo restores UTF-8 bytes including BOM and CRLF.

### The value of a verified repair journal

A journal includes the original and canonical cleaned UTF-8 text, rules,
counts, source row locations, diagnostics and before/after repair records.
Apply and undo independently recompute the plan, verify it matches the
journal, and require source/current text to match exactly. If a data file is
edited or the recorded plan is inconsistent, execution is refused. It is not
a digital signature or authenticated audit trail: a person who recomputes an
entire forged journal can create a consistent replacement. Journal privacy
matters: **it contains the entire original dataset**, not merely counts or
hashes. Never put real or sensitive data in a public repo. Size limits: inputs
4 MiB (both original and repaired CSV), rule files 1 MiB, journals 64 MiB.
Canonical serialization can add bytes, even just the final newline. Both `plan`
and `select` reject a repaired result above 4 MiB before creating any journal;
this avoids producing a plan that the CLI would later refuse to apply or undo.
Exactly 4 MiB is allowed. Split large datasets outside this CLI if necessary. Full-buffer design, not for huge or
hostile files or multi-user services.

### Ecosystem positioning / unresolved work

Existing packages already address many CSV workflows. The narrow point of this
experiment is deterministic preparation of a **separate repair journal** from
one source CSV plus explicit rules, precondition-checked apply and exact UTF-8
rollback (including original BOM and line endings). It is not a new parser,
general validation/quality scoring system, cross-table validator, keyed snapshot
diff, collaborative CSV merge, or generic operational transformation engine.
See [related work](RELATED_WORK.md) for what we checked and the considerable
overlap. The documented comparisons do not prove nobody else has a similar
implementation or that a competition reviewer will accept this scope.

Possible later work: approving individual row or cell operations; compact byte-span
journals rather than full snapshots; bounded streaming; authenticated hashes;
atomic output via temporary file. None is implemented yet.

Only synthetic fixture data is included.
