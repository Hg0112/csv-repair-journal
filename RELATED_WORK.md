# Related work: scope comparison

Public project documentation checked 2026-12-22. No other package was cloned,
installed or copied. This is a comparison of documented capabilities, not a
claim that an unlisted feature does not exist in source code or future versions.

| Project and observed version | Documented capabilities relevant here | Difference from this prototype |
|---|---|---|
| [moon-csv-lite 0.1.0](https://mooncakes.io/docs/clhhhhh/moon-csv-lite), [README](https://github.com/clhhhhhh/moon-csv-lite) | Parser/writer, flexible dialects, schema/type checks, audit reports, quality contracts and gates, drift comparisons, normalization and deduplication helpers. | Strong overlap in cleanup and parsing. Published feature list and API do not identify a reversible single-source rules journal with original text binding and exact undo. This prototype does not replace its much broader data-quality and transform toolkit. |
| [MoonFriction current README](https://github.com/Kleinrat/MoonFriction), [0.44.0 docs](https://mooncakes.io/docs/Kleinrat/frictionless%400.44.0) | Frictionless Data Package/Table Schema validation, source locations, typed constraints and references, non-overwriting export, multi-snapshot diagnosis, disk indexes, persisted monitor receipts, replay of successive deliveries and correction checks. README announces 0.44.6. | Substantial validation, history and precondition overlap. Documented mechanisms concern dataset validation/diagnosis, preservation/export and recovery of monitoring state or successive deliveries. No documented single-file rules-based repair plan enabling byte-exact rollback after whitespace edits/deduplication. The registry page for 0.44.6 was not independently readable; the current public repository README was inspected. |
| [Wayfarer 0.1.0](https://mooncakes.io/docs/2515050242/wayfarer%400.1.0), [README](https://github.com/2515050242/wayfarer) | Source-located parsing and validation of groups of related CSVs using declarative profiles; required tables/columns, types, keys, cross-file references, GTFS, JSON diagnostics. No normalization on non-empty rules. | Does not document writing cleaned files or undoing an automated repair. This prototype has no cross-table, key or GTFS rules. |
| [csv-reconcile 0.4.0](https://mooncakes.io/docs/WanderHY/csv-reconcile) | Keyed comparison of two CSV snapshots, detailed before/after differences, release policies and protected-column gates. | Comparison of independently prepared snapshots, not a repair plan generated from one dirty input and replayed/reversed; no such feature identified in the published API or README. |
| [moonbit-csv-preflight 0.5.2](https://mooncakes.io/docs/wh2665840637-ctrl/moonbit-csv-preflight) | December hackathon project, verifies keyed three-way CSV imports and concurrent-edit conflicts; audit records physical lines and base/current/proposed values, output to new file without overwriting, idempotent patch application. | Particularly close on preview, safe apply and data protection. It merges independently edited data from three keyed snapshots; documented modes do not include a rules-generated whitespace/dedup repair journal or exact original UTF-8 restoration. Our prototype has no merge or concurrency resolution. |
| [MoonVerity 0.1.2](https://mooncakes.io/docs/Wchwch777/moonverity) | Executable data contracts, CSV/JSONL normalization, projection, scores, contract comparisons and validation gates. | Overlaps validation and normalization, no documented repair journal/undo command. |
| [opgrain 0.3.2](https://mooncakes.io/docs/sbqrre/opgrain) | Generic JSON0 operational transformation, verified old values, reversible operations, snapshot journals/history, replay, text projection and undo. | Strong overlap in general reversible-operation concepts, but different structured-data/collaborative editing domain; package docs did not identify CSV-specific rule cleaning or literal CSV byte recovery. |

The focused prototype's explicit behaviors are demonstrated by its own tests:
read one fixed UTF-8 CSV and a rule JSON file, prepare a deterministic change plan
without touching the input, validate plan consistency and exact input before
application, retain problematic rows rather than invent values, write new files
only, and recover the original bytes with a separate undo step. There is no
reason to claim novelty in CSV parsing, validation, normalization, deduplication,
audit reporting, generic reversible logging, or protected file writes alone.
An official decision on project fit is still required.
